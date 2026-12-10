import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/firebase_notification_service.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../domain/entities/app_notification_entity.dart';
import '../../domain/services/order_notification_events.dart';

class NotificationProvider extends ChangeNotifier {
  static const _limit = 100;
  List<AppNotificationEntity> _notifications = [];
  Map<String, OrderNoticeState>? _checkpoint;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _orders;
  String? _key;
  int _generation = 0;
  SharedPreferences? _storage;
  Future<void> _writes = Future<void>.value();
  bool isLoading = false;
  String? error;
  List<AppNotificationEntity> get notifications =>
      List.unmodifiable(_notifications);

  void bind(UserEntity? profile) {
    final session = Firebase.apps.isEmpty
        ? null
        : FirebaseAuth.instance.currentUser;
    final driverId = profile?.driverId;
    final dispatch = profile?.isAdmin ?? false;
    final verified =
        profile != null &&
        session != null &&
        session.email?.toLowerCase() == profile.email.toLowerCase() &&
        (dispatch || (driverId != null && driverId.isNotEmpty));
    final next = verified
        ? 'dispatch_inbox_v1:${session.uid}:${dispatch ? 'admin' : driverId}'
        : null;
    if (next == _key) return;
    final generation = ++_generation;
    _key = next;
    unawaited(_orders?.cancel());
    _orders = null;
    _notifications = [];
    _checkpoint = null;
    _storage = null;
    error = null;
    isLoading = next != null;
    // ProxyProvider can bind while the widget tree is building.
    scheduleMicrotask(() {
      if (generation == _generation) notifyListeners();
    });
    if (next != null) {
      unawaited(_restoreAndListen(next, generation, dispatch, driverId));
    }
  }

  Future<void> _restoreAndListen(
    String key,
    int generation,
    bool dispatch,
    String? driverId,
  ) async {
    try {
      await _writes;
      final storage = await SharedPreferences.getInstance();
      if (generation != _generation) return;
      _storage = storage;
      final raw = storage.getString(key);
      if (raw != null) {
        try {
          final doc = jsonDecode(raw) as Map<String, dynamic>;
          final checkpoint = doc['checkpoint'] as Map<String, dynamic>?;
          _checkpoint = checkpoint?.map(
            (id, v) => MapEntry(id, OrderNoticeState.fromJson(v as List)),
          );
          _notifications = [
            for (final item in doc['inbox'] as List)
              AppNotificationEntity.fromJson(item as Map<String, dynamic>),
          ];
        } catch (_) {
          _checkpoint = null;
        }
      }
      final all = FirebaseFirestore.instance.collection('orders');
      final query = dispatch
          ? all
          : all.where('assigned_driver_id', isEqualTo: driverId);
      isLoading = false;
      notifyListeners();
      _orders = query
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              if (generation != _generation ||
                  snapshot.metadata.isFromCache ||
                  snapshot.metadata.hasPendingWrites) {
                return;
              }
              _accept(snapshot, dispatch, driverId);
            },
            onError: (Object _) {
              if (generation != _generation) return;
              error = 'تعذر استقبال تحديثات الطلبات.';
              notifyListeners();
            },
          );
    } catch (_) {
      if (generation != _generation) return;
      isLoading = false;
      error = 'تعذر فتح الإشعارات على الجهاز.';
      notifyListeners();
    }
  }

  void _accept(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    bool dispatch,
    String? driverId,
  ) {
    final checkpoint = <String, OrderNoticeState>{};
    final previous = _checkpoint;
    final notices = <AppNotificationEntity>[];
    final now = DateTime.now();
    var changed = previous == null || previous.length != snapshot.docs.length;
    for (final row in snapshot.docs) {
      final data = row.data();
      final after = OrderNoticeState.fromOrder(data);
      final before = previous?[row.id];
      checkpoint[row.id] = after;
      if (before?.status == after.status &&
          before?.detailDigest == after.detailDigest) {
        continue;
      }
      changed = true;
      if (previous == null) continue; // First baseline is not a new assignment.
      final notice = compareOrderNotice(
        orderId: row.id,
        before: before,
        after: after,
        detectedAt: now,
        dispatch: dispatch,
        driverId: driverId,
        trackingNumber: data['tracking_number'] as String?,
      );
      if (notice != null) notices.add(notice);
    }
    if (!changed && error == null) return;
    _checkpoint = checkpoint;
    error = null;
    if (notices.isNotEmpty) {
      _notifications = [...notices, ..._notifications].take(_limit).toList();
    }
    _save();
    notifyListeners();
    // If there was a large catch-up, keep each item in the inbox but avoid
    // posting dozens of system alerts all at once.
    if (notices.length > 1) {
      unawaited(
        FirebaseNotificationService.showLocal(
          title: 'تحديثات الطلبات',
          body: 'فيه ${notices.length} تحديثات. راجع الإشعارات في التطبيق.',
        ),
      );
    } else if (notices.isNotEmpty) {
      final notice = notices.single;
      unawaited(
        FirebaseNotificationService.showLocal(
          title: notice.title,
          body: notice.message,
        ),
      );
    }
  }

  void _save() {
    final storage = _storage;
    final key = _key;
    final generation = _generation;
    if (storage == null || key == null) return;
    final json = jsonEncode({
      'checkpoint': _checkpoint?.map(
        (id, state) => MapEntry(id, state.toJson()),
      ),
      'inbox': _notifications.map((n) => n.toJson()).toList(),
    });
    _writes = _writes.then((_) async {
      try {
        if (!await storage.setString(key, json)) {
          throw StateError('Local write failed');
        }
      } catch (_) {
        if (generation != _generation) return;
        error = 'تعذر حفظ الإشعارات على الجهاز.';
        notifyListeners();
      }
    });
  }

  List<AppNotificationEntity> getNotificationsForAdmin() => _notifications
      .where((n) => n.targetRole != NotificationRole.driver)
      .toList();
  int get unreadCountForAdmin =>
      getNotificationsForAdmin().where((n) => !n.isRead).length;
  List<AppNotificationEntity> getNotificationsForDriver(String driverId) =>
      _notifications
          .where(
            (n) =>
                n.targetRole == NotificationRole.all ||
                (n.targetRole == NotificationRole.driver &&
                    n.targetDriverId == driverId),
          )
          .toList();
  int unreadCountForDriver(String driverId) =>
      getNotificationsForDriver(driverId).where((n) => !n.isRead).length;

  @visibleForTesting
  void addNotification(AppNotificationEntity item) {
    if (_notifications.any((n) => n.id == item.id)) return;
    _notifications.insert(0, item);
    notifyListeners();
  }

  Future<void> markAsRead(String id) async => _markMany([id]);
  Future<void> markAllAsReadForAdmin() async => _markMany(
    getNotificationsForAdmin().where((n) => !n.isRead).map((n) => n.id),
  );
  Future<void> markAllAsReadForDriver(String driverId) async => _markMany(
    getNotificationsForDriver(driverId)
        .where((n) => !n.isRead)
        .map((n) => n.id),
  );

  void _markMany(Iterable<String> ids) {
    final selected = ids.toSet();
    if (selected.isEmpty) return;
    _notifications = _notifications
        .map((n) => selected.contains(n.id) ? n.copyWith(isRead: true) : n)
        .toList();
    _save();
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    unawaited(_orders?.cancel());
    super.dispose();
  }
}
