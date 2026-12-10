import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

abstract class LocationService {
  Future<bool> isLocationServiceEnabled();
  Future<bool> checkPermission();
  Future<bool> requestPermission();
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
  Future<LocationCoordinate?> getCurrentLocation({bool forceRefresh = false});
  Stream<LocationCoordinate> get locationStream;
  void startTracking({LocationCoordinate? simulatedBase});
  void stopTracking();
  bool get isTracking;
  void dispose();
}

class LocationCoordinate {
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? heading;
  final double? speed;
  final DateTime timestamp;
  final bool isRealGps;

  const LocationCoordinate({
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.heading,
    this.speed,
    required this.timestamp,
    this.isRealGps = false,
  });

  @override
  String toString() => '($latitude, $longitude, realGps: $isRealGps)';
}

/// Robust implementation supporting device GPS & fallback simulated movement during shift
class GeolocatorLocationService implements LocationService {
  final _streamController = StreamController<LocationCoordinate>.broadcast();
  StreamSubscription<Position>? _positionSubscription;
  Timer? _simulationTimer;
  Timer? _fallbackStartTimer;
  bool _isTracking = false;
  bool _hasReceivedRealGps = false;
  LocationCoordinate? _lastKnownLocation;

  @override
  bool get isTracking => _isTracking;

  @override
  Stream<LocationCoordinate> get locationStream => _streamController.stream;

