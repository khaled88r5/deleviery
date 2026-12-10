import '../../../../core/services/driver_location_service.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/driver_entity.dart';
import '../../domain/repositories/driver_repository.dart';
import '../../data/models/driver_model.dart';

class DriverProvider extends ChangeNotifier {
  final DriverRepository driverRepository;
  StreamSubscription? _locationSub;
  StreamSubscription<Map<String, DriverLiveLocation>>? _liveSub;
  Map<String, DriverLiveLocation> _live = {};

  Timer? _liveClock;
  String? liveFeedError;

  void startLiveFeed(DriverLocationService service) {
    if (_liveSub != null) return;
    _liveSub = service.watchAllLocations().listen(
      (positions) {
        _live = positions;
        liveFeedError = null;
        notifyListeners();
      },
      onError: (Object _) {
        liveFeedError = 'تعذر الاتصال بمواقع السائقين المباشرة.';
        notifyListeners();
      },
    );
    _liveClock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => notifyListeners(),
    );
  }

  void stopLiveFeed() {
    unawaited(_liveSub?.cancel());
    _liveSub = null;
    _liveClock?.cancel();
    _liveClock = null;
    _live = {};
    liveFeedError = null;
  }

  StreamSubscription<List<DriverEntity>>? _driversSub;

  List<DriverEntity> _drivers = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _searchQuery = '';
  DriverStatus? _selectedStatusFilter;
  String? _selectedZoneFilter;

  DriverProvider({required this.driverRepository}) {
    loadDrivers();
    _listenToLiveLocationUpdates();
    _listenToDriversStream();
  }

  void _listenToDriversStream() {
    _driversSub?.cancel();
    _driversSub = driverRepository.driversStream?.listen((liveDrivers) {
      {
        _drivers = liveDrivers;
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  void _listenToLiveLocationUpdates() {
    _locationSub?.cancel();
    _locationSub = driverRepository.locationStream.listen((event) {
      try {
        final index = _drivers.indexWhere((d) => d.id == event.driverId);
        if (index != -1) {
          final existing = _drivers[index];
          final updated = DriverModel(
            id: existing.id,
            name: existing.name,
            phone: existing.phone,
            email: existing.email,
            vehicleType: existing.vehicleType,
            licensePlate: existing.licensePlate,
            status: existing.status,
            currentLatitude: event.lat,
            currentLongitude: event.lng,
            maxConcurrentOrders: existing.maxConcurrentOrders,
            rating: existing.rating,
            totalDeliveriesCompleted: existing.totalDeliveriesCompleted,
            shiftStartedAt: existing.shiftStartedAt,
            assignedZone: existing.assignedZone,
            lastLocationUpdate: DateTime.now(),
          );
          final updatedList = List<DriverEntity>.from(_drivers);
          updatedList[index] = updated;
          _drivers = updatedList;
          notifyListeners();
        }
      } catch (e) {
        debugPrint('⚠️ Error updating driver live location: $e');
      }
    });
  }

  Future<void> updateDriverLocation(String id, double lat, double lng) async {
    await driverRepository.updateDriverLocation(id, lat, lng);
  }

  @override
  void dispose() {
    _locationSub?.cancel();
    _driversSub?.cancel();
    stopLiveFeed();
    super.dispose();
  }

  List<DriverEntity> get drivers => _drivers.map((d) {
    final position = _live[d.id];
    if (position == null ||
        d is! DriverModel ||
        d.status != DriverStatus.onShift) {
      return d;
    }
    return d.copyWith(
      currentLatitude: position.latitude,
      currentLongitude: position.longitude,
      lastLocationUpdate: position.updatedAt,
    );
  }).toList();
  List<DriverEntity> get activeDrivers =>
      _drivers.where((d) => !d.isInactive).toList();
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  DriverStatus? get selectedStatusFilter => _selectedStatusFilter;
  String? get selectedZoneFilter => _selectedZoneFilter;

  List<DriverEntity> get filteredDrivers {
    return _drivers.where((driver) {
      if (_selectedStatusFilter != null &&
          driver.status != _selectedStatusFilter) {
        return false;
      }
      if (_selectedZoneFilter != null &&
          _selectedZoneFilter != 'All' &&
          driver.assignedZone != _selectedZoneFilter) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesName = driver.name.toLowerCase().contains(q);
        final matchesPhone = driver.phone.toLowerCase().contains(q);
        final matchesPlate = driver.licensePlate.toLowerCase().contains(q);
        final matchesVehicle = driver.vehicleType.toLowerCase().contains(q);
        return matchesName || matchesPhone || matchesPlate || matchesVehicle;
      }
      return true;
    }).toList();
  }

  int get totalDriversCount => _drivers.length;
  int get activeOnShiftCount =>
      _drivers.where((d) => d.status == DriverStatus.onShift).length;
  int get offDutyCount =>
      _drivers.where((d) => d.status == DriverStatus.offDuty).length;
  int get inactiveCount =>
      _drivers.where((d) => d.status == DriverStatus.inactive).length;

  List<String> get availableZones {
    final zones = _drivers.map((d) => d.assignedZone).toSet().toList();
    zones.sort();
    return ['All', ...zones];
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setStatusFilter(DriverStatus? status) {
    _selectedStatusFilter = status;
    notifyListeners();
  }

  void setZoneFilter(String? zone) {
    _selectedZoneFilter = zone;
    notifyListeners();
  }

  Future<void> loadDrivers() async {
    _isLoading = true;
    notifyListeners();

    final result = await driverRepository.getDrivers();
    result.fold(
      onSuccess: (data) {
        _drivers = List<DriverEntity>.from(data);
        _errorMessage = null;
      },
      onError: (failure) {
        _errorMessage = failure.message;
      },
    );

    _isLoading = false;
    notifyListeners();
  }

  DriverEntity? getDriverById(String id) {
    try {
      return drivers.firstWhere((d) => d.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<bool> createDriver(DriverModel driver) async {
    _isLoading = true;
    notifyListeners();

    final result = await driverRepository.createDriver(driver);
    bool success = false;
    result.fold(
      onSuccess: (created) {
        _drivers.removeWhere((d) => d.id == created.id);
        _drivers.add(created);
        _errorMessage = null;
        success = true;
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
      },
    );

    _isLoading = false;
    notifyListeners();
    return success;
  }

  Future<bool> updateDriver(DriverModel driver) async {
    _isLoading = true;
    notifyListeners();

    final result = await driverRepository.updateDriver(driver);
    bool success = false;
    result.fold(
      onSuccess: (updated) {
        final index = _drivers.indexWhere((d) => d.id == updated.id);
        if (index != -1) {
          _drivers[index] = updated;
        }
        _errorMessage = null;
        success = true;
      },
      onError: (failure) {
        _errorMessage = failure.message;
        success = false;
      },
    );

    _isLoading = false;
    notifyListeners();
    return success;
  }

  Future<bool> setDriverStatus(String id, DriverStatus status) async {
    final result = await driverRepository.setDriverStatus(id, status);
    bool success = false;
    result.fold(
      onSuccess: (_) {
        final index = _drivers.indexWhere((d) => d.id == id);
        if (index != -1) {
          final existing = _drivers[index];
          final updated = DriverModel(
            id: existing.id,
            name: existing.name,
            phone: existing.phone,
            email: existing.email,
            vehicleType: existing.vehicleType,
            licensePlate: existing.licensePlate,
            status: status,
            currentLatitude: existing.currentLatitude,
            currentLongitude: existing.currentLongitude,
            maxConcurrentOrders: existing.maxConcurrentOrders,
            rating: existing.rating,
            totalDeliveriesCompleted: existing.totalDeliveriesCompleted,
            shiftStartedAt: status == DriverStatus.onShift
                ? DateTime.now()
                : null,
            assignedZone: existing.assignedZone,
            lastLocationUpdate: existing.lastLocationUpdate,
          );
          _drivers[index] = updated;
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

  Future<bool> deleteDriver(String id) async {
    final result = await driverRepository.deleteDriver(id);
    bool success = false;
    result.fold(
      onSuccess: (_) {
        _drivers.removeWhere((d) => d.id == id);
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

  // ---------------------------------------------------------------------------
  // CLOUD DATA SYNC RECEIVER METHODS
  // ---------------------------------------------------------------------------

  void applyCloudDriverCreated(DriverModel created) {
    try {
      final index = _drivers.indexWhere((d) => d.id == created.id);
      if (index == -1) {
        final updatedList = List<DriverEntity>.from(_drivers)..add(created);
        _drivers = updatedList;
        driverRepository.createDriver(created);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('⚠️ Error applying cloud driver created: $e');
    }
  }

  void applyCloudDriverUpdated(DriverModel updated) {
    try {
      final index = _drivers.indexWhere((d) => d.id == updated.id);
      if (index != -1) {
        final updatedList = List<DriverEntity>.from(_drivers);
        updatedList[index] = updated;
        _drivers = updatedList;
        driverRepository.updateDriver(updated);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('⚠️ Error applying cloud driver updated: $e');
    }
  }

  void applyCloudDriverDeleted(String driverId) {
    try {
      final updatedList = List<DriverEntity>.from(_drivers)
        ..removeWhere((d) => d.id == driverId);
      _drivers = updatedList;
      driverRepository.deleteDriver(driverId);
      notifyListeners();
    } catch (e) {
      debugPrint('⚠️ Error applying cloud driver deleted: $e');
    }
  }
}
