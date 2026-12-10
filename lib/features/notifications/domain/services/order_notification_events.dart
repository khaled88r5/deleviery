import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../entities/app_notification_entity.dart';

/// Small checkpoint for comparing confirmed snapshots. Contact information and
/// street addresses are not stored in the device inbox/checkpoint.
class OrderNoticeState {
  final String status;
  final String detailDigest;
  const OrderNoticeState(this.status, this.detailDigest);

  factory OrderNoticeState.fromOrder(Map<String, dynamic> order) =>
      OrderNoticeState(
        order['status'] as String? ?? '',
        sha256
            .convert(
              utf8.encode(
                jsonEncode([
                  for (final field in const [
                    'customer_phone',
                    'delivery_address',
                    'destination_lat',
                    'destination_lng',
                  ])
                    order[field],
                ]),
              ),
            )
            .toString(),
      );

  List<String> toJson() => [status, detailDigest];
  factory OrderNoticeState.fromJson(List<dynamic> json) =>
      OrderNoticeState(json[0] as String, json[1] as String);
}

AppNotificationEntity? compareOrderNotice({
  required String orderId,
  required OrderNoticeState? before,
  required OrderNoticeState after,
  required DateTime detectedAt,
  required bool dispatch,
  String? driverId,
  String? trackingNumber,
}) {
  final String title;
  final String body;
  final NotificationType type;
  if (dispatch) {
    if (before?.status == after.status) return null;
    switch (after.status) {
      case 'pickedUp':
        title = 'السائق استلم الطلب';
      case 'delivered':
        title = 'الطلب اتسلّم';
      case 'failed':
        title = 'تعذر تسليم الطلب';
      default:
        return null;
    }
    body = 'راجع آخر حالة للطلب في التطبيق.';
    type = NotificationType.orderDeliveredByDriver;
  } else if (before == null &&
      (after.status == 'assigned' || after.status == 'pickedUp')) {
    title = 'إسناد طلب جديد';
    body = 'افتح التطبيق لمراجعة الطلب.';
    type = NotificationType.orderAssigned;
  } else if (before != null &&
      before.detailDigest != after.detailDigest &&
      (after.status == 'assigned' || after.status == 'pickedUp')) {
    title = 'بيانات الطلب اتغيرت';
    body = 'راجع العنوان وتفاصيل التوصيل في التطبيق.';
    type = NotificationType.orderUpdatedByAdmin;
  } else {
    return null;
  }
  return AppNotificationEntity(
    id: '$orderId:${type.name}:${detectedAt.microsecondsSinceEpoch}',
    title: title,
    message: body,
    timestamp: detectedAt,
    targetRole: dispatch ? NotificationRole.admin : NotificationRole.driver,
    targetDriverId: driverId,
    orderId: orderId,
    trackingNumber: trackingNumber,
    type: type,
  );
}
