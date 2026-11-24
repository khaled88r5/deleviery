import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/whatsapp_notification_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../orders/presentation/widgets/order_status_badge.dart';
import '../providers/driver_shift_provider.dart';
import '../widgets/delivery_status_action_sheet.dart';
import 'driver_daily_route_modal.dart';
import 'driver_order_detail_screen.dart';

class DriverOrdersScreen extends StatefulWidget {
  const DriverOrdersScreen({super.key});

  @override
  State<DriverOrdersScreen> createState() => _DriverOrdersScreenState();
}

class _DriverOrdersScreenState extends State<DriverOrdersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shift = context.watch<DriverShiftProvider>();
    final activeOrders = shift.myActiveOrders;
    final pastOrders = shift.myOrders.where((o) => o.isDelivered || o.isFailed).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          // Sleek Tab Control Header
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TabBar(
                      controller: _tabController,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor: AppColors.textSecondary,
                      labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
                      tabs: [
                        Tab(text: 'النشطة (${activeOrders.length})'),
                        Tab(text: 'السجل المنفذ (${pastOrders.length})'),
                      ],
                    ),
                  ),
                ),
                if (activeOrders.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  IconButton(
                    tooltip: 'ترتيب مسار اليوم',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primarySoft,
                      foregroundColor: AppColors.primary,
                    ),
                    icon: const Icon(Icons.alt_route_rounded, size: 20),
                    onPressed: () => DriverDailyRouteModal.show(context),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
          // Active Tab
          activeOrders.isEmpty
              ? const EmptyStateView(
                  icon: Icons.done_all_rounded,
                  title: 'No Active Deliveries',
                  description: 'All assigned parcels have been delivered or your queue is currently clear.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: activeOrders.length,
                  itemBuilder: (context, index) {
                    final order = activeOrders[index];
                    return CustomCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => DriverOrderDetailScreen(order: order),
                          ),
                        );
                      },
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                order.trackingNumber,
                                style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700),
                              ),
                              OrderStatusBadge(status: order.status),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            order.customerName,
                            style: AppTypography.titleSmall.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.location_on_outlined, size: 16, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  order.deliveryAddress,
                                  style: AppTypography.bodySmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (order.codAmount > 0)
                                Text(
                                  'Collect: ${Formatters.formatCurrency(order.codAmount)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF15803D),
                                    fontSize: 12,
                                  ),
                                )
                              else
                                const Text(
                                  'Prepaid Order',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                    fontSize: 12,
                                  ),
                                ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Call Customer',
                                    icon: const Icon(Icons.phone_rounded, size: 20, color: AppColors.primary),
                                    onPressed: () => shift.callCustomer(order.customerPhone),
                                  ),
                                  IconButton(
                                    tooltip: 'Notify via WhatsApp',
                                    icon: const Icon(Icons.chat_rounded, size: 20, color: Color(0xFF16A34A)),
                                    onPressed: () async {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Fetching current GPS & calculating driving ETA...'),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                      final driverPos = await shift.getFreshestLocation();
                                      final custPos = LatLng(order.destinationLat, order.destinationLng);
                                      final result = await sl<WhatsAppNotificationService>().notifyCustomerViaWhatsApp(
                                        recipientPhone: order.customerPhone,
                                        orderNumber: order.trackingNumber,
                                        driverLocation: driverPos,
                                        customerLocation: custPos,
                                      );
                                      if (!result.success && context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(result.errorMessage ?? 'Could not launch WhatsApp'),
                                            backgroundColor: AppColors.error,
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Navigate',
                                    icon: const Icon(Icons.navigation_rounded, size: 20, color: AppColors.primary),
                                    onPressed: () => shift.navigateToOrder(order),
                                  ),
                                  CustomButton(
                                    text: 'Status',
                                    height: 34,
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    onPressed: () {
                                      DeliveryStatusActionSheet.show(
                                        context,
                                        order: order,
                                        onMarkPickedUp: () => shift.markOrderPickedUp(order.id),
                                        onMarkDelivered: () => shift.markOrderDelivered(order.id),
                                        onMarkDeliveredWithPod: ({
                                          required paymentMethod,
                                          podReceiptUrl,
                                          driverNotes,
                                        }) => shift.markOrderDelivered(
                                          order.id,
                                          paymentMethod: paymentMethod,
                                          podReceiptUrl: podReceiptUrl,
                                          driverNotes: driverNotes,
                                        ),
                                        onMarkFailed: (reason) => shift.markOrderFailed(order.id, reason),
                                      );
                                    },
                                    variant: ButtonVariant.secondary,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),

          // History Tab
          pastOrders.isEmpty
              ? const EmptyStateView(
                  icon: Icons.history_rounded,
                  title: 'No Completed Orders Yet',
                  description: 'Delivered and failed delivery records will appear here.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: pastOrders.length,
                  itemBuilder: (context, index) {
                    final order = pastOrders[index];
                    return CustomCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => DriverOrderDetailScreen(order: order),
                          ),
                        );
                      },
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: order.isDelivered ? const Color(0xFFD1FAE5) : AppColors.statusFailedBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              order.isDelivered ? Icons.check_circle_rounded : Icons.error_rounded,
                              color: order.isDelivered ? const Color(0xFF047857) : AppColors.statusFailed,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(order.customerName, style: AppTypography.titleSmall.copyWith(fontSize: 14)),
                                Text(order.trackingNumber, style: AppTypography.bodySmall),
                                if (order.isFailed && order.failureReason != null)
                                  Text(
                                    'Reason: ${order.failureReason}',
                                    style: AppTypography.bodySmall.copyWith(color: AppColors.statusFailed),
                                  ),
                              ],
                            ),
                          ),
                          OrderStatusBadge(status: order.status),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
