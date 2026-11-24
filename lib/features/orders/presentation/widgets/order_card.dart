import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../domain/entities/order_entity.dart';
import 'order_status_badge.dart';

class OrderCard extends StatelessWidget {
  final OrderEntity order;
  final VoidCallback? onTap;
  final VoidCallback? onAssignTap;
  final VoidCallback? onNavigateTap;
  final bool showActions;

  const OrderCard({
    super.key,
    required this.order,
    this.onTap,
    this.onAssignTap,
    this.onNavigateTap,
    this.showActions = true,
  });

  @override
  Widget build(BuildContext context) {
    return CustomCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Tracking Number + Status Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.inventory_2_outlined, size: 16, color: AppColors.primary),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    order.trackingNumber,
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const SizedBox(height: 12),

          // Customer and Address
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.customerName,
                      style: AppTypography.titleSmall.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      order.deliveryAddress,
                      style: AppTypography.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Meta Row: Weight, COD, Zone
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceLightBlue,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.scale_outlined, size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      '${order.packageWeightKg} kg',
                      style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 12),
                    if (order.codAmount > 0) ...[
                      const Icon(Icons.payments_outlined, size: 14, color: Color(0xFF047857)),
                      const SizedBox(width: 4),
                      Text(
                        'COD: ${Formatters.formatCurrency(order.codAmount)}',
                        style: AppTypography.bodySmall.copyWith(
                          color: const Color(0xFF047857),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ] else
                      Text(
                        'Prepaid',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                Text(
                  order.zone.split('-').first.trim(),
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Footer: Assigned Driver & Actions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: order.assignedDriverName != null
                        ? AppColors.primarySoft
                        : const Color(0xFFF1F5F9),
                    child: Icon(
                      Icons.person,
                      size: 14,
                      color: order.assignedDriverName != null ? AppColors.primary : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    order.assignedDriverName ?? 'Unassigned',
                    style: AppTypography.bodyMedium.copyWith(
                      color: order.assignedDriverName != null ? AppColors.textPrimary : AppColors.textMuted,
                      fontWeight: order.assignedDriverName != null ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
              if (showActions)
                Row(
                  children: [
                    if (onNavigateTap != null)
                      IconButton(
                        onPressed: onNavigateTap,
                        icon: const Icon(Icons.navigation_rounded, size: 18, color: AppColors.primary),
                        tooltip: 'Open in Google Maps',
                        visualDensity: VisualDensity.compact,
                      ),
                    if (onAssignTap != null)
                      TextButton.icon(
                        onPressed: onAssignTap,
                        icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                        label: Text(order.assignedDriverId == null ? 'Assign' : 'Reassign'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
