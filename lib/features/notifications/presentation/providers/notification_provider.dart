import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/live_location_sync_service.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../domain/entities/app_notification_entity.dart';

class NotificationProvider extends ChangeNotifier {
  final List<AppNotificationEntity> _notifications = [];
  final _uuid = const Uuid();

  List<AppNotificationEntity> get notifications => List.unmodifiable(_notifications);

  NotificationProvider() {
    // Initial welcome / system notifications
    _notifications.addAll([
      AppNotificationEntity(
        id: 'NOTIF-INIT-1',
        title: 'نظام إدارة التوزيع جاهز',
        message: 'مرحباً بك في نظام التوزيع الذكي. تم تفعيل التتبع اللحظي ومسارات التوصيل.',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        targetRole: NotificationRole.all,
        type: NotificationType.generalAlert,
        isRead: false,
      ),
    ]);

    if (sl.isRegistered<LiveLocationSyncService>()) {
      sl<LiveLocationSyncService>().onNotificationReceived = (notif) => addNotification(notif, broadcast: false);
    }
  }

  List<AppNotificationEntity> getNotificationsForAdmin() {
    return _notifications
        .where((n) => n.targetRole == NotificationRole.admin || n.targetRole == NotificationRole.all)
        .toList();
  }

  int get unreadCountForAdmin {
    return getNotificationsForAdmin().where((n) => !n.isRead).length;
  }

  List<AppNotificationEntity> getNotificationsForDriver(String driverId) {
    return _notifications.where((n) {
      if (n.targetRole == NotificationRole.all) return true;
      if (n.targetRole == NotificationRole.driver) {
        return n.targetDriverId == null || n.targetDriverId == driverId;
      }
      return false;
    }).toList();
  }

  int unreadCountForDriver(String driverId) {
    return getNotificationsForDriver(driverId).where((n) => !n.isRead).length;
  }

  void addNotification(AppNotificationEntity notification, {bool broadcast = true}) {
    final index = _notifications.indexWhere((n) => n.id == notification.id);
    if (index == -1) {
      _notifications.insert(0, notification);
      notifyListeners();

      if (broadcast && sl.isRegistered<LiveLocationSyncService>()) {
        sl<LiveLocationSyncService>().broadcastNotification(notification);
      }
    }
  }

  /// Triggered when Admin edits an assigned order's details (phone, address, coordinates)
  void notifyDriverOrderUpdated({
    required String driverId,
    required OrderEntity order,
    required String updateSummary,
  }) {
    addNotification(
      AppNotificationEntity(
        id: _uuid.v4(),
        title: 'تحديث بيانات الطلب ${order.trackingNumber}',
        message: 'قام المسؤول بتعديل بيانات الطلب الخاص بك: $updateSummary. برجاء مراجعة خط السير.',
        timestamp: DateTime.now(),
        targetRole: NotificationRole.driver,
        targetDriverId: driverId,
        orderId: order.id,
        trackingNumber: order.trackingNumber,
        type: NotificationType.orderUpdatedByAdmin,
        isRead: false,
      ),
    );
  }

  /// Triggered when Driver marks an order as Delivered
  void notifyAdminOrderDelivered({
    required String driverName,
    required OrderEntity order,
  }) {
    addNotification(
      AppNotificationEntity(
        id: _uuid.v4(),
        title: 'تم تسليم الطلب بنجاح',
        message: 'قام السائق $driverName بتوصيل الطلب ${order.trackingNumber} بنجاح للعميل ${order.customerName}.',
        timestamp: DateTime.now(),
        targetRole: NotificationRole.admin,
        orderId: order.id,
        trackingNumber: order.trackingNumber,
        type: NotificationType.orderDeliveredByDriver,
        isRead: false,
      ),
    );
  }

  /// Triggered when an order is assigned or mid-shift dispatched to a driver
  void notifyDriverOrderAssigned({
    required String driverId,
    required OrderEntity order,
    bool isMidShiftHubPickup = false,
  }) {
    addNotification(
      AppNotificationEntity(
        id: _uuid.v4(),
        title: isMidShiftHubPickup ? 'طلب استلام من المركز (Hub Pickup)' : 'إسناد طلب جديد إليك',
        message: isMidShiftHubPickup
            ? 'تم إسناد الطلب ${order.trackingNumber} إليك للاستلام من المركز وتوصيله للعميل ${order.customerName}.'
            : 'تم إسناد الطلب ${order.trackingNumber} إلى قائمة توصيلاتك اليومية.',
        timestamp: DateTime.now(),
        targetRole: NotificationRole.driver,
        targetDriverId: driverId,
        orderId: order.id,
        trackingNumber: order.trackingNumber,
        type: NotificationType.orderAssigned,
        isRead: false,
      ),
    );
  }

  void markAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  void markAllAsReadForAdmin() {
    for (int i = 0; i < _notifications.length; i++) {
      if (_notifications[i].targetRole == NotificationRole.admin || _notifications[i].targetRole == NotificationRole.all) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
    notifyListeners();
  }

  void markAllAsReadForDriver(String driverId) {
    for (int i = 0; i < _notifications.length; i++) {
      if (_notifications[i].targetRole == NotificationRole.all ||
          (_notifications[i].targetRole == NotificationRole.driver &&
              (_notifications[i].targetDriverId == null || _notifications[i].targetDriverId == driverId))) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
    notifyListeners();
  }
}
