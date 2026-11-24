import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/live_location_sync_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/shift_history_service.dart';
import '../../../../core/services/stationary_detection_service.dart';
import '../../../drivers/data/models/driver_model.dart';
import '../../../drivers/domain/entities/driver_entity.dart';
import '../../../drivers/domain/repositories/driver_repository.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/providers/order_provider.dart';

class DriverShiftProvider extends ChangeNotifier {
  final LocationService locationService;
  final DriverRepository driverRepository;
  OrderProvider orderProvider;

  DriverEntity? _driver;
  bool _isOnShift = false;
  DateTime? _shiftStartTime;
  Timer? _shiftTimer;
  Duration _shiftDuration = Duration.zero;

  double? _currentLat;
  double? _currentLng;
  StreamSubscription<LocationCoordinate>? _locationSub;

  bool _isUpdatingStatus = false;
  String? _statusError;

  bool _hasLocationPermission = false;
  bool _isLocationServiceEnabled = true;
  bool _isLocating = false;

  DriverShiftProvider({
    required this.locationService,
    required this.driverRepository,
    required this.orderProvider,
  });

  bool get isUpdatingStatus => _isUpdatingStatus;
  String? get statusError => _statusError;
  DriverEntity? get driver => _driver;
  bool get isOnShift => _isOnShift;
  DateTime? get shiftStartTime => _shiftStartTime;
  Duration get shiftDuration => _shiftDuration;
  double get currentLat => _currentLat ?? _driver?.currentLatitude ?? 30.0385;
  double get currentLng => _currentLng ?? _driver?.currentLongitude ?? 31.2115;
  bool get isTracking => locationService.isTracking;

  bool get hasLocationPermission => _hasLocationPermission;
  bool get isLocationServiceEnabled => _isLocationServiceEnabled;
  bool get isLocating => _isLocating;

  void syncWithOrderProvider(OrderProvider newOrderProvider) {
    orderProvider = newOrderProvider;
    notifyListeners();
  }

  List<OrderEntity> get myOrders {
    if (_driver == null) return [];
    return orderProvider.orders.where((o) => o.assignedDriverId == _driver!.id).toList();
  }

  List<OrderEntity> get myActiveOrders {
    return myOrders.where((o) => o.isActive).toList();
  }

  List<OrderEntity> get myCompletedOrders {
    return myOrders.where((o) => o.isDelivered).toList();
  }

  void initializeForDriver(DriverEntity driver) {
    _driver = driver;
    _isOnShift = driver.status == DriverStatus.onShift;
    _currentLat = driver.currentLatitude;
    _currentLng = driver.currentLongitude;

    // Proactively fetch device location & check permissions
    _fetchInitialDeviceLocation();

    if (_isOnShift) {
      _shiftStartTime = driver.shiftStartedAt ?? DateTime.now();
      _startDurationTimer();
      _startLiveTracking();
    } else {
      _shiftTimer?.cancel();
      _shiftDuration = Duration.zero;
      _stopLiveTracking();
    }
    notifyListeners();
  }

