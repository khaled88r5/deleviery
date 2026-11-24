import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/smart_distribution_service.dart';
import '../../../../core/utils/geo_calculator.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../drivers/domain/entities/driver_entity.dart';
import '../../../drivers/presentation/providers/service_area_provider.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/providers/order_provider.dart';

class SmartDistributionModal extends StatefulWidget {
  final List<OrderEntity> pendingOrders;
  final List<DriverEntity> availableDrivers;
  final List<OrderEntity> allOrders;
  final OrderProvider orderProvider;

  const SmartDistributionModal({
    super.key,
    required this.pendingOrders,
    required this.availableDrivers,
    required this.allOrders,
    required this.orderProvider,
  });

  static Future<void> show(
    BuildContext context, {
    required List<OrderEntity> pendingOrders,
    required List<DriverEntity> availableDrivers,
    required List<OrderEntity> allOrders,
    required OrderProvider orderProvider,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SmartDistributionModal(
        pendingOrders: pendingOrders,
        availableDrivers: availableDrivers,
        allOrders: allOrders,
        orderProvider: orderProvider,
      ),
    );
  }

  @override
  State<SmartDistributionModal> createState() => _SmartDistributionModalState();
}

class _SmartDistributionModalState extends State<SmartDistributionModal> {
  late DistributionPlan _plan;
  bool _isExecuting = false;
  SmartDistributionStrategy _strategy = SmartDistributionStrategy.combined;

  @override
  void initState() {
    super.initState();
    _recalculatePlan();
  }

  void _recalculatePlan() {
    final service = sl<SmartDistributionService>();
    final serviceAreas = context.read<ServiceAreaProvider>().serviceAreas;

    _plan = service.calculateDistribution(
      pendingOrders: widget.pendingOrders,
      availableDrivers: widget.availableDrivers,
      allOrders: widget.allOrders,
      serviceAreas: serviceAreas,
      strategy: _strategy,
    );
  }

  void _changeDriverForAssignment(ProposedAssignment assignment, DriverEntity newDriver) {
    setState(() {
      assignment.driver = newDriver;
    });
  }

