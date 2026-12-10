import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/mid_shift_pickup_service.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/providers/order_provider.dart';
import '../providers/distribution_hub_provider.dart';

class MidShiftPickupModal extends StatefulWidget {
  final OrderEntity order;

  const MidShiftPickupModal({super.key, required this.order});

  static Future<void> show(BuildContext context, {required OrderEntity order}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MidShiftPickupModal(order: order),
    );
  }

  @override
  State<MidShiftPickupModal> createState() => _MidShiftPickupModalState();
}

class _MidShiftPickupModalState extends State<MidShiftPickupModal> {
  bool _isLoading = true;
  bool _isAssigning = false;
  List<DriverPickupComparison> _comparisons = [];
  String? _selectedDriverId;
  bool _prioritizeAsNextStop = false;

  @override
  void initState() {
    super.initState();
    _loadComparisons();
  }

  Future<void> _loadComparisons() async {
    final hubProvider = context.read<DistributionHubProvider>();
    final driverProvider = context.read<DriverProvider>();
    final orderProvider = context.read<OrderProvider>();

    final hub = hubProvider.hub;
    if (hub == null) {
      setState(() => _isLoading = false);
      return;
    }

    final service = sl<MidShiftPickupService>();
    final results = await service.compareDriversForHubPickup(
      hub: hub,
      order: widget.order,
      allDrivers: driverProvider.drivers,
      allOrders: orderProvider.orders,
    );

    if (mounted) {
      setState(() {
        _comparisons = results;
        if (results.isNotEmpty && results.first.isEligible) {
          _selectedDriverId = results.first.driver.id;
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _assignSelectedDriver() async {
    if (_selectedDriverId == null) return;
    final orderProvider = context.read<OrderProvider>();
    final driverProvider = context.read<DriverProvider>();

    final driver = driverProvider.drivers.firstWhere(
      (d) => d.id == _selectedDriverId,
    );

    setState(() => _isAssigning = true);

    try {
      final success = await orderProvider.assignOrder(
        widget.order.id,
        driver.id,
        driver.name,
      );

      if (success) {
        // Reorder stops if prioritized as next stop
        if (_prioritizeAsNextStop) {
          final existingActive = orderProvider
              .getActiveOrdersForDriver(driver.id)
              .where((o) => o.id != widget.order.id)
              .map((o) => o.id)
              .toList();
          final reorderedIds = [widget.order.id, ...existingActive];
          await orderProvider.reorderDriverOrders(driver.id, reorderedIds);
        }
      }

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'تم إسناد الطلب ${widget.order.trackingNumber} للسائق ${driver.name} للاستلام من المركز بنجاح ✓'
                  : 'لم يتم حفظ التغيير. تحقق من الاتصال وحاول تاني.',
            ),
            backgroundColor: success
                ? AppColors.statusDelivered
                : const Color(0xFFD97706),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء إسناد الطلب: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAssigning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hub = context.watch<DistributionHubProvider>().hub;

    DriverPickupComparison? selectedComparison;
    if (_selectedDriverId != null && _comparisons.isNotEmpty) {
      final match = _comparisons
          .where((c) => c.driver.id == _selectedDriverId)
          .toList();
      if (match.isNotEmpty) selectedComparison = match.first;
    }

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
        maxHeight: MediaQuery.of(context).size.height * 0.90,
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
          const SizedBox(height: 16),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.transfer_within_a_station_rounded,
                  color: Color(0xFFD97706),
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'إسناد واستلام من المركز في منتصف الوردية',
                      style: AppTypography.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'حساب دقيق لمسافة ومدة الوصول للمركز ثم للعميل وترتيب طابور السائق',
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

          // Hub & Dropoff Summary Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLightBlue,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.warehouse_rounded,
                      size: 16,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'مركز الاستلام: ${hub?.name ?? 'المركز اللوجستي الرئيسي'} (${hub?.address ?? 'وسط القاهرة'})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      'تجهيز: ${hub?.defaultPickupHandlingMinutes ?? 10} دقيقة',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 16,
                      color: Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'عنوان العميل للتسليم: ${widget.order.deliveryAddress}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Courier Comparison List
          Text(
            'السائقون المتاحون (مرتبون حسب الأفضل والأقرب للمركز)',
            style: AppTypography.titleSmall,
          ),
          const SizedBox(height: 8),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('جاري حساب المسافات ووقت الوصول المتوقع...'),
                      ],
                    ),
                  )
                : _comparisons.isEmpty
                ? const Center(
                    child: Text('لا يوجد سائقون في وردية نشطة حالياً.'),
                  )
                : ListView.builder(
                    itemCount: _comparisons.length,
                    itemBuilder: (context, index) {
                      final item = _comparisons[index];
                      final isSelected = _selectedDriverId == item.driver.id;

                      return InkWell(
                        onTap: item.isEligible
                            ? () => setState(
                                () => _selectedDriverId = item.driver.id,
                              )
                            : null,
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primarySoft.withValues(alpha: 0.6)
                                : (item.isEligible
                                      ? AppColors.surface
                                      : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.surfaceBorder,
                              width: isSelected ? 2.0 : 1.0,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Driver Name & Status Row
                              Row(
                                children: [
                                  Radio<String>(
                                    value: item.driver.id,
                                    groupValue: _selectedDriverId,
                                    onChanged: item.isEligible
                                        ? (val) => setState(
                                            () => _selectedDriverId = val,
                                          )
                                        : null,
                                    activeColor: AppColors.primary,
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              item.driver.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            if (index == 0 && item.isEligible)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: const Color(
                                                    0xFFD1FAE5,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: const Text(
                                                  'الخيار الأفضل',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFF047857),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        Text(
                                          '${item.driver.vehicleType} • الحمولة الحالية: ${item.currentActiveOrders}/${item.driver.maxConcurrentOrders}',
                                          style: AppTypography.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Total Trip Time & Distance
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        item.formattedTotalDuration,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      Text(
                                        '${item.totalDistanceKm.toStringAsFixed(1)} كم للمشوار بالكامل',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const Divider(height: 12),

                              // Driver to Hub vs Hub to Customer Details
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '1. السائق ← المركز: ${item.formattedDriverToHubDuration} (${item.driverToHubDistanceKm.toStringAsFixed(1)} كم)',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  Text(
                                    '2. المركز ← العميل: ${item.formattedHubToCustomerTime} (${item.distanceHubToCustomerKm.toStringAsFixed(1)} كم)',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),

                              // Queue Position & Preceding Orders Badge
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFFDCFCE7),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.format_list_numbered_rounded,
                                      size: 14,
                                      color: Color(0xFF16A34A),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'ترتيب الأوردر في خط سير السائق: ${item.queuePositionArabicLabel}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF15803D),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (item.precedingOrdersCount > 0) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '• إجمالي وقت إنهاء الطلبات السابقة قبل هذا الطلب: حوالي ${item.estimatedWaitTimeMinutes} دقيقة',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 10),

          // Priority / Sequence Option
          if (selectedComparison != null &&
              selectedComparison.precedingOrdersCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: _prioritizeAsNextStop,
                    onChanged: (val) =>
                        setState(() => _prioritizeAsNextStop = val ?? false),
                    activeColor: AppColors.primary,
                  ),
                  const Expanded(
                    child: Text(
                      'أولوية قصوى: تقديم هذا الطلب ليكون المحطة التالية مباشرة للسائق (Stop #1)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'إلغاء',
                  onPressed: () => Navigator.of(context).pop(),
                  variant: ButtonVariant.outline,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: CustomButton(
                  text: 'إسناد وتوجيه للاستلام',
                  icon: Icons.check_circle_rounded,
                  isLoading: _isAssigning,
                  onPressed: _selectedDriverId != null
                      ? _assignSelectedDriver
                      : null,
                  variant: ButtonVariant.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
