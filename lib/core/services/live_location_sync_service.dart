import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../../features/drivers/data/models/driver_model.dart';
import '../../features/drivers/domain/entities/driver_entity.dart';
import '../../features/notifications/domain/entities/app_notification_entity.dart';
import '../../features/orders/data/models/order_model.dart';
import '../../features/orders/domain/entities/order_entity.dart';

/// CloudDataSyncService / LiveLocationSyncService
/// Provides real-time bidirectional synchronization between Driver (phone)
/// and Admin (laptop/web/desktop) for locations, orders, drivers, and notifications.
class LiveLocationSyncService {
  static const String topic = 'dms_cloud_sync_64492';
  static const String baseUrl = 'https://ntfy.sh/$topic';

  // Primary reliable relay bridge
  static const String webhookToken = '707c2430-c4de-4a0d-9fa3-39f0a484878f';
  static const String webhookUrl = 'https://webhook.site/$webhookToken';
  static const String webhookPollUrl = 'https://webhook.site/token/$webhookToken/requests?per_page=12';

  final String instanceId = const Uuid().v4();
  final Set<String> _processedUuids = {};

  Timer? _pollTimer;
  int _lastSinceTimestamp = 0;
  bool _isListening = false;
  DateTime? _lastLocationBroadcastTime;

  // Callbacks for incoming cloud events
  void Function(String driverId, double lat, double lng, String? status)? onLocationReceived;
  void Function(OrderModel order)? onOrderCreated;
  void Function(OrderModel order, String updateSummary)? onOrderUpdated;
  void Function(
    String orderId,
    OrderStatus status,
    PaymentMethod? paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
    String? failureReason,
  )? onOrderStatusUpdated;
  void Function(String orderId, String driverId, String driverName, bool isHubPickup)? onOrderAssigned;
  void Function(DriverModel driver)? onDriverCreated;
  void Function(DriverModel driver)? onDriverUpdated;
  void Function(String driverId)? onDriverDeleted;
  void Function(AppNotificationEntity notification)? onNotificationReceived;

  // ---------------------------------------------------------------------------
  // ENTITY TO JSON HELPERS
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _orderEntityToJson(OrderEntity o) {
    if (o is OrderModel) return o.toJson();
    return {
      'id': o.id,
      'tracking_number': o.trackingNumber,
      'customer_name': o.customerName,
      'customer_phone': o.customerPhone,
      'delivery_address': o.deliveryAddress,
      'delivery_notes': o.deliveryNotes,
      'destination_lat': o.destinationLat,
      'destination_lng': o.destinationLng,
      'status': o.status.name,
      'assigned_driver_id': o.assignedDriverId,
      'assigned_driver_name': o.assignedDriverName,
      'created_at': o.createdAt.toIso8601String(),
      'updated_at': o.updatedAt.toIso8601String(),
      'assigned_at': o.assignedAt?.toIso8601String(),
      'picked_up_at': o.pickedUpAt?.toIso8601String(),
      'delivered_at': o.deliveredAt?.toIso8601String(),
      'failure_reason': o.failureReason,
      'package_description': o.packageDescription,
      'package_weight_kg': o.packageWeightKg,
      'cod_amount': o.codAmount,
      'zone': o.zone,
      'delivery_sequence': o.deliverySequence,
      'payment_method': o.paymentMethod?.name,
      'pod_receipt_url': o.podReceiptUrl,
      'driver_notes': o.driverNotes,
    };
  }

  Map<String, dynamic> _driverEntityToJson(DriverEntity d) {
    if (d is DriverModel) return d.toJson();
    return {
      'id': d.id,
      'name': d.name,
      'phone': d.phone,
      'email': d.email,
      'vehicle_type': d.vehicleType,
      'license_plate': d.licensePlate,
      'status': d.status.name,
      'current_latitude': d.currentLatitude,
      'current_longitude': d.currentLongitude,
      'max_concurrent_orders': d.maxConcurrentOrders,
      'rating': d.rating,
      'total_deliveries_completed': d.totalDeliveriesCompleted,
      'shift_started_at': d.shiftStartedAt?.toIso8601String(),
      'assigned_zone': d.assignedZone,
      'last_location_update': d.lastLocationUpdate.toIso8601String(),
    };
  }

