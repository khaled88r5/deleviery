import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/driver_entity.dart';
import '../../domain/repositories/driver_repository.dart';
import '../datasources/mock_drivers_data.dart';
import '../models/driver_model.dart';

class FirestoreDriverRepository implements DriverRepository {
  final FirebaseFirestore? _customFirestore;
  final _locationStreamCtrl = StreamController<({String driverId, double lat, double lng})>.broadcast();
  final _driversStreamCtrl = StreamController<List<DriverEntity>>.broadcast();
  List<DriverModel> _cachedDrivers = [];
  bool _isSeeding = false;
  bool _isInitialized = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _snapshotSub;

  FirebaseFirestore get _firestore => _customFirestore ?? FirebaseFirestore.instance;
  bool get _hasFirebase => Firebase.apps.isNotEmpty;

  FirestoreDriverRepository({FirebaseFirestore? firestore})
      : _customFirestore = firestore {
    if (_hasFirebase) {
      _initFirestoreListener();
    } else {
      _cachedDrivers = MockDriversData.getInitialDrivers();
      _isInitialized = true;
    }
  }

  @override
  Stream<({String driverId, double lat, double lng})> get locationStream => _locationStreamCtrl.stream;

  @override
  Stream<List<DriverEntity>> get driversStream => _driversStreamCtrl.stream;

  void _initFirestoreListener() {
    try {
      _snapshotSub = _firestore.collection('drivers').snapshots().listen(
        (snapshot) {
          final list = <DriverModel>[];
          for (final doc in snapshot.docs) {
            try {
              final data = doc.data();
              if (data.containsKey('name') && data.containsKey('phone')) {
                final json = Map<String, dynamic>.from(data);
                json['id'] = doc.id;
                final model = DriverModel.fromJson(json);
                list.add(model);

                // Broadcast live location if valid coordinates exist
                if (model.currentLatitude != 0.0 && model.currentLongitude != 0.0) {
                  _locationStreamCtrl.add((
                    driverId: model.id,
                    lat: model.currentLatitude,
                    lng: model.currentLongitude,
                  ));
                }
              }
            } catch (e) {
              debugPrint('⚠️ Error parsing driver doc ${doc.id}: $e');
            }
          }

          if (list.isEmpty && !_isSeeding && !_isInitialized) {
            _seedInitialDrivers();
          } else {
            _cachedDrivers = list;
            _isInitialized = true;
            _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
          }
        },
        onError: (err) {
          debugPrint('⚠️ Firestore drivers stream error: $err');
        },
      );
    } catch (e) {
      debugPrint('⚠️ Failed to initialize Firestore drivers listener: $e');
    }
  }

  Future<void> _seedInitialDrivers() async {
    if (_isSeeding) return;
    _isSeeding = true;
    try {
      debugPrint('🌱 Seeding initial drivers to Cloud Firestore collection "drivers"...');
      final initial = MockDriversData.getInitialDrivers();
      final batch = _firestore.batch();
      for (final driver in initial) {
        final docRef = _firestore.collection('drivers').doc(driver.id);
        batch.set(docRef, driver.toJson());
      }
      await batch.commit();
      _cachedDrivers = initial;
      _isInitialized = true;
      _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
      debugPrint('✅ Successfully seeded ${initial.length} drivers into Cloud Firestore!');
    } catch (e) {
      debugPrint('⚠️ Firestore drivers auto-seeding note: $e');
      if (_cachedDrivers.isEmpty) {
        _cachedDrivers = MockDriversData.getInitialDrivers();
        _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
      }
    } finally {
      _isSeeding = false;
    }
  }

  @override
  Future<ApiResult<List<DriverEntity>>> getDrivers() async {
    try {
      if (_cachedDrivers.isNotEmpty) {
        return Success(List<DriverEntity>.from(_cachedDrivers));
      }

      final snapshot = await _firestore.collection('drivers').get();
      final list = <DriverModel>[];
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          if (data.containsKey('name')) {
            final json = Map<String, dynamic>.from(data);
            json['id'] = doc.id;
            list.add(DriverModel.fromJson(json));
          }
        } catch (_) {}
      }

      if (list.isEmpty) {
        await _seedInitialDrivers();
        return Success(List<DriverEntity>.from(_cachedDrivers));
      }

