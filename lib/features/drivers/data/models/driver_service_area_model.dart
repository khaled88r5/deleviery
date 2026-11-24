import 'package:latlong2/latlong.dart';
import '../../domain/entities/driver_service_area.dart';

class DriverServiceAreaModel extends DriverServiceArea {
  const DriverServiceAreaModel({
    required super.id,
    required super.name,
    required super.driverId,
    required super.areaType,
    super.centerLatitude,
    super.centerLongitude,
    super.radiusMeters,
    super.polygonPoints = const [],
    required super.createdAt,
    required super.updatedAt,
    super.isActive = true,
  });

  factory DriverServiceAreaModel.fromJson(Map<String, dynamic> json) {
    List<LatLng> points = [];
    if (json['polygon_points'] != null) {
      points = (json['polygon_points'] as List).map((p) {
        return LatLng(
          (p['lat'] as num).toDouble(),
          (p['lng'] as num).toDouble(),
        );
      }).toList();
    }

    return DriverServiceAreaModel(
      id: json['id'] as String,
      name: json['name'] as String,
      driverId: json['driver_id'] as String,
      areaType: json['area_type'] == 'polygon' ? ServiceAreaType.polygon : ServiceAreaType.circle,
      centerLatitude: (json['center_latitude'] as num?)?.toDouble(),
      centerLongitude: (json['center_longitude'] as num?)?.toDouble(),
      radiusMeters: (json['radius_meters'] as num?)?.toDouble(),
      polygonPoints: points,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'driver_id': driverId,
      'area_type': areaType.name,
      'center_latitude': centerLatitude,
      'center_longitude': centerLongitude,
      'radius_meters': radiusMeters,
      'polygon_points': polygonPoints.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'is_active': isActive,
    };
  }

  DriverServiceAreaModel copyWith({
    String? id,
    String? name,
    String? driverId,
    ServiceAreaType? areaType,
    double? centerLatitude,
    double? centerLongitude,
    double? radiusMeters,
    List<LatLng>? polygonPoints,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isActive,
  }) {
    return DriverServiceAreaModel(
      id: id ?? this.id,
      name: name ?? this.name,
      driverId: driverId ?? this.driverId,
      areaType: areaType ?? this.areaType,
      centerLatitude: centerLatitude ?? this.centerLatitude,
      centerLongitude: centerLongitude ?? this.centerLongitude,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      polygonPoints: polygonPoints ?? this.polygonPoints,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isActive: isActive ?? this.isActive,
    );
  }
}