  @override
  Future<bool> isLocationServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (e) {
      debugPrint('Error checking isLocationServiceEnabled: $e');
      return true;
    }
  }

  @override
  Future<bool> checkPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (e) {
      debugPrint('Location permission check error: $e');
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (e) {
      debugPrint('Location permission request error: $e');
      return false;
    }
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (e) {
      return false;
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (e) {
      return false;
    }
  }

  @override
  Future<LocationCoordinate?> getCurrentLocation({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _lastKnownLocation != null &&
        _lastKnownLocation!.isRealGps) {
      return _lastKnownLocation;
    }

    final isMobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    try {
      final serviceEnabled = await isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('Location services are disabled on device');
        return isMobile ? null : (_lastKnownLocation ?? _fallbackDefault());
      }

      var hasPerm = await checkPermission();
      if (!hasPerm) {
        final granted = await requestPermission();
        if (!granted) {
          debugPrint('Location permission not granted by user');
          return isMobile ? null : (_lastKnownLocation ?? _fallbackDefault());
        }
      }

      // Try fetching high-accuracy current position from device hardware GPS (10s timeout)
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      final coord = LocationCoordinate(
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracy: pos.accuracy,
        heading: pos.heading,
        speed: pos.speed,
        timestamp: pos.timestamp,
        isRealGps: true,
      );
      _lastKnownLocation = coord;
      return coord;
    } catch (e) {
      debugPrint(
        'Failed to get real GPS: $e; attempting last known position...',
      );
      try {
        final lastPos = await Geolocator.getLastKnownPosition();
        if (lastPos != null) {
          final coord = LocationCoordinate(
            latitude: lastPos.latitude,
            longitude: lastPos.longitude,
            accuracy: lastPos.accuracy,
            heading: lastPos.heading,
            speed: lastPos.speed,
            timestamp: lastPos.timestamp,
            isRealGps: true,
          );
          _lastKnownLocation = coord;
          return coord;
        }
      } catch (lastErr) {
        debugPrint('Error getting last known position: $lastErr');
      }

      return isMobile ? null : (_lastKnownLocation ?? _fallbackDefault());
    }
  }

  @override
  void startTracking({LocationCoordinate? simulatedBase}) {
    if (_isTracking) return;
    _isTracking = true;
    _hasReceivedRealGps = false;

    final isMobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);

    // If we already have a real GPS location, emit it immediately
    if (_lastKnownLocation != null && _lastKnownLocation!.isRealGps) {
      _streamController.add(_lastKnownLocation!);
    } else if (!isMobile &&
        (simulatedBase != null || _lastKnownLocation != null)) {
      final base = _lastKnownLocation ?? simulatedBase ?? _fallbackDefault();
      _streamController.add(base);
    }

    // 1. Immediately request fresh GPS position on mobile
    getCurrentLocation(forceRefresh: true)
        .then((coord) {
          if (coord != null && coord.isRealGps && _isTracking) {
            _hasReceivedRealGps = true;
            _fallbackStartTimer?.cancel();
            _fallbackStartTimer = null;
            _simulationTimer?.cancel();
            _simulationTimer = null;
            _lastKnownLocation = coord;
            _streamController.add(coord);
          }
        })
        .catchError((err) {
          debugPrint('Error getting initial GPS position: $err');
        });

    // 2. Start real GPS position stream
    try {
      final LocationSettings settings =
          defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
              intervalDuration: const Duration(seconds: 10),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: "مسار: الشيفت شغال",
                notificationText:
                    "الموقع بيتحدث أثناء الشيفت. انهي الشيفت لإيقاف التتبع.",
                notificationChannelName: "تتبع الشيفت",
                notificationIcon: AndroidResource(name: "ic_notification"),
                setOngoing: true,
              ),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 0,
            );

      _positionSubscription =
          Geolocator.getPositionStream(locationSettings: settings).listen(
            (pos) {
              _hasReceivedRealGps = true;
              _fallbackStartTimer?.cancel();
              _fallbackStartTimer = null;
              _simulationTimer?.cancel();
              _simulationTimer = null;

              final coord = LocationCoordinate(
                latitude: pos.latitude,
                longitude: pos.longitude,
                accuracy: pos.accuracy,
                heading: pos.heading,
                speed: pos.speed,
                timestamp: pos.timestamp,
                isRealGps: true,
              );
              _lastKnownLocation = coord;
              _streamController.add(coord);
            },
            onError: (err) {
              debugPrint('Position stream error: $err');
              stopTracking();
            },
          );
    } catch (e) {
      debugPrint('Could not bind real GPS stream: $e');
    }

    // 3. Fallback movement simulation ONLY on non-mobile platforms (desktop/tests without GPS hardware)
    if (!isMobile) {
      _fallbackStartTimer = Timer(const Duration(seconds: 5), () {
        if (!_isTracking || _hasReceivedRealGps) return;
        debugPrint(
          'No real device GPS received; starting fallback movement simulation for desktop',
        );

        final base = _lastKnownLocation ?? simulatedBase ?? _fallbackDefault();
        int step = 0;
        _simulationTimer = Timer.periodic(const Duration(seconds: 8), (_) {
          if (_hasReceivedRealGps) {
            _simulationTimer?.cancel();
            _simulationTimer = null;
            return;
          }
          step++;
          final currentBase = _lastKnownLocation ?? base;
          final latOffset =
              0.0003 * (step % 4 == 0 ? 1 : (step % 2 == 0 ? -1 : 0.5));
          final lngOffset =
              0.0003 * (step % 3 == 0 ? 1 : (step % 2 == 0 ? -0.8 : 0.3));
          final updated = LocationCoordinate(
            latitude: currentBase.latitude + latOffset,
            longitude: currentBase.longitude + lngOffset,
            speed: 24.5,
            heading: (step * 45) % 360,
            timestamp: DateTime.now(),
            isRealGps: false,
          );
          _lastKnownLocation = updated;
          _streamController.add(updated);
        });
      });
    }
  }

  @override
  void stopTracking() {
    _isTracking = false;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _fallbackStartTimer?.cancel();
    _fallbackStartTimer = null;
    _simulationTimer?.cancel();
    _simulationTimer = null;
  }

  LocationCoordinate _fallbackDefault() {
    // Cairo / Giza Hub coordinate fallback when no GPS is available
    return LocationCoordinate(
      latitude: 30.0444,
      longitude: 31.2357,
      accuracy: 5.0,
      timestamp: DateTime.now(),
      isRealGps: false,
    );
  }

  @override
  void dispose() {
    stopTracking();
    _streamController.close();
  }
}
