import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/driver_entity.dart';
import '../../domain/repositories/driver_repository.dart';
import '../models/driver_model.dart';

class FirestoreDriverRepository implements DriverRepository {
  final FirebaseFirestore? _customFirestore;
  final _locationStreamCtrl =
      StreamController<({String driverId, double lat, double lng})>.broadcast();
  final _driversStreamCtrl = StreamController<List<DriverEntity>>.broadcast();
  List<DriverModel> _cachedDrivers = [];
  bool _isInitialized = false;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _snapshotSub;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;
  bool get _hasFirebase => Firebase.apps.isNotEmpty;

  FirestoreDriverRepository({FirebaseFirestore? firestore})
    : _customFirestore = firestore {
    if (_hasFirebase) {
      _initFirestoreListener();
    } else {
      _isInitialized = true;
    }
  }

  @override
  Stream<({String driverId, double lat, double lng})> get locationStream =>
      _locationStreamCtrl.stream;

  @override
  Stream<List<DriverEntity>> get driversStream => _driversStreamCtrl.stream;

  void _initFirestoreListener() {
    try {
      _snapshotSub = _firestore
          .collection('drivers')
          .snapshots()
          .listen(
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
                  }
                } catch (e) {
                  debugPrint('⚠️ Error parsing driver doc ${doc.id}: $e');
                }
              }

              if (!snapshot.metadata.isFromCache || list.isNotEmpty) {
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

      _cachedDrivers = list;
      return Success(List<DriverEntity>.from(_cachedDrivers));
    } catch (e) {
      if (_isInitialized && _cachedDrivers.isNotEmpty) {
        return Success(List<DriverEntity>.from(_cachedDrivers));
      }
      return const FailureResult(
        ServerFailure('تعذر تحميل البيانات. تحقق من الاتصال والصلاحيات.'),
      );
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
      await _firestore
          .collection('drivers')
          .doc(driver.id)
          .set(driver.toJson());
      _cachedDrivers.removeWhere((d) => d.id == driver.id);
      _cachedDrivers.add(driver);
      _driversStreamCtrl.add(List<DriverEntity>.from(_cachedDrivers));
      return Success(driver);
    } catch (e) {
      debugPrint('⚠️ Firestore createDriver error: $e');
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
      );
    }
  }

  @override
  Future<ApiResult<DriverEntity>> updateDriver(DriverModel driver) async {
    try {
      final all = driver.toJson();
      final changes = {
        for (final key in const [
          'name',
          'phone',
          'email',
          'vehicle_type',
          'license_plate',
          'max_concurrent_orders',
          'assigned_zone',
        ])
          key: all[key],
      };
      final ref = _firestore.collection('drivers').doc(driver.id);
      return await _firestore.runTransaction<ApiResult<DriverEntity>>((
        tx,
      ) async {
        final current = (await tx.get(ref)).data();
        if (current == null) {
          return const FailureResult(NotFoundFailure('السائق غير موجود.'));
        }
        final merged = DriverModel.fromJson({
          ...current,
          ...changes,
          'id': driver.id,
        });
        tx.update(ref, changes);
        return Success(merged);
      });
    } catch (e) {
      debugPrint('⚠️ Firestore updateDriver error: $e');
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
      );
    }
  }

  @override
  Future<ApiResult<void>> setDriverStatus(
    String id,
    DriverStatus status,
  ) async {
    final now = DateTime.now();
    final updateData = <String, dynamic>{
      'status': status.name,
      'is_online': status == DriverStatus.onShift,
    };
    if (status == DriverStatus.onShift) {
      updateData['shift_started_at'] = now.toIso8601String();
    } else {
      updateData['shift_started_at'] = null;
    }

    try {
      await _firestore.collection('drivers').doc(id).update(updateData);
    } catch (e) {
      debugPrint('⚠️ Firestore setDriverStatus error: $e');
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
      );
    }
    return const Success(null);
  }

  @override
  Future<ApiResult<void>> updateDriverLocation(
    String id,
    double lat,
    double lng,
  ) async {
    final now = DateTime.now();
    try {
      await _firestore.collection('drivers').doc(id).set({
        'current_latitude': lat,
        'current_longitude': lng,
        'last_location_update': now.toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('⚠️ Firestore updateDriverLocation error: $e');
      return const FailureResult(
        ServerFailure("تعذر حفظ التغيير. تحقق من الاتصال والصلاحيات."),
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
      return const FailureResult(
        ServerFailure('تعذر حذف السائق. تحقق من الاتصال والصلاحيات.'),
      );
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
