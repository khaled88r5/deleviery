enum DriverStatus {
  onShift,    // Currently on shift and available/working
  offDuty,    // Off shift / resting
  inactive,   // Account deactivated by admin
}

class DriverEntity {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String vehicleType;     // "Motorcycle", "Van", "Cargo Bike", "Electric Scooter"
  final String licensePlate;
  final DriverStatus status;
  final double currentLatitude;
  final double currentLongitude;
  final int maxConcurrentOrders;
  final double rating;
  final int totalDeliveriesCompleted;
  final DateTime? shiftStartedAt;
  final String assignedZone;
  final DateTime lastLocationUpdate;

  const DriverEntity({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.vehicleType,
    required this.licensePlate,
    required this.status,
    required this.currentLatitude,
    required this.currentLongitude,
    this.maxConcurrentOrders = 5,
    this.rating = 4.9,
    this.totalDeliveriesCompleted = 0,
    this.shiftStartedAt,
    required this.assignedZone,
    required this.lastLocationUpdate,
  });

  bool get isOnShift => status == DriverStatus.onShift;
  bool get isOffDuty => status == DriverStatus.offDuty;
  bool get isInactive => status == DriverStatus.inactive;
  bool get isEligibleForOrders => isOnShift && !isInactive;
}
