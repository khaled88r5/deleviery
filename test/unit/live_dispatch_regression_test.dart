import 'dart:convert';

import 'package:deleviery/core/services/driver_location_service.dart';
import 'package:deleviery/core/services/routing_service.dart';
import 'package:deleviery/features/drivers/data/repositories/firestore_driver_repository.dart';
import 'package:deleviery/features/orders/data/repositories/firestore_order_repository.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const start = LatLng(30.04, 31.21);
  const end = LatLng(30.05, 31.22);
  test(
    'road requests share in-flight results and respect GeoJSON order',
    () async {
      var calls = 0;
      final routing = OsrmRoutingService(
        client: MockClient((req) async {
          calls++;
          expect(req.url.path, contains('31.21,30.04;31.22,30.05'));
          return http.Response(
            jsonEncode({
              'code': 'Ok',
              'routes': [
                {
                  'distance': 2200,
                  'duration': 180,
                  'geometry': {
                    'coordinates': [
                      [31.21, 30.04],
                      [31.212, 30.049],
                      [31.22, 30.05],
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      final results = await Future.wait([
        routing.getRoute(origin: start, destination: end),
        routing.getRoute(origin: start, destination: end),
      ]);
      expect(calls, 1);
      expect(results.first.isRealRoad, isTrue);
      expect(results.first.routeGeometry, [
        start,
        const LatLng(30.049, 31.212),
        end,
      ]);
      expect(results[1], same(results[0]));
    },
  );
  test('unavailable road routing never supplies a straight polyline', () async {
    final routing = OsrmRoutingService(
      client: MockClient((_) async => http.Response('', 503)),
    );
    final result = await routing.getRoute(origin: start, destination: end);
    expect(result.isRealRoad, isFalse);
    expect(result.routeGeometry, isEmpty);
    expect(result.distanceMeters, greaterThan(0));
  });
  test(
    'RTDB fixes retain their server time and reject malformed coordinates',
    () {
      final timestamp = DateTime.now().subtract(const Duration(minutes: 6));
      final row = {
        'lat': 30.04,
        'lng': 31.21,
        'status': 'onShift',
        'updatedAt': timestamp.millisecondsSinceEpoch,
      };
      final fix = DriverLiveLocation.fromSnapshot('D1', row)!;
      expect(
        fix.updatedAt.millisecondsSinceEpoch,
        timestamp.millisecondsSinceEpoch,
      );
      expect(fix.isStale(), isTrue);
      expect(
        DriverLiveLocation.fromSnapshot('D1', {...row, 'lat': 'fake'}),
        isNull,
      );
      expect(
        DriverLiveLocation.fromSnapshot('D1', {...row, 'lng': 240}),
        isNull,
      );
      expect(
        DriverLiveLocation.fromSnapshot('D1', {...row, 'updatedAt': null}),
        isNull,
      );
    },
  );
  test('Firestore write failures are not reported as success', () async {
    final orders = FirestoreOrderRepository();
    final drivers = FirestoreDriverRepository();
    addTearDown(orders.dispose);
    addTearDown(drivers.dispose);
    expect(
      (await orders.updateOrderStatus('O1', OrderStatus.delivered)).isSuccess,
      isFalse,
    );
    expect((await orders.deleteOrder('O1')).isSuccess, isFalse);
    expect((await drivers.deleteDriver('D1')).isSuccess, isFalse);
  });
}
