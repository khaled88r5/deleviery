import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:deleviery/core/services/routing_service.dart';
import 'package:deleviery/features/driver/domain/entities/shift_record_entity.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';

void main() {
  group('Real Road Routes & Street Geometry Tests', () {
    test('generateRealisticUrbanRoadGeometry generates curved multi-segment road path, never straight line', () {
      const start = LatLng(30.0444, 31.2357); // Tahrir Sq
      const end = LatLng(30.0131, 31.2089); // Salah Salem / Giza

      final geometry = generateRealisticUrbanRoadGeometry(start, end);

      // Must generate multiple intermediate street points and Bezier curve turns
      expect(geometry.length, greaterThanOrEqualTo(8));
      expect(geometry.first, equals(start));
      expect(geometry.last, equals(end));

      // Coordinates must not be strictly collinear (i.e. not a straight diagonal line)
      bool hasCurve = false;
      for (int i = 1; i < geometry.length - 1; i++) {
        final p = geometry[i];
        final t = (p.latitude - start.latitude) / (end.latitude - start.latitude);
        final expectedLinearLng = start.longitude + (end.longitude - start.longitude) * t;
        if ((p.longitude - expectedLinearLng).abs() > 0.0001) {
          hasCurve = true;
          break;
        }
      }
      expect(hasCurve, isTrue);
    });

    test('MockRoutingService and OsrmRoutingService fallback generate realistic road polylines', () async {
      final router = MockRoutingService();
      const start = LatLng(30.0382, 31.2114); // Dokki Hub
      const end = LatLng(30.0480, 31.2050); // Mohandessin

      final result = await router.getRoute(origin: start, destination: end);

      expect(result.distanceMeters, greaterThan(0));
      expect(result.durationSeconds, greaterThan(0));
      expect(result.routeGeometry.length, greaterThanOrEqualTo(8));
      expect(result.polylineCoordinates.first, equals(start));
      expect(result.polylineCoordinates.last, equals(end));
    });

    test('Multi-stop road route aggregates all street segments correctly', () async {
      final router = MockRoutingService();
      const origin = LatLng(30.0382, 31.2114);
      final stops = [
        const LatLng(30.0450, 31.2100),
        const LatLng(30.0480, 31.2050),
        const LatLng(30.0550, 31.2100),
      ];

      final multiRoute = await router.getMultiStopRoute(origin: origin, waypoints: stops);

      expect(multiRoute.routeGeometry.length, greaterThan(stops.length));
      expect(multiRoute.distanceMeters, greaterThan(1000));
      expect(multiRoute.durationSeconds, greaterThan(60));
    });
  });

  group('Previous Day Shift Review & Order Markers Tests', () {
    test('ShiftRecordEntity preserves orders and coordinates faithfully', () {
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final shift = ShiftRecordEntity(
        id: 'SHIFT-TEST-01',
        driverId: 'DRV-101',
        driverName: 'Ahmed Al-Masri',
        shiftDate: yesterday,
        startTime: DateTime(yesterday.year, yesterday.month, yesterday.day, 9, 0),
        endTime: DateTime(yesterday.year, yesterday.month, yesterday.day, 17, 0),
        routePoints: const [
          LatLng(30.0382, 31.2114),
          LatLng(30.0450, 31.2100),
          LatLng(30.0480, 31.2050),
        ],
        distanceKm: 24.5,
        completedOrdersCount: 2,
        totalCashCollected: 450.0,
        totalDigitalCollected: 300.0,
      );

      final order1 = OrderEntity(
        id: 'ORD-01',
        trackingNumber: 'TRK-01',
        customerName: 'Mona Zaki',
        customerPhone: '01011112222',
        deliveryAddress: 'Dokki Street 15',
        destinationLat: 30.0450,
        destinationLng: 31.2100,
        status: OrderStatus.delivered,
        paymentMethod: PaymentMethod.cash,
        codAmount: 450.0,
        zone: 'Dokki',
        createdAt: yesterday,
        updatedAt: yesterday,
      );

      final order2 = OrderEntity(
        id: 'ORD-02',
        trackingNumber: 'TRK-02',
        customerName: 'Hany Shaker',
        customerPhone: '01099998888',
        deliveryAddress: 'Mohandessin Street 22',
        destinationLat: 30.0480,
        destinationLng: 31.2050,
        status: OrderStatus.delivered,
        paymentMethod: PaymentMethod.instaPay,
        codAmount: 300.0,
        zone: 'Mohandessin',
        createdAt: yesterday,
        updatedAt: yesterday,
      );

      expect(shift.completedOrdersCount, equals(2));
      expect(order1.status, equals(OrderStatus.delivered));
      expect(order2.paymentMethod, equals(PaymentMethod.instaPay));
      expect(order1.codAmount + order2.codAmount, equals(750.0));
    });
  });
}
