import '../../../../core/network/api_result.dart';
import '../../domain/entities/driver_entity.dart';
import '../../data/models/driver_model.dart';

abstract class DriverRepository {
  Stream<({String driverId, double lat, double lng})> get locationStream;
  Stream<List<DriverEntity>>? get driversStream => null;
  Future<ApiResult<List<DriverEntity>>> getDrivers();
  Future<ApiResult<DriverEntity>> getDriverById(String id);
  Future<ApiResult<DriverEntity>> createDriver(DriverModel driver);
  Future<ApiResult<DriverEntity>> updateDriver(DriverModel driver);
  Future<ApiResult<void>> setDriverStatus(String id, DriverStatus status);
  Future<ApiResult<void>> updateDriverLocation(String id, double lat, double lng);
  Future<ApiResult<void>> deleteDriver(String id);
}