  // ---------------------------------------------------------------------------
  // PUBLISHING / BROADCAST METHODS
  // ---------------------------------------------------------------------------

  Future<bool> _publish(Map<String, dynamic> data) async {
    data['instanceId'] = instanceId;
    data['sentAt'] = DateTime.now().millisecondsSinceEpoch;
    final jsonStr = jsonEncode(data);

    bool ok = false;

    // 1. Primary Publish to Webhook Relay
    try {
      final res = await http.post(
        Uri.parse(webhookUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonStr,
      ).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        ok = true;
      }
    } catch (_) {}

    // 2. Secondary Publish to ntfy
    try {
      final res = await http.post(
        Uri.parse(baseUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonStr,
      ).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        ok = true;
      }
    } catch (_) {}

    return ok;
  }

  /// Driver broadcasts real-time GPS location
  Future<bool> broadcastLocation({
    required String driverId,
    required String driverName,
    required double lat,
    required double lng,
    String? status,
  }) async {
    final now = DateTime.now();
    if (_lastLocationBroadcastTime != null && now.difference(_lastLocationBroadcastTime!).inSeconds < 2) {
      return true; // Throttled to avoid network spamming
    }
    _lastLocationBroadcastTime = now;

    return _publish({
      'type': 'driver_location',
      'driverId': driverId,
      'driverName': driverName,
      'lat': lat,
      'lng': lng,
      'status': status ?? 'onShift',
    });
  }

  /// Broadcast when an order is updated by Admin or Driver
  Future<bool> broadcastOrderUpdated(OrderEntity order, String updateSummary) async {
    return _publish({
      'type': 'order_updated',
      'order': _orderEntityToJson(order),
      'updateSummary': updateSummary,
    });
  }

  /// Broadcast when a new order is created
  Future<bool> broadcastOrderCreated(OrderEntity order) async {
    return _publish({
      'type': 'order_created',
      'order': _orderEntityToJson(order),
    });
  }

  /// Broadcast when order status changes (e.g. Delivered with POD, In Transit, Failed)
  Future<bool> broadcastOrderStatusUpdated({
    required String orderId,
    required OrderStatus status,
    PaymentMethod? paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
    String? failureReason,
  }) async {
    return _publish({
      'type': 'order_status_updated',
      'orderId': orderId,
      'status': status.name,
      'paymentMethod': paymentMethod?.name,
      'podReceiptUrl': podReceiptUrl,
      'driverNotes': driverNotes,
      'failureReason': failureReason,
    });
  }

  /// Broadcast when order is assigned to a courier
  Future<bool> broadcastOrderAssigned({
    required String orderId,
    required String driverId,
    required String driverName,
    bool isHubPickup = false,
  }) async {
    return _publish({
      'type': 'order_assigned',
      'orderId': orderId,
      'driverId': driverId,
      'driverName': driverName,
      'isHubPickup': isHubPickup,
    });
  }

  /// Broadcast when a driver profile is created
  Future<bool> broadcastDriverCreated(DriverEntity driver) async {
    return _publish({
      'type': 'driver_created',
      'driver': _driverEntityToJson(driver),
    });
  }

  /// Broadcast when a driver profile is updated
  Future<bool> broadcastDriverUpdated(DriverEntity driver) async {
    return _publish({
      'type': 'driver_updated',
      'driver': _driverEntityToJson(driver),
    });
  }

  /// Broadcast when a driver profile is deleted
  Future<bool> broadcastDriverDeleted(String driverId) async {
    return _publish({
      'type': 'driver_deleted',
      'driverId': driverId,
    });
  }

  /// Broadcast system notification across devices
  Future<bool> broadcastNotification(AppNotificationEntity notification) async {
    return _publish({
      'type': 'app_notification',
      'notification': {
        'id': notification.id,
        'title': notification.title,
        'message': notification.message,
        'timestamp': notification.timestamp.toIso8601String(),
        'target_role': notification.targetRole.name,
        'target_driver_id': notification.targetDriverId,
        'order_id': notification.orderId,
        'tracking_number': notification.trackingNumber,
        'type': notification.type.name,
        'is_read': notification.isRead,
      },
    });
  }

