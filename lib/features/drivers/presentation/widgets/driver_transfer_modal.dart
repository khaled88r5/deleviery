import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../domain/entities/driver_entity.dart';

class DriverTransferModal extends StatefulWidget {
  final DriverEntity driver;
  final List<OrderEntity> activeOrders;
  final List<DriverEntity> availableDrivers;
  final Future<void> Function(DriverEntity targetDriver) onConfirmTransferAndDeactivate;

  const DriverTransferModal({
    super.key,
    required this.driver,
    required this.activeOrders,
    required this.availableDrivers,
    required this.onConfirmTransferAndDeactivate,
  });

  static Future<void> show(
    BuildContext context, {
    required DriverEntity driver,
    required List<OrderEntity> activeOrders,
    required List<DriverEntity> availableDrivers,
    required Future<void> Function(DriverEntity targetDriver) onConfirmTransferAndDeactivate,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DriverTransferModal(
        driver: driver,
        activeOrders: activeOrders,
        availableDrivers: availableDrivers,
        onConfirmTransferAndDeactivate: onConfirmTransferAndDeactivate,
      ),
    );
  }

  @override
  State<DriverTransferModal> createState() => _DriverTransferModalState();
}

class _DriverTransferModalState extends State<DriverTransferModal> {
  DriverEntity? _selectedTargetDriver;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Select first eligible target driver
    final eligible = widget.availableDrivers
        .where((d) => d.id != widget.driver.id && !d.isInactive)
        .toList();
    if (eligible.isNotEmpty) {
      _selectedTargetDriver = eligible.first;
    }
  }

  @override
  Widget build(BuildContext context) {
    final eligibleDrivers = widget.availableDrivers
        .where((d) => d.id != widget.driver.id && !d.isInactive)
        .toList();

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
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
                  color: AppColors.statusPendingBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: AppColors.statusPending,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reassignment Required',
                      style: AppTypography.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Deactivating ${widget.driver.name}',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Warning Notice
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.warning_amber_rounded, size: 20, color: Color(0xFFD97706)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'This driver has ${widget.activeOrders.length} active orders. System policy requires transferring all active deliveries to an available driver before deactivation can proceed.',
                    style: AppTypography.bodyMedium.copyWith(
                      color: const Color(0xFF92400E),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Orders preview chips
          Text(
            'Active Orders to Transfer (${widget.activeOrders.length})',
            style: AppTypography.titleSmall,
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.activeOrders.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final order = widget.activeOrders[index];
                return Chip(
                  label: Text(
                    order.trackingNumber,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  backgroundColor: AppColors.surfaceLightBlue,
                  side: const BorderSide(color: AppColors.surfaceBorder),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                );
              },
            ),
          ),
          const SizedBox(height: 18),

          // Select Target Driver
          Text(
            'Select Target Driver',
            style: AppTypography.titleSmall,
          ),
          const SizedBox(height: 8),
          if (eligibleDrivers.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No other active drivers available! Please create or activate another driver first.',
                style: AppTypography.bodyMedium.copyWith(color: AppColors.statusFailed),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: eligibleDrivers.length,
                itemBuilder: (context, index) {
                  final target = eligibleDrivers[index];
                  final isSelected = _selectedTargetDriver?.id == target.id;

                  return CustomCard(
                    onTap: () => setState(() => _selectedTargetDriver = target),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    margin: const EdgeInsets.only(bottom: 8),
                    backgroundColor: isSelected ? AppColors.primarySoft : AppColors.surface,
                    border: Border.all(
                      color: isSelected ? AppColors.primary : AppColors.surfaceBorder,
                      width: isSelected ? 1.5 : 1.0,
                    ),
                    child: Row(
                      children: [
                        Radio<String>(
                          value: target.id,
                          groupValue: _selectedTargetDriver?.id,
                          onChanged: (_) => setState(() => _selectedTargetDriver = target),
                          activeColor: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                target.name,
                                style: AppTypography.titleSmall.copyWith(fontSize: 14),
                              ),
                              Text(
                                '${target.vehicleType} • ${target.assignedZone}',
                                style: AppTypography.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: target.status == DriverStatus.onShift
                                ? const Color(0xFFD1FAE5)
                                : AppColors.surfaceLightBlue,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            target.status == DriverStatus.onShift ? 'On Shift' : 'Off Duty',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: target.status == DriverStatus.onShift
                                  ? const Color(0xFF047857)
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 20),

          // Actions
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
                  text: 'Transfer & Deactivate',
                  isLoading: _isSubmitting,
                  onPressed: _selectedTargetDriver == null
                      ? null
                      : () async {
                          setState(() => _isSubmitting = true);
                          await widget.onConfirmTransferAndDeactivate(_selectedTargetDriver!);
                          if (context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                  variant: ButtonVariant.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
