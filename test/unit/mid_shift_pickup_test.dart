import 'package:flutter_test/flutter_test.dart';
import 'package:deleviery/core/services/mid_shift_pickup_service.dart';
import 'package:deleviery/core/services/routing_service.dart';
import 'package:deleviery/features/admin/domain/entities/distribution_hub.dart';
import 'package:deleviery/features/drivers/domain/entities/driver_entity.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';

void main() {
  group('MidShiftPickupService Composite Journey Tests', () {
    late MidShiftPickupService service;
    late DistributionHub hub;
    late OrderEntity testOrder;

    setUp(() {
      service = MidShiftPickupService(routingService: MockRoutingService());

      final now = DateTime.now();
      hub = DistributionHub(
        id: 'HUB-CENTRAL-01',
        name: 'Downtown Cairo Logistics Hub',
        latitude: 30.0444,
        longitude: 31.2357,
        address: 'Downtown, Cairo',
        defaultPickupHandlingMinutes: 10,
        createdAt: now,
        updatedAt: now,
      );

      testOrder = OrderEntity(
        id: 'ORD-999',
        trackingNumber: 'TRK-999',
        customerName: 'Tarek Sharaf',
        customerPhone: '+201282734599',
        deliveryAddress: 'Zamalek, Cairo',
        destinationLat: 30.0600,
        destinationLng: 31.2200,
        packageDescription: 'Medical Supplies',
        packageWeightKg: 1.5,
        codAmount: 350.0,
        status: OrderStatus.pending,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo - Central & Giza',
      );
    });

    test('Ranks courier closest to hub with capacity at the top', () async {
      final now = DateTime.now();

      // Driver 1: Very close to Hub (~1 km away), On shift, capacity available
      final driverClose = DriverEntity(
        id: 'DRV-CLOSE',
        name: 'Ahmed Close',
        phone: '+201011111111',
        email: 'close@test.com',
        vehicleType: 'Motorcycle',
        licensePlate: '111',
        status: DriverStatus.onShift,
        currentLatitude: 30.0460,
        currentLongitude: 31.2360,
        maxConcurrentOrders: 5,
        rating: 4.9,
        totalDeliveriesCompleted: 10,
        shiftStartedAt: now,
        assignedZone: 'Cairo - Central & Giza',
        lastLocationUpdate: now,
      );

      // Driver 2: Far from Hub (~15 km away in Pyramids), On shift, capacity available
      final driverFar = DriverEntity(
        id: 'DRV-FAR',
        name: 'Hassan Far',
        phone: '+201022222222',
        email: 'far@test.com',
        vehicleType: 'Car',
        licensePlate: '222',
        status: DriverStatus.onShift,
        currentLatitude: 29.9792,
        currentLongitude: 31.1342,
        maxConcurrentOrders: 5,
        rating: 4.8,
        totalDeliveriesCompleted: 15,
        shiftStartedAt: now,
        assignedZone: 'Giza - Pyramids & West',
        lastLocationUpdate: now,
      );

      // Driver 3: Close to Hub, but at max capacity (5 active orders)
      final driverFull = DriverEntity(
        id: 'DRV-FULL',
        name: 'Mahmoud Full',
        phone: '+201033333333',
        email: 'full@test.com',
        vehicleType: 'Motorcycle',
        licensePlate: '333',
        status: DriverStatus.onShift,
        currentLatitude: 30.0450,
        currentLongitude: 31.2350,
        maxConcurrentOrders: 5,
        rating: 4.7,
        totalDeliveriesCompleted: 20,
        shiftStartedAt: now,
        assignedZone: 'Cairo - Central & Giza',
        lastLocationUpdate: now,
      );

      // Create 5 active orders assigned to driverFull
      final allOrders = List.generate(
        5,
        (i) => OrderEntity(
          id: 'ACTIVE-ORD-$i',
          trackingNumber: 'TRK-ACT-$i',
          customerName: 'Customer $i',
          customerPhone: '+20100000000$i',
          deliveryAddress: 'Address $i',
          destinationLat: 30.0450,
          destinationLng: 31.2350,
          packageDescription: 'Box',
          packageWeightKg: 1.0,
          codAmount: 0,
          status: OrderStatus.pickedUp,
          assignedDriverId: 'DRV-FULL',
          assignedDriverName: 'Mahmoud Full',
          createdAt: now,
          updatedAt: now,
          zone: 'Cairo - Central & Giza',
        ),
      );

      final comparisons = await service.compareDriversForHubPickup(
        hub: hub,
        order: testOrder,
        allDrivers: [driverFar, driverFull, driverClose],
        allOrders: allOrders,
      );

      expect(comparisons, isNotEmpty);
      expect(comparisons.length, 3);

      // Driver Close must be ranked first (#1 recommendation)
      final topPick = comparisons.first;
      expect(topPick.driver.id, 'DRV-CLOSE');
      expect(topPick.isEligible, isTrue);
      expect(topPick.handlingMinutes, 10);
      expect(topPick.recommendationReason, contains('Closest to Hub'));

      // Driver Full must have isEligible == false because remaining capacity is 0
      final fullPick = comparisons.firstWhere((c) => c.driver.id == 'DRV-FULL');
      expect(fullPick.isEligible, isFalse);
      expect(fullPick.remainingCapacity, 0);

      // Leg 1 + Handling + Leg 2 adds up
      expect(topPick.totalTripDistanceKm, greaterThan(0));
      expect(topPick.totalTripDurationSeconds, greaterThan(600)); // Greater than handling buffer alone
    });
  });
}
