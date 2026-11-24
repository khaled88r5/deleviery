import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/confirmation_dialog.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../orders/presentation/providers/order_provider.dart';
import '../../domain/entities/driver_entity.dart';
import '../providers/driver_provider.dart';
import '../widgets/driver_card.dart';
import '../widgets/driver_transfer_modal.dart';
import 'add_edit_driver_dialog.dart';

class DriversListScreen extends StatelessWidget {
  const DriversListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final driverProvider = context.watch<DriverProvider>();
    final orderProvider = context.watch<OrderProvider>();
    final drivers = driverProvider.filteredDrivers;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.person_add_rounded, color: Colors.white),
        label: const Text('إضافة سائق', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: () {
          AddEditDriverDialog.show(
            context,
            onSave: (model) => driverProvider.createDriver(model),
          );
        },
      ),
      body: Column(
        children: [
          // Filter & Search Controls Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: AppColors.surface,
            child: Column(
              children: [
                // Search Input
                TextField(
                  onChanged: (val) => driverProvider.setSearchQuery(val),
                  decoration: InputDecoration(
                    hintText: 'بحث باسم السائق أو الهاتف أو المركبة...',
                    hintStyle: const TextStyle(fontSize: 12),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    isDense: true,
                    suffixIcon: driverProvider.searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () => driverProvider.setSearchQuery(''),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),

                // Status Filter Chips
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFilterChip(
                              context,
                              label: 'All (${driverProvider.totalDriversCount})',
                              isSelected: driverProvider.selectedStatusFilter == null,
                              onSelected: () => driverProvider.setStatusFilter(null),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              context,
                              label: 'On Shift (${driverProvider.activeOnShiftCount})',
                              isSelected: driverProvider.selectedStatusFilter == DriverStatus.onShift,
                              onSelected: () => driverProvider.setStatusFilter(DriverStatus.onShift),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              context,
                              label: 'Off Duty (${driverProvider.offDutyCount})',
                              isSelected: driverProvider.selectedStatusFilter == DriverStatus.offDuty,
                              onSelected: () => driverProvider.setStatusFilter(DriverStatus.offDuty),
                            ),
                            const SizedBox(width: 8),
                            _buildFilterChip(
                              context,
                              label: 'Inactive (${driverProvider.inactiveCount})',
                              isSelected: driverProvider.selectedStatusFilter == DriverStatus.inactive,
                              onSelected: () => driverProvider.setStatusFilter(DriverStatus.inactive),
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

          // Drivers List
          Expanded(
            child: driverProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : drivers.isEmpty
                    ? EmptyStateView(
                        icon: Icons.people_outline_rounded,
                        title: 'No drivers found',
                        description: 'Try adjusting your search criteria or register a new driver.',
                        actionLabel: 'Add Driver',
                        onAction: () {
                          AddEditDriverDialog.show(
                            context,
                            onSave: (model) => driverProvider.createDriver(model),
                          );
                        },
                      )
                    : RefreshIndicator(
                        onRefresh: () => driverProvider.loadDrivers(),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: drivers.length,
                          itemBuilder: (context, index) {
                            final driver = drivers[index];
                            final activeOrders = orderProvider.getActiveOrdersForDriver(driver.id);

                            return DriverCard(
                              driver: driver,
                              activeOrdersCount: activeOrders.length,
                              onEdit: () {
                                AddEditDriverDialog.show(
                                  context,
                                  driver: driver,
                                  onSave: (model) => driverProvider.updateDriver(model),
                                );
                              },
                              onToggleStatus: () {
                                final newStatus = driver.status == DriverStatus.onShift
                                    ? DriverStatus.offDuty
                                    : DriverStatus.onShift;
                                driverProvider.setDriverStatus(driver.id, newStatus);
                              },
                              onDeactivate: () => _handleDeactivateDriver(context, driver, activeOrders, driverProvider, orderProvider),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context, {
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

  void _handleDeactivateDriver(
    BuildContext context,
    DriverEntity driver,
    List<dynamic> activeOrders,
    DriverProvider driverProvider,
    OrderProvider orderProvider,
  ) {
    if (driver.isInactive) {
      // Reactivate
      driverProvider.setDriverStatus(driver.id, DriverStatus.offDuty);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تمت إعادة تفعيل حساب السائق (${driver.name}) بنجاح ✓'),
          backgroundColor: AppColors.statusDelivered,
        ),
      );
      return;
    }

    // POLICY CHECK: Must transfer active orders before deactivation!
    if (activeOrders.isNotEmpty) {
      DriverTransferModal.show(
        context,
        driver: driver,
        activeOrders: orderProvider.getActiveOrdersForDriver(driver.id),
        availableDrivers: driverProvider.drivers,
        onConfirmTransferAndDeactivate: (targetDriver) async {
          try {
            // 1. Reassign all active orders to the target driver
            await orderProvider.reassignAllOrders(
              fromDriverId: driver.id,
              toDriverId: targetDriver.id,
              toDriverName: targetDriver.name,
            );
            // 2. Set driver status to inactive
            await driverProvider.setDriverStatus(driver.id, DriverStatus.inactive);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('تم تحويل الطلبات بنجاح وإيقاف حساب السائق (${driver.name})'),
                  backgroundColor: AppColors.statusDelivered,
                ),
              );
            }
          } catch (e) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('حدث خطأ أثناء تحويل الطلبات: $e'),
                  backgroundColor: AppColors.error,
                ),
              );
            }
          }
        },
      );
    } else {
      // No active orders, confirm deactivation directly
      ConfirmationDialog.show(
        context,
        title: 'إيقاف حساب السائق؟',
        message: 'هل أنت متأكد من رغبتك في إيقاف حساب (${driver.name})؟ لن يتمكن السائق من تسجيل الدخول أو استلام طلبات حتى تتم إعادة تفعيله.',
        confirmText: 'تأكيد الإيقاف',
        isDestructive: true,
      ).then((confirmed) {
        if (confirmed == true && context.mounted) {
          driverProvider.setDriverStatus(driver.id, DriverStatus.inactive);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('تم إيقاف حساب السائق (${driver.name}) بنجاح'),
              backgroundColor: AppColors.statusFailed,
            ),
          );
        }
      });
    }
  }
}
