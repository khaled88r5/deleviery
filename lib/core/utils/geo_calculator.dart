import 'dart:math' as math;
import 'package:latlong2/latlong.dart';

/// Geographic calculations using Haversine formula, point-in-polygon, and circular zone containment
class GeoCalculator {
  GeoCalculator._();

  static const double earthRadiusKm = 6371.0;
  static const double earthRadiusMeters = 6371000.0;

  /// Calculates the great-circle distance between two points in kilometers.
  static double distanceBetweenKm(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) {
    final dLat = _toRadians(endLatitude - startLatitude);
    final dLon = _toRadians(endLongitude - startLongitude);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(startLatitude)) *
            math.cos(_toRadians(endLatitude)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  /// Calculates distance in meters
  static double distanceBetweenMeters(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) {
    return distanceBetweenKm(startLatitude, startLongitude, endLatitude, endLongitude) * 1000;
  }

  /// Formats distance human-readably (e.g., "450 m" or "3.2 km")
  static String formatDistance(double km) {
    if (km < 1.0) {
      final meters = (km * 1000).round();
      return '$meters m';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  /// Computes the center (average latitude and longitude) of a list of coordinates
  static (double lat, double lng) computeCenter(List<(double lat, double lng)> points) {
    if (points.isEmpty) return (0.0, 0.0);
    double sumLat = 0;
    double sumLng = 0;
    for (final p in points) {
      sumLat += p.$1;
      sumLng += p.$2;
    }
    return (sumLat / points.length, sumLng / points.length);
  }

  /// Checks if a coordinate is within a circular area of a given radius in meters
  static bool isPointInCircle({
    required double pointLat,
    required double pointLng,
    required double centerLat,
    required double centerLng,
    required double radiusMeters,
  }) {
    final dist = distanceBetweenMeters(centerLat, centerLng, pointLat, pointLng);
    return dist <= radiusMeters;
  }

  /// Checks if a coordinate is within an arbitrary polygon using the Ray-Casting algorithm
  static bool isPointInPolygon({
    required double pointLat,
    required double pointLng,
    required List<LatLng> polygon,
  }) {
    if (polygon.length < 3) return false;

    bool inside = false;
    int j = polygon.length - 1;

    for (int i = 0; i < polygon.length; i++) {
      final xi = polygon[i].latitude;
      final yi = polygon[i].longitude;
      final xj = polygon[j].latitude;
      final yj = polygon[j].longitude;

      final intersect = ((yi > pointLng) != (yj > pointLng)) &&
          (pointLat < (xj - xi) * (pointLng - yi) / (yj - yi) + xi);

      if (intersect) {
        inside = !inside;
      }
      j = i;
    }

    return inside;
  }

  /// Calculates centroid of a polygon
  static LatLng computePolygonCentroid(List<LatLng> polygon) {
    if (polygon.isEmpty) return const LatLng(0, 0);
    double latSum = 0;
    double lngSum = 0;
    for (final p in polygon) {
      latSum += p.latitude;
      lngSum += p.longitude;
    }
    return LatLng(latSum / polygon.length, lngSum / polygon.length);
  }

  static double _toRadians(double degree) {
    return degree * math.pi / 180;
  }
}
