import '../../../../core/network/api_result.dart';
import '../entities/driver_service_area.dart';
import '../../data/models/driver_service_area_model.dart';

abstract class ServiceAreaRepository {
  Future<ApiResult<List<DriverServiceArea>>> getServiceAreas();
  Future<ApiResult<List<DriverServiceArea>>> getAreasByDriverId(String driverId);
  Future<ApiResult<DriverServiceArea>> createServiceArea(DriverServiceAreaModel area);
  Future<ApiResult<DriverServiceArea>> updateServiceArea(DriverServiceAreaModel area);
  Future<ApiResult<void>> deleteServiceArea(String areaId);
  Future<List<DriverServiceArea>> findAreasContainingPoint(double latitude, double longitude);
}
