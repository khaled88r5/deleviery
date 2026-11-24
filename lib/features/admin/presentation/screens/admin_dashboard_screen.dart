import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/shift_history_service.dart';
import '../../../../core/services/stationary_detection_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../../core/widgets/stat_card.dart';
import '../../../driver/domain/entities/shift_record_entity.dart';
import '../../../drivers/domain/entities/driver_entity.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';
import '../../../orders/presentation/providers/order_provider.dart';
import '../../../orders/presentation/screens/order_detail_screen.dart';
import '../../../orders/presentation/widgets/order_status_badge.dart';
import '../widgets/performance_chart.dart';
import 'driver_shift_route_modal.dart';
import 'mid_shift_pickup_modal.dart';
import 'smart_distribution_modal.dart';

class AdminDashboardScreen extends StatefulWidget {
  final VoidCallback onNavigateToOrders;
  final VoidCallback onNavigateToDrivers;
  final VoidCallback onNavigateToMap;

  const AdminDashboardScreen({
    super.key,
    required this.onNavigateToOrders,
    required this.onNavigateToDrivers,
    required this.onNavigateToMap,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  DateTime _selectedDate = DateTime.now();

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get _isToday => _isSameDay(_selectedDate, DateTime.now());
  bool get _isYesterday => _isSameDay(_selectedDate, DateTime.now().subtract(const Duration(days: 1)));

  Future<void> _pickCustomDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderProvider = context.watch<OrderProvider>();
    final driverProvider = context.watch<DriverProvider>();

    final dayDeliveredOrders = orderProvider.getDeliveredOrdersForDate(_selectedDate);
    final dayCodTotal = orderProvider.getCodCollectedForDate(_selectedDate);
    final dayCashTotal = orderProvider.getCashCollectedForDate(_selectedDate);
    final dayDigitalTotal = orderProvider.getDigitalCollectedForDate(_selectedDate);
    final dayInstaPayTotal = orderProvider.getInstaPayCollectedForDate(_selectedDate);
    final dayWalletTotal = orderProvider.getBankWalletCollectedForDate(_selectedDate);
    final driverSummaries = orderProvider.getDriverCollectionsForDate(_selectedDate);

    final recentOrders = orderProvider.orders.take(5).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            orderProvider.loadOrders(),
            driverProvider.loadDrivers(),
          ]);
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Work Date Filter Selector Bar
              _buildDateFilterBar(),
              const SizedBox(height: 16),

