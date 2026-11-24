import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:deleviery/core/services/location_link_parser.dart';
import 'package:deleviery/core/services/route_optimization_service.dart';
import 'package:deleviery/core/services/mid_shift_pickup_service.dart';
import 'package:deleviery/core/services/routing_service.dart';
import 'package:deleviery/features/admin/domain/entities/distribution_hub.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';
import 'package:deleviery/features/drivers/domain/entities/driver_entity.dart';

void main() {
  group('LocationLinkParser Tests', () {
    test('Parses raw coordinates string accurately', () {
      final loc = LocationLinkParser.parseLocation('30.0444, 31.2357');
      expect(loc, isNotNull);
      expect(loc!.latitude, closeTo(30.0444, 0.0001));
      expect(loc.longitude, closeTo(31.2357, 0.0001));
    });

    test('Parses Google Maps URL with ?q= query parameter', () {
      final loc = LocationLinkParser.parseLocation('https://maps.google.com/?q=30.0612,31.3361');
      expect(loc, isNotNull);
      expect(loc!.latitude, closeTo(30.0612, 0.0001));
      expect(loc.longitude, closeTo(31.3361, 0.0001));
    });

    test('Parses Google Maps URL with @lat,lng format', () {
      final loc = LocationLinkParser.parseLocation('https://www.google.com/maps/@29.9792,31.1342,16z');
      expect(loc, isNotNull);
      expect(loc!.latitude, closeTo(29.9792, 0.0001));
      expect(loc.longitude, closeTo(31.1342, 0.0001));
    });

    test('Resolves known Egyptian landmark text to coordinates', () {
      final maadi = LocationLinkParser.parseLocation('المعادي');
      expect(maadi, isNotNull);
      expect(maadi!.latitude, closeTo(29.9602, 0.01));

      final nasrCity = LocationLinkParser.parseLocation('مدينة نصر');
      expect(nasrCity, isNotNull);
      expect(nasrCity!.latitude, closeTo(30.0561, 0.01));
    });

    test('Returns null for random non-coordinate non-landmark text', () {
      final result = LocationLinkParser.parseLocation('شارع غير معروف رقم 99999');
      expect(result, isNull);
    });
  });

  group('RouteOptimizationService Tests', () {
    late RouteOptimizationService routeService;
    final driverLocation = const LatLng(30.0382, 31.2114); // Dokki Hub

    setUp(() {
      routeService = RouteOptimizationService(routingService: MockRoutingService());
    });

    OrderEntity createTestOrder({
      required String id,
      required String customerName,
      required double lat,
      required double lng,
    }) {
      final now = DateTime.now();
      return OrderEntity(
        id: id,
        trackingNumber: 'TRK-$id',
        customerName: customerName,
        customerPhone: '01012345678',
        deliveryAddress: customerName,
        destinationLat: lat,
        destinationLng: lng,
        packageDescription: 'Package $id',
        packageWeightKg: 1.0,
        codAmount: 150.0,
        assignedDriverId: 'driver_1',
        assignedDriverName: 'أحمد محمود',
        status: OrderStatus.assigned,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo - Central',
      );
    }

    test('Handles empty order list gracefully', () async {
      final plan = await routeService.optimizeRoute(
        driverLocation: driverLocation,
        orders: [],
      );
      expect(plan.stops, isEmpty);
      expect(plan.totalDistanceKm, 0.0);
    });

    test('Handles single order correctly', () async {
      final order = createTestOrder(
        id: 'ord_1',
        customerName: 'عميل المهندسين',
        lat: 30.0500,
        lng: 31.2000,
      );
      final plan = await routeService.optimizeRoute(
        driverLocation: driverLocation,
        orders: [order],
      );
      expect(plan.stops.length, 1);
      expect(plan.stops.first.order.id, 'ord_1');
      expect(plan.stops.first.sequenceNumber, 1);
      expect(plan.totalDistanceKm, greaterThan(0.0));
      expect(plan.totalDurationSeconds, greaterThan(0));
    });

    test('Reorders multiple stops nearest-first to minimize travel path', () async {
      final nearOrder = createTestOrder(
        id: 'near',
        customerName: 'قريب - الدقي',
        lat: 30.0400,
        lng: 31.2150,
      );
      final farOrder = createTestOrder(
        id: 'far',
        customerName: 'بعيد - التجمع الخامس',
        lat: 30.0200,
        lng: 31.4500,
      );
      final midOrder = createTestOrder(
        id: 'mid',
        customerName: 'متوسط - مدينة نصر',
        lat: 30.0600,
        lng: 31.3400,
      );

      final plan = await routeService.optimizeRoute(
        driverLocation: driverLocation,
        orders: [farOrder, nearOrder, midOrder],
      );

      expect(plan.stops.length, 3);
      expect(plan.stops[0].order.id, 'near');
      expect(plan.stops[0].sequenceNumber, 1);
      expect(plan.stops[1].order.id, 'mid');
      expect(plan.stops[1].sequenceNumber, 2);
      expect(plan.stops[2].order.id, 'far');
      expect(plan.stops[2].sequenceNumber, 3);

      expect(plan.distanceSavedKm, greaterThanOrEqualTo(0.0));
    });
  });

  group('MidShiftPickupService Queue & Sequence Tests', () {
    late MidShiftPickupService pickupService;
    late DistributionHub hub;

    setUp(() {
      pickupService = MidShiftPickupService(routingService: MockRoutingService());
      final now = DateTime.now();
      hub = DistributionHub(
        id: 'HUB-DOKKI-01',
        name: 'Dokki Distribution Center',
        latitude: 30.0382,
        longitude: 31.2114,
        address: 'Dokki, Giza',
        defaultPickupHandlingMinutes: 10,
        createdAt: now,
        updatedAt: now,
      );
    });

    test('Accurately calculates projected queue position and excludes delivered orders', () async {
      final now = DateTime.now();
      final driver = DriverEntity(
        id: 'drv_test',
        name: 'كابتن رامي',
        phone: '01000000001',
        email: 'rami@delivery.com',
        vehicleType: 'Motorcycle',
        licensePlate: 'أ ب ج 1234',
        status: DriverStatus.onShift,
        currentLatitude: 30.0400,
        currentLongitude: 31.2100,
        maxConcurrentOrders: 10,
        rating: 4.9,
        assignedZone: 'Cairo - Central & Giza',
        lastLocationUpdate: now,
      );

      final allOrders = [
        OrderEntity(
          id: 'ord_done_1',
          trackingNumber: 'TRK-D1',
          customerName: 'عميل تم التسليم 1',
          customerPhone: '0101',
          deliveryAddress: 'الدقي',
          destinationLat: 30.0390,
          destinationLng: 31.2120,
          packageDescription: 'Delivered Item 1',
          packageWeightKg: 1.0,
          codAmount: 100,
          assignedDriverId: 'drv_test',
          status: OrderStatus.delivered,
          createdAt: now,
          updatedAt: now,
          zone: 'Cairo - Central & Giza',
        ),
        OrderEntity(
          id: 'ord_done_2',
          trackingNumber: 'TRK-D2',
          customerName: 'عميل تم التسليم 2',
          customerPhone: '0102',
          deliveryAddress: 'الدقي',
          destinationLat: 30.0392,
          destinationLng: 31.2122,
          packageDescription: 'Delivered Item 2',
          packageWeightKg: 1.0,
          codAmount: 100,
          assignedDriverId: 'drv_test',
          status: OrderStatus.delivered,
          createdAt: now,
          updatedAt: now,
          zone: 'Cairo - Central & Giza',
        ),
        OrderEntity(
          id: 'ord_active_1',
          trackingNumber: 'TRK-A1',
          customerName: 'عميل حالي 1',
          customerPhone: '0103',
          deliveryAddress: 'العجوزة',
          destinationLat: 30.0550,
          destinationLng: 31.2100,
          packageDescription: 'Active Item 1',
          packageWeightKg: 1.0,
          codAmount: 120,
          assignedDriverId: 'drv_test',
          status: OrderStatus.pickedUp,
          createdAt: now,
          updatedAt: now,
          zone: 'Cairo - Central & Giza',
        ),
        OrderEntity(
          id: 'ord_active_2',
          trackingNumber: 'TRK-A2',
          customerName: 'عميل حالي 2',
          customerPhone: '0104',
          deliveryAddress: 'المهندسين',
          destinationLat: 30.0600,
          destinationLng: 31.2000,
          packageDescription: 'Active Item 2',
          packageWeightKg: 1.0,
          codAmount: 200,
          assignedDriverId: 'drv_test',
          status: OrderStatus.assigned,
          createdAt: now,
          updatedAt: now,
          zone: 'Cairo - Central & Giza',
        ),
      ];

      final newOrder = OrderEntity(
        id: 'ord_new',
        trackingNumber: 'TRK-NEW',
        customerName: 'عميل جديد مطلوب إسناده',
        customerPhone: '0105',
        deliveryAddress: 'مدينة نصر',
        destinationLat: 30.0612,
        destinationLng: 31.3361,
        packageDescription: 'New Item',
        packageWeightKg: 1.0,
        codAmount: 350,
        status: OrderStatus.pending,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo - Central & Giza',
      );

      final comparisons = await pickupService.compareDriversForHubPickup(
        order: newOrder,
        hub: hub,
        allDrivers: [driver],
        allOrders: allOrders,
      );

      expect(comparisons.length, 1);
      final comp = comparisons.first;

      expect(comp.precedingOrdersCount, 2);
      expect(comp.projectedSequencePosition, 3);
      expect(comp.queuePositionArabicLabel, contains('المحطة رقم 3'));
      expect(comp.estimatedWaitTimeMinutes, greaterThan(0));
    });
  });
}
