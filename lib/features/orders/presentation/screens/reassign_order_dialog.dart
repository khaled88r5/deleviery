import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/utils/geo_calculator.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../drivers/domain/entities/driver_entity.dart';
import '../../domain/entities/order_entity.dart';

class ReassignOrderDialog extends StatefulWidget {
  final OrderEntity order;
  final List<DriverEntity> availableDrivers;
  final Map<String, int> driverWorkloads;
  final Future<bool> Function(String driverId, String driverName) onAssign;

  const ReassignOrderDialog({
    super.key,
    required this.order,
    required this.availableDrivers,
    required this.driverWorkloads,
    required this.onAssign,
  });

  static Future<bool?> show(
    BuildContext context, {
    required OrderEntity order,
    required List<DriverEntity> availableDrivers,
    required Map<String, int> driverWorkloads,
    required Future<bool> Function(String driverId, String driverName) onAssign,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) => ReassignOrderDialog(
        order: order,
        availableDrivers: availableDrivers,
        driverWorkloads: driverWorkloads,
        onAssign: onAssign,
      ),
    );
  }

  @override
  State<ReassignOrderDialog> createState() => _ReassignOrderDialogState();
}

class _ReassignOrderDialogState extends State<ReassignOrderDialog> {
  DriverEntity? _selectedDriver;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Default to the first eligible driver that isn't the current driver
    final eligible = widget.availableDrivers
        .where((d) => !d.isInactive)
        .toList();
    if (eligible.isNotEmpty) {
      _selectedDriver = eligible.firstWhere(
        (d) => d.id != widget.order.assignedDriverId,
        orElse: () => eligible.first,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sort drivers by proximity to order delivery coordinates
    final sortedDrivers =
        List<DriverEntity>.from(
          widget.availableDrivers.where((d) => !d.isInactive),
        )..sort((a, b) {
          final distA = GeoCalculator.distanceBetweenKm(
            a.currentLatitude,
            a.currentLongitude,
            widget.order.destinationLat,
            widget.order.destinationLng,
          );
          final distB = GeoCalculator.distanceBetweenKm(
            b.currentLatitude,
            b.currentLongitude,
            widget.order.destinationLat,
            widget.order.destinationLng,
          );
          return distA.compareTo(distB);
        });

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.swap_horiz_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Assign Driver',
                            style: AppTypography.titleLarge,
                          ),
                          Text(
                            widget.order.trackingNumber,
                            style: AppTypography.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8),

              // Order Summary Box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLightBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.order.customerName,
                      style: AppTypography.titleSmall.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.order.deliveryAddress,
                      style: AppTypography.bodyMedium,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Currently assigned to: ${widget.order.assignedDriverName ?? "Nobody (Pending)"}',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              Text(
                'Available Fleet (Sorted by Geographical Proximity)',
                style: AppTypography.titleSmall.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 8),

              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sortedDrivers.length,
                  itemBuilder: (context, index) {
                    final driver = sortedDrivers[index];
                    final isSelected = _selectedDriver?.id == driver.id;
                    final isCurrent =
                        widget.order.assignedDriverId == driver.id;
                    final workload = widget.driverWorkloads[driver.id] ?? 0;

                    final distanceKm = GeoCalculator.distanceBetweenKm(
                      driver.currentLatitude,
                      driver.currentLongitude,
                      widget.order.destinationLat,
                      widget.order.destinationLng,
                    );

                    return CustomCard(
                      onTap: () => setState(() => _selectedDriver = driver),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      margin: const EdgeInsets.only(bottom: 8),
                      backgroundColor: isSelected
                          ? AppColors.primarySoft
                          : AppColors.surface,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.surfaceBorder,
                        width: isSelected ? 1.5 : 1.0,
                      ),
                      child: Row(
                        children: [
                          Radio<String>(
                            value: driver.id,
                            groupValue: _selectedDriver?.id,
                            onChanged: (_) =>
                                setState(() => _selectedDriver = driver),
                            activeColor: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      driver.name,
                                      style: AppTypography.titleSmall.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                    if (isCurrent) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceBorder,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: const Text(
                                          'Current',
                                          style: TextStyle(fontSize: 10),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${driver.vehicleType} • Workload: $workload / ${driver.maxConcurrentOrders}',
                                  style: AppTypography.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                GeoCalculator.formatDistance(distanceKm),
                                style: AppTypography.titleSmall.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                driver.status == DriverStatus.onShift
                                    ? 'On Shift'
                                    : 'Off Duty',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: driver.status == DriverStatus.onShift
                                      ? const Color(0xFF047857)
                                      : AppColors.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  CustomButton(
                    text: 'إلغاء',
                    onPressed: () => Navigator.of(context).pop(),
                    variant: ButtonVariant.outline,
                  ),
                  const SizedBox(width: 12),
                  CustomButton(
                    text: 'تأكيد الإسناد للسائق',
                    isLoading: _isLoading,
                    onPressed: _selectedDriver == null
                        ? null
                        : () async {
                            final nav = Navigator.of(context);
                            final messenger = ScaffoldMessenger.of(context);
                            final driverName = _selectedDriver!.name;
                            final tracking = widget.order.trackingNumber;

                            setState(() => _isLoading = true);
                            try {
                              final success = await widget.onAssign(
                                _selectedDriver!.id,
                                driverName,
                              );

                              if (!mounted) return;
                              if (success) {
                                nav.pop(true);
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'تم إسناد الطلب $tracking للسائق $driverName بنجاح ✓',
                                    ),
                                    backgroundColor: AppColors.statusDelivered,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'حدث خطأ أثناء إسناد الطلب: $e',
                                    ),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            } finally {
                              if (mounted) {
                                setState(() => _isLoading = false);
                              }
                            }
                          },
                    variant: ButtonVariant.primary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