  Future<void> _fetchInitialDeviceLocation() async {
    try {
      final serviceEnabled = await locationService.isLocationServiceEnabled();
      _isLocationServiceEnabled = serviceEnabled;
      final hasPerm = await locationService.checkPermission();
      _hasLocationPermission = hasPerm;

      if (!hasPerm) {
        // Automatically request permission so the Android system dialog is prompted
        final granted = await locationService.requestPermission();
        _hasLocationPermission = granted;
      }

      if (_hasLocationPermission && _isLocationServiceEnabled) {
        _isLocating = true;
        notifyListeners();
        final coord = await locationService.getCurrentLocation(forceRefresh: true);
        if (coord != null) {
          _currentLat = coord.latitude;
          _currentLng = coord.longitude;
          if (_driver != null) {
            await driverRepository.updateDriverLocation(_driver!.id, coord.latitude, coord.longitude);
            if (sl.isRegistered<LiveLocationSyncService>()) {
              sl<LiveLocationSyncService>().broadcastLocation(
                driverId: _driver!.id,
                driverName: _driver!.name,
                lat: coord.latitude,
                lng: coord.longitude,
                status: _driver!.status.name,
              );
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching initial driver location: $e');
    } finally {
      _isLocating = false;
      notifyListeners();
    }
  }

  Future<LatLng> getFreshestLocation() async {
    try {
      final coord = await locationService.getCurrentLocation(forceRefresh: true);
      if (coord != null) {
        _currentLat = coord.latitude;
        _currentLng = coord.longitude;
        if (_driver != null) {
          await driverRepository.updateDriverLocation(_driver!.id, coord.latitude, coord.longitude);
        }
        notifyListeners();
        return LatLng(coord.latitude, coord.longitude);
      }
    } catch (e) {
      debugPrint('Error getting freshest location: $e');
    }
    return LatLng(currentLat, currentLng);
  }

  Future<bool> requestLocationPermission() async {
    final granted = await locationService.requestPermission();
    _hasLocationPermission = granted;
    final enabled = await locationService.isLocationServiceEnabled();
    _isLocationServiceEnabled = enabled;
    if (granted && enabled) {
      await getFreshestLocation();
    }
    notifyListeners();
    return granted;
  }

  Future<bool> openLocationSettings() async {
    return await locationService.openLocationSettings();
  }

  Future<bool> openAppSettings() async {
    return await locationService.openAppSettings();
  }

  Future<bool> startShift() async {
    if (_driver == null) return false;

    // 1. Proactively request location permissions & get fresh GPS
    final granted = await locationService.requestPermission();
    _hasLocationPermission = granted;
    final enabled = await locationService.isLocationServiceEnabled();
    _isLocationServiceEnabled = enabled;

    if (granted && enabled) {
      final coord = await locationService.getCurrentLocation(forceRefresh: true);
      if (coord != null) {
        _currentLat = coord.latitude;
        _currentLng = coord.longitude;
      }
    }

    // 2. Update status in repository
    final result = await driverRepository.setDriverStatus(_driver!.id, DriverStatus.onShift);
    return result.fold(
      onSuccess: (_) {
        _isOnShift = true;
        _shiftStartTime = DateTime.now();
        _driver = DriverEntity(
          id: _driver!.id,
          name: _driver!.name,
          phone: _driver!.phone,
          email: _driver!.email,
          vehicleType: _driver!.vehicleType,
          licensePlate: _driver!.licensePlate,
          status: DriverStatus.onShift,
          currentLatitude: _currentLat ?? _driver!.currentLatitude,
          currentLongitude: _currentLng ?? _driver!.currentLongitude,
          maxConcurrentOrders: _driver!.maxConcurrentOrders,
          rating: _driver!.rating,
          totalDeliveriesCompleted: _driver!.totalDeliveriesCompleted,
          shiftStartedAt: _shiftStartTime,
          assignedZone: _driver!.assignedZone,
          lastLocationUpdate: DateTime.now(),
        );

        _startDurationTimer();
        _startLiveTracking();

        // Record shift start in history service
        if (sl.isRegistered<ShiftHistoryService>() && _driver != null) {
          sl<ShiftHistoryService>().startShift(
            driverId: _driver!.id,
            driverName: _driver!.name,
            startLocation: LatLng(
              _currentLat ?? _driver!.currentLatitude,
              _currentLng ?? _driver!.currentLongitude,
            ),
          );
        }

        notifyListeners();
        return true;
      },
      onError: (_) => false,
    );
  }

  Future<bool> endShift() async {
    if (_driver == null) return false;

    final result = await driverRepository.setDriverStatus(_driver!.id, DriverStatus.offDuty);
    return result.fold(
      onSuccess: (_) {
        _isOnShift = false;
        _shiftStartTime = null;
        _shiftTimer?.cancel();
        _shiftTimer = null;
        _shiftDuration = Duration.zero;

        _stopLiveTracking();

        // Record shift end in history service
        if (sl.isRegistered<ShiftHistoryService>() && _driver != null) {
          sl<ShiftHistoryService>().endShift(_driver!.id);
        }

        _driver = DriverEntity(
          id: _driver!.id,
          name: _driver!.name,
          phone: _driver!.phone,
          email: _driver!.email,
          vehicleType: _driver!.vehicleType,
          licensePlate: _driver!.licensePlate,
          status: DriverStatus.offDuty,
          currentLatitude: _currentLat ?? _driver!.currentLatitude,
          currentLongitude: _currentLng ?? _driver!.currentLongitude,
          maxConcurrentOrders: _driver!.maxConcurrentOrders,
          rating: _driver!.rating,
          totalDeliveriesCompleted: _driver!.totalDeliveriesCompleted,
          shiftStartedAt: null,
          assignedZone: _driver!.assignedZone,
          lastLocationUpdate: DateTime.now(),
        );

        notifyListeners();
        return true;
      },
      onError: (_) => false,
    );
  }

  void _startDurationTimer() {
    _shiftTimer?.cancel();
    _shiftTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_shiftStartTime != null) {
        _shiftDuration = DateTime.now().difference(_shiftStartTime!);
        notifyListeners();
      }
    });
  }

  void _startLiveTracking() {
    _stopLiveTracking();

    final base = (_currentLat != null && _currentLng != null)
        ? LocationCoordinate(
            latitude: _currentLat!,
            longitude: _currentLng!,
            timestamp: DateTime.now(),
            isRealGps: true,
          )
        : null;

    locationService.startTracking(simulatedBase: base);

    _locationSub = locationService.locationStream.listen((coord) {
      _currentLat = coord.latitude;
      _currentLng = coord.longitude;
      if (_driver != null) {
        driverRepository.updateDriverLocation(_driver!.id, coord.latitude, coord.longitude);
        if (sl.isRegistered<LiveLocationSyncService>()) {
          sl<LiveLocationSyncService>().broadcastLocation(
            driverId: _driver!.id,
            driverName: _driver!.name,
            lat: coord.latitude,
            lng: coord.longitude,
            status: _driver!.status.name,
          );
        }
        if (sl.isRegistered<StationaryDetectionService>()) {
          sl<StationaryDetectionService>().processDriverUpdate(
            driver: _driver!,
            activeOrdersCount: myActiveOrders.length,
            newPosition: LatLng(coord.latitude, coord.longitude),
          );
        }
        if (sl.isRegistered<ShiftHistoryService>()) {
          sl<ShiftHistoryService>().recordBreadcrumb(
            driverId: _driver!.id,
            driverName: _driver!.name,
            coordinate: LatLng(coord.latitude, coord.longitude),
          );
        }
      }
      notifyListeners();
    });
  }

  void _stopLiveTracking() {
    _locationSub?.cancel();
    _locationSub = null;
    locationService.stopTracking();
    if (_driver != null && sl.isRegistered<StationaryDetectionService>()) {
      sl<StationaryDetectionService>().clearDriver(_driver!.id);
    }
  }

  /// Completely resets the shift provider state upon driver logout
  void reset() {
    _stopLiveTracking();
    _shiftTimer?.cancel();
    _shiftTimer = null;
    _shiftDuration = Duration.zero;
    _isOnShift = false;
    _driver = null;
    _currentLat = null;
    _currentLng = null;
    notifyListeners();
  }

  Future<bool> markOrderPickedUp(String orderId) async {
    if (_isUpdatingStatus) return false;
    _isUpdatingStatus = true;
    _statusError = null;
    notifyListeners();

    try {
      final success = await orderProvider.updateOrderStatus(orderId, OrderStatus.pickedUp);
      if (!success) {
        _statusError = orderProvider.errorMessage ?? 'Failed to update order status';
      }
      return success;
    } catch (e) {
      _statusError = e.toString();
      return false;
    } finally {
      _isUpdatingStatus = false;
      notifyListeners();
    }
  }

  Future<bool> markOrderDelivered(
    String orderId, {
    PaymentMethod paymentMethod = PaymentMethod.cash,
    String? podReceiptUrl,
    String? driverNotes,
  }) async {
    if (_isUpdatingStatus) return false;
    _isUpdatingStatus = true;
    _statusError = null;
    notifyListeners();

    try {
      final success = await orderProvider.updateOrderStatus(
        orderId,
        OrderStatus.delivered,
        paymentMethod: paymentMethod,
        podReceiptUrl: podReceiptUrl,
        driverNotes: driverNotes,
      );
      if (success) {
        if (_driver != null) {
          final updatedCompleted = _driver!.totalDeliveriesCompleted + 1;
          final updatedModel = DriverModel(
            id: _driver!.id,
            name: _driver!.name,
            phone: _driver!.phone,
            email: _driver!.email,
            vehicleType: _driver!.vehicleType,
            licensePlate: _driver!.licensePlate,
            status: _driver!.status,
            currentLatitude: _currentLat ?? _driver!.currentLatitude,
            currentLongitude: _currentLng ?? _driver!.currentLongitude,
            maxConcurrentOrders: _driver!.maxConcurrentOrders,
            rating: _driver!.rating,
            totalDeliveriesCompleted: updatedCompleted,
            shiftStartedAt: _driver!.shiftStartedAt,
            assignedZone: _driver!.assignedZone,
            lastLocationUpdate: DateTime.now(),
          );
          _driver = updatedModel;
          await driverRepository.updateDriver(updatedModel);
        }
      } else {
        _statusError = orderProvider.errorMessage ?? 'Failed to mark order as delivered';
      }
      return success;
    } catch (e) {
      _statusError = e.toString();
      return false;
    } finally {
      _isUpdatingStatus = false;
      notifyListeners();
    }
  }

  Future<bool> markOrderFailed(String orderId, String reason) async {
    if (_isUpdatingStatus) return false;
    _isUpdatingStatus = true;
    _statusError = null;
    notifyListeners();

    try {
      final success = await orderProvider.updateOrderStatus(orderId, OrderStatus.failed, failureReason: reason);
      if (!success) {
        _statusError = orderProvider.errorMessage ?? 'Failed to mark order as failed';
      }
      return success;
    } catch (e) {
      _statusError = e.toString();
      return false;
    } finally {
      _isUpdatingStatus = false;
      notifyListeners();
    }
  }

  Future<bool> navigateToOrder(OrderEntity order) async {
    return await NavigationService.openGoogleMapsNavigation(
      destinationLat: order.destinationLat,
      destinationLng: order.destinationLng,
      destinationLabel: order.deliveryAddress,
    );
  }

  Future<bool> callCustomer(String phoneNumber) async {
    return await NavigationService.callPhoneNumber(phoneNumber);
  }

  @override
  void dispose() {
    _shiftTimer?.cancel();
    _stopLiveTracking();
    super.dispose();
  }
}
