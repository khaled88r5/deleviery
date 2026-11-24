import '../../features/drivers/domain/entities/driver_entity.dart';
import '../../features/drivers/domain/entities/driver_service_area.dart';
import '../../features/orders/domain/entities/order_entity.dart';
import '../utils/geo_calculator.dart';

enum SmartDistributionStrategy {
  proximityOnly,     // Pure geographical proximity to current driver location
  serviceAreaOnly,   // Strictly assign by defined driver service zones
  combined,          // Preferred hybrid: prioritzes service area + proximity + workload
}

class ProposedAssignment {
  final OrderEntity order;
  DriverEntity driver;
  final double distanceKm;
  final int estimatedDurationMinutes;
  final DriverServiceArea? matchingServiceArea;
  final String assignmentReason;
  final String? warningMessage;

  ProposedAssignment({
    required this.order,
    required this.driver,
    required this.distanceKm,
    required this.estimatedDurationMinutes,
    this.matchingServiceArea,
    required this.assignmentReason,
    this.warningMessage,
  });

  bool get hasWarning => warningMessage != null && warningMessage!.isNotEmpty;
}

class DriverWorkloadSummary {
  final DriverEntity driver;
  final int currentActiveCount;
  final int proposedNewCount;
  final double estimatedDistanceKm;

  int get totalAfterAssignment => currentActiveCount + proposedNewCount;
  int get remainingCapacity => driver.maxConcurrentOrders - totalAfterAssignment;

  DriverWorkloadSummary({
    required this.driver,
    required this.currentActiveCount,
    required this.proposedNewCount,
    required this.estimatedDistanceKm,
  });
}

class DistributionPlan {
  final List<ProposedAssignment> assignments;
  final List<DriverWorkloadSummary> summaries;
  final List<OrderEntity> unassignableOrders;
  final double totalEstimatedDistanceKm;
  final SmartDistributionStrategy strategy;

  DistributionPlan({
    required this.assignments,
    required this.summaries,
    required this.unassignableOrders,
    required this.totalEstimatedDistanceKm,
    required this.strategy,
  });

  bool get hasAssignments => assignments.isNotEmpty;
}

