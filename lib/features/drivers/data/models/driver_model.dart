import '../../domain/entities/driver_entity.dart';

class DriverModel extends DriverEntity {
  const DriverModel({
    required super.id,
    required super.name,
    required super.phone,
    required super.email,
    required super.vehicleType,
    required super.licensePlate,
    required super.status,
    required super.currentLatitude,
    required super.currentLongitude,
    super.maxConcurrentOrders = 5,
    super.rating = 4.9,
    super.totalDeliveriesCompleted = 0,
    super.shiftStartedAt,
    required super.assignedZone,
    required super.lastLocationUpdate,
  });

  factory DriverModel.fromJson(Map<String, dynamic> json) {
    return DriverModel(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String,
      email: json['email'] as String,
      vehicleType: json['vehicle_type'] as String,
      licensePlate: json['license_plate'] as String,
      status: _statusFromString(json['status'] as String?),
      currentLatitude: (json['current_latitude'] as num).toDouble(),
      currentLongitude: (json['current_longitude'] as num).toDouble(),
      maxConcurrentOrders: json['max_concurrent_orders'] as int? ?? 5,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.9,
      totalDeliveriesCompleted: json['total_deliveries_completed'] as int? ?? 0,
      shiftStartedAt: json['shift_started_at'] != null
          ? DateTime.parse(json['shift_started_at'] as String)
          : null,
      assignedZone:
          json['assigned_zone'] as String? ?? 'Cairo - Central & Giza',
      lastLocationUpdate: json['last_location_update'] != null
          ? DateTime.parse(json['last_location_update'] as String)
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'email': email,
      'vehicle_type': vehicleType,
      'license_plate': licensePlate,
      'status': status.name,
      'current_latitude': currentLatitude,
      'current_longitude': currentLongitude,
      'max_concurrent_orders': maxConcurrentOrders,
      'rating': rating,
      'total_deliveries_completed': totalDeliveriesCompleted,
      'shift_started_at': shiftStartedAt?.toIso8601String(),
      'assigned_zone': assignedZone,
      'last_location_update': lastLocationUpdate.toIso8601String(),
    };
  }

  DriverModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? vehicleType,
    String? licensePlate,
    DriverStatus? status,
    double? currentLatitude,
    double? currentLongitude,
    int? maxConcurrentOrders,
    double? rating,
    int? totalDeliveriesCompleted,
    DateTime? shiftStartedAt,
    String? assignedZone,
    DateTime? lastLocationUpdate,
  }) {
    return DriverModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      vehicleType: vehicleType ?? this.vehicleType,
      licensePlate: licensePlate ?? this.licensePlate,
      status: status ?? this.status,
      currentLatitude: currentLatitude ?? this.currentLatitude,
      currentLongitude: currentLongitude ?? this.currentLongitude,
      maxConcurrentOrders: maxConcurrentOrders ?? this.maxConcurrentOrders,
      rating: rating ?? this.rating,
      totalDeliveriesCompleted:
          totalDeliveriesCompleted ?? this.totalDeliveriesCompleted,
      shiftStartedAt: shiftStartedAt ?? this.shiftStartedAt,
      assignedZone: assignedZone ?? this.assignedZone,
      lastLocationUpdate: lastLocationUpdate ?? this.lastLocationUpdate,
    );
  }

  static DriverStatus _statusFromString(String? value) {
    switch (value) {
      case 'onShift':
        return DriverStatus.onShift;
      case 'inactive':
        return DriverStatus.inactive;
      case 'offDuty':
      default:
        return DriverStatus.offDuty;
    }
  }
}