              // 2. Stationary Alert System Banner
              ListenableBuilder(
                listenable: sl<StationaryDetectionService>(),
                builder: (context, _) {
                  final stationaryService = sl<StationaryDetectionService>();
                  final alerts = stationaryService.activeAlerts;
                  if (alerts.isEmpty) return const SizedBox.shrink();

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFCA5A5), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: const BoxDecoration(
                                color: Color(0xFFEF4444),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${alerts.length} Stationary Driver Alert${alerts.length > 1 ? "s" : ""}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: Color(0xFF991B1B),
                                    ),
                                  ),
                                  const Text(
                                    'Couriers on active shift have stopped moving beyond the 15-minute threshold.',
                                    style: TextStyle(fontSize: 12, color: Color(0xFF7F1D1D)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...alerts.map((alert) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.two_wheeler_rounded, size: 18, color: Color(0xFFDC2626)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        alert.driverName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      Text(
                                        'Stopped for ${alert.formattedDuration} • ${alert.activeOrdersCount} active parcel(s)',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Call Driver',
                                  icon: const Icon(Icons.phone_rounded, size: 18, color: AppColors.primary),
                                  onPressed: () => NavigationService.callPhoneNumber(alert.driverPhone),
                                  visualDensity: VisualDensity.compact,
                                ),
                                IconButton(
                                  tooltip: 'View on Map',
                                  icon: const Icon(Icons.map_rounded, size: 18, color: AppColors.primary),
                                  onPressed: widget.onNavigateToMap,
                                  visualDensity: VisualDensity.compact,
                                ),
                                IconButton(
                                  tooltip: 'Dismiss Alert',
                                  icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                                  onPressed: () => stationaryService.dismissAlert(alert.id),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  );
                },
              ),

              // 3. Smart Auto-Distribution Banner
              CustomCard(
                backgroundColor: AppColors.primary,
                border: Border.all(color: Colors.transparent),
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.auto_awesome_rounded, size: 14, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      'Smart Proximity Dispatch',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Optimized Geographical Assignment',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${orderProvider.pendingOrdersCount} orders pending. Auto-group by GPS coordinates and balance driver capacity.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        SmartDistributionModal.show(
                          context,
                          pendingOrders: orderProvider.orders.where((o) => o.isPending).toList(),
                          availableDrivers: driverProvider.drivers,
                          allOrders: orderProvider.orders,
                          orderProvider: orderProvider,
                        );
                      },
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text(
                        'Auto-Distribute',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 4. KPI Stats Grid (Reactive to selected date)
              LayoutBuilder(
                builder: (context, constraints) {
                  final crossAxisCount = constraints.maxWidth > 900 ? 4 : (constraints.maxWidth > 600 ? 2 : 2);
                  return GridView.count(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.45,
                    children: [
                      StatCard(
                        title: _isToday ? 'طلبات اليوم' : 'طلبات منفذة باليوم',
                        value: _isToday ? orderProvider.totalOrdersCount.toString() : dayDeliveredOrders.length.toString(),
                        icon: Icons.inventory_2_rounded,
                        iconColor: AppColors.primary,
                        iconBgColor: AppColors.primarySoft,
                        subtitle: '${dayDeliveredOrders.length} تم تسليمها بنجاح',
                        onTap: widget.onNavigateToOrders,
                      ),
                      StatCard(
                        title: 'تحصيلات اليوم الكلية',
                        value: Formatters.formatCurrency(dayCodTotal),
                        icon: Icons.payments_rounded,
                        iconColor: const Color(0xFF15803D),
                        iconBgColor: const Color(0xFFDCFCE7),
                        subtitle: 'كاش + تحويلات',
                        onTap: widget.onNavigateToOrders,
                      ),
                      StatCard(
                        title: 'فلوس كاش (مع السائقين)',
                        value: Formatters.formatCurrency(dayCashTotal),
                        icon: Icons.wallet_rounded,
                        iconColor: const Color(0xFF047857),
                        iconBgColor: const Color(0xFFD1FAE5),
                        subtitle: 'في انتظار التوريد للخزانة',
                        onTap: widget.onNavigateToOrders,
                      ),
                      StatCard(
                        title: 'تحويلات رقمية',
                        value: Formatters.formatCurrency(dayDigitalTotal),
                        icon: Icons.send_to_mobile_rounded,
                        iconColor: const Color(0xFF1D4ED8),
                        iconBgColor: const Color(0xFFDBEAFE),
                        subtitle: 'إنستاباي ومحافظ بنكية',
                        onTap: widget.onNavigateToOrders,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),

              // 5. Financial Collections & Payment Methods Detailed Card
              _buildFinancialCollectionsReport(
                totalCod: dayCodTotal,
                cashTotal: dayCashTotal,
                digitalTotal: dayDigitalTotal,
                instaPayTotal: dayInstaPayTotal,
                walletTotal: dayWalletTotal,
                deliveredCount: dayDeliveredOrders.length,
              ),
              const SizedBox(height: 20),

              // 6. Driver Collections & Shift Route History Card
              _buildDriverCollectionsCard(
                summaries: driverSummaries,
                driverProvider: driverProvider,
              ),
              const SizedBox(height: 20),

              // 7. Performance Chart
              PerformanceChart(
                deliveredCount: orderProvider.deliveredOrdersCount,
                inTransitCount: orderProvider.inTransitOrdersCount + orderProvider.assignedOrdersCount,
                pendingCount: orderProvider.pendingOrdersCount,
                failedCount: orderProvider.failedOrdersCount,
              ),
              const SizedBox(height: 20),

              // 8. Active Drivers Fleet Workload
              CustomCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Driver Fleet Live Status', style: AppTypography.titleMedium),
                        TextButton(
                          onPressed: widget.onNavigateToDrivers,
                          child: const Text('View All Fleet'),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    ...driverProvider.drivers.map((driver) {
                      final activeOrders = orderProvider.getActiveOrdersForDriver(driver.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: AppColors.primarySoft,
                              child: Text(
                                driver.name.substring(0, 1),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(driver.name, style: AppTypography.titleSmall.copyWith(fontSize: 13)),
                                  Text(
                                    '${driver.vehicleType} • ${driver.assignedZone}',
                                    style: AppTypography.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${activeOrders.length} / ${driver.maxConcurrentOrders} orders',
                                  style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  driver.status == DriverStatus.onShift ? 'On Shift' : 'Off Duty',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: driver.status == DriverStatus.onShift
                                        ? const Color(0xFF047857)
                                        : AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 9. Recent Orders
              CustomCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Recent Orders', style: AppTypography.titleMedium),
                        TextButton(
                          onPressed: widget.onNavigateToOrders,
                          child: const Text('View All Orders'),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    ...recentOrders.map((order) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceLightBlue,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.receipt_long_rounded, color: AppColors.primary, size: 20),
                        ),
                        title: Text(order.customerName, style: AppTypography.titleSmall.copyWith(fontSize: 14)),
                        subtitle: Text(
                          '${order.trackingNumber} • ${order.deliveryAddress}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (order.isPending) ...[
                              IconButton(
                                tooltip: 'Find Best Driver for Hub Pickup',
                                icon: const Icon(Icons.transfer_within_a_station_rounded, size: 18, color: Color(0xFFD97706)),
                                onPressed: () {
                                  MidShiftPickupModal.show(context, order: order);
                                },
                                visualDensity: VisualDensity.compact,
                              ),
                              const SizedBox(width: 4),
                            ],
                            OrderStatusBadge(status: order.status),
                          ],
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => OrderDetailScreen(orderId: order.id),
                            ),
                          );
                        },
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  // Work Date Filter Bar Widget
  Widget _buildDateFilterBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.calendar_month_rounded, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('يوم العمل المعروض:', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                Text(
                  _isToday
                      ? 'اليوم • ${Formatters.formatDate(_selectedDate)}'
                      : (_isYesterday ? 'أمس • ${Formatters.formatDate(_selectedDate)}' : Formatters.formatDate(_selectedDate)),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDateFilterChip(
                label: 'اليوم',
                isSelected: _isToday,
                onTap: () => setState(() => _selectedDate = DateTime.now()),
              ),
              const SizedBox(width: 6),
              _buildDateFilterChip(
                label: 'أمس',
                isSelected: _isYesterday,
                onTap: () => setState(() => _selectedDate = DateTime.now().subtract(const Duration(days: 1))),
              ),
              const SizedBox(width: 6),
              InkWell(
                onTap: _pickCustomDate,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: !_isToday && !_isYesterday ? AppColors.primary : AppColors.surfaceLightBlue,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.event_rounded,
                    size: 16,
                    color: !_isToday && !_isYesterday ? Colors.white : AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  // Financial Collections & Payment Methods Card
  Widget _buildFinancialCollectionsReport({
    required double totalCod,
    required double cashTotal,
    required double digitalTotal,
    required double instaPayTotal,
    required double walletTotal,
    required int deliveredCount,
  }) {
    return CustomCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF15803D), size: 20),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('تقرير التحصيلات وطرق الدفع', style: AppTypography.titleMedium),
                      Text(
                        'إجمالي $deliveredCount طلبات تم تسليمها في هذا اليوم',
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
              Text(
                Formatters.formatCurrency(totalCod),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF15803D)),
              ),
            ],
          ),
          const Divider(height: 20),

          // Cash vs Digital side-by-side breakdown
          Row(
            children: [
              // Cash In Hand
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.payments_rounded, color: Color(0xFF16A34A), size: 18),
                          SizedBox(width: 6),
                          Text(
                            'كاش نقدي',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF166534)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.formatCurrency(cashTotal),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF14532D)),
                      ),
                      const Text(
                        'مبالغ في يد السائقين للتوريد',
                        style: TextStyle(fontSize: 10, color: Color(0xFF15803D)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Digital Transfers
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.send_to_mobile_rounded, color: Color(0xFF2563EB), size: 18),
                          SizedBox(width: 6),
                          Text(
                            'تحويلات رقمية',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1E40AF)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        Formatters.formatCurrency(digitalTotal),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF1E3A8A)),
                      ),
                      const Text(
                        'إنستاباي ومحافظ بنكية',
                        style: TextStyle(fontSize: 10, color: Color(0xFF2563EB)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Sub-details pills
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.qr_code_2_rounded, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'تحويلات إنستاباي: ${Formatters.formatCurrency(instaPayTotal)}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const Icon(Icons.phone_android_rounded, size: 16, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'محافظ بنكية: ${Formatters.formatCurrency(walletTotal)}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Driver Collections & Shift Route History Card
  Widget _buildDriverCollectionsCard({
    required List<DriverDailyFinancialSummary> summaries,
    required DriverProvider driverProvider,
  }) {
    final shiftService = sl<ShiftHistoryService>();
    final dayShifts = shiftService.getShiftsForDate(_selectedDate);

    return CustomCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.two_wheeler_rounded, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Text('تحصيلات وخط سير السائقين باليوم', style: AppTypography.titleMedium),
                ],
              ),
              Text(
                '${summaries.length} سائق نشط',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
              ),
            ],
          ),
          const Divider(height: 16),

          if (summaries.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'لم يتم تسجيل تسليمات أو تحصيلات للسائقين في هذا اليوم',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
              ),
            )
          else
            ...summaries.map((summary) {
              // Find matching shift in ShiftHistoryService
              final match = dayShifts.where((s) => s.driverId == summary.driverId).toList();
              final shiftRecord = match.isNotEmpty
                  ? match.first
                  : ShiftRecordEntity(
                      id: 'SHIFT-${summary.driverId}-GEN',
                      driverId: summary.driverId,
                      driverName: summary.driverName,
                      shiftDate: _selectedDate,
                      startTime: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, 9, 0),
                      endTime: _isToday ? null : DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, 17, 0),
                      routePoints: summary.orders.map((o) => LatLng(o.destinationLat, o.destinationLng)).toList(),
                      distanceKm: summary.orders.length * 4.2,
                      completedOrdersCount: summary.completedOrdersCount,
                      totalCashCollected: summary.totalCashCollected,
                      totalDigitalCollected: summary.totalDigitalCollected,
                    );

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.primarySoft,
                          child: Text(
                            summary.driverName.substring(0, 1),
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(summary.driverName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                              Text(
                                '${summary.completedOrdersCount} طلبات تم تسليمها • الإجمالي: ${Formatters.formatCurrency(summary.totalCollected)}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () {
                            DriverShiftRouteModal.show(
                              context,
                              shift: shiftRecord,
                              orders: summary.orders,
                            );
                          },
                          icon: const Icon(Icons.alt_route_rounded, size: 16, color: AppColors.primary),
                          label: const Text(
                            'خط سير الشيفت',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.payments_rounded, size: 14, color: Color(0xFF16A34A)),
                              const SizedBox(width: 4),
                              Text(
                                'كاش مع السائق: ${Formatters.formatCurrency(summary.totalCashCollected)}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF166534)),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              const Icon(Icons.send_to_mobile_rounded, size: 14, color: Color(0xFF2563EB)),
                              const SizedBox(width: 4),
                              Text(
                                'تحويلات: ${Formatters.formatCurrency(summary.totalDigitalCollected)}',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1E40AF)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
