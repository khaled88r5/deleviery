import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// One live position as published by a driver device.
class DriverLiveLocation {
  final String driverId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? heading;
  final double? speed;
  final DateTime updatedAt;
  final String status;

  const DriverLiveLocation({
    required this.driverId,
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
    this.accuracy,
    this.heading,
    this.speed,
    this.status = 'onShift',
  });

  LatLng get point => LatLng(latitude, longitude);

  bool isStale({Duration after = const Duration(minutes: 3)}) =>
      DateTime.now().difference(updatedAt) > after;

  static DriverLiveLocation? fromSnapshot(String driverId, dynamic value) {
    if (value is! Map) return null;
    double? n(String key) {
      final v = value[key];
      return v is num && v.isFinite ? v.toDouble() : null;
    }

    final lat = n('lat');
    final lng = n('lng');
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      return null;
    }
    final ts = n('updatedAt');
    if (ts == null ||
        ts <= 0 ||
        ts >= 8640000000000000 ||
        value['status'] != 'onShift') {
      return null;
    }
    return DriverLiveLocation(
      driverId: driverId,
      latitude: lat,
      longitude: lng,
      accuracy: n('accuracy'),
      heading: n('heading'),
      speed: n('speed'),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(ts.toInt()),
    );
  }
}

/// Live driver positions on Firebase Realtime Database.
///
/// RTDB is used only for the live position feed: the dashboard listens for changes,
/// and rules control who can read or publish them. Orders, drivers and notifications
/// stay in Cloud Firestore.
///
/// Layout: `driver_locations/{driverId} = {lat, lng, accuracy, heading, speed,
/// updatedAt, status}`. One small node per driver, overwritten in place, so the
/// tree never grows and there is no history to page through.
class DriverLocationService {
  static const String node = 'driver_locations';

  /// Override when the database lives in a non-default region, e.g.
  /// `https://delivery-64492-default-rtdb.europe-west1.firebasedatabase.app`.
  static const _configuredUrl = String.fromEnvironment('DRIVER_RTDB_URL');

  FirebaseDatabase? _database;

  // Per-driver throttle state so a chatty GPS does not flood the socket.
  final Map<String, DateTime> _lastPublishAt = {};
  final Set<String> _inFlight = {};
  static const Duration _minPublishInterval = Duration(seconds: 15);

  bool get isAvailable => _db() != null;

  FirebaseDatabase? _db() {
    if (_database != null) return _database;

    if (Firebase.apps.isEmpty) {
      debugPrint(
        'DriverLocationService: Firebase is not initialised, live location is off.',
      );
      return null;
    }

    try {
      final app = Firebase.app();
      final url = _configuredUrl.isNotEmpty
          ? _configuredUrl
          : app.options.databaseURL;
      if (url == null || url.isEmpty) return null;
      _database = FirebaseDatabase.instanceFor(app: app, databaseURL: url);
      debugPrint('DriverLocationService: connected to $url');
    } catch (e) {
      debugPrint(
        'DriverLocationService: could not open Realtime Database ($e). '
        'Enable Realtime Database in the Firebase console and set DRIVER_RTDB_URL.',
      );
      _database = null;
    }
    return _database;
  }

  /// Publishes the driver position. Returns true when the value was written.
  Future<bool> publishLocation({
    required String driverId,
    required double latitude,
    required double longitude,
    required DateTime capturedAt,
    double? accuracy,
    double? heading,
    double? speed,
    String status = 'onShift',
    bool force = false,
  }) async {
    final db = _db();
    if (db == null) return false;

    final now = DateTime.now();
    final last = _lastPublishAt[driverId];
    if (_inFlight.contains(driverId) ||
        (!force &&
            last != null &&
            now.difference(last) < _minPublishInterval)) {
      return false;
    }
    _lastPublishAt[driverId] = now;
    _inFlight.add(driverId);

    try {
      await db.ref('$node/$driverId').set({
        'lat': latitude,
        'lng': longitude,
        'accuracy': accuracy,
        'heading': heading,
        'speed': speed,
        'status': status,
        'capturedAt': capturedAt.millisecondsSinceEpoch,
        'updatedAt': ServerValue.timestamp,
      });
      return true;
    } catch (e) {
      debugPrint('DriverLocationService: publish failed for $driverId: $e');
      return false;
    } finally {
      _inFlight.remove(driverId);
    }
  }

  /// Emits the full map of live positions on every change.
  Stream<Map<String, DriverLiveLocation>> watchAllLocations() {
    final db = _db();
    if (db == null) return Stream.error(StateError('RTDB is not configured.'));
    return db.ref(node).onValue.map((event) {
      final value = event.snapshot.value;
      final result = <String, DriverLiveLocation>{};
      if (value is Map) {
        value.forEach((key, child) {
          final location = DriverLiveLocation.fromSnapshot(
            key.toString(),
            child,
          );
          if (location != null) result[key.toString()] = location;
        });
      }
      return result;
    });
  }

  /// Emits the position of one driver, or null when it is removed.
  Stream<DriverLiveLocation?> watchDriver(String driverId) {
    final db = _db();
    if (db == null) return const Stream.empty();
    return db.ref('$node/$driverId').onValue.map((event) {
      return DriverLiveLocation.fromSnapshot(driverId, event.snapshot.value);
    });
  }

  /// Removes the live node, e.g. when the driver ends the shift.
  Future<void> clearDriver(String driverId) async {
    final db = _db();
    if (db == null) return;
    _lastPublishAt.remove(driverId);
    try {
      await db.ref('$node/$driverId').remove();
    } catch (e) {
      debugPrint('DriverLocationService: clear failed for $driverId: $e');
    }
  }
}
