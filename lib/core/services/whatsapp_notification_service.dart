import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'routing_service.dart';

class WhatsAppNotificationResult {
  final bool success;
  final String? errorMessage;
  final String generatedMessage;
  final String formattedEta;
  final String recipientPhone;

  const WhatsAppNotificationResult({
    required this.success,
    this.errorMessage,
    required this.generatedMessage,
    required this.formattedEta,
    required this.recipientPhone,
  });
}

class WhatsAppNotificationService {
  final RoutingService routingService;

  WhatsAppNotificationService({required this.routingService});

  /// Cleans and formats phone number for international WhatsApp deep-linking
  String cleanPhoneNumber(String rawPhone) {
    // Strip spaces, dashes, parentheses
    String cleaned = rawPhone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (cleaned.startsWith('+')) {
      cleaned = cleaned.substring(1);
    }
    // If phone starts with local Egyptian 01, convert to 201
    if (cleaned.startsWith('01') && cleaned.length == 11) {
      cleaned = '2$cleaned';
    }
    return cleaned;
  }

  /// Calculates driving ETA using the routing service
  Future<({String etaLabel, RouteResult route})> calculateEta({
    required LatLng driverLocation,
    required LatLng customerLocation,
  }) async {
    final route = await routingService.getRoute(
      origin: driverLocation,
      destination: customerLocation,
    );

    final timeFormatter = DateFormat('hh:mm a');
    final formattedTime = timeFormatter.format(route.estimatedArrivalTime);
    final durationStr = route.formattedDuration;

    final String etaLabel = '$formattedTime (حوالي $durationStr - مسافة ${route.formattedDistance})';
    return (etaLabel: etaLabel, route: route);
  }

  /// Generates the standard customer dispatch Arabic notification message
  String buildArabicNotificationMessage({
    required String orderNumber,
    required String etaLabel,
  }) {
    return 'أهلاً بحضرتك، أنا في طريقي إليك لتوصيل الطلب رقم $orderNumber.\n\n'
        'وقت الوصول المتوقع: $etaLabel\n\n'
        'شكراً لحضرتك.';
  }

  /// Opens WhatsApp directly in the conversation with the recipient with pre-filled message
  Future<WhatsAppNotificationResult> notifyCustomerViaWhatsApp({
    required String recipientPhone,
    required String orderNumber,
    required LatLng driverLocation,
    required LatLng customerLocation,
  }) async {
    try {
      final etaData = await calculateEta(
        driverLocation: driverLocation,
        customerLocation: customerLocation,
      );

      final message = buildArabicNotificationMessage(
        orderNumber: orderNumber,
        etaLabel: etaData.etaLabel,
      );

      final formattedPhone = cleanPhoneNumber(recipientPhone);
      final encodedMessage = Uri.encodeComponent(message);

      // Try universal WhatsApp deep link first
      final universalUrl = Uri.parse('https://wa.me/$formattedPhone?text=$encodedMessage');
      final schemeUrl = Uri.parse('whatsapp://send?phone=$formattedPhone&text=$encodedMessage');

      bool launched = false;
      if (await canLaunchUrl(schemeUrl)) {
        launched = await launchUrl(schemeUrl, mode: LaunchMode.externalApplication);
      } else if (await canLaunchUrl(universalUrl)) {
        launched = await launchUrl(universalUrl, mode: LaunchMode.externalApplication);
      } else {
        // Fallback to platform default browser
        launched = await launchUrl(universalUrl, mode: LaunchMode.platformDefault);
      }

      if (launched) {
        return WhatsAppNotificationResult(
          success: true,
          generatedMessage: message,
          formattedEta: etaData.etaLabel,
          recipientPhone: formattedPhone,
        );
      } else {
        return WhatsAppNotificationResult(
          success: false,
          errorMessage: 'Could not open WhatsApp. Ensure WhatsApp or a web browser is installed.',
          generatedMessage: message,
          formattedEta: etaData.etaLabel,
          recipientPhone: formattedPhone,
        );
      }
    } catch (e) {
      debugPrint('WhatsApp notification error: $e');
      return WhatsAppNotificationResult(
        success: false,
        errorMessage: 'Error launching WhatsApp: $e',
        generatedMessage: '',
        formattedEta: '',
        recipientPhone: recipientPhone,
      );
    }
  }
}
