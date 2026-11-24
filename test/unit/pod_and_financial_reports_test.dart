import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:deleviery/core/services/zone_detector_service.dart';
import 'package:deleviery/core/services/shift_history_service.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';
import 'package:deleviery/features/orders/data/models/order_model.dart';
import 'package:deleviery/features/orders/data/repositories/mock_order_repository.dart';
import 'package:deleviery/features/orders/presentation/providers/order_provider.dart';

void main() {
  group('ZoneDetectorService Auto-Detection Tests', () {
    test('Accurately detects Dokki & Mohandessin Zone from coordinates', () {
      final zone = ZoneDetectorService.detectZone(
        latitude: 30.0450,
        longitude: 31.2100,
      );
      expect(zone, 'Cairo - Dokki & Mohandessin');
    });

    test('Accurately detects Giza & Pyramids Zone from coordinates', () {
      final zone = ZoneDetectorService.detectZone(
        latitude: 29.9792,
        longitude: 31.1342,
      );
      expect(zone, 'Giza - Pyramids & West');
    });

    test('Accurately detects Nasr City Zone from coordinates', () {
      final zone = ZoneDetectorService.detectZone(
        latitude: 30.0650,
        longitude: 31.3350,
      );
      expect(zone, 'Cairo - Nasr City & Heliopolis');
    });

    test('Accurately detects New Cairo & Fifth Settlement from coordinates', () {
      final zone = ZoneDetectorService.detectZone(
        latitude: 30.0150,
        longitude: 31.4300,
      );
      expect(zone, 'New Cairo & Fifth Settlement');
    });

    test('Identifies long-distance dummy test orders (Paris) as Long Distance', () {
      final zone = ZoneDetectorService.detectZone(
        latitude: 48.8584,
        longitude: 2.2945,
      );
      expect(zone, 'Long Distance Dummy Order');
    });
  });

  group('Proof of Delivery (POD) & Payment Methods Tests', () {
    test('OrderEntity supports Cash, InstaPay, and BankWallet methods', () {
      final now = DateTime.now();
      final cashOrder = OrderEntity(
        id: 'ord_cash',
        trackingNumber: 'TRK-CASH',
        customerName: 'عميل كاش',
        customerPhone: '0101',
        deliveryAddress: 'الدقي',
        destinationLat: 30.0385,
        destinationLng: 31.2115,
        status: OrderStatus.delivered,
        codAmount: 300.0,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo - Dokki & Mohandessin',
        paymentMethod: PaymentMethod.cash,
        driverNotes: 'تم استلام المبلغ نقداً',
      );

      expect(cashOrder.isPaidInCash, isTrue);
      expect(cashOrder.isPaidDigitally, isFalse);
      expect(cashOrder.paymentMethodArabicLabel, contains('كاش'));

      final instaOrder = OrderEntity(
        id: 'ord_insta',
        trackingNumber: 'TRK-INSTA',
        customerName: 'عميل إنستاباي',
        customerPhone: '0102',
        deliveryAddress: 'المهندسين',
        destinationLat: 30.0480,
        destinationLng: 31.2050,
        status: OrderStatus.delivered,
        codAmount: 500.0,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo - Dokki & Mohandessin',
        paymentMethod: PaymentMethod.instaPay,
        podReceiptUrl: 'receipt_screen_123.jpg',
        driverNotes: 'التحويل تم على رقم مختلف وتم التأكيد',
      );

      expect(instaOrder.isPaidInCash, isFalse);
      expect(instaOrder.isPaidDigitally, isTrue);
      expect(instaOrder.paymentMethodArabicLabel, contains('إنستاباي'));
      expect(instaOrder.driverNotes, contains('التحويل تم على رقم مختلف'));
      expect(instaOrder.podReceiptUrl, isNotNull);
    });

    test('OrderModel JSON serialization preserves POD fields faithfully', () {
      final now = DateTime.now();
      final model = OrderModel(
        id: 'pod_test',
        trackingNumber: 'TRK-POD-1',
        customerName: 'محمد أحمد',
        customerPhone: '01123456789',
        deliveryAddress: 'مدينة نصر',
        destinationLat: 30.0650,
        destinationLng: 31.3350,
        status: OrderStatus.delivered,
        codAmount: 750.0,
        createdAt: now,
        updatedAt: now,
        zone: 'Cairo - Nasr City & Heliopolis',
        paymentMethod: PaymentMethod.bankWallet,
        podReceiptUrl: 'vodafone_cash_sms.jpg',
        driverNotes: 'الزبون سيء وأخرني 20 دقيقة',
      );

      final json = model.toJson();
      expect(json['payment_method'], 'bankWallet');
      expect(json['pod_receipt_url'], 'vodafone_cash_sms.jpg');
      expect(json['driver_notes'], contains('الزبون سيء'));

      final reconstructed = OrderModel.fromJson(json);
      expect(reconstructed.paymentMethod, PaymentMethod.bankWallet);
      expect(reconstructed.podReceiptUrl, 'vodafone_cash_sms.jpg');
      expect(reconstructed.driverNotes, contains('الزبون سيء'));
    });
  });

  group('ShiftHistoryService & Breadcrumb Recording Tests', () {
    test('Records breadcrumb coordinates and accumulates distance', () {
      final service = ShiftHistoryService();
      final now = DateTime.now();

      service.startShift(
        driverId: 'drv_test_bread',
        driverName: 'سائق تجربة خط السير',
        startLocation: const LatLng(30.0382, 31.2114),
      );

      final activeShifts = service.getShiftsForDate(now);
      final myShift = activeShifts.firstWhere((s) => s.driverId == 'drv_test_bread');
      expect(myShift.routePoints.length, 1);
      expect(myShift.isActive, isTrue);

      // Add breadcrumb
      service.recordBreadcrumb(
        driverId: 'drv_test_bread',
        driverName: 'سائق تجربة خط السير',
        coordinate: const LatLng(30.0500, 31.2180),
      );

      final updatedShift = service.getShiftForDriverAndDate('drv_test_bread', now);
      expect(updatedShift, isNotNull);
      expect(updatedShift!.routePoints.length, 2);
      expect(updatedShift.distanceKm, greaterThan(0.0));

      // End shift
      service.endShift('drv_test_bread');
      final endedShift = service.getShiftForDriverAndDate('drv_test_bread', now);
      expect(endedShift!.isActive, isFalse);
      expect(endedShift.endTime, isNotNull);
    });
  });

  group('OrderProvider Daily Financial Metrics & Date Filter Tests', () {
    test('Calculates cash vs digital collections for specific dates accurately', () async {
      final repo = MockOrderRepository(simulatedDelay: Duration.zero);
      final provider = OrderProvider(orderRepository: repo);
      await provider.loadOrders();

      final today = DateTime.now();
      final yesterday = today.subtract(const Duration(days: 1));

      // Test Today collections
      final todayDelivered = provider.getDeliveredOrdersForDate(today);
      expect(todayDelivered.isNotEmpty, isTrue);

      final todayCash = provider.getCashCollectedForDate(today);
      final todayDigital = provider.getDigitalCollectedForDate(today);
      final todayTotal = provider.getCodCollectedForDate(today);

      expect(todayTotal, equals(todayCash + todayDigital));
      expect(todayCash, greaterThan(0));
      expect(todayDigital, greaterThan(0));

      // Test Yesterday collections
      final yestDelivered = provider.getDeliveredOrdersForDate(yesterday);
      expect(yestDelivered.isNotEmpty, isTrue);

      final yestCash = provider.getCashCollectedForDate(yesterday);
      final yestDigital = provider.getDigitalCollectedForDate(yesterday);
      final yestTotal = provider.getCodCollectedForDate(yesterday);

      expect(yestTotal, equals(yestCash + yestDigital));
      expect(yestCash, greaterThan(0));
      expect(yestDigital, greaterThan(0));

      // Test Driver summaries
      final driverSummaries = provider.getDriverCollectionsForDate(today);
      expect(driverSummaries.isNotEmpty, isTrue);
      for (final summary in driverSummaries) {
        expect(summary.completedOrdersCount, greaterThan(0));
        expect(summary.totalCollected, equals(summary.totalCashCollected + summary.totalDigitalCollected));
      }
    });
  });
}
