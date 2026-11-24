import 'package:latlong2/latlong.dart';

class StationaryAlert {
  final String id;
  final String driverId;
  final String driverName;
  final String driverPhone;
  final double currentLatitude;
  final double currentLongitude;
  final Duration stationaryDuration;
  final DateTime lastMovementTime;
  final int activeOrdersCount;
  final DateTime timestamp;
  final bool isDismissed;

  const StationaryAlert({
    required this.id,
    required this.driverId,
    required this.driverName,
    required this.driverPhone,
    required this.currentLatitude,
    required this.currentLongitude,
    required this.stationaryDuration,
    required this.lastMovementTime,
    required this.activeOrdersCount,
    required this.timestamp,
    this.isDismissed = false,
  });

  LatLng get coordinates => LatLng(currentLatitude, currentLongitude);

  String get formattedDuration {
    final minutes = stationaryDuration.inMinutes;
    if (minutes < 60) {
      return '$minutes min${minutes == 1 ? '' : 's'} stationary';
    }
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    return '${hours}h ${mins}m stationary';
  }

  StationaryAlert copyWith({
    String? id,
    String? driverId,
    String? driverName,
    String? driverPhone,
    double? currentLatitude,
    double? currentLongitude,
    Duration? stationaryDuration,
    DateTime? lastMovementTime,
    int? activeOrdersCount,
    DateTime? timestamp,
    bool? isDismissed,
  }) {
    return StationaryAlert(
      id: id ?? this.id,
      driverId: driverId ?? this.driverId,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      currentLatitude: currentLatitude ?? this.currentLatitude,
      currentLongitude: currentLongitude ?? this.currentLongitude,
      stationaryDuration: stationaryDuration ?? this.stationaryDuration,
      lastMovementTime: lastMovementTime ?? this.lastMovementTime,
      activeOrdersCount: activeOrdersCount ?? this.activeOrdersCount,
      timestamp: timestamp ?? this.timestamp,
      isDismissed: isDismissed ?? this.isDismissed,
    );
  }
}
