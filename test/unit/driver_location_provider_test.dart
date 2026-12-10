import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:deleviery/core/services/location_service.dart';
import 'package:deleviery/core/services/routing_service.dart';
import 'package:deleviery/core/services/whatsapp_notification_service.dart';
import 'package:deleviery/features/driver/presentation/providers/driver_shift_provider.dart';
import 'package:deleviery/features/drivers/data/repositories/mock_driver_repository.dart';
import 'package:deleviery/features/drivers/domain/entities/driver_entity.dart';
import 'package:deleviery/features/orders/data/repositories/mock_order_repository.dart';
import 'package:deleviery/features/orders/presentation/providers/order_provider.dart';

class FakeLocationService implements LocationService {
  LocationCoordinate? nextLocation;
  bool isTrackingState = false;
  final _controller = StreamController<LocationCoordinate>.broadcast();

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<bool> checkPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> openAppSettings() async => true;

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Future<LocationCoordinate?> getCurrentLocation({
    bool forceRefresh = false,
  }) async {
    return nextLocation;
  }

  @override
  Stream<LocationCoordinate> get locationStream => _controller.stream;

  @override
  void startTracking({LocationCoordinate? simulatedBase}) {
    isTrackingState = true;
    if (nextLocation != null) {
      _controller.add(nextLocation!);
    }
  }

  @override
  void stopTracking() {
    isTrackingState = false;
  }

  @override
  bool get isTracking => isTrackingState;

  @override
  void dispose() {
    _controller.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('Driver Device GPS & Fresh Location Tests', () {
    late FakeLocationService fakeLocationService;
    late MockDriverRepository mockDriverRepo;
    late MockOrderRepository mockOrderRepo;
    late OrderProvider orderProvider;
    late DriverShiftProvider shiftProvider;

    final initialDriver = DriverEntity(
      id: 'DRV-101',
      name: 'Mahmoud Hassan',
      phone: '+201012345678',
      email: 'mahmoud@test.com',
      vehicleType: 'Motorcycle',
      licensePlate: 'ABC 123',
      status: DriverStatus.offDuty,
      currentLatitude: 30.0385, // Initial dummy coordinate
      currentLongitude: 31.2115,
      maxConcurrentOrders: 4,
      rating: 4.8,
      totalDeliveriesCompleted: 10,
      assignedZone: 'Cairo - Dokki',
      lastLocationUpdate: DateTime.now(),
    );

    setUp(() {
      fakeLocationService = FakeLocationService();
      mockDriverRepo = MockDriverRepository(simulatedDelay: Duration.zero);
      mockOrderRepo = MockOrderRepository(simulatedDelay: Duration.zero);
      orderProvider = OrderProvider(orderRepository: mockOrderRepo);
      shiftProvider = DriverShiftProvider(
        locationService: fakeLocationService,
        driverRepository: mockDriverRepo,
        orderProvider: orderProvider,
      );
    });

    test('getFreshestLocation updates navigation without writing to the driver profile', () async {
      shiftProvider.initializeForDriver(initialDriver);

      // Suppose the driver is physically at Alexandria (31.2001, 29.9187)
      fakeLocationService.nextLocation = LocationCoordinate(
        latitude: 31.2001,
        longitude: 29.9187,
        timestamp: DateTime.now(),
        isRealGps: true,
      );

      final freshCoords = await shiftProvider.getFreshestLocation();

      expect(freshCoords.latitude, closeTo(31.2001, 0.0001));
      expect(freshCoords.longitude, closeTo(29.9187, 0.0001));
      expect(shiftProvider.currentLat, closeTo(31.2001, 0.0001));
      expect(shiftProvider.currentLng, closeTo(29.9187, 0.0001));

      // Live fixes belong to RTDB during a shift, not to the driver profile.
      final updatedResult = await mockDriverRepo.getDriverById('DRV-101');
      expect(updatedResult.isSuccess, isTrue);
      final updatedDriver = updatedResult.dataOrNull!;
      expect(updatedDriver.currentLatitude, initialDriver.currentLatitude);
      expect(updatedDriver.currentLongitude, initialDriver.currentLongitude);
    });

    test('WhatsApp notification uses real driver position to calculate accurate ETA', () async {
      final routingService = MockRoutingService();
      final whatsappService = WhatsAppNotificationService(
        routingService: routingService,
      );

      // Real driver location in Maadi, Cairo
      const driverMaadi = LatLng(29.9602, 31.2569);
      // Customer delivery destination in New Cairo
      const customerNewCairo = LatLng(30.0131, 31.4289);

      final etaResult = await whatsappService.calculateEta(
        driverLocation: driverMaadi,
        customerLocation: customerNewCairo,
      );

      expect(etaResult.route.distanceKm, greaterThan(10.0));
      expect(etaResult.etaLabel, contains('حوالي'));
      expect(etaResult.etaLabel, contains('مسافة'));

      final msg = whatsappService.buildArabicNotificationMessage(
        orderNumber: 'ORD-5544',
        etaLabel: etaResult.etaLabel,
      );

      expect(msg, contains('أهلاً بحضرتك'));
      expect(msg, contains('ORD-5544'));
      expect(msg, contains('وقت الوصول المتوقع'));
    });
  });
}
