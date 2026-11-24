enum NotificationRole {
  admin,
  driver,
  all,
}

enum NotificationType {
  orderUpdatedByAdmin,
  orderDeliveredByDriver,
  orderAssigned,
  shiftEvent,
  generalAlert,
}

class AppNotificationEntity {
  final String id;
  final String title;
  final String message;
  final DateTime timestamp;
  final NotificationRole targetRole;
  final String? targetDriverId;
  final String? orderId;
  final String? trackingNumber;
  final NotificationType type;
  final bool isRead;

  const AppNotificationEntity({
    required this.id,
    required this.title,
    required this.message,
    required this.timestamp,
    required this.targetRole,
    this.targetDriverId,
    this.orderId,
    this.trackingNumber,
    required this.type,
    this.isRead = false,
  });

  AppNotificationEntity copyWith({
    String? id,
    String? title,
    String? message,
    DateTime? timestamp,
    NotificationRole? targetRole,
    String? targetDriverId,
    String? orderId,
    String? trackingNumber,
    NotificationType? type,
    bool? isRead,
  }) {
    return AppNotificationEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      timestamp: timestamp ?? this.timestamp,
      targetRole: targetRole ?? this.targetRole,
      targetDriverId: targetDriverId ?? this.targetDriverId,
      orderId: orderId ?? this.orderId,
      trackingNumber: trackingNumber ?? this.trackingNumber,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
      'targetRole': targetRole.name,
      'targetDriverId': targetDriverId,
      'orderId': orderId,
      'trackingNumber': trackingNumber,
      'type': type.name,
      'isRead': isRead,
    };
  }

  factory AppNotificationEntity.fromJson(Map<String, dynamic> json) {
    return AppNotificationEntity(
      id: json['id'] as String,
      title: json['title'] as String,
      message: json['message'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      targetRole: NotificationRole.values.firstWhere(
        (r) => r.name == json['targetRole'],
        orElse: () => NotificationRole.all,
      ),
      targetDriverId: json['targetDriverId'] as String?,
      orderId: json['orderId'] as String?,
      trackingNumber: json['trackingNumber'] as String?,
      type: NotificationType.values.firstWhere(
        (t) => t.name == json['type'],
        orElse: () => NotificationType.generalAlert,
      ),
      isRead: json['isRead'] as bool? ?? false,
    );
  }
}
