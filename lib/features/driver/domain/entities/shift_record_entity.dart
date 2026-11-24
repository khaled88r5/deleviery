import 'package:latlong2/latlong.dart';

class ShiftRecordEntity {
  final String id;
  final String driverId;
  final String driverName;
  final DateTime shiftDate;
  final DateTime startTime;
  final DateTime? endTime;
  final List<LatLng> routePoints;
  final double distanceKm;
  final int completedOrdersCount;
  final double totalCashCollected;
  final double totalDigitalCollected;

  const ShiftRecordEntity({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.shiftDate,
    required this.startTime,
    this.endTime,
    required this.routePoints,
    required this.distanceKm,
    required this.completedOrdersCount,
    this.totalCashCollected = 0.0,
    this.totalDigitalCollected = 0.0,
  });

  bool get isActive => endTime == null;

  Duration get shiftDuration {
    final end = endTime ?? DateTime.now();
    return end.difference(startTime);
  }

  String get formattedDuration {
    final d = shiftDuration;
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    return '${hours}h ${minutes}m';
  }
}
