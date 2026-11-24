import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/route_optimization_service.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../orders/presentation/providers/order_provider.dart';
import '../providers/driver_shift_provider.dart';

class DriverDailyRouteModal extends StatefulWidget {
  const DriverDailyRouteModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const DriverDailyRouteModal(),
    );
  }

  @override
  State<DriverDailyRouteModal> createState() => _DriverDailyRouteModalState();
}

class _DriverDailyRouteModalState extends State<DriverDailyRouteModal> {
  bool _isLoading = true;
  OptimizedRoutePlan? _plan;
  List<OptimizedStop> _stops = [];
  bool _isApplying = false;

  @override
  void initState() {
    super.initState();
    _computeOptimalRoute();
  }

  Future<void> _computeOptimalRoute() async {
    setState(() => _isLoading = true);
    final shift = context.read<DriverShiftProvider>();
    final driverPos = await shift.getFreshestLocation();
    final activeOrders = shift.myActiveOrders;

    if (activeOrders.isEmpty) {
      setState(() {
        _isLoading = false;
        _stops = [];
        _plan = null;
      });
      return;
    }

    final optimizer = sl<RouteOptimizationService>();
    final plan = await optimizer.optimizeRoute(
      driverLocation: driverPos,
      orders: activeOrders,
    );

    if (mounted) {
      setState(() {
        _plan = plan;
        _stops = List.from(plan.stops);
        _isLoading = false;
      });
    }
  }

  void _moveStop(int fromIndex, int toIndex) {
    if (toIndex < 0 || toIndex >= _stops.length) return;
    setState(() {
      final item = _stops.removeAt(fromIndex);
      _stops.insert(toIndex, item);
    });
  }

  Future<void> _applyOrderSequence() async {
    final shift = context.read<DriverShiftProvider>();
    final orderProvider = context.read<OrderProvider>();
    final driver = shift.driver;
    if (driver == null || _stops.isEmpty) return;

    setState(() => _isApplying = true);
    final orderedIds = _stops.map((s) => s.order.id).toList();

    final success = await orderProvider.reorderDriverOrders(driver.id, orderedIds);
    setState(() => _isApplying = false);

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'تم اعتماد مسار اليوم وترتيب ${_stops.length} طلبات بنجاح!'
                : 'حدث خطأ أثناء حفظ ترتيب المسار',
          ),
          backgroundColor: success ? AppColors.statusDelivered : AppColors.error,
        ),
      );
    }
  }

  Future<void> _openInGoogleMaps() async {
    final shift = context.read<DriverShiftProvider>();
    final driverPos = await shift.getFreshestLocation();

    if (_stops.isEmpty) return;

    final waypoints = _stops.map((s) {
      return (
        point: LatLng(s.order.destinationLat, s.order.destinationLng),
        label: s.order.trackingNumber,
        customerName: s.order.customerName,
      );
    }).toList();

    final launched = await NavigationService.openGoogleMapsMultiStopNavigation(
      origin: driverPos,
      stops: waypoints,
    );

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر فتح تطبيق خرائط جوجل على هذا الجهاز'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeFormat = DateFormat('hh:mm a');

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
          const SizedBox(height: 14),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.alt_route_rounded, color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('تحسين وترتيب مسار اليوم', style: AppTypography.titleLarge),
                    Text(
                      'خوارزمية ذكية لاختيار أقصر طريق وتجنب اللف والتأخير',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Efficiency KPI Card
          if (_plan != null && _stops.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.energy_savings_leaf_rounded, color: Color(0xFF16A34A), size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'إجمالي المسافة: ${_plan!.totalDistanceKm.toStringAsFixed(1)} كم',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF166534)),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '(${_plan!.formattedTotalDuration})',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF166534)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _plan!.distanceSavedKm > 0.5
                              ? 'يوفر هذا الترتيب حوالي ${_plan!.distanceSavedKm.toStringAsFixed(1)} كم و ${_plan!.minutesSaved} دقيقة قيادة!'
                              : 'تم ترتيب ${_stops.length} محطات بأفضل تسلسل جغرافي متصل.',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF15803D)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),

          // Ordered Stops Section Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'تسلسل نقاط التوقف (${_stops.length} طلبات قادمة)',
                style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700),
              ),
              IconButton(
                tooltip: 'إعادة الحساب',
                icon: const Icon(Icons.refresh_rounded, size: 20, color: AppColors.primary),
                onPressed: _computeOptimalRoute,
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Stops List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('جاري حساب أفضل مسار جغرافي للشحنات...'),
                      ],
                    ),
                  )
                : _stops.isEmpty
                    ? const Center(
                        child: Text('لا توجد طلبات نشطة في قائمة التوصيل الخاصة بك حالياً.'),
                      )
                    : ReorderableListView.builder(
                        itemCount: _stops.length,
                        onReorder: (oldIndex, newIndex) {
                          setState(() {
                            if (newIndex > oldIndex) newIndex--;
                            final item = _stops.removeAt(oldIndex);
                            _stops.insert(newIndex, item);
                          });
                        },
                        itemBuilder: (context, index) {
                          final stop = _stops[index];
                          final order = stop.order;

                          return Container(
                            key: ValueKey(order.id),
                            margin: const EdgeInsets.only(bottom: 10),
                            child: CustomCard(
                              padding: const EdgeInsets.all(12),
                              border: Border.all(color: AppColors.surfaceBorder),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Stop Number Circle
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: index == 0 ? AppColors.primary : const Color(0xFF0F172A),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // Order Details
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              order.trackingNumber,
                                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                            ),
                                            const SizedBox(width: 6),
                                            if (index == 0)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFEF3C7),
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: const Text(
                                                  'المحطة التالية',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: Color(0xFFD97706),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'العميل: ${order.customerName} (${order.customerPhone})',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          order.deliveryAddress,
                                          style: AppTypography.bodySmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Icon(Icons.access_time_rounded, size: 13, color: AppColors.primary),
                                            const SizedBox(width: 4),
                                            Text(
                                              'وصول متوقع: ${timeFormat.format(stop.estimatedArrivalTime)}',
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.primary),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              '• مسافة: ${stop.legDistanceKm.toStringAsFixed(1)} كم',
                                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Reorder Handle / Controls
                                  Column(
                                    children: [
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
                                        onPressed: index > 0 ? () => _moveStop(index, index - 1) : null,
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                                        onPressed: index < _stops.length - 1 ? () => _moveStop(index, index + 1) : null,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 12),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'فتح في جوجل ماب',
                  icon: Icons.map_rounded,
                  variant: ButtonVariant.outline,
                  onPressed: _stops.isNotEmpty ? _openInGoogleMaps : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: CustomButton(
                  text: 'اعتماد هذا الترتيب للمسار',
                  icon: Icons.check_circle_rounded,
                  isLoading: _isApplying,
                  variant: ButtonVariant.primary,
                  onPressed: _stops.isNotEmpty ? _applyOrderSequence : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
