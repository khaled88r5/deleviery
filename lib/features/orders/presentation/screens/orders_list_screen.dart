import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';
import '../../domain/entities/order_entity.dart';
import '../providers/order_provider.dart';
import '../widgets/order_card.dart';
import 'create_order_modal.dart';
import 'order_detail_screen.dart';
import 'reassign_order_dialog.dart';

class OrdersListScreen extends StatelessWidget {
  const OrdersListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final orderProvider = context.watch<OrderProvider>();
    final driverProvider = context.watch<DriverProvider>();
    final orders = orderProvider.filteredOrders;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add_shopping_cart_rounded, color: Colors.white),
        label: const Text('طلب جديد', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: () => CreateOrderModal.show(context),
      ),
      body: Column(
        children: [
          // Search & Filters Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: AppColors.surface,
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => orderProvider.setSearchQuery(val),
                  decoration: InputDecoration(
                    hintText: 'بحث برقم الشحنة، العميل، الهاتف، أو العنوان...',
                    hintStyle: const TextStyle(fontSize: 12),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    suffixIcon: orderProvider.searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () => orderProvider.setSearchQuery(''),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),

                // Status Tabs & Zone Filter
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFilterChip(
                              label: 'All (${orderProvider.totalOrdersCount})',
                              isSelected: orderProvider.selectedStatusFilter == null,
                              onSelected: () => orderProvider.setStatusFilter(null),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              label: 'Pending (${orderProvider.pendingOrdersCount})',
                              isSelected: orderProvider.selectedStatusFilter == OrderStatus.pending,
                              onSelected: () => orderProvider.setStatusFilter(OrderStatus.pending),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              label: 'Assigned (${orderProvider.assignedOrdersCount})',
                              isSelected: orderProvider.selectedStatusFilter == OrderStatus.assigned,
                              onSelected: () => orderProvider.setStatusFilter(OrderStatus.assigned),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              label: 'In Transit (${orderProvider.inTransitOrdersCount})',
                              isSelected: orderProvider.selectedStatusFilter == OrderStatus.pickedUp,
                              onSelected: () => orderProvider.setStatusFilter(OrderStatus.pickedUp),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              label: 'Delivered (${orderProvider.deliveredOrdersCount})',
                              isSelected: orderProvider.selectedStatusFilter == OrderStatus.delivered,
                              onSelected: () => orderProvider.setStatusFilter(OrderStatus.delivered),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              label: 'Failed (${orderProvider.failedOrdersCount})',
                              isSelected: orderProvider.selectedStatusFilter == OrderStatus.failed,
                              onSelected: () => orderProvider.setStatusFilter(OrderStatus.failed),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Orders List
          Expanded(
            child: orderProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : orders.isEmpty
                    ? EmptyStateView(
                        icon: Icons.inventory_2_outlined,
                        title: 'No orders found',
                        description: 'No orders match your filter criteria or search query.',
                        actionLabel: 'Create Order',
                        onAction: () => CreateOrderModal.show(context),
                      )
                    : RefreshIndicator(
                        onRefresh: () => orderProvider.loadOrders(),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: orders.length,
                          itemBuilder: (context, index) {
                            final order = orders[index];
                            return OrderCard(
                              order: order,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => OrderDetailScreen(orderId: order.id),
                                  ),
                                );
                              },
                              onNavigateTap: () {
                                NavigationService.openGoogleMapsNavigation(
                                  destinationLat: order.destinationLat,
                                  destinationLng: order.destinationLng,
                                  destinationLabel: order.deliveryAddress,
                                );
                              },
                              onAssignTap: () {
                                final Map<String, int> workloads = {};
                                for (final d in driverProvider.drivers) {
                                  workloads[d.id] = orderProvider.getActiveOrdersForDriver(d.id).length;
                                }
                                ReassignOrderDialog.show(
                                  context,
                                  order: order,
                                  availableDrivers: driverProvider.drivers,
                                  driverWorkloads: workloads,
                                  onAssign: (id, name) => orderProvider.assignOrder(order.id, id, name),
                                );
                              },
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelected(),
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.primarySoft,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        color: isSelected ? AppColors.primary : AppColors.textSecondary,
      ),
      side: BorderSide(
        color: isSelected ? AppColors.primary : AppColors.surfaceBorder,
        width: 1,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    );
  }
}
