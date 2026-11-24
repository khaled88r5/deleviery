import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class NavigationService {
  NavigationService._();

  /// Opens Google Maps navigation to a single destination
  static Future<bool> openGoogleMapsNavigation({
    required double destinationLat,
    required double destinationLng,
    String? destinationLabel,
  }) async {
    final query = destinationLabel != null
        ? Uri.encodeComponent('$destinationLabel ($destinationLat,$destinationLng)')
        : '$destinationLat,$destinationLng';

    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$query&travelmode=driving',
    );

    try {
      if (await canLaunchUrl(url)) {
        return await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        return await launchUrl(url, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      debugPrint('Error launching navigation: $e');
      return false;
    }
  }

  /// Opens multi-stop itinerary on Google Maps with ordered stops and customer labels
  static Future<bool> openGoogleMapsMultiStopNavigation({
    required LatLng origin,
    required List<({LatLng point, String label, String customerName})> stops,
  }) async {
    if (stops.isEmpty) return false;

    if (stops.length == 1) {
      final s = stops.first;
      return openGoogleMapsNavigation(
        destinationLat: s.point.latitude,
        destinationLng: s.point.longitude,
        destinationLabel: '${s.label} - ${s.customerName}',
      );
    }

    final originStr = '${origin.latitude},${origin.longitude}';
    final lastStop = stops.last;
    final destinationStr = '${lastStop.point.latitude},${lastStop.point.longitude}';

    // Intermediate waypoints (stops 0 to N-2)
    final intermediateStops = stops.sublist(0, stops.length - 1);
    final waypointsStr = intermediateStops
        .map((s) => '${s.point.latitude},${s.point.longitude}')
        .join('|');

    final encodedWaypoints = Uri.encodeComponent(waypointsStr);

    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&origin=$originStr'
      '&destination=$destinationStr'
      '&waypoints=$encodedWaypoints'
      '&travelmode=driving',
    );

    try {
      if (await canLaunchUrl(url)) {
        return await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        return await launchUrl(url, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      debugPrint('Error launching multi-stop navigation: $e');
      return false;
    }
  }

  /// Opens phone dialer
  static Future<bool> callPhoneNumber(String phoneNumber) async {
    final cleaned = phoneNumber.replaceAll(RegExp(r'\s+'), '');
    final uri = Uri(scheme: 'tel', path: cleaned);
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      }
      return false;
    } catch (e) {
      debugPrint('Error making phone call: $e');
      return false;
    }
  }
}
