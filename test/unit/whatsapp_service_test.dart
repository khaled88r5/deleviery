import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:deleviery/core/services/routing_service.dart';
import 'package:deleviery/core/services/whatsapp_notification_service.dart';

void main() {
  group('WhatsAppNotificationService Tests', () {
    late WhatsAppNotificationService service;

    setUp(() {
      service = WhatsAppNotificationService(routingService: MockRoutingService());
    });

    test('cleanPhoneNumber sanitizes Egyptian & international numbers cleanly', () {
      // Local Egyptian format starting with 01
      expect(service.cleanPhoneNumber('01227680497'), '201227680497');
      expect(service.cleanPhoneNumber('01282734599'), '201282734599');

      // Formatted with spaces, dashes, or parentheses
      expect(service.cleanPhoneNumber('+20 122-768-0497'), '201227680497');
      expect(service.cleanPhoneNumber('(012) 827-34599'), '201282734599');

      // International format with plus
      expect(service.cleanPhoneNumber('+201227680497'), '201227680497');
    });

    test('buildArabicNotificationMessage generates exact specified dispatch message', () {
      const orderNumber = 'TRK-2026-CAI-001';
      const etaLabel = '02:30 PM (حوالي 18 mins)';

      final message = service.buildArabicNotificationMessage(
        orderNumber: orderNumber,
        etaLabel: etaLabel,
      );

      expect(message, contains('أهلاً بحضرتك، أنا في طريقي إليك لتوصيل الطلب رقم $orderNumber.'));
      expect(message, contains('وقت الوصول المتوقع: $etaLabel'));
      expect(message, contains('شكراً لحضرتك.'));
    });

    test('calculateEta computes realistic road ETA based on routing service', () async {
      const driverPos = LatLng(30.0444, 31.2357); // Cairo Downtown
      const customerPos = LatLng(30.0131, 31.4289); // New Cairo (~20 km)

      final eta = await service.calculateEta(
        driverLocation: driverPos,
        customerLocation: customerPos,
      );

      expect(eta.etaLabel, isNotEmpty);
      expect(eta.route.distanceKm, greaterThan(15.0));
      expect(eta.route.durationSeconds, greaterThan(600));
      expect(eta.etaLabel, contains('حوالي'));
    });
  });
}
