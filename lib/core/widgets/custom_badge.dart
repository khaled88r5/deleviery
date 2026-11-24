import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../../features/drivers/domain/entities/driver_entity.dart';
import '../../features/orders/domain/entities/order_entity.dart';

class CustomBadge extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color textColor;
  final IconData? icon;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const CustomBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.icon,
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  });

  factory CustomBadge.orderStatus(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return CustomBadge(
          label: 'Pending',
          backgroundColor: AppColors.statusPendingBg,
          textColor: AppColors.statusPending,
          icon: Icons.hourglass_top_rounded,
        );
      case OrderStatus.assigned:
        return CustomBadge(
          label: 'Assigned',
          backgroundColor: AppColors.statusAssignedBg,
          textColor: AppColors.statusAssigned,
          icon: Icons.person_pin_circle_rounded,
        );
      case OrderStatus.pickedUp:
        return CustomBadge(
          label: 'In Transit',
          backgroundColor: AppColors.statusPickedUpBg,
          textColor: AppColors.statusPickedUp,
          icon: Icons.local_shipping_rounded,
        );
      case OrderStatus.delivered:
        return CustomBadge(
          label: 'Delivered',
          backgroundColor: AppColors.statusDeliveredBg,
          textColor: AppColors.statusDelivered,
          icon: Icons.check_circle_rounded,
        );
      case OrderStatus.failed:
        return CustomBadge(
          label: 'Failed',
          backgroundColor: AppColors.statusFailedBg,
          textColor: AppColors.statusFailed,
          icon: Icons.error_rounded,
        );
    }
  }

  factory CustomBadge.driverStatus(DriverStatus status) {
    switch (status) {
      case DriverStatus.onShift:
        return const CustomBadge(
          label: 'On Shift',
          backgroundColor: Color(0xFFD1FAE5),
          textColor: Color(0xFF047857),
          icon: Icons.radio_button_checked,
        );
      case DriverStatus.offDuty:
        return const CustomBadge(
          label: 'Off Duty',
          backgroundColor: Color(0xFFF1F5F9),
          textColor: Color(0xFF64748B),
          icon: Icons.bedtime_outlined,
        );
      case DriverStatus.inactive:
        return const CustomBadge(
          label: 'Deactivated',
          backgroundColor: Color(0xFFFEE2E2),
          textColor: Color(0xFFB91C1C),
          icon: Icons.block_rounded,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
