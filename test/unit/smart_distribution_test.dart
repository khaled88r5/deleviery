import 'package:flutter_test/flutter_test.dart';
import 'package:deleviery/core/services/smart_distribution_service.dart';
import 'package:deleviery/features/drivers/domain/entities/driver_entity.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';

void main() {
  group('SmartDistributionService Tests', () {
    late SmartDistributionService service;

    setUp(() {
      service = SmartDistributionService();
    });

    test('Assigns orders to geographically closest active driver within capacity', () {
      final now = DateTime.now();

      // Driver in Cairo Dokki
      final cairoDriver = DriverEntity(
        id: 'DRV-1',
        name: 'Ahmed Cairo',
        phone: '+20100',
        email: 'ahmed@test.com',
        vehicleType: 'Motorcycle',
        licensePlate: 'C-1',
        status: DriverStatus.onShift,
        currentLatitude: 30.0385,
        currentLongitude: 31.2115,
        maxConcurrentOrders: 3,
        assignedZone: 'Cairo',
        lastLocationUpdate: now,
      );

      // Driver at Giza Pyramids
      final pyramidsDriver = DriverEntity(
        id: 'DRV-2',
        name: 'Youssef Giza',
        phone: '+20102',
        email: 'youssef@test.com',
        vehicleType: 'Van',
        licensePlate: 'G-1',
        status: DriverStatus.onShift,
        currentLatitude: 29.9792,
        currentLongitude: 31.1342,
        maxConcurrentOrders: 3,
        assignedZone: 'Giza',
        lastLocationUpdate: now,
      );

      // Order located at Pyramids entrance
      final pyramidsOrder = OrderEntity(
        id: 'ORD-1',
        trackingNumber: 'TRK-1',
        customerName: 'Visitor Center',
        customerPhone: '+20111',
        deliveryAddress: 'Pyramids Entrance Gate',
        destinationLat: 29.9800,
        destinationLng: 31.1350, // ~150 meters from pyramids driver
        status: OrderStatus.pending,
        createdAt: now,
        updatedAt: now,
        zone: 'Giza',
      );

      // Order located in Dokki
      final dokkiOrder = OrderEntity(
        id: 'ORD-2',
        trackingNumber: 'TRK-2',
        customerName: 'Dokki Customer',
        customerPhone: '+20122',
        deliveryAddress: 'Mossaddak St, Dokki',
        destinationLat: 30.0390,
        destinationLng: 31.2120, // ~100 meters from cairo driver
        status: OrderStatus.pending,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo',
      );

      final plan = service.calculateDistribution(
        pendingOrders: [pyramidsOrder, dokkiOrder],
        availableDrivers: [cairoDriver, pyramidsDriver],
        allOrders: [],
      );

      expect(plan.hasAssignments, isTrue);
      expect(plan.assignments.length, 2);

      // Verify Pyramids order was assigned to Giza driver
      final pyramidsAssignment = plan.assignments.firstWhere((a) => a.order.id == 'ORD-1');
      expect(pyramidsAssignment.driver.id, pyramidsDriver.id);

      // Verify Dokki order was assigned to Cairo driver
      final dokkiAssignment = plan.assignments.firstWhere((a) => a.order.id == 'ORD-2');
      expect(dokkiAssignment.driver.id, cairoDriver.id);
    });

    test('Respects driver max capacity and moves excess to unassignable list', () {
      final now = DateTime.now();

      final busyDriver = DriverEntity(
        id: 'DRV-BUSY',
        name: 'Single Slot Driver',
        phone: '+20100',
        email: 'busy@test.com',
        vehicleType: 'Bike',
        licensePlate: 'B-1',
        status: DriverStatus.onShift,
        currentLatitude: 30.0,
        currentLongitude: 31.0,
        maxConcurrentOrders: 1, // Only 1 order max
        assignedZone: 'Cairo',
        lastLocationUpdate: now,
      );

      final order1 = OrderEntity(
        id: 'ORD-A',
        trackingNumber: 'A',
        customerName: 'Cust A',
        customerPhone: '1',
        deliveryAddress: 'Addr A',
        destinationLat: 30.01,
        destinationLng: 31.01,
        status: OrderStatus.pending,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo',
      );

      final order2 = OrderEntity(
        id: 'ORD-B',
        trackingNumber: 'B',
        customerName: 'Cust B',
        customerPhone: '2',
        deliveryAddress: 'Addr B',
        destinationLat: 30.02,
        destinationLng: 31.02,
        status: OrderStatus.pending,
        createdAt: now.add(const Duration(minutes: 1)),
        updatedAt: now,
        zone: 'Cairo',
      );

      final plan = service.calculateDistribution(
        pendingOrders: [order1, order2],
        availableDrivers: [busyDriver],
        allOrders: [],
      );

      // Exactly 1 order assigned, 1 unassigned because driver capacity reached
      expect(plan.assignments.length, 1);
      expect(plan.unassignableOrders.length, 1);
      expect(plan.unassignableOrders.first.id, 'ORD-B');
    });
  });
}
