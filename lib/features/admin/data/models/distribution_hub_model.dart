import '../../domain/entities/distribution_hub.dart';

class DistributionHubModel extends DistributionHub {
  const DistributionHubModel({
    required super.id,
    required super.name,
    required super.latitude,
    required super.longitude,
    required super.address,
    super.isActive = true,
    super.defaultPickupHandlingMinutes = 10,
    required super.createdAt,
    required super.updatedAt,
  });

  factory DistributionHubModel.fromJson(Map<String, dynamic> json) {
    return DistributionHubModel(
      id: json['id'] as String,
      name: json['name'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      address: json['address'] as String,
      isActive: json['is_active'] as bool? ?? true,
      defaultPickupHandlingMinutes: json['default_pickup_handling_minutes'] as int? ?? 10,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'is_active': isActive,
      'default_pickup_handling_minutes': defaultPickupHandlingMinutes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  DistributionHubModel copyWith({
    String? id,
    String? name,
    double? latitude,
    double? longitude,
    String? address,
    bool? isActive,
    int? defaultPickupHandlingMinutes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DistributionHubModel(
      id: id ?? this.id,
      name: name ?? this.name,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      isActive: isActive ?? this.isActive,
      defaultPickupHandlingMinutes: defaultPickupHandlingMinutes ?? this.defaultPickupHandlingMinutes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