  Future<void> _executeAssignments() async {
    if (!_plan.hasAssignments) return;

    setState(() => _isExecuting = true);

    final Map<String, ({String driverId, String driverName})> batch = {};
    for (final a in _plan.assignments) {
      batch[a.order.id] = (driverId: a.driver.id, driverName: a.driver.name);
    }

    final success = await widget.orderProvider.batchAssignOrders(batch);
    setState(() => _isExecuting = false);

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Successfully dispatched ${_plan.assignments.length} orders via ${_getStrategyName(_strategy)}!'
                : 'Failed to complete auto-assignment',
          ),
          backgroundColor: success ? AppColors.statusDelivered : AppColors.error,
        ),
      );
    }
  }

  String _getStrategyName(SmartDistributionStrategy strategy) {
    switch (strategy) {
      case SmartDistributionStrategy.combined:
        return 'Combined Smart Hybrid';
      case SmartDistributionStrategy.serviceAreaOnly:
        return 'Service Area Only';
      case SmartDistributionStrategy.proximityOnly:
        return 'Proximity Only';
    }
  }

  @override
  Widget build(BuildContext context) {
    final eligibleDrivers = widget.availableDrivers.where((d) => !d.isInactive).toList();

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.surfaceBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.hub_rounded, color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Smart Geographical Dispatch', style: AppTypography.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Multi-strategy automatic assignment with service zones & workload optimization',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Strategy Selector Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: const Text('Combined Hybrid (Recommended)'),
                  selected: _strategy == SmartDistributionStrategy.combined,
                  selectedColor: AppColors.primarySoft,
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _strategy = SmartDistributionStrategy.combined;
                        _recalculatePlan();
                      });
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.layers_rounded, size: 16),
                  label: const Text('Service Area Only'),
                  selected: _strategy == SmartDistributionStrategy.serviceAreaOnly,
                  selectedColor: AppColors.primarySoft,
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _strategy = SmartDistributionStrategy.serviceAreaOnly;
                        _recalculatePlan();
                      });
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  avatar: const Icon(Icons.near_me_rounded, size: 16),
                  label: const Text('Proximity Only'),
                  selected: _strategy == SmartDistributionStrategy.proximityOnly,
                  selectedColor: AppColors.primarySoft,
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _strategy = SmartDistributionStrategy.proximityOnly;
                        _recalculatePlan();
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Overview banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLightBlue,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryStat(
                  label: 'Pending Orders',
                  value: widget.pendingOrders.length.toString(),
                  color: AppColors.statusPending,
                ),
                Container(width: 1, height: 32, color: AppColors.surfaceBorder),
                _buildSummaryStat(
                  label: 'Proposed',
                  value: _plan.assignments.length.toString(),
                  color: AppColors.primary,
                ),
                Container(width: 1, height: 32, color: AppColors.surfaceBorder),
                _buildSummaryStat(
                  label: 'Unassigned',
                  value: _plan.unassignableOrders.length.toString(),
                  color: _plan.unassignableOrders.isNotEmpty ? AppColors.error : AppColors.textSecondary,
                ),
                Container(width: 1, height: 32, color: AppColors.surfaceBorder),
                _buildSummaryStat(
                  label: 'Est. Total Route',
                  value: GeoCalculator.formatDistance(_plan.totalEstimatedDistanceKm),
                  color: const Color(0xFF047857),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Proposed Assignments List
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Proposed Assignments (${_plan.assignments.length})', style: AppTypography.titleSmall),
              const Text(
                'Tap driver to override',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),

          Expanded(
            child: _plan.assignments.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.info_outline_rounded, size: 48, color: AppColors.primary),
                          const SizedBox(height: 12),
                          const Text('No orders could be auto-assigned under this strategy.', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(
                            _strategy == SmartDistributionStrategy.serviceAreaOnly
                                ? 'No active couriers cover the geographical areas of these orders. Switch to Combined or Proximity strategy.'
                                : 'Ensure active couriers have remaining concurrent order capacity.',
                            style: AppTypography.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _plan.assignments.length,
                    itemBuilder: (context, index) {
                      final item = _plan.assignments[index];

                      return CustomCard(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppColors.primarySoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.delivery_dining_rounded, color: AppColors.primary, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            item.order.trackingNumber,
                                            style: AppTypography.titleSmall.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.surfaceLightBlue,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '${GeoCalculator.formatDistance(item.distanceKm)} • ~${item.estimatedDurationMinutes}m',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.order.deliveryAddress,
                                        style: AppTypography.bodySmall,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.assignmentReason,
                                    style: const TextStyle(fontSize: 11, color: Color(0xFF047857), fontWeight: FontWeight.w600),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Driver Override Picker
                                PopupMenuButton<DriverEntity>(
                                  tooltip: 'Override Courier',
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.4)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.two_wheeler_rounded, size: 14, color: AppColors.primary),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.driver.name,
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                        ),
                                        const Icon(Icons.arrow_drop_down_rounded, size: 18, color: AppColors.primary),
                                      ],
                                    ),
                                  ),
                                  onSelected: (newDriver) => _changeDriverForAssignment(item, newDriver),
                                  itemBuilder: (context) => eligibleDrivers.map((d) {
                                    return PopupMenuItem<DriverEntity>(
                                      value: d,
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.two_wheeler_rounded,
                                            size: 16,
                                            color: d.id == item.driver.id ? AppColors.primary : AppColors.textSecondary,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            d.name,
                                            style: TextStyle(
                                              fontWeight: d.id == item.driver.id ? FontWeight.bold : FontWeight.normal,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ],
                            ),
                            if (item.hasWarning) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.warning_amber_rounded, size: 14, color: Color(0xFFD97706)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        item.warningMessage!,
                                        style: const TextStyle(fontSize: 10, color: Color(0xFF92400E)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 14),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'Cancel',
                  onPressed: () => Navigator.of(context).pop(),
                  variant: ButtonVariant.outline,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: CustomButton(
                  text: _plan.hasAssignments ? 'Confirm & Dispatch (${_plan.assignments.length})' : 'Close',
                  isLoading: _isExecuting,
                  onPressed: _plan.hasAssignments ? _executeAssignments : () => Navigator.of(context).pop(),
                  variant: ButtonVariant.primary,
                  icon: _plan.hasAssignments ? Icons.auto_awesome_rounded : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryStat({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}
