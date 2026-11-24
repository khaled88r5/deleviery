import 'package:latlong2/latlong.dart';
import '../../../../core/network/api_result.dart';
import '../../domain/entities/driver_service_area.dart';
import '../../domain/repositories/service_area_repository.dart';
import '../models/driver_service_area_model.dart';

class MockServiceAreaRepository implements ServiceAreaRepository {
  final List<DriverServiceAreaModel> _areas = [];
  final Duration simulatedDelay;

  MockServiceAreaRepository({this.simulatedDelay = const Duration(milliseconds: 30)}) {
    _initDefaultAreas();
  }

  void _initDefaultAreas() {
    final now = DateTime.now();

    _areas.addAll([
      // Area 1: Dokki & Mohandessin Circle assigned to Ahmed Al-Masri (DRV-101)
      DriverServiceAreaModel(
        id: 'AREA-001',
        name: 'Dokki & Mohandessin Central Zone',
        driverId: 'DRV-101',
        areaType: ServiceAreaType.circle,
        centerLatitude: 30.0450,
        centerLongitude: 31.2100,
        radiusMeters: 3800.0, // 3.8 km radius covering Dokki, Mohandessin, Agouza
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now,
        isActive: true,
      ),

      // Area 2: Pyramids Plateau Polygon assigned to Youssef Taha (DRV-102)
      DriverServiceAreaModel(
        id: 'AREA-002',
        name: 'Pyramids of Giza & West Hub Zone',
        driverId: 'DRV-102',
        areaType: ServiceAreaType.polygon,
        centerLatitude: 29.9800,
        centerLongitude: 31.1350,
        polygonPoints: const [
          LatLng(30.0050, 31.1100), // North-West (Remaya)
          LatLng(30.0100, 31.1650), // North-East (Al-Haram St.)
          LatLng(29.9650, 31.1650), // South-East (Nazlet El-Semman)
          LatLng(29.9600, 31.1100), // South-West (Desert Plateau)
        ],
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now,
        isActive: true,
      ),

      // Area 3: Zamalek & Downtown Riverfront assigned to Omar Khateeb (DRV-104)
      DriverServiceAreaModel(
        id: 'AREA-003',
        name: 'Zamalek & Downtown Riverside Zone',
        driverId: 'DRV-104',
        areaType: ServiceAreaType.circle,
        centerLatitude: 30.0550,
        centerLongitude: 31.2280,
        radiusMeters: 2800.0,
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now,
        isActive: true,
      ),
    ]);
  }

  Future<void> _delay() async {
    if (simulatedDelay > Duration.zero) {
      await Future.delayed(simulatedDelay);
    }
  }

  @override
  Future<ApiResult<List<DriverServiceArea>>> getServiceAreas() async {
    await _delay();
    return Success(List.unmodifiable(_areas));
  }

  @override
  Future<ApiResult<List<DriverServiceArea>>> getAreasByDriverId(String driverId) async {
    await _delay();
    final filtered = _areas.where((a) => a.driverId == driverId && a.isActive).toList();
    return Success(filtered);
  }

  @override
  Future<ApiResult<DriverServiceArea>> createServiceArea(DriverServiceAreaModel area) async {
    await _delay();
    _areas.add(area);
    return Success(area);
  }

  @override
  Future<ApiResult<DriverServiceArea>> updateServiceArea(DriverServiceAreaModel area) async {
    await _delay();
    final index = _areas.indexWhere((a) => a.id == area.id);
    if (index != -1) {
      _areas[index] = area;
      return Success(area);
    }
    return Success(area);
  }

  @override
  Future<ApiResult<void>> deleteServiceArea(String areaId) async {
    await _delay();
    _areas.removeWhere((a) => a.id == areaId);
    return const Success(null);
  }

  @override
  Future<List<DriverServiceArea>> findAreasContainingPoint(double latitude, double longitude) async {
    await _delay();
    return _areas.where((a) => a.isActive && a.containsCoordinate(latitude, longitude)).toList();
  }
}
