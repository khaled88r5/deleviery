import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../../features/admin/domain/entities/stationary_alert.dart';
import '../../features/drivers/domain/entities/driver_entity.dart';
import '../utils/geo_calculator.dart';

class StationarySettings {
  bool isEnabled;
  Duration maxStationaryDuration;
  double movementThresholdMeters;
  bool applyToAllDrivers;

  StationarySettings({
    this.isEnabled = true,
    this.maxStationaryDuration = const Duration(minutes: 15),
    this.movementThresholdMeters = 50.0,
    this.applyToAllDrivers = true,
  });
}

class DriverMovementRecord {
  LatLng lastSignificantPosition;
  DateTime lastMovementTime;
  DateTime? lastAlertGeneratedAt;

  DriverMovementRecord({
    required this.lastSignificantPosition,
    required this.lastMovementTime,
    this.lastAlertGeneratedAt,
  });
}

class StationaryDetectionService extends ChangeNotifier {
  final StationarySettings settings = StationarySettings();

  final Map<String, DriverMovementRecord> _driverRecords = {};
  final List<StationaryAlert> _alerts = [];

  List<StationaryAlert> get activeAlerts => _alerts.where((a) => !a.isDismissed).toList();
  List<StationaryAlert> get allAlerts => List.unmodifiable(_alerts);

  /// Updates settings
  void updateSettings({
    bool? isEnabled,
    Duration? maxStationaryDuration,
    double? movementThresholdMeters,
    bool? applyToAllDrivers,
  }) {
    if (isEnabled != null) settings.isEnabled = isEnabled;
    if (maxStationaryDuration != null) settings.maxStationaryDuration = maxStationaryDuration;
    if (movementThresholdMeters != null) settings.movementThresholdMeters = movementThresholdMeters;
    if (applyToAllDrivers != null) settings.applyToAllDrivers = applyToAllDrivers;
    notifyListeners();
  }

  /// Processes a location update for a driver.
  /// If driver is on shift and has stayed within the threshold distance for longer than maxStationaryDuration,
  /// generates a StationaryAlert (without spamming duplicate alerts).
  StationaryAlert? processDriverUpdate({
    required DriverEntity driver,
    required int activeOrdersCount,
    required LatLng newPosition,
    DateTime? now,
  }) {
    if (!settings.isEnabled) return null;

    // RULE: Stationary detection applies ONLY during active shift
    if (driver.status != DriverStatus.onShift || driver.isInactive) {
      _driverRecords.remove(driver.id);
      return null;
    }

    final currentTime = now ?? DateTime.now();
    final record = _driverRecords[driver.id];

    if (record == null) {
      // First recorded position during active shift
      _driverRecords[driver.id] = DriverMovementRecord(
        lastSignificantPosition: newPosition,
        lastMovementTime: driver.lastLocationUpdate,
      );
      return null;
    }

    // Calculate distance moved from last significant position
    final distanceMovedMeters = GeoCalculator.distanceBetweenMeters(
      record.lastSignificantPosition.latitude,
      record.lastSignificantPosition.longitude,
      newPosition.latitude,
      newPosition.longitude,
    );

    // If driver moved more than the noise threshold, reset stationary timer!
    if (distanceMovedMeters >= settings.movementThresholdMeters) {
      record.lastSignificantPosition = newPosition;
      record.lastMovementTime = currentTime;
      // Driver has moved, so resolve any previous active alert for this driver
      _resolveAlertForDriver(driver.id);
      return null;
    }

    // Driver is stationary within the threshold: check elapsed duration
    final stationaryDuration = currentTime.difference(record.lastMovementTime);

    if (stationaryDuration >= settings.maxStationaryDuration) {
      // Check cooldown to avoid generating duplicate alerts every few seconds
      final lastAlert = record.lastAlertGeneratedAt;
      if (lastAlert != null && currentTime.difference(lastAlert).inMinutes < 5) {
        return null; // Cooldown active
      }

      record.lastAlertGeneratedAt = currentTime;

      final alert = StationaryAlert(
        id: 'ALERT-${driver.id}-${currentTime.millisecondsSinceEpoch}',
        driverId: driver.id,
        driverName: driver.name,
        driverPhone: driver.phone,
        currentLatitude: newPosition.latitude,
        currentLongitude: newPosition.longitude,
        stationaryDuration: stationaryDuration,
        lastMovementTime: record.lastMovementTime,
        activeOrdersCount: activeOrdersCount,
        timestamp: currentTime,
        isDismissed: false,
      );

      _alerts.insert(0, alert);
      notifyListeners();
      return alert;
    }

    return null;
  }

  void _resolveAlertForDriver(String driverId) {
    bool changed = false;
    for (int i = 0; i < _alerts.length; i++) {
      if (_alerts[i].driverId == driverId && !_alerts[i].isDismissed) {
        _alerts[i] = _alerts[i].copyWith(isDismissed: true);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void clearDriver(String driverId) {
    _driverRecords.remove(driverId);
    _resolveAlertForDriver(driverId);
    notifyListeners();
  }

  void dismissAlert(String alertId) {
    final index = _alerts.indexWhere((a) => a.id == alertId);
    if (index != -1) {
      _alerts[index] = _alerts[index].copyWith(isDismissed: true);
      notifyListeners();
    }
  }

  void clearAllAlerts() {
    _alerts.clear();
    _driverRecords.clear();
    notifyListeners();
  }
}
