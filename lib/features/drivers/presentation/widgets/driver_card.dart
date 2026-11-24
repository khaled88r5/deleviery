import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/custom_badge.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../domain/entities/driver_entity.dart';

class DriverCard extends StatelessWidget {
  final DriverEntity driver;
  final int activeOrdersCount;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onToggleStatus;
  final VoidCallback? onDeactivate;

  const DriverCard({
    super.key,
    required this.driver,
    required this.activeOrdersCount,
    this.onTap,
    this.onEdit,
    this.onToggleStatus,
    this.onDeactivate,
  });

  IconData _getVehicleIcon(String vehicle) {
    final v = vehicle.toLowerCase();
    if (v.contains('bike') || v.contains('bicycle')) {
      return Icons.pedal_bike_rounded;
    } else if (v.contains('motor') || v.contains('scooter')) {
      return Icons.two_wheeler_rounded;
    } else if (v.contains('van')) {
      return Icons.airport_shuttle_rounded;
    }
    return Icons.directions_car_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return CustomCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Name, Vehicle Icon, Status Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(
                      _getVehicleIcon(driver.vehicleType),
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        driver.name,
                        style: AppTypography.titleSmall.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.star_rounded, size: 14, color: Colors.amber[700]),
                          const SizedBox(width: 2),
                          Text(
                            driver.rating.toStringAsFixed(1),
                            style: AppTypography.bodySmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('•', style: TextStyle(color: AppColors.textMuted)),
                          const SizedBox(width: 6),
                          Text(
                            '${driver.totalDeliveriesCompleted} delivered',
                            style: AppTypography.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              CustomBadge.driverStatus(driver.status),
            ],
          ),
          const SizedBox(height: 14),

          // Vehicle & Plate row
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        driver.vehicleType,
                        style: AppTypography.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBorder.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  driver.licensePlate,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Workload Progress Bar
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Active Workload',
                    style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    '$activeOrdersCount / ${driver.maxConcurrentOrders} orders',
                    style: AppTypography.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: activeOrdersCount >= driver.maxConcurrentOrders
                          ? AppColors.statusFailed
                          : AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (activeOrdersCount / driver.maxConcurrentOrders).clamp(0.0, 1.0),
                  backgroundColor: AppColors.surfaceLightBlue,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    activeOrdersCount >= driver.maxConcurrentOrders
                        ? AppColors.statusFailed
                        : AppColors.primary,
                  ),
                  minHeight: 6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Bottom Bar: Zone & Action Menu
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.map_outlined, size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    driver.assignedZone,
                    style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.textSecondary),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onSelected: (val) {
                  if (val == 'edit') onEdit?.call();
                  if (val == 'status') onToggleStatus?.call();
                  if (val == 'deactivate') onDeactivate?.call();
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 16),
                        SizedBox(width: 8),
                        Text('Edit Driver'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'status',
                    child: Row(
                      children: [
                        Icon(
                          driver.status == DriverStatus.onShift
                              ? Icons.pause_circle_outline_rounded
                              : Icons.play_circle_outline_rounded,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(driver.status == DriverStatus.onShift ? 'Set Off Duty' : 'Set On Shift'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'deactivate',
                    child: Row(
                      children: [
                        Icon(
                          driver.isInactive ? Icons.restore_rounded : Icons.block_rounded,
                          size: 16,
                          color: driver.isInactive ? Colors.green : AppColors.statusFailed,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          driver.isInactive ? 'Reactivate Driver' : 'Deactivate Driver',
                          style: TextStyle(
                            color: driver.isInactive ? Colors.green : AppColors.statusFailed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
