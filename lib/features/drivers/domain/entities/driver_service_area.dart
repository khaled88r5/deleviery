import 'package:latlong2/latlong.dart';
import '../../../../core/utils/geo_calculator.dart';

enum ServiceAreaType {
  circle,
  polygon,
}

class DriverServiceArea {
  final String id;
  final String name;
  final String driverId;
  final ServiceAreaType areaType;
  final double? centerLatitude;
  final double? centerLongitude;
  final double? radiusMeters;
  final List<LatLng> polygonPoints;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isActive;

  const DriverServiceArea({
    required this.id,
    required this.name,
    required this.driverId,
    required this.areaType,
    this.centerLatitude,
    this.centerLongitude,
    this.radiusMeters,
    this.polygonPoints = const [],
    required this.createdAt,
    required this.updatedAt,
    this.isActive = true,
  });

  bool get isCircle => areaType == ServiceAreaType.circle;
  bool get isPolygon => areaType == ServiceAreaType.polygon;

  int get colorValue {
    final hash = driverId.hashCode;
    const colors = [
      0xFF3B82F6, // Blue
      0xFF10B981, // Emerald
      0xFF8B5CF6, // Purple
      0xFFF59E0B, // Amber
      0xFFEC4899, // Pink
      0xFF06B6D4, // Cyan
      0xFF6366F1, // Indigo
    ];
    return colors[hash.abs() % colors.length];
  }

  /// Checks whether a given destination coordinate falls inside this service area
  bool containsCoordinate(double latitude, double longitude) {
    if (!isActive) return false;

    if (isCircle && centerLatitude != null && centerLongitude != null && radiusMeters != null) {
      return GeoCalculator.isPointInCircle(
        pointLat: latitude,
        pointLng: longitude,
        centerLat: centerLatitude!,
        centerLng: centerLongitude!,
        radiusMeters: radiusMeters!,
      );
    } else if (isPolygon && polygonPoints.length >= 3) {
      return GeoCalculator.isPointInPolygon(
        pointLat: latitude,
        pointLng: longitude,
        polygon: polygonPoints,
      );
    }
    return false;
  }

  /// Calculates visual center for map markers or popups
  LatLng get centerPoint {
    if (isCircle && centerLatitude != null && centerLongitude != null) {
      return LatLng(centerLatitude!, centerLongitude!);
    }
    if (isPolygon && polygonPoints.isNotEmpty) {
      return GeoCalculator.computePolygonCentroid(polygonPoints);
    }
    return const LatLng(30.0385, 31.2115);
  }
}
