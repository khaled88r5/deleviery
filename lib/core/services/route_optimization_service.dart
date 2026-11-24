import 'package:latlong2/latlong.dart';
import '../../features/orders/domain/entities/order_entity.dart';
import '../utils/geo_calculator.dart';
import 'routing_service.dart';

class OptimizedStop {
  final int sequenceNumber;
  final OrderEntity order;
  final double legDistanceKm;
  final int legDurationSeconds;
  final double cumulativeDistanceKm;
  final int cumulativeDurationSeconds;
  final DateTime estimatedArrivalTime;

  const OptimizedStop({
    required this.sequenceNumber,
    required this.order,
    required this.legDistanceKm,
    required this.legDurationSeconds,
    required this.cumulativeDistanceKm,
    required this.cumulativeDurationSeconds,
    required this.estimatedArrivalTime,
  });

  String get formattedLegDuration {
    final mins = (legDurationSeconds / 60).round();
    return '$mins min${mins == 1 ? '' : 's'}';
  }

  String get formattedCumulativeDuration {
    final mins = (cumulativeDurationSeconds / 60).round();
    if (mins < 60) return '$mins mins';
    final hours = mins ~/ 60;
    final rem = mins % 60;
    return '${hours}h ${rem}m';
  }
}

class OptimizedRoutePlan {
  final List<OptimizedStop> stops;
  final double totalDistanceKm;
  final int totalDurationSeconds;
  final double distanceSavedKm;
  final int minutesSaved;

  const OptimizedRoutePlan({
    required this.stops,
    required this.totalDistanceKm,
    required this.totalDurationSeconds,
    required this.distanceSavedKm,
    required this.minutesSaved,
  });

  String get formattedTotalDuration {
    final mins = (totalDurationSeconds / 60).round();
    if (mins < 60) return '$mins mins';
    final hours = mins ~/ 60;
    final rem = mins % 60;
    return '${hours}h ${rem}m';
  }
}

class RouteOptimizationService {
  final RoutingService routingService;

  RouteOptimizationService({required this.routingService});

  /// Computes the optimal sequence of stops for a driver using Nearest-Neighbor + 2-Opt
  Future<OptimizedRoutePlan> optimizeRoute({
    required LatLng driverLocation,
    required List<OrderEntity> orders,
    DateTime? startTime,
  }) async {
    final baseTime = startTime ?? DateTime.now();

    // Only active orders (assigned / picked up)
    final activeOrders = orders.where((o) => o.isActive).toList();

    if (activeOrders.isEmpty) {
      return OptimizedRoutePlan(
        stops: [],
        totalDistanceKm: 0.0,
        totalDurationSeconds: 0,
        distanceSavedKm: 0.0,
        minutesSaved: 0,
      );
    }

    // Baseline distance before optimization (as currently ordered)
    double unoptimizedTotalKm = 0.0;
    LatLng prev = driverLocation;
    for (final o in activeOrders) {
      final dest = LatLng(o.destinationLat, o.destinationLng);
      unoptimizedTotalKm += GeoCalculator.distanceBetweenKm(prev.latitude, prev.longitude, dest.latitude, dest.longitude);
      prev = dest;
    }

    // Nearest Neighbor Heuristic
    final unvisited = List<OrderEntity>.from(activeOrders);
    final sequenced = <OrderEntity>[];
    LatLng currentPos = driverLocation;

    while (unvisited.isNotEmpty) {
      int bestIndex = 0;
      double minDistance = double.infinity;

      for (int i = 0; i < unvisited.length; i++) {
        final dist = GeoCalculator.distanceBetweenKm(
          currentPos.latitude,
          currentPos.longitude,
          unvisited[i].destinationLat,
          unvisited[i].destinationLng,
        );
        if (dist < minDistance) {
          minDistance = dist;
          bestIndex = i;
        }
      }

      final chosen = unvisited.removeAt(bestIndex);
      sequenced.add(chosen);
      currentPos = LatLng(chosen.destinationLat, chosen.destinationLng);
    }

    // 2-Opt Edge Swap Optimization (if >= 4 stops)
    if (sequenced.length >= 4) {
      bool improved = true;
      int iterations = 0;
      while (improved && iterations < 50) {
        iterations++;
        improved = false;
        for (int i = 0; i < sequenced.length - 1; i++) {
          for (int k = i + 1; k < sequenced.length; k++) {
            final currentDist = _calculateRouteDistance(driverLocation, sequenced);
            final swapped = _twoOptSwap(sequenced, i, k);
            final newDist = _calculateRouteDistance(driverLocation, swapped);

            if (newDist < currentDist - 0.05) {
              sequenced.clear();
              sequenced.addAll(swapped);
              improved = true;
              break;
            }
          }
          if (improved) break;
        }
      }
    }

    // Build Detailed Optimized Stops
    final List<OptimizedStop> stops = [];
    double cumulativeKm = 0.0;
    int cumulativeSecs = 0;
    LatLng current = driverLocation;

    for (int idx = 0; idx < sequenced.length; idx++) {
      final order = sequenced[idx];
      final dest = LatLng(order.destinationLat, order.destinationLng);

      final route = await routingService.getRoute(origin: current, destination: dest);

      cumulativeKm += route.distanceKm;
      // Add route duration + 5 minutes average delivery drop-off buffer per stop
      const dropOffBufferSeconds = 300;
      cumulativeSecs += route.durationSeconds + dropOffBufferSeconds;

      stops.add(
        OptimizedStop(
          sequenceNumber: idx + 1,
          order: order,
          legDistanceKm: route.distanceKm,
          legDurationSeconds: route.durationSeconds,
          cumulativeDistanceKm: cumulativeKm,
          cumulativeDurationSeconds: cumulativeSecs,
          estimatedArrivalTime: baseTime.add(Duration(seconds: cumulativeSecs)),
        ),
      );

      current = dest;
    }

    final double savedKm = (unoptimizedTotalKm - cumulativeKm).clamp(0.0, 999.0);
    final int savedMins = (savedKm * 2.5).round(); // ~2.5 mins per km in city driving

    return OptimizedRoutePlan(
      stops: stops,
      totalDistanceKm: cumulativeKm,
      totalDurationSeconds: cumulativeSecs,
      distanceSavedKm: savedKm,
      minutesSaved: savedMins,
    );
  }

  double _calculateRouteDistance(LatLng start, List<OrderEntity> list) {
    double total = 0.0;
    LatLng current = start;
    for (final item in list) {
      final dest = LatLng(item.destinationLat, item.destinationLng);
      total += GeoCalculator.distanceBetweenKm(current.latitude, current.longitude, dest.latitude, dest.longitude);
      current = dest;
    }
    return total;
  }

  List<OrderEntity> _twoOptSwap(List<OrderEntity> route, int i, int k) {
    final newRoute = <OrderEntity>[];
    for (int c = 0; c < i; c++) {
      newRoute.add(route[c]);
    }
    for (int c = k; c >= i; c--) {
      newRoute.add(route[c]);
    }
    for (int c = k + 1; c < route.length; c++) {
      newRoute.add(route[c]);
    }
    return newRoute;
  }
}