      _cachedDrivers = list;
      return Success(List<DriverEntity>.from(_cachedDrivers));
    } catch (e) {
      debugPrint('⚠️ Firestore getDrivers error: $e. Falling back to cached drivers.');
      if (_cachedDrivers.isEmpty) {
        _cachedDrivers = MockDriversData.getInitialDrivers();
      }
      return Success(List<DriverEntity>.from(_cachedDrivers));
    }
  }

  @override
  Future<ApiResult<DriverEntity>> getDriverById(String id) async {
    try {
      final doc = await _firestore.collection('drivers').doc(id).get();
      if (doc.exists && doc.data() != null) {
        final json = Map<String, dynamic>.from(doc.data()!);
        json['id'] = doc.id;
        return Success(DriverModel.fromJson(json));
      }
    } catch (e) {
      debugPrint('⚠️ Firestore getDriverById error: $e');
    }

    final cached = _cachedDrivers.where((d) => d.id == id).firstOrNull;
    if (cached != null) return Success(cached);

    return const FailureResult(NotFoundFailure('السائق غير موجود'));
  }

  @override
  Future<ApiResult<DriverEntity>> createDriver(DriverModel driver) async {
    try {
      await _firestore.collection('drivers').doc(driver.id).set(driver.toJson());
      _cachedDrivers.removeWhere((d) => d.id == driver.id);
      _cachedDrivers.add(driver);
      _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
      return Success(driver);
    } catch (e) {
      debugPrint('⚠️ Firestore createDriver error: $e');
      _cachedDrivers.add(driver);
      _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
      return Success(driver);
    }
  }

  @override
  Future<ApiResult<DriverEntity>> updateDriver(DriverModel driver) async {
    try {
      await _firestore.collection('drivers').doc(driver.id).set(
        driver.toJson(),
        SetOptions(merge: true),
      );
      final index = _cachedDrivers.indexWhere((d) => d.id == driver.id);
      if (index != -1) {
        _cachedDrivers[index] = driver;
      } else {
        _cachedDrivers.add(driver);
      }
      _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
      return Success(driver);
    } catch (e) {
      debugPrint('⚠️ Firestore updateDriver error: $e');
      final index = _cachedDrivers.indexWhere((d) => d.id == driver.id);
      if (index != -1) _cachedDrivers[index] = driver;
      _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
      return Success(driver);
    }
  }

  @override
  Future<ApiResult<void>> setDriverStatus(String id, DriverStatus status) async {
    final now = DateTime.now();
    final updateData = <String, dynamic>{
      'status': status.name,
      'is_online': status == DriverStatus.onShift,
    };
    if (status == DriverStatus.onShift) {
      updateData['shift_started_at'] = now.toIso8601String();
    }

    try {
      await _firestore.collection('drivers').doc(id).set(
        updateData,
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('⚠️ Firestore setDriverStatus error: $e');
    }

    final index = _cachedDrivers.indexWhere((d) => d.id == id);
    if (index != -1) {
      final existing = _cachedDrivers[index];
      _cachedDrivers[index] = existing.copyWith(
        status: status,
        shiftStartedAt: status == DriverStatus.onShift ? now : null,
      );
      _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
    }
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> updateDriverLocation(String id, double lat, double lng) async {
    final now = DateTime.now();
    try {
      await _firestore.collection('drivers').doc(id).set({
        'current_latitude': lat,
        'current_longitude': lng,
        'last_location_update': now.toIso8601String(),
        'status': DriverStatus.onShift.name,
        'is_online': true,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('⚠️ Firestore updateDriverLocation error: $e');
    }

    final index = _cachedDrivers.indexWhere((d) => d.id == id);
    if (index != -1) {
      final existing = _cachedDrivers[index];
      _cachedDrivers[index] = existing.copyWith(
        currentLatitude: lat,
        currentLongitude: lng,
        lastLocationUpdate: now,
      );
    }

    _locationStreamCtrl.add((driverId: id, lat: lat, lng: lng));
    _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> deleteDriver(String id) async {
    try {
      await _firestore.collection('drivers').doc(id).delete();
    } catch (e) {
      debugPrint('⚠️ Firestore deleteDriver error: $e');
    }
    _cachedDrivers.removeWhere((d) => d.id == id);
    _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
    return const Success(null);
  }

  void dispose() {
    _snapshotSub?.cancel();
    _locationStreamCtrl.close();
    _driversStreamCtrl.close();
  }
}
