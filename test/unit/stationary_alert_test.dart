import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:deleviery/core/services/stationary_detection_service.dart';
import 'package:deleviery/features/drivers/domain/entities/driver_entity.dart';

void main() {
  group('Stationary Driver Detection Service Tests', () {
    late StationaryDetectionService service;

    setUp(() {
      service = StationaryDetectionService();
      service.clearAllAlerts();
    });

    final testDriverOnShift = DriverEntity(
      id: 'DRV-101',
      name: 'Khaled Hassan',
      phone: '+201012345678',
      email: 'khaled@test.com',
      vehicleType: 'Motorcycle',
      licensePlate: 'ABC 123',
      status: DriverStatus.onShift,
      currentLatitude: 30.0444,
      currentLongitude: 31.2357,
      maxConcurrentOrders: 5,
      rating: 4.9,
      totalDeliveriesCompleted: 12,
      shiftStartedAt: DateTime(2026, 11, 13, 8, 0),
      assignedZone: 'Cairo - Central & Giza',
      lastLocationUpdate: DateTime(2026, 11, 13, 10, 0),
    );

    final testDriverOffDuty = DriverEntity(
      id: 'DRV-102',
      name: 'Omar Youssef',
      phone: '+201098765432',
      email: 'omar@test.com',
      vehicleType: 'Car',
      licensePlate: 'XYZ 789',
      status: DriverStatus.offDuty,
      currentLatitude: 30.0444,
      currentLongitude: 31.2357,
      maxConcurrentOrders: 5,
      rating: 4.8,
      totalDeliveriesCompleted: 5,
      shiftStartedAt: null,
      assignedZone: 'Cairo - Central & Giza',
      lastLocationUpdate: DateTime(2026, 11, 13, 10, 0),
    );

    test('Ignores off-duty drivers completely', () {
      final alert = service.processDriverUpdate(
        driver: testDriverOffDuty,
        activeOrdersCount: 2,
        newPosition: const LatLng(30.0444, 31.2357),
        now: DateTime(2026, 11, 13, 11, 0),
      );

      expect(alert, isNull);
      expect(service.activeAlerts, isEmpty);
    });

    test('Initial location update records baseline without alert', () {
      final t0 = DateTime(2026, 11, 13, 10, 0);
      final alert = service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 3,
        newPosition: const LatLng(30.0444, 31.2357),
        now: t0,
      );

      expect(alert, isNull);
      expect(service.activeAlerts, isEmpty);
    });

    test('Generates stationary alert when on-shift driver remains in place for 16 minutes', () {
      final t0 = DateTime(2026, 11, 13, 10, 0);
      service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 3,
        newPosition: const LatLng(30.0444, 31.2357),
        now: t0,
      );

      // 16 minutes later, GPS coordinates moved only 5 meters (GPS noise within 50m threshold)
      final t1 = t0.add(const Duration(minutes: 16));
      final alert = service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 3,
        newPosition: const LatLng(30.04443, 31.23572),
        now: t1,
      );

      expect(alert, isNotNull);
      expect(alert!.driverId, 'DRV-101');
      expect(alert.activeOrdersCount, 3);
      expect(alert.stationaryDuration.inMinutes, 16);
      expect(service.activeAlerts.length, 1);
    });

    test('Resets stationary timer and resolves alert when driver moves significantly (>50m)', () {
      final t0 = DateTime(2026, 11, 13, 10, 0);
      service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 2,
        newPosition: const LatLng(30.0444, 31.2357),
        now: t0,
      );

      // Trigger alert at 16 mins
      final t1 = t0.add(const Duration(minutes: 16));
      service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 2,
        newPosition: const LatLng(30.0444, 31.2357),
        now: t1,
      );
      expect(service.activeAlerts.length, 1);

      // Driver moves 500m away at 20 mins
      final t2 = t0.add(const Duration(minutes: 20));
      final moveAlert = service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 2,
        newPosition: const LatLng(30.0480, 31.2390), // ~500m move
        now: t2,
      );

      expect(moveAlert, isNull);
      // Active alert resolved because driver resumed movement!
      expect(service.activeAlerts, isEmpty);
    });

    test('Dismisses alert manually upon admin acknowledgement', () {
      final t0 = DateTime(2026, 11, 13, 10, 0);
      service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 1,
        newPosition: const LatLng(30.0444, 31.2357),
        now: t0,
      );

      final t1 = t0.add(const Duration(minutes: 17));
      final alert = service.processDriverUpdate(
        driver: testDriverOnShift,
        activeOrdersCount: 1,
        newPosition: const LatLng(30.0444, 31.2357),
        now: t1,
      );

      expect(service.activeAlerts.length, 1);
      service.dismissAlert(alert!.id);
      expect(service.activeAlerts, isEmpty);
    });
  });
}