class SmartDistributionService {
  /// Calculates optimal geographical assignments based on strategy, areas, driver locations, and capacity
  DistributionPlan calculateDistribution({
    required List<OrderEntity> pendingOrders,
    required List<DriverEntity> availableDrivers,
    required List<OrderEntity> allOrders,
    List<DriverServiceArea> serviceAreas = const [],
    SmartDistributionStrategy strategy = SmartDistributionStrategy.combined,
  }) {
    if (pendingOrders.isEmpty || availableDrivers.isEmpty) {
      return DistributionPlan(
        assignments: [],
        summaries: [],
        unassignableOrders: pendingOrders,
        totalEstimatedDistanceKm: 0.0,
        strategy: strategy,
      );
    }

    // Only consider active, non-deactivated drivers
    final eligibleDrivers = availableDrivers
        .where((d) => d.status == DriverStatus.onShift && !d.isInactive)
        .toList();

    // If no drivers are on shift, fallback to available off-duty drivers with a warning
    final driversToUse = eligibleDrivers.isNotEmpty
        ? eligibleDrivers
        : availableDrivers.where((d) => !d.isInactive).toList();

    // Map active order counts
    final Map<String, int> activeCountMap = {};
    for (final driver in driversToUse) {
      final currentActive = allOrders
          .where((o) => o.assignedDriverId == driver.id && o.isActive)
          .length;
      activeCountMap[driver.id] = currentActive;
    }

    final List<ProposedAssignment> proposed = [];
    final List<OrderEntity> unassigned = [];
    final Map<String, double> driverDistanceSum = {for (final d in driversToUse) d.id: 0.0};
    final Map<String, int> driverNewAssignmentsCount = {for (final d in driversToUse) d.id: 0};

    // Sort orders FIFO
    final sortedOrders = List<OrderEntity>.from(pendingOrders)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    for (final order in sortedOrders) {
      DriverEntity? selectedDriver;
      DriverServiceArea? matchedArea;
      double chosenDistance = 0.0;
      String reason = '';
      String? warning;

      // Find any active service areas containing the order's destination
      final containingAreas = serviceAreas.where(
        (a) => a.isActive && a.containsCoordinate(order.destinationLat, order.destinationLng),
      ).toList();

      if (strategy == SmartDistributionStrategy.serviceAreaOnly) {
        // STRATEGY 1: Strictly by Service Area
        for (final area in containingAreas) {
          final candidate = driversToUse.where((d) => d.id == area.driverId).firstOrNull;
          if (candidate != null) {
            final currentLoad = (activeCountMap[candidate.id] ?? 0) + (driverNewAssignmentsCount[candidate.id] ?? 0);
            if (currentLoad < candidate.maxConcurrentOrders) {
              selectedDriver = candidate;
              matchedArea = area;
              chosenDistance = GeoCalculator.distanceBetweenKm(
                candidate.currentLatitude,
                candidate.currentLongitude,
                order.destinationLat,
                order.destinationLng,
              );
              reason = 'Destination inside assigned zone: ${area.name}';
              break;
            }
          }
        }

        if (selectedDriver == null) {
          unassigned.add(order);
          continue;
        }
      } else if (strategy == SmartDistributionStrategy.proximityOnly) {
        // STRATEGY 2: Pure Proximity
        double minDistance = double.infinity;
        for (final driver in driversToUse) {
          final currentLoad = (activeCountMap[driver.id] ?? 0) + (driverNewAssignmentsCount[driver.id] ?? 0);
          if (currentLoad >= driver.maxConcurrentOrders) continue;

          final distance = GeoCalculator.distanceBetweenKm(
            driver.currentLatitude,
            driver.currentLongitude,
            order.destinationLat,
            order.destinationLng,
          );

          if (distance < minDistance) {
            minDistance = distance;
            selectedDriver = driver;
            chosenDistance = distance;
          }
        }

        if (selectedDriver != null) {
          reason = 'Closest available courier (${GeoCalculator.formatDistance(chosenDistance)})';
          // Check if it happens to be outside their area
          final driverAreas = serviceAreas.where((a) => a.driverId == selectedDriver!.id).toList();
          if (driverAreas.isNotEmpty) {
            final isInsideAny = driverAreas.any((a) => a.containsCoordinate(order.destinationLat, order.destinationLng));
            if (!isInsideAny) {
              warning = 'Delivery location is outside ${selectedDriver.name}\'s service area';
            }
          }
        } else {
          unassigned.add(order);
          continue;
        }
      } else {
        // STRATEGY 3: Combined Smart Hybrid (Prioritizes Area + Proximity + Workload balance)
        // First check if a driver whose area covers this destination is available and not overloaded
        DriverEntity? bestAreaDriver;
        double minAreaDistance = double.infinity;

        for (final area in containingAreas) {
          final candidate = driversToUse.where((d) => d.id == area.driverId).firstOrNull;
          if (candidate != null) {
            final currentLoad = (activeCountMap[candidate.id] ?? 0) + (driverNewAssignmentsCount[candidate.id] ?? 0);
            if (currentLoad < candidate.maxConcurrentOrders) {
              final dist = GeoCalculator.distanceBetweenKm(
                candidate.currentLatitude,
                candidate.currentLongitude,
                order.destinationLat,
                order.destinationLng,
              );
              if (dist < minAreaDistance) {
                minAreaDistance = dist;
                bestAreaDriver = candidate;
                matchedArea = area;
              }
            }
          }
        }

        if (bestAreaDriver != null) {
          selectedDriver = bestAreaDriver;
          chosenDistance = minAreaDistance;
          reason = 'Matches assigned area: ${matchedArea?.name} (${GeoCalculator.formatDistance(chosenDistance)})';
        } else {
          // Fallback to closest available driver with load capacity
          double minDistance = double.infinity;
          for (final driver in driversToUse) {
            final currentLoad = (activeCountMap[driver.id] ?? 0) + (driverNewAssignmentsCount[driver.id] ?? 0);
            if (currentLoad >= driver.maxConcurrentOrders) continue;

            final distance = GeoCalculator.distanceBetweenKm(
              driver.currentLatitude,
              driver.currentLongitude,
              order.destinationLat,
              order.destinationLng,
            );

            if (distance < minDistance) {
              minDistance = distance;
              selectedDriver = driver;
              chosenDistance = distance;
            }
          }

          if (selectedDriver != null) {
            reason = 'Nearest courier (${GeoCalculator.formatDistance(chosenDistance)}) • Service area fallback';
            warning = 'Destination is outside designated service areas';
          } else {
            unassigned.add(order);
            continue;
          }
        }
      }

      // Estimate driving duration at 32 km/h
      final durationMinutes = (chosenDistance * 1.28 / 32.0 * 60).round();

      proposed.add(
        ProposedAssignment(
          order: order,
          driver: selectedDriver,
          distanceKm: chosenDistance,
          estimatedDurationMinutes: durationMinutes < 5 ? 5 : durationMinutes,
          matchingServiceArea: matchedArea,
          assignmentReason: reason,
          warningMessage: warning,
        ),
      );
      driverNewAssignmentsCount[selectedDriver.id] = (driverNewAssignmentsCount[selectedDriver.id] ?? 0) + 1;
      driverDistanceSum[selectedDriver.id] = (driverDistanceSum[selectedDriver.id] ?? 0) + chosenDistance;
    }

    final List<DriverWorkloadSummary> summaries = [];
    double grandTotalDistance = 0.0;

    for (final driver in driversToUse) {
      final newCount = driverNewAssignmentsCount[driver.id] ?? 0;
      final dist = driverDistanceSum[driver.id] ?? 0.0;
      grandTotalDistance += dist;

      summaries.add(
        DriverWorkloadSummary(
          driver: driver,
          currentActiveCount: activeCountMap[driver.id] ?? 0,
          proposedNewCount: newCount,
          estimatedDistanceKm: dist,
        ),
      );
    }

    return DistributionPlan(
      assignments: proposed,
      summaries: summaries,
      unassignableOrders: unassigned,
      totalEstimatedDistanceKm: grandTotalDistance,
      strategy: strategy,
    );
  }
}