  // ---------------------------------------------------------------------------
  // LISTENING / SUBSCRIBING
  // ---------------------------------------------------------------------------

  /// Starts cross-device synchronization loop
  void startSync({
    void Function(String driverId, double lat, double lng, String? status)? onLocation,
    void Function(OrderModel order)? onOrderNew,
    void Function(OrderModel order, String updateSummary)? onOrderEdit,
    void Function(
      String orderId,
      OrderStatus status,
      PaymentMethod? paymentMethod,
      String? podReceiptUrl,
      String? driverNotes,
      String? failureReason,
    )? onStatusChange,
    void Function(String orderId, String driverId, String driverName, bool isHubPickup)? onAssign,
    void Function(DriverModel driver)? onDriverNew,
    void Function(DriverModel driver)? onDriverEdit,
    void Function(String driverId)? onDriverRemove,
    void Function(AppNotificationEntity notification)? onNotif,
  }) {
    if (onLocation != null) onLocationReceived = onLocation;
    if (onOrderNew != null) onOrderCreated = onOrderNew;
    if (onOrderEdit != null) onOrderUpdated = onOrderEdit;
    if (onStatusChange != null) onOrderStatusUpdated = onStatusChange;
    if (onAssign != null) onOrderAssigned = onAssign;
    if (onDriverNew != null) onDriverCreated = onDriverNew;
    if (onDriverEdit != null) onDriverUpdated = onDriverEdit;
    if (onDriverRemove != null) onDriverDeleted = onDriverRemove;
    if (onNotif != null) onNotificationReceived = onNotif;

    if (_isListening) return;
    _isListening = true;
    _lastSinceTimestamp = (DateTime.now().subtract(const Duration(minutes: 5)).millisecondsSinceEpoch / 1000).round();

    // Initial poll
    _pollSync();

    // Continuous poll every 3s
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _pollSync();
    });
  }

  /// Backwards-compatible alias for admin sync
  void startAdminSync({
    required void Function(String driverId, double lat, double lng, String? status) onLocationReceived,
  }) {
    startSync(onLocation: onLocationReceived);
  }

  Future<void> _pollSync() async {
    // 1. Primary Poll from Webhook Relay
    try {
      final res = await http.get(Uri.parse(webhookPollUrl)).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final dataList = decoded['data'] as List?;
        if (dataList != null) {
          for (final item in dataList.reversed) {
            final uuid = item['uuid'] as String?;
            if (uuid == null || _processedUuids.contains(uuid)) continue;
            _processedUuids.add(uuid);
            if (_processedUuids.length > 500) {
              _processedUuids.remove(_processedUuids.first);
            }

            final content = item['content'] as String?;
            if (content != null && content.isNotEmpty) {
              try {
                final payload = jsonDecode(content);
                final senderId = payload['instanceId'] as String?;
                if (senderId != null && senderId == instanceId) continue;
                final type = payload['type'] as String?;
                _dispatchIncomingEvent(type, payload);
              } catch (_) {}
            }
          }
        }
      }
    } catch (e) {
      debugPrint('ℹ️ [CloudSync] Webhook poll check note: $e');
    }

    // 2. Secondary poll from ntfy (if available)
    try {
      final uri = Uri.parse('$baseUrl/json?poll=1&since=$_lastSinceTimestamp');
      final res = await http.get(uri).timeout(const Duration(seconds: 2));
      if (res.statusCode == 200) {
        final lines = res.body.split('\n');
        for (final line in lines) {
          if (line.trim().isEmpty) continue;
          try {
            final json = jsonDecode(line);
            if (json['event'] == 'message' && json['message'] != null) {
              final time = json['time'] as int?;
              if (time != null && time > _lastSinceTimestamp) {
                _lastSinceTimestamp = time;
              }

              final payload = jsonDecode(json['message']);
              final senderId = payload['instanceId'] as String?;
              if (senderId != null && senderId == instanceId) continue;

              final type = payload['type'] as String?;
              _dispatchIncomingEvent(type, payload);
            }
          } catch (e) {
            debugPrint('⚠️ [CloudSync] Error parsing line: $e');
          }
        }
      }
    } catch (_) {}
  }

  void _dispatchIncomingEvent(String? type, Map<String, dynamic> payload) {
    switch (type) {
      case 'driver_location':
        final driverId = payload['driverId'] as String?;
        final lat = (payload['lat'] as num?)?.toDouble();
        final lng = (payload['lng'] as num?)?.toDouble();
        final status = payload['status'] as String?;
        if (driverId != null && lat != null && lng != null) {
          onLocationReceived?.call(driverId, lat, lng, status);
        }
        break;

      case 'order_created':
        final orderJson = payload['order'] as Map<String, dynamic>?;
        if (orderJson != null) {
          final order = OrderModel.fromJson(orderJson);
          onOrderCreated?.call(order);
        }
        break;

      case 'order_updated':
        final orderJson = payload['order'] as Map<String, dynamic>?;
        final summary = payload['updateSummary'] as String? ?? 'تحديث في بيانات الطلب والموقع';
        if (orderJson != null) {
          final order = OrderModel.fromJson(orderJson);
          onOrderUpdated?.call(order, summary);
        }
        break;

      case 'order_status_updated':
        final orderId = payload['orderId'] as String?;
        final statusStr = payload['status'] as String?;
        final paymentStr = payload['paymentMethod'] as String?;
        final podReceiptUrl = payload['podReceiptUrl'] as String?;
        final driverNotes = payload['driverNotes'] as String?;
        final failureReason = payload['failureReason'] as String?;
        if (orderId != null && statusStr != null) {
          final status = OrderStatus.values.firstWhere((s) => s.name == statusStr, orElse: () => OrderStatus.pending);
          final payment = paymentStr != null
              ? PaymentMethod.values.firstWhere((p) => p.name == paymentStr, orElse: () => PaymentMethod.cash)
              : null;
          onOrderStatusUpdated?.call(orderId, status, payment, podReceiptUrl, driverNotes, failureReason);
        }
        break;

      case 'order_assigned':
        final orderId = payload['orderId'] as String?;
        final driverId = payload['driverId'] as String?;
        final driverName = payload['driverName'] as String? ?? 'سائق';
        final isHub = payload['isHubPickup'] as bool? ?? false;
        if (orderId != null && driverId != null) {
          onOrderAssigned?.call(orderId, driverId, driverName, isHub);
        }
        break;

      case 'driver_created':
        final driverJson = payload['driver'] as Map<String, dynamic>?;
        if (driverJson != null) {
          final driver = DriverModel.fromJson(driverJson);
          onDriverCreated?.call(driver);
        }
        break;

      case 'driver_updated':
        final driverJson = payload['driver'] as Map<String, dynamic>?;
        if (driverJson != null) {
          final driver = DriverModel.fromJson(driverJson);
          onDriverUpdated?.call(driver);
        }
        break;

      case 'driver_deleted':
        final driverId = payload['driverId'] as String?;
        if (driverId != null) {
          onDriverDeleted?.call(driverId);
        }
        break;

      case 'app_notification':
        final notifJson = payload['notification'] as Map<String, dynamic>?;
        if (notifJson != null) {
          final notif = AppNotificationEntity(
            id: notifJson['id'] as String? ?? const Uuid().v4(),
            title: notifJson['title'] as String? ?? 'إشعار جديد',
            message: notifJson['message'] as String? ?? '',
            timestamp: DateTime.tryParse(notifJson['timestamp'] as String? ?? '') ?? DateTime.now(),
            targetRole: NotificationRole.values.firstWhere(
              (r) => r.name == notifJson['target_role'],
              orElse: () => NotificationRole.all,
            ),
            targetDriverId: notifJson['target_driver_id'] as String?,
            orderId: notifJson['order_id'] as String?,
            trackingNumber: notifJson['tracking_number'] as String?,
            type: NotificationType.values.firstWhere(
              (t) => t.name == notifJson['type'],
              orElse: () => NotificationType.generalAlert,
            ),
            isRead: notifJson['is_read'] as bool? ?? false,
          );
          onNotificationReceived?.call(notif);
        }
        break;
    }
  }

  void stopAdminSync() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _isListening = false;
  }

  void stopSync() => stopAdminSync();

  void dispose() {
    stopAdminSync();
  }
}
