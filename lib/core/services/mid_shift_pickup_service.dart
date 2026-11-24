import 'package:latlong2/latlong.dart';
import '../../features/admin/domain/entities/distribution_hub.dart';
import '../../features/drivers/domain/entities/driver_entity.dart';
import '../../features/orders/domain/entities/order_entity.dart';
import 'routing_service.dart';

class DriverPickupComparison {
  final DriverEntity driver;
  final double distanceDriverToHubKm;
  final int durationDriverToHubSeconds;
  final double distanceHubToCustomerKm;
  final int durationHubToCustomerSeconds;
  final int handlingDurationSeconds;
  final double totalTripDistanceKm;
  final int totalTripDurationSeconds;
  final int activeOrdersCount;
  final int projectedSequencePosition;
  final int precedingOrdersCount;
  final int estimatedWaitTimeMinutes;
  final List<OrderEntity> driverActiveOrders;
  final int remainingCapacity;
  final bool isEligible;
  final double rankScore;
  final String recommendationReason;
  final List<LatLng> routeWaypoints;

  const DriverPickupComparison({
    required this.driver,
    required this.distanceDriverToHubKm,
    required this.durationDriverToHubSeconds,
    required this.distanceHubToCustomerKm,
    required this.durationHubToCustomerSeconds,
    required this.handlingDurationSeconds,
    required this.totalTripDistanceKm,
    required this.totalTripDurationSeconds,
    required this.activeOrdersCount,
    required this.projectedSequencePosition,
    required this.precedingOrdersCount,
    required this.estimatedWaitTimeMinutes,
    required this.driverActiveOrders,
    required this.remainingCapacity,
    required this.isEligible,
    required this.rankScore,
    required this.recommendationReason,
    required this.routeWaypoints,
  });

  String get formattedDriverToHubTime {
    final mins = (durationDriverToHubSeconds / 60).round();
    return '$mins min${mins == 1 ? '' : 's'}';
  }

  String get formattedHubToCustomerTime {
    final mins = (durationHubToCustomerSeconds / 60).round();
    return '$mins min${mins == 1 ? '' : 's'}';
  }

  String get formattedTotalTime {
    final mins = (totalTripDurationSeconds / 60).round();
    if (mins < 60) return '$mins mins';
    final hours = mins ~/ 60;
    final rem = mins % 60;
    return '${hours}h ${rem}m';
  }

  String get queuePositionArabicLabel {
    if (precedingOrdersCount == 0) {
      return 'المحطة التالية مباشرة (رقم 1)';
    }
    return 'المحطة رقم $projectedSequencePosition (يسبقه $precedingOrdersCount طلبات جارية)';
  }

  int get currentActiveOrders => activeOrdersCount;
  String get formattedTotalDuration => formattedTotalTime;
  double get totalDistanceKm => totalTripDistanceKm;
  String get formattedDriverToHubDuration => formattedDriverToHubTime;
  double get driverToHubDistanceKm => distanceDriverToHubKm;
  int get handlingMinutes => (handlingDurationSeconds / 60).round();
}

class MidShiftPickupService {
  final RoutingService routingService;

  MidShiftPickupService({required this.routingService});

  Future<List<DriverPickupComparison>> compareDriversForHubPickup({
    required DistributionHub hub,
    required OrderEntity order,
    required List<DriverEntity> allDrivers,
    required List<OrderEntity> allOrders,
    int? customPickupHandlingMinutes,
  }) async {
    final hubPos = LatLng(hub.latitude, hub.longitude);
    final customerPos = LatLng(order.destinationLat, order.destinationLng);

    final handlingMinutes = customPickupHandlingMinutes ?? hub.defaultPickupHandlingMinutes;
    final handlingSeconds = handlingMinutes * 60;

    // Hub to Customer leg is common for all drivers
    final hubToCustomerRoute = await routingService.getRoute(
      origin: hubPos,
      destination: customerPos,
    );

    final List<DriverPickupComparison> results = [];

    for (final driver in allDrivers) {
      if (driver.isInactive) continue;

      final driverPos = LatLng(driver.currentLatitude, driver.currentLongitude);

      // Only count active deliveries (delivered / failed are strictly excluded)
      final activeOrdersList = allOrders
          .where((o) => o.assignedDriverId == driver.id && o.isActive)
          .toList();
      final activeOrders = activeOrdersList.length;
      final remainingCapacity = driver.maxConcurrentOrders - activeOrders;
      final isOnShift = driver.status == DriverStatus.onShift;
      final hasCapacity = remainingCapacity > 0;
      final isEligible = isOnShift && hasCapacity;

      final projectedSequence = activeOrders + 1;
      final precedingOrders = activeOrders;
      final estimatedWaitMins = precedingOrders * 15; // ~15 mins average per active delivery

      // Leg 1: Driver to Hub
      final driverToHubRoute = await routingService.getRoute(
        origin: driverPos,
        destination: hubPos,
      );

      final totalDistanceKm = driverToHubRoute.distanceKm + hubToCustomerRoute.distanceKm;
      final totalSeconds = driverToHubRoute.durationSeconds +
          hubToCustomerRoute.durationSeconds +
          handlingSeconds;

      // Composite Scoring algorithm:
      // Lower score = better recommendation.
      double score = 0.0;
      if (!isOnShift) score += 10000;
      if (!hasCapacity) score += 20000;

      // Seconds to hub
      score += driverToHubRoute.durationSeconds * 1.5;
      // Workload penalty (each active order adds equivalent of 5 minutes virtual penalty)
      score += activeOrders * 300;
      // Total trip time
      score += totalSeconds * 0.5;

      String reason;
      if (!isOnShift) {
        reason = 'Currently Off Duty';
      } else if (!hasCapacity) {
        reason = 'At maximum capacity ($activeOrders/${driver.maxConcurrentOrders} active orders)';
      } else if (driverToHubRoute.durationSeconds < 600 && activeOrders <= 2) {
        reason = 'Closest to Hub (${driverToHubRoute.formattedDuration}) with light workload ($activeOrders orders)';
      } else {
        reason = 'Eligible • ETA to Hub: ${driverToHubRoute.formattedDuration} • Load: $activeOrders/${driver.maxConcurrentOrders}';
      }

      final combinedRouteGeometry = [
        ...driverToHubRoute.routeGeometry,
        ...hubToCustomerRoute.routeGeometry.skip(1),
      ];

      results.add(
        DriverPickupComparison(
          driver: driver,
          distanceDriverToHubKm: driverToHubRoute.distanceKm,
          durationDriverToHubSeconds: driverToHubRoute.durationSeconds,
          distanceHubToCustomerKm: hubToCustomerRoute.distanceKm,
          durationHubToCustomerSeconds: hubToCustomerRoute.durationSeconds,
          handlingDurationSeconds: handlingSeconds,
          totalTripDistanceKm: totalDistanceKm,
          totalTripDurationSeconds: totalSeconds,
          activeOrdersCount: activeOrders,
          projectedSequencePosition: projectedSequence,
          precedingOrdersCount: precedingOrders,
          estimatedWaitTimeMinutes: estimatedWaitMins,
          driverActiveOrders: activeOrdersList,
          remainingCapacity: remainingCapacity,
          isEligible: isEligible,
          rankScore: score,
          recommendationReason: reason,
          routeWaypoints: combinedRouteGeometry,
        ),
      );
    }

    // Sort by rank score (lowest score first)
    results.sort((a, b) => a.rankScore.compareTo(b.rankScore));
    return results;
  }
}
