import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../../data/models/driver_service_area_model.dart';
import '../../domain/entities/driver_service_area.dart';
import '../../domain/repositories/service_area_repository.dart';

enum AreaDrawingMode {
  none,
  circle,
  polygon,
}

class ServiceAreaProvider extends ChangeNotifier {
  final ServiceAreaRepository serviceAreaRepository;

  List<DriverServiceArea> _serviceAreas = [];
  bool _isLoading = false;
  String? _errorMessage;

  // Map drawing state for Admin map
  AreaDrawingMode _drawingMode = AreaDrawingMode.none;
  LatLng? _drawingCenter;
  double _drawingRadiusMeters = 3000.0;
  List<LatLng> _drawingPolygonPoints = [];
  String? _drawingDriverId;
  String _drawingAreaName = '';

  ServiceAreaProvider({required this.serviceAreaRepository}) {
    loadServiceAreas();
  }

  List<DriverServiceArea> get serviceAreas => _serviceAreas;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  AreaDrawingMode get drawingMode => _drawingMode;
  bool get isDrawing => _drawingMode != AreaDrawingMode.none;
  LatLng? get drawingCenter => _drawingCenter;
  double get drawingRadiusMeters => _drawingRadiusMeters;
  List<LatLng> get drawingPolygonPoints => _drawingPolygonPoints;
  String? get drawingDriverId => _drawingDriverId;
  String get drawingAreaName => _drawingAreaName;

  Future<void> loadServiceAreas() async {
    _isLoading = true;
    notifyListeners();

    final result = await serviceAreaRepository.getServiceAreas();
    result.fold(
      onSuccess: (data) {
        _serviceAreas = data;
        _errorMessage = null;
      },
      onError: (failure) {
        _errorMessage = failure.message;
      },
    );

    _isLoading = false;
    notifyListeners();
  }

  List<DriverServiceArea> getAreasForDriver(String driverId) {
    return _serviceAreas.where((a) => a.driverId == driverId && a.isActive).toList();
  }

  List<DriverServiceArea> findAreasContaining(double lat, double lng) {
    return _serviceAreas.where((a) => a.isActive && a.containsCoordinate(lat, lng)).toList();
  }

  // --- DRAWING ACTIONS ON ADMIN MAP ---

  void startDrawingCircle({required String driverId, required String areaName, LatLng? center}) {
    _drawingMode = AreaDrawingMode.circle;
    _drawingDriverId = driverId;
    _drawingAreaName = areaName;
    _drawingCenter = center ?? const LatLng(30.0444, 31.2357);
    _drawingRadiusMeters = 3000.0;
    _drawingPolygonPoints = [];
    notifyListeners();
  }

  void startDrawingPolygon({required String driverId, required String areaName}) {
    _drawingMode = AreaDrawingMode.polygon;
    _drawingDriverId = driverId;
    _drawingAreaName = areaName;
    _drawingCenter = null;
    _drawingPolygonPoints = [];
    notifyListeners();
  }

  void setDrawingCenter(LatLng center) {
    _drawingCenter = center;
    notifyListeners();
  }

  void setDrawingRadiusMeters(double meters) {
    _drawingRadiusMeters = meters.clamp(500.0, 50000.0);
    notifyListeners();
  }

  void addPolygonPoint(LatLng point) {
    _drawingPolygonPoints.add(point);
    notifyListeners();
  }

  void removeLastPolygonPoint() {
    if (_drawingPolygonPoints.isNotEmpty) {
      _drawingPolygonPoints.removeLast();
      notifyListeners();
    }
  }

  void cancelDrawing() {
    _drawingMode = AreaDrawingMode.none;
    _drawingCenter = null;
    _drawingPolygonPoints = [];
    _drawingDriverId = null;
    _drawingAreaName = '';
    notifyListeners();
  }

  Future<bool> saveDrawingArea() async {
    if (_drawingDriverId == null || _drawingAreaName.trim().isEmpty) return false;

    final now = DateTime.now();
    final newId = 'AREA-${now.millisecondsSinceEpoch.toString().substring(7)}';

    DriverServiceAreaModel model;
    if (_drawingMode == AreaDrawingMode.circle) {
      if (_drawingCenter == null) return false;
      model = DriverServiceAreaModel(
        id: newId,
        name: _drawingAreaName.trim(),
        driverId: _drawingDriverId!,
        areaType: ServiceAreaType.circle,
        centerLatitude: _drawingCenter!.latitude,
        centerLongitude: _drawingCenter!.longitude,
        radiusMeters: _drawingRadiusMeters,
        createdAt: now,
        updatedAt: now,
        isActive: true,
      );
    } else if (_drawingMode == AreaDrawingMode.polygon) {
      if (_drawingPolygonPoints.length < 3) return false;
      model = DriverServiceAreaModel(
        id: newId,
        name: _drawingAreaName.trim(),
        driverId: _drawingDriverId!,
        areaType: ServiceAreaType.polygon,
        polygonPoints: List.unmodifiable(_drawingPolygonPoints),
        createdAt: now,
        updatedAt: now,
        isActive: true,
      );
    } else {
      return false;
    }

    final success = await createServiceArea(model);
    if (success) {
      cancelDrawing();
    }
    return success;
  }

  Future<bool> createServiceArea(DriverServiceAreaModel area) async {
    final result = await serviceAreaRepository.createServiceArea(area);
    bool success = false;
    result.fold(
      onSuccess: (created) {
        _serviceAreas.add(created);
        success = true;
        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }

  Future<bool> updateServiceArea(DriverServiceAreaModel area) async {
    final result = await serviceAreaRepository.updateServiceArea(area);
    bool success = false;
    result.fold(
      onSuccess: (updated) {
        final index = _serviceAreas.indexWhere((a) => a.id == updated.id);
        if (index != -1) {
          _serviceAreas[index] = updated;
        }
        success = true;
        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }

  Future<bool> deleteServiceArea(String areaId) async {
    final result = await serviceAreaRepository.deleteServiceArea(areaId);
    bool success = false;
    result.fold(
      onSuccess: (_) {
        _serviceAreas.removeWhere((a) => a.id == areaId);
        success = true;
        notifyListeners();
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
        notifyListeners();
      },
    );
    return success;
  }
}
