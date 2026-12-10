import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../features/driver/domain/entities/shift_record_entity.dart';
import '../utils/geo_calculator.dart';

class ShiftHistoryService extends ChangeNotifier {
  final List<ShiftRecordEntity> _records = [];

  ShiftHistoryService({bool includeDemoHistory = true}) {
    if (includeDemoHistory) _initMockShiftHistory();
  }

  List<ShiftRecordEntity> get records => List.unmodifiable(_records);

  void _initMockShiftHistory() {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));

    _records.addAll([
      // 1. Ahmed Al-Masri (DRV-101) - Shift Yesterday
      ShiftRecordEntity(
        id: 'SHIFT-101-YEST',
        driverId: 'DRV-101',
        driverName: 'Ahmed Al-Masri',
        shiftDate: yesterday,
        startTime: DateTime(
          yesterday.year,
          yesterday.month,
          yesterday.day,
          9,
          0,
        ),
        endTime: DateTime(
          yesterday.year,
          yesterday.month,
          yesterday.day,
          17,
          30,
        ),
        routePoints: const [
          LatLng(30.0382, 31.2114), // Dokki Hub
          LatLng(30.0395, 31.2130), // Tahrir bridge link
          LatLng(30.0450, 31.2100), // Mossaddak
          LatLng(30.0480, 31.2050), // Mohandessin
          LatLng(30.0550, 31.2100), // Agouza
          LatLng(30.0620, 31.1980), // Lebanon Sq
          LatLng(30.0500, 31.2180), // Nile St
          LatLng(30.0382, 31.2114), // Return to Hub
        ],
        distanceKm: 28.5,
        completedOrdersCount: 4,
        totalCashCollected: 550.0,
        totalDigitalCollected: 350.0,
      ),

      // 2. Youssef Taha (DRV-102) - Shift Yesterday
      ShiftRecordEntity(
        id: 'SHIFT-102-YEST',
        driverId: 'DRV-102',
        driverName: 'Youssef Taha',
        shiftDate: yesterday,
        startTime: DateTime(
          yesterday.year,
          yesterday.month,
          yesterday.day,
          8,
          30,
        ),
        endTime: DateTime(
          yesterday.year,
          yesterday.month,
          yesterday.day,
          16,
          45,
        ),
        routePoints: const [
          LatLng(29.9800, 31.1350), // Pyramids Hub
          LatLng(29.9792, 31.1342), // Plateau Gate 2
          LatLng(29.9850, 31.1450), // Remaya
          LatLng(29.9980, 31.1680), // Faisal
          LatLng(29.9910, 31.1550), // Haram St
          LatLng(29.9800, 31.1350), // Return to Hub
        ],
        distanceKm: 34.2,
        completedOrdersCount: 5,
        totalCashCollected: 400.0,
        totalDigitalCollected: 890.0,
      ),

      // 3. Ahmed Al-Masri (DRV-101) - Active Shift Today
      ShiftRecordEntity(
        id: 'SHIFT-101-TODAY',
        driverId: 'DRV-101',
        driverName: 'Ahmed Al-Masri',
        shiftDate: now,
        startTime: DateTime(now.year, now.month, now.day, 9, 30),
        endTime: null, // Active
        routePoints: [
          const LatLng(30.0382, 31.2114), // Dokki Hub
          const LatLng(30.0400, 31.2120),
          const LatLng(30.0410, 31.2105), // Customer Mona
          const LatLng(30.0450, 31.2100), // Mossaddak
          const LatLng(30.0500, 31.2180), // Agouza
        ],
        distanceKm: 14.8,
        completedOrdersCount: 2,
        totalCashCollected: 480.0,
        totalDigitalCollected: 350.0,
      ),

      // 4. Youssef Taha (DRV-102) - Active Shift Today
      ShiftRecordEntity(
        id: 'SHIFT-102-TODAY',
        driverId: 'DRV-102',
        driverName: 'Youssef Taha',
        shiftDate: now,
        startTime: DateTime(now.year, now.month, now.day, 10, 0),
        endTime: null, // Active
        routePoints: [
          const LatLng(29.9800, 31.1350), // West Hub
          const LatLng(29.9850, 31.1400),
          const LatLng(29.9910, 31.1550), // Customer Khaled
        ],
        distanceKm: 11.2,
        completedOrdersCount: 1,
        totalCashCollected: 0.0,
        totalDigitalCollected: 620.0,
      ),
    ]);
  }

  /// Appends a live breadcrumb coordinate to the driver's active shift
  void recordBreadcrumb({
    required String driverId,
    required String driverName,
    required LatLng coordinate,
  }) {
    final index = _records.indexWhere(
      (r) => r.driverId == driverId && r.isActive,
    );
    if (index != -1) {
      final existing = _records[index];
      final updatedPoints = List<LatLng>.from(existing.routePoints)
        ..add(coordinate);
      double extraDist = 0.0;
      if (existing.routePoints.isNotEmpty) {
        final last = existing.routePoints.last;
        extraDist = GeoCalculator.distanceBetweenKm(
          last.latitude,
          last.longitude,
          coordinate.latitude,
          coordinate.longitude,
        );
      }
      _records[index] = ShiftRecordEntity(
        id: existing.id,
        driverId: existing.driverId,
        driverName: existing.driverName,
        shiftDate: existing.shiftDate,
        startTime: existing.startTime,
        endTime: null,
        routePoints: updatedPoints,
        distanceKm: existing.distanceKm + extraDist,
        completedOrdersCount: existing.completedOrdersCount,
        totalCashCollected: existing.totalCashCollected,
        totalDigitalCollected: existing.totalDigitalCollected,
      );
      notifyListeners();
    }
  }

  /// Starts a new shift record for a driver
  void startShift({
    required String driverId,
    required String driverName,
    required LatLng startLocation,
  }) {
    final now = DateTime.now();
    final newShift = ShiftRecordEntity(
      id: 'SHIFT-$driverId-${now.millisecondsSinceEpoch}',
      driverId: driverId,
      driverName: driverName,
      shiftDate: now,
      startTime: now,
      endTime: null,
      routePoints: [startLocation],
      distanceKm: 0.0,
      completedOrdersCount: 0,
      totalCashCollected: 0.0,
      totalDigitalCollected: 0.0,
    );
    _records.insert(0, newShift);
    notifyListeners();
  }

  /// Ends an active shift record
  void endShift(String driverId) {
    final index = _records.indexWhere(
      (r) => r.driverId == driverId && r.isActive,
    );
    if (index != -1) {
      final existing = _records[index];
      _records[index] = ShiftRecordEntity(
        id: existing.id,
        driverId: existing.driverId,
        driverName: existing.driverName,
        shiftDate: existing.shiftDate,
        startTime: existing.startTime,
        endTime: DateTime.now(),
        routePoints: existing.routePoints,
        distanceKm: existing.distanceKm,
        completedOrdersCount: existing.completedOrdersCount,
        totalCashCollected: existing.totalCashCollected,
        totalDigitalCollected: existing.totalDigitalCollected,
      );
      notifyListeners();
    }
  }

  /// Returns shifts on a specific calendar date
  List<ShiftRecordEntity> getShiftsForDate(DateTime date) {
    return _records.where((r) {
      return r.shiftDate.year == date.year &&
          r.shiftDate.month == date.month &&
          r.shiftDate.day == date.day;
    }).toList();
  }

  /// Finds shift for driver on a specific date
  ShiftRecordEntity? getShiftForDriverAndDate(String driverId, DateTime date) {
    final dayShifts = getShiftsForDate(date);
    final match = dayShifts.where((r) => r.driverId == driverId).toList();
    return match.isNotEmpty ? match.first : null;
  }
}
