class DistributionHub {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String address;
  final bool isActive;
  final int defaultPickupHandlingMinutes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const DistributionHub({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.address,
    this.isActive = true,
    this.defaultPickupHandlingMinutes = 10,
    required this.createdAt,
    required this.updatedAt,
  });
}
