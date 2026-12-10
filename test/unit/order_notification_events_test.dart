import 'package:deleviery/features/notifications/domain/entities/app_notification_entity.dart';
import 'package:deleviery/features/notifications/domain/services/order_notification_events.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const assigned = {'status': 'assigned', 'delivery_address': 'Address 1'};
  final now = DateTime(2026, 12, 10);
  AppNotificationEntity? compare(
    Map<String, dynamic>? before,
    Map<String, dynamic> after, {
    bool dispatch = false,
  }) => compareOrderNotice(
    orderId: 'O1',
    before: before == null ? null : OrderNoticeState.fromOrder(before),
    after: OrderNoticeState.fromOrder(after),
    detectedAt: now,
    dispatch: dispatch,
    driverId: dispatch ? null : 'D1',
  );
  test('new assignment notifies a driver, not dispatch', () {
    final result = compare(null, assigned)!;
    expect(result.type, NotificationType.orderAssigned);
    expect(result.targetDriverId, 'D1');
    expect(compare(null, assigned, dispatch: true), isNull);
  });
  test('address or coordinate edit notifies driver, reorder does not', () {
    for (final edit in [
      {'delivery_address': 'Address 2'},
      {'destination_lng': 31.18},
    ]) {
      expect(
        compare(assigned, {...assigned, ...edit})?.type,
        NotificationType.orderUpdatedByAdmin,
      );
    }
    expect(compare(assigned, {...assigned, 'delivery_sequence': 4}), isNull);
    expect(compare(assigned, assigned), isNull);
  });
  test('dispatch gets distinct pickup, delivered and failure alerts', () {
    final titles = ['pickedUp', 'delivered', 'failed'].map((status) {
      final after = {...assigned, 'status': status};
      expect(compare(assigned, after), isNull);
      expect(compare(after, after, dispatch: true), isNull);
      return compare(assigned, after, dispatch: true)!.title;
    }).toSet();
    expect(titles, hasLength(3));
  });
  test(
    'persisted comparison checkpoint contains no raw contact or street text',
    () {
      final checkpoint = OrderNoticeState.fromOrder({
        ...assigned,
        'customer_phone': '555555',
      }).toJson();
      expect(checkpoint.join(':'), isNot(contains('Address 1')));
      expect(checkpoint.join(':'), isNot(contains('555555')));
      expect(OrderNoticeState.fromJson(checkpoint).toJson(), checkpoint);
    },
  );
}
