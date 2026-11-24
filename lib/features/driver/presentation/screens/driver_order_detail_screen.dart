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
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/providers/order_provider.dart';
import '../../../orders/presentation/widgets/order_status_badge.dart';
import '../../../orders/presentation/widgets/order_timeline_view.dart';
import '../providers/driver_shift_provider.dart';
import '../widgets/delivery_status_action_sheet.dart';

class DriverOrderDetailScreen extends StatelessWidget {
  final OrderEntity order;

  const DriverOrderDetailScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final shift = context.watch<DriverShiftProvider>();
    final orderProvider = context.watch<OrderProvider>();

    // Fetch freshest order instance
    final currentOrder = orderProvider.orders.firstWhere(
      (o) => o.id == order.id,
      orElse: () => order,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(currentOrder.trackingNumber),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: OrderStatusBadge(status: currentOrder.status)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Prominent Navigation & Delivery Card
            CustomCard(
              padding: const EdgeInsets.all(18),
              backgroundColor: AppColors.surfaceLightBlue,
              border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.navigation_rounded, color: AppColors.primary, size: 24),
                      const SizedBox(width: 10),
                      Text('الملاحة وعنوان التسليم', style: AppTypography.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    currentOrder.deliveryAddress,
                    style: AppTypography.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: CustomButton(
                          text: 'فتح الخريطة',
                          icon: Icons.navigation_rounded,
                          onPressed: () => shift.navigateToOrder(currentOrder),
                          variant: ButtonVariant.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: CustomButton(
                          text: 'اتصال بالعميل',
                          icon: Icons.phone_rounded,
                          onPressed: () => shift.callCustomer(currentOrder.customerPhone),
                          variant: ButtonVariant.outline,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CustomButton(
                    text: 'إشعار العميل عبر واتساب (مع المسافة والوقت)',
                    icon: Icons.chat_rounded,
                    backgroundColor: const Color(0xFF16A34A),
                    textColor: Colors.white,
                    variant: ButtonVariant.primary,
                    width: double.infinity,
                    onPressed: () async {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('جاري حساب موقعك الحالي والمسافة لفتح واتساب...'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                      final driverPos = await shift.getFreshestLocation();
                      final custPos = LatLng(currentOrder.destinationLat, currentOrder.destinationLng);
                      final result = await sl<WhatsAppNotificationService>().notifyCustomerViaWhatsApp(
                        recipientPhone: currentOrder.customerPhone,
                        orderNumber: currentOrder.trackingNumber,
                        driverLocation: driverPos,
                        customerLocation: custPos,
                      );
                      if (!result.success && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(result.errorMessage ?? 'تعذر فتح تطبيق واتساب'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Cash Collection Warning if COD
            if (currentOrder.codAmount > 0) ...[
              CustomCard(
                padding: const EdgeInsets.all(16),
                backgroundColor: const Color(0xFFFEF3C7).withValues(alpha: 0.6),
                border: Border.all(color: const Color(0xFFFDE68A)),
                child: Row(
                  children: [
                    const Icon(Icons.payments_rounded, color: Color(0xFFD97706), size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'تحصيل نقدي مطلوب (COD)',
                            style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF92400E)),
                          ),
                          Text(
                            'يرجى تحصيل ${Formatters.formatCurrency(currentOrder.codAmount)} نقداً أو تحويل إلكتروني عند التسليم.',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Customer Details Card
            CustomCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('بيانات العميل', style: AppTypography.titleMedium),
                  const Divider(height: 20),
                  _buildDetailRow(
                    icon: Icons.person_rounded,
                    label: 'اسم المستلم',
                    value: currentOrder.customerName,
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    icon: Icons.phone_rounded,
                    label: 'رقم الهاتف',
                    value: currentOrder.customerPhone,
                  ),
                  if (currentOrder.deliveryNotes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildDetailRow(
                      icon: Icons.notes_rounded,
                      label: 'ملاحظات التوصيل والعنوان',
                      value: currentOrder.deliveryNotes,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Package Details Card
            CustomCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('تفاصيل الشحنة', style: AppTypography.titleMedium),
                  const Divider(height: 20),
                  _buildDetailRow(
                    icon: Icons.inventory_2_rounded,
                    label: 'المحتويات',
                    value: currentOrder.packageDescription,
                  ),
                  const SizedBox(height: 12),
                  _buildDetailRow(
                    icon: Icons.scale_rounded,
                    label: 'الوزن',
                    value: '${currentOrder.packageWeightKg} كجم',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Proof of Delivery (POD) Details (if delivered)
            if (currentOrder.isDelivered) ...[
              CustomCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.verified_rounded, color: Color(0xFF16A34A), size: 20),
                        const SizedBox(width: 8),
                        Text('إثبات التسليم والتحصيل (POD)', style: AppTypography.titleMedium.copyWith(color: const Color(0xFF15803D))),
                      ],
                    ),
                    const Divider(height: 20),
                    _buildDetailRow(
                      icon: Icons.payments_rounded,
                      label: 'طريقة الدفع',
                      value: currentOrder.paymentMethodArabicLabel,
                    ),
                    if (currentOrder.driverNotes != null && currentOrder.driverNotes!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        icon: Icons.comment_rounded,
                        label: 'ملاحظة السائق عند التسليم',
                        value: currentOrder.driverNotes!,
                      ),
                    ],
                    if (currentOrder.podReceiptUrl != null) ...[
                      const SizedBox(height: 12),
                      _buildDetailRow(
                        icon: Icons.receipt_long_rounded,
                        label: 'إيصال التحويل الرقمي',
                        value: 'تم إرفاق صورة إيصال التحويل ✓',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Order Timeline
            CustomCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('مراحل توصيل الطلب', style: AppTypography.titleMedium),
                  const Divider(height: 20),
                  OrderTimelineView(order: currentOrder),
                ],
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: AppColors.floatingShadow,
          border: const Border(top: BorderSide(color: AppColors.surfaceBorder)),
        ),
        child: SafeArea(
          child: CustomButton(
            text: currentOrder.isDelivered
                ? 'تم تسليم الطلب بنجاح ✓'
                : (currentOrder.isFailed ? 'تعذر تسليم الطلب' : 'تحديث حالة التوصيل والتسليم'),
            icon: currentOrder.isDelivered ? Icons.check_circle_rounded : Icons.edit_note_rounded,
            height: 48,
            isLoading: shift.isUpdatingStatus,
            variant: currentOrder.isDelivered ? ButtonVariant.secondary : ButtonVariant.primary,
            onPressed: currentOrder.isDelivered
                ? null
                : () {
                    DeliveryStatusActionSheet.show(
                      context,
                      order: currentOrder,
                      onMarkPickedUp: () async {
                        final ok = await shift.markOrderPickedUp(currentOrder.id);
                        if (ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Order ${currentOrder.trackingNumber} is now In Transit'),
                              backgroundColor: AppColors.statusPickedUp,
                            ),
                          );
                        }
                      },
                      onMarkDelivered: () async {
                        await shift.markOrderDelivered(currentOrder.id);
                      },
                      onMarkDeliveredWithPod: ({
                        required PaymentMethod paymentMethod,
                        String? podReceiptUrl,
                        String? driverNotes,
                      }) async {
                        final ok = await shift.markOrderDelivered(
                          currentOrder.id,
                          paymentMethod: paymentMethod,
                          podReceiptUrl: podReceiptUrl,
                          driverNotes: driverNotes,
                        );
                        if (ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('تم تأكيد تسليم ${currentOrder.trackingNumber} بنجاح (${currentOrder.paymentMethodArabicLabel})!'),
                              backgroundColor: AppColors.statusDelivered,
                            ),
                          );
                        }
                      },
                      onMarkFailed: (reason) async {
                        final ok = await shift.markOrderFailed(currentOrder.id, reason);
                        if (ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Order ${currentOrder.trackingNumber} marked as Failed'),
                              backgroundColor: AppColors.statusFailed,
                            ),
                          );
                        }
                      },
                    );
                  },
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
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
      ],
    );
  }
}
