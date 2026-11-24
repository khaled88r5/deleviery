import 'dart:async';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/driver_entity.dart';
import '../../domain/repositories/driver_repository.dart';
import '../datasources/mock_drivers_data.dart';
import '../models/driver_model.dart';

class MockDriverRepository implements DriverRepository {
  final List<DriverModel> _drivers = [];
  final Duration simulatedDelay;
  final _locationStreamCtrl = StreamController<({String driverId, double lat, double lng})>.broadcast();

  MockDriverRepository({this.simulatedDelay = const Duration(milliseconds: 50)}) {
    _drivers.addAll(MockDriversData.getInitialDrivers());
  }

  @override
  Stream<({String driverId, double lat, double lng})> get locationStream => _locationStreamCtrl.stream;

  @override
  Stream<List<DriverEntity>>? get driversStream => null;

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
  }

  @override
  Future<ApiResult<List<DriverEntity>>> getDrivers() async {
    await _delay();
    return Success(List<DriverEntity>.from(_drivers));
  }

  @override
  Future<ApiResult<DriverEntity>> getDriverById(String id) async {
    await _delay();
    final index = _drivers.indexWhere((d) => d.id == id);
    if (index != -1) {
      return Success(_drivers[index]);
    }
    return const FailureResult(NotFoundFailure('Driver not found'));
  }

  @override
  Future<ApiResult<DriverEntity>> createDriver(DriverModel driver) async {
    await _delay();
    _drivers.add(driver);
    return Success(driver);
  }

  @override
  Future<ApiResult<DriverEntity>> updateDriver(DriverModel driver) async {
    await _delay();
    final index = _drivers.indexWhere((d) => d.id == driver.id);
    if (index != -1) {
      _drivers[index] = driver;
      return Success(driver);
    }
    return const FailureResult(NotFoundFailure('Driver not found to update'));
  }

  @override
  Future<ApiResult<void>> setDriverStatus(String id, DriverStatus status) async {
    await _delay();
    final index = _drivers.indexWhere((d) => d.id == id);
    if (index != -1) {
      final existing = _drivers[index];
      _drivers[index] = existing.copyWith(
        status: status,
        shiftStartedAt: status == DriverStatus.onShift ? DateTime.now() : null,
      );
      return const Success(null);
    }
    return const FailureResult(NotFoundFailure('Driver not found'));
  }

  @override
  Future<ApiResult<void>> updateDriverLocation(String id, double lat, double lng) async {
    final index = _drivers.indexWhere((d) => d.id == id);
    if (index != -1) {
      final existing = _drivers[index];
      _drivers[index] = existing.copyWith(
        currentLatitude: lat,
        currentLongitude: lng,
        lastLocationUpdate: DateTime.now(),
      );
      // Broadcast location change to all active listeners (e.g. DriverProvider / Admin Map)
      _locationStreamCtrl.add((driverId: id, lat: lat, lng: lng));
      return const Success(null);
    }
    return const FailureResult(NotFoundFailure('Driver not found'));
  }

  @override
  Future<ApiResult<void>> deleteDriver(String id) async {
    await _delay();
    _drivers.removeWhere((d) => d.id == id);
    return const Success(null);
  }

  void dispose() {
    _locationStreamCtrl.close();
  }
}
