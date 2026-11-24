import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/order_entity.dart';

class OrderTimelineView extends StatelessWidget {
  final OrderEntity order;

  const OrderTimelineView({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final steps = [
      _TimelineStep(
        title: 'Order Created',
        subtitle: Formatters.formatDateTime(order.createdAt),
        isCompleted: true,
        isActive: order.isPending,
        icon: Icons.receipt_long_rounded,
      ),
      _TimelineStep(
        title: 'Assigned to Driver',
        subtitle: order.assignedAt != null
            ? '${order.assignedDriverName ?? "Driver"} • ${Formatters.formatDateTime(order.assignedAt!)}'
            : 'Awaiting assignment',
        isCompleted: order.assignedAt != null,
        isActive: order.isAssigned,
        icon: Icons.person_pin_circle_rounded,
      ),
      _TimelineStep(
        title: 'Picked Up & In Transit',
        subtitle: order.pickedUpAt != null
            ? Formatters.formatDateTime(order.pickedUpAt!)
            : 'Pending pickup from hub/merchant',
        isCompleted: order.pickedUpAt != null,
        isActive: order.isPickedUp,
        icon: Icons.local_shipping_rounded,
      ),
      if (order.isFailed)
        _TimelineStep(
          title: 'Delivery Failed',
          subtitle: order.failureReason ?? 'Delivery could not be completed',
          isCompleted: true,
          isActive: true,
          isError: true,
          icon: Icons.error_rounded,
        )
      else
        _TimelineStep(
          title: 'Delivered',
          subtitle: order.deliveredAt != null
              ? Formatters.formatDateTime(order.deliveredAt!)
              : 'Estimated completion on delivery',
          isCompleted: order.isDelivered,
          isActive: order.isDelivered,
          icon: Icons.check_circle_rounded,
        ),
    ];

    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isLast = index == steps.length - 1;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: step.isError
                          ? AppColors.statusFailedBg
                          : step.isCompleted
                              ? AppColors.primary
                              : AppColors.background,
                      border: Border.all(
                        color: step.isError
                            ? AppColors.statusFailed
                            : step.isCompleted
                                ? AppColors.primary
                                : AppColors.surfaceBorder,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      step.icon,
                      size: 16,
                      color: step.isError
                          ? AppColors.statusFailed
                          : step.isCompleted
                              ? Colors.white
                              : AppColors.textMuted,
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: step.isCompleted ? AppColors.primary : AppColors.surfaceBorder,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: AppTypography.titleSmall.copyWith(
                          color: step.isError
                              ? AppColors.statusFailed
                              : step.isCompleted
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                          fontWeight: step.isCompleted ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.subtitle,
                        style: AppTypography.bodySmall.copyWith(
                          color: step.isError ? AppColors.statusFailed : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _TimelineStep {
  final String title;
  final String subtitle;
  final bool isCompleted;
  final bool isActive;
  final bool isError;
  final IconData icon;

  _TimelineStep({
    required this.title,
    required this.subtitle,
    required this.isCompleted,
    required this.isActive,
    this.isError = false,
    required this.icon,
  });
}
