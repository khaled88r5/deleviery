import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/whatsapp_notification_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../admin/presentation/screens/mid_shift_pickup_modal.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';
import '../../domain/entities/order_entity.dart';
import '../providers/order_provider.dart';
import '../widgets/order_status_badge.dart';
import '../widgets/order_timeline_view.dart';
import 'edit_order_modal.dart';
import 'reassign_order_dialog.dart';

class OrderDetailScreen extends StatelessWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  Widget build(BuildContext context) {
    final orderProvider = context.watch<OrderProvider>();
    final driverProvider = context.watch<DriverProvider>();

    final orderIndex = orderProvider.orders.indexWhere((o) => o.id == orderId);
    if (orderIndex == -1) {
      return Scaffold(
        appBar: AppBar(title: const Text('تفاصيل الطلب')),
        body: const Center(child: Text('الطلب غير موجود')),
      );
    }
    final order = orderProvider.orders[orderIndex];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(order.trackingNumber),
        actions: [
          IconButton(
            tooltip: 'تعديل بيانات العميل والموقع',
            icon: const Icon(Icons.edit_location_alt_rounded, color: AppColors.primary),
            onPressed: () => EditOrderModal.show(context, order: order),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: OrderStatusBadge(status: order.status)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Quick Actions Card
            CustomCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: CustomButton(
                          text: 'الملاحة بالخريطة',
                          icon: Icons.navigation_rounded,
                          onPressed: () {
                            NavigationService.openGoogleMapsNavigation(
                              destinationLat: order.destinationLat,
                              destinationLng: order.destinationLng,
                              destinationLabel: order.deliveryAddress,
                            );
                          },
                          variant: ButtonVariant.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomButton(
                          text: 'اتصال بالعميل',
                          icon: Icons.phone_rounded,
                          onPressed: () => NavigationService.callPhoneNumber(order.customerPhone),
                          variant: ButtonVariant.outline,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: CustomButton(
                          text: 'إشعار واتساب',
                          icon: Icons.chat_rounded,
                          backgroundColor: const Color(0xFF16A34A),
                          textColor: Colors.white,
                          variant: ButtonVariant.primary,
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final hubPos = const LatLng(30.0444, 31.2357);
                            final custPos = LatLng(order.destinationLat, order.destinationLng);
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('جاري فتح واتساب مع حساب المسافة ووقت الوصول...'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                            final result = await sl<WhatsAppNotificationService>().notifyCustomerViaWhatsApp(
                              recipientPhone: order.customerPhone,
                              orderNumber: order.trackingNumber,
                              driverLocation: hubPos,
                              customerLocation: custPos,
                            );
                            if (!result.success) {
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(result.errorMessage ?? 'تعذر فتح تطبيق واتساب'),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomButton(
                          text: 'تحديث الحالة',
                          icon: Icons.published_with_changes_rounded,
                          variant: ButtonVariant.secondary,
                          onPressed: () => _showAdminStatusDialog(context, order, orderProvider),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Delivery Status Timeline
            CustomCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('مراحل التوصيل', style: AppTypography.titleMedium),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          order.zone,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  OrderTimelineView(order: order),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Customer & Delivery Address Card
            CustomCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('بيانات العميل', style: AppTypography.titleMedium),
                  const Divider(height: 20),
                  _buildDetailRow(
                    icon: Icons.person_outline_rounded,
                    label: 'اسم العميل',
                    value: order.customerName,
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    icon: Icons.phone_outlined,
                    label: 'رقم الهاتف',
                    value: order.customerPhone,
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    icon: Icons.location_on_outlined,
                    label: 'عنوان التوصيل',
                    value: order.deliveryAddress,
                  ),
                  if (order.deliveryNotes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      icon: Icons.note_alt_outlined,
                      label: 'ملاحظات التوصيل',
                      value: order.deliveryNotes,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Package & Payment Card
            CustomCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('بيانات الشحنة والتحصيل', style: AppTypography.titleMedium),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDetailRow(
                          icon: Icons.inventory_2_outlined,
                          label: 'المحتويات',
                          value: order.packageDescription,
                        ),
                      ),
                      Expanded(
                        child: _buildDetailRow(
                          icon: Icons.scale_outlined,
                          label: 'الوزن',
                          value: '${order.packageWeightKg} كجم',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDetailRow(
                          icon: Icons.payments_outlined,
                          label: 'طريقة الدفع',
                          value: order.codAmount > 0 ? 'دفع عند الاستلام (COD)' : 'مدفوع مسبقاً',
                        ),
                      ),
                      Expanded(
                        child: _buildDetailRow(
                          icon: Icons.monetization_on_outlined,
                          label: 'مبلغ التحصيل',
                          value: order.codAmount > 0 ? Formatters.formatCurrency(order.codAmount) : '0.00 ج.م',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Assigned Driver Card
            CustomCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('السائق المسؤول', style: AppTypography.titleMedium),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (order.isPending) ...[
                            CustomButton(
                              text: 'استلام من المركز',
                              icon: Icons.transfer_within_a_station_rounded,
                              variant: ButtonVariant.secondary,
                              height: 36,
                              onPressed: () {
                                MidShiftPickupModal.show(context, order: order);
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                          CustomButton(
                            text: order.assignedDriverId == null ? 'إسناد' : 'تغيير السائق',
                            icon: Icons.swap_horiz_rounded,
                            variant: ButtonVariant.ghost,
                            height: 36,
                            onPressed: () {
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
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  if (order.assignedDriverName != null)
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.primarySoft,
                          child: const Icon(Icons.person_rounded, color: AppColors.primary),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.assignedDriverName!,
                                style: AppTypography.titleSmall.copyWith(fontSize: 15),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'كود السائق: ${order.assignedDriverId}',
                                style: AppTypography.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, color: AppColors.statusPending),
                          const SizedBox(width: 8),
                          Text(
                            'الطلب قيد الانتظار ولم يتم إسناده لسائق بعد.',
                            style: AppTypography.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Proof of Delivery (POD) & Collections Card (if delivered)
            if (order.isDelivered) ...[
              CustomCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.verified_rounded, color: Color(0xFF16A34A), size: 20),
                        const SizedBox(width: 8),
                        Text('تقرير إثبات التسليم والتحصيل (POD)', style: AppTypography.titleMedium.copyWith(color: const Color(0xFF15803D))),
                      ],
                    ),
                    const Divider(height: 20),
                    _buildDetailRow(
                      icon: Icons.payments_rounded,
                      label: 'طريقة التحصيل والدفع',
                      value: order.paymentMethodArabicLabel,
                    ),
                    if (order.driverNotes != null && order.driverNotes!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        icon: Icons.comment_rounded,
                        label: 'ملاحظة السائق المسجلة عند التسليم',
                        value: order.driverNotes!,
                      ),
                    ],
                    if (order.podReceiptUrl != null) ...[
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        icon: Icons.receipt_long_rounded,
                        label: 'مستند إيصال التحويل الرقمي',
                        value: 'تم إرفاق إيصال الدفع (${order.podReceiptUrl})',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showAdminStatusDialog(BuildContext context, OrderEntity order, OrderProvider orderProvider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('تغيير حالة الطلب إدارياً', style: AppTypography.titleLarge),
              const SizedBox(height: 4),
              Text('${order.trackingNumber} • الحالة الحالية: ${order.status.name}', style: AppTypography.bodySmall),
              const Divider(height: 20),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.statusDeliveredBg, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.check_circle_rounded, color: AppColors.statusDelivered),
                ),
                title: const Text('تسجيل كـ تم التوصيل (Delivered)', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('تأكيد تسليم الطلب وتحصيل القيمة'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final ok = await orderProvider.updateOrderStatus(
                    order.id,
                    OrderStatus.delivered,
                    paymentMethod: PaymentMethod.cash,
                  );
                  if (ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تم تحديث حالة الطلب ${order.trackingNumber} إلى: تم التوصيل'),
                        backgroundColor: AppColors.statusDelivered,
                      ),
                    );
                  }
                },
              ),
              const Divider(height: 12),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.statusPickedUpBg, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.local_shipping_rounded, color: AppColors.statusPickedUp),
                ),
                title: const Text('تسجيل كـ قيد التوصيل (In Transit)', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('استلام الطرد وهو الآن مع السائق في الطريق'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final ok = await orderProvider.updateOrderStatus(order.id, OrderStatus.pickedUp);
                  if (ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تم تحديث حالة الطلب ${order.trackingNumber} إلى: قيد التوصيل'),
                        backgroundColor: AppColors.statusPickedUp,
                      ),
                    );
                  }
                },
              ),
              const Divider(height: 12),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.statusFailedBg, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.error_outline_rounded, color: AppColors.statusFailed),
                ),
                title: const Text('تسجيل كـ تعذر التسليم (Failed)', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.statusFailed)),
                subtitle: const Text('العميل رفض الاستلام أو العنوان غير صحيح'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final ok = await orderProvider.updateOrderStatus(
                    order.id,
                    OrderStatus.failed,
                    failureReason: 'تم الإلغاء أو تعذر التسليم بقرار الإدارة',
                  );
                  if (ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تم تسجيل الطلب ${order.trackingNumber} كـ تعذر التوصيل'),
                        backgroundColor: AppColors.statusFailed,
                      ),
                    );
                  }
                },
              ),
              const Divider(height: 12),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.statusPendingBg, borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.schedule_rounded, color: AppColors.statusPending),
                ),
                title: const Text('إعادة للانتظار (Pending)', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('إلغاء التعيين وإعادة الطلب لقائمة التوزيع'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final ok = await orderProvider.updateOrderStatus(order.id, OrderStatus.pending);
                  if (ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('تمت إعادة الطلب ${order.trackingNumber} لقائمة الانتظار'),
                        backgroundColor: AppColors.statusPending,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    Widget? trailing,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted)),
              const SizedBox(height: 2),
              Text(value, style: AppTypography.bodyLarge.copyWith(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
