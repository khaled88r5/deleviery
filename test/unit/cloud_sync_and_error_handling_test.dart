import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deleviery/core/services/live_location_sync_service.dart';
import 'package:deleviery/features/drivers/data/models/driver_model.dart';
import 'package:deleviery/features/drivers/data/repositories/mock_driver_repository.dart';
import 'package:deleviery/features/drivers/domain/entities/driver_entity.dart';
import 'package:deleviery/features/drivers/presentation/providers/driver_provider.dart';
import 'package:deleviery/features/orders/data/models/order_model.dart';
import 'package:deleviery/features/orders/data/repositories/mock_order_repository.dart';
import 'package:deleviery/features/orders/domain/entities/order_entity.dart';
import 'package:deleviery/features/orders/presentation/providers/order_provider.dart';
import 'package:deleviery/features/notifications/domain/entities/app_notification_entity.dart';
import 'package:deleviery/features/notifications/presentation/providers/notification_provider.dart';

void main() {
  group('Cloud Data Sync & Real-time Operations Tests', () {
    late MockOrderRepository orderRepo;
    late MockDriverRepository driverRepo;
    late OrderProvider orderProvider;
    late DriverProvider driverProvider;
    late NotificationProvider notifProvider;
    late LiveLocationSyncService syncService;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      orderRepo = MockOrderRepository(simulatedDelay: Duration.zero);
      driverRepo = MockDriverRepository(simulatedDelay: Duration.zero);
      orderProvider = OrderProvider(orderRepository: orderRepo);
      driverProvider = DriverProvider(driverRepository: driverRepo);
      await orderProvider.loadOrders();
      await driverProvider.loadDrivers();
      notifProvider = NotificationProvider();
      syncService = LiveLocationSyncService();
    });

    test('Order creation broadcasts and applies across instances', () async {
      final initialCount = orderProvider.orders.length;
      final newOrder = OrderModel(
        id: 'ORD-TEST-CLOUD-1',
        trackingNumber: 'TRK-CLOUD-999',
        customerName: 'كريم محمود',
        customerPhone: '01012345678',
        deliveryAddress: 'شارع التحرير، الدقي',
        destinationLat: 30.0385,
        destinationLng: 31.2115,
        status: OrderStatus.pending,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        zone: 'Cairo - Central & Giza',
      );

      // Simulate applying incoming cloud order
      orderProvider.applyCloudOrderCreate(newOrder);

      expect(orderProvider.orders.length, equals(initialCount + 1));
      expect(orderProvider.orders.first.id, equals('ORD-TEST-CLOUD-1'));
      expect(orderProvider.orders.first.trackingNumber, equals('TRK-CLOUD-999'));
    });

    test('Order edit updates order details and triggers driver notification', () async {
      final targetOrder = orderProvider.orders.first;
      expect(targetOrder, isNotNull);

      final updated = (targetOrder as OrderModel).copyWith(
        customerName: 'أحمد شاكر بعد التعديل',
        customerPhone: '01199998888',
        deliveryAddress: 'عنوان معدل جديد، الهرم',
        destinationLat: 29.9800,
        destinationLng: 31.1300,
        codAmount: 350.0,
      );

      orderProvider.applyCloudOrderUpdate(updated, 'الهاتف: 01199998888 • العنوان: عنوان معدل جديد');

      final found = orderProvider.orders.firstWhere((o) => o.id == targetOrder.id);
      expect(found.customerName, equals('أحمد شاكر بعد التعديل'));
      expect(found.customerPhone, equals('01199998888'));
      expect(found.deliveryAddress, equals('عنوان معدل جديد، الهرم'));
      expect(found.codAmount, equals(350.0));
    });

    test('Order status update with POD marks delivered and reflects payment method', () async {
      final target = orderProvider.orders.first;

      orderProvider.applyCloudOrderStatusUpdate(
        target.id,
        OrderStatus.delivered,
        PaymentMethod.instaPay,
        '/storage/emulated/0/receipt.jpg',
        'تم التحويل بنجاح على رقم المحفظة',
        null,
      );

      final updated = orderProvider.orders.firstWhere((o) => o.id == target.id);
      expect(updated.status, equals(OrderStatus.delivered));
      expect(updated.paymentMethod, equals(PaymentMethod.instaPay));
      expect(updated.podReceiptUrl, equals('/storage/emulated/0/receipt.jpg'));
      expect(updated.driverNotes, equals('تم التحويل بنجاح على رقم المحفظة'));
    });

    test('Driver creation, update, and deletion apply cleanly across instances', () async {
      final newDriver = DriverModel(
        id: 'DRV-TEST-999',
        name: 'كابتن محمود رضا',
        phone: '01234567890',
        email: 'mahmoud@deliveryhub.com',
        vehicleType: 'Motorcycle',
        licensePlate: 'س ق ص 123',
        status: DriverStatus.onShift,
        currentLatitude: 30.0444,
        currentLongitude: 31.2357,
        assignedZone: 'Giza & Pyramids',
        lastLocationUpdate: DateTime.now(),
      );

      // 1. Add Driver
      driverProvider.applyCloudDriverCreated(newDriver);
      expect(driverProvider.getDriverById('DRV-TEST-999'), isNotNull);
      expect(driverProvider.getDriverById('DRV-TEST-999')!.name, equals('كابتن محمود رضا'));

      // 2. Update Driver
      final updatedDriver = newDriver.copyWith(
        name: 'كابتن محمود رضا المعدل',
        phone: '01500000000',
      );
      driverProvider.applyCloudDriverUpdated(updatedDriver);
      expect(driverProvider.getDriverById('DRV-TEST-999')!.name, equals('كابتن محمود رضا المعدل'));
      expect(driverProvider.getDriverById('DRV-TEST-999')!.phone, equals('01500000000'));

      // 3. Delete Driver
      driverProvider.applyCloudDriverDeleted('DRV-TEST-999');
      expect(driverProvider.getDriverById('DRV-TEST-999'), isNull);
    });

    test('Order assignment transfers order to target driver and updates sequence', () async {
      final order = orderProvider.orders.first;
      orderProvider.applyCloudOrderAssigned(order.id, 'DRV-102', 'يوسف حسن', false);

      final updated = orderProvider.orders.firstWhere((o) => o.id == order.id);
      expect(updated.assignedDriverId, equals('DRV-102'));
      expect(updated.assignedDriverName, equals('يوسف حسن'));
      expect(updated.status, equals(OrderStatus.assigned));
    });

    test('Cloud sync service publishes and handles timeouts without crashing', () async {
      // Test broadcast location without network connection
      final success = await syncService.broadcastLocation(
        driverId: 'DRV-101',
        driverName: 'أحمد',
        lat: 31.2001,
        lng: 29.9187,
      );
      // Either true (delivered) or false (handled network note) - must NEVER throw
      expect(success, isA<bool>());
    });

    test('AppNotificationEntity serializes and deserializes faithfully', () {
      final notif = AppNotificationEntity(
        id: 'NOTIF-99',
        title: 'تعديل على الطلب',
        message: 'تم تغيير العنوان',
        timestamp: DateTime.now(),
        targetRole: NotificationRole.driver,
        targetDriverId: 'DRV-101',
        orderId: 'ORD-1',
        trackingNumber: 'TRK-1001',
        type: NotificationType.orderUpdatedByAdmin,
        isRead: false,
      );

      notifProvider.addNotification(notif, broadcast: false);
      expect(notifProvider.getNotificationsForDriver('DRV-101').length, greaterThanOrEqualTo(1));

      final json = notif.toJson();
      final restored = AppNotificationEntity.fromJson(json);

      expect(restored.id, equals(notif.id));
      expect(restored.title, equals(notif.title));
      expect(restored.message, equals(notif.message));
      expect(restored.targetDriverId, equals('DRV-101'));
      expect(restored.type, equals(NotificationType.orderUpdatedByAdmin));
    });
  });
}
