import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../orders/presentation/widgets/order_status_badge.dart';
import '../providers/driver_shift_provider.dart';
import '../widgets/delivery_status_action_sheet.dart';
import '../widgets/shift_status_card.dart';
import 'driver_order_detail_screen.dart';

class DriverDashboardScreen extends StatelessWidget {
  final VoidCallback onNavigateToOrders;
  final VoidCallback onNavigateToMap;

  const DriverDashboardScreen({
    super.key,
    required this.onNavigateToOrders,
    required this.onNavigateToMap,
  });

  @override
  Widget build(BuildContext context) {
    final shift = context.watch<DriverShiftProvider>();
    final myActiveOrders = shift.myActiveOrders;
    final nextDelivery = myActiveOrders.isNotEmpty ? myActiveOrders.first : null;

    final totalCodToCollect = myActiveOrders.fold(0.0, (sum, o) => sum + o.codAmount);
    final deliveredTodayCount = shift.myCompletedOrders.length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Shift Status Card
            const ShiftStatusCard(),
            const SizedBox(height: 16),

            // 2. Current Priority Delivery (Visually Prominent Primary Card)
            if (nextDelivery != null) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: AppColors.floatingShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'الأولوية الحالية • #${nextDelivery.id}',
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (nextDelivery.codAmount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'COD ${Formatters.formatCurrency(nextDelivery.codAmount)}',
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.successContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'مدفوع مسبقاً',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSuccessContainer,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    Text(
                      nextDelivery.customerName,
                      style: GoogleFonts.cairo(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      nextDelivery.deliveryAddress,
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.9),
                        height: 1.4,
                      ),
                    ),
                    if (nextDelivery.deliveryNotes.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'ملاحظة: ${nextDelivery.deliveryNotes}',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 12,
                          color: AppColors.onPrimaryContainer,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Action buttons grid
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryContainer,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: onNavigateToMap,
                            icon: const Icon(Icons.directions_rounded, size: 18),
                            label: Text(
                              'الموقع',
                              style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryContainer,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () => NavigationService.callPhoneNumber(nextDelivery.customerPhone),
                            icon: const Icon(Icons.call_rounded, size: 18),
                            label: Text(
                              'اتصال',
                              style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primary,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () {
                              DeliveryStatusActionSheet.show(
                                context,
                                order: nextDelivery,
                                onMarkPickedUp: () => shift.markOrderPickedUp(nextDelivery.id),
                                onMarkDelivered: () => shift.markOrderDelivered(nextDelivery.id),
                                onMarkFailed: (reason) => shift.markOrderFailed(nextDelivery.id, reason),
                                onMarkDeliveredWithPod: ({required paymentMethod, podReceiptUrl, driverNotes}) =>
                                    shift.markOrderDelivered(
                                  nextDelivery.id,
                                  paymentMethod: paymentMethod,
                                  podReceiptUrl: podReceiptUrl,
                                  driverNotes: driverNotes,
                                ),
                              );
                            },
                            icon: const Icon(Icons.edit_note_rounded, size: 18),
                            label: Text(
                              'تحديث',
                              style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // 3. Driver KPIs (Grid 2x2)
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.6,
              children: [
                _buildKpiCard(
                  title: 'الشحنات النشطة',
                  value: myActiveOrders.length.toString(),
                  valueColor: AppColors.primary,
                  onTap: onNavigateToOrders,
                ),
                _buildKpiCard(
                  title: 'التسليمات المكتملة',
                  value: deliveredTodayCount.toString(),
                  valueColor: AppColors.success,
                  onTap: onNavigateToOrders,
                ),
                _buildKpiCard(
                  title: 'المبلغ المطلوب تحصيله',
                  value: Formatters.formatCurrency(totalCodToCollect),
                  valueColor: AppColors.textPrimary,
                  onTap: onNavigateToOrders,
                ),
                _buildKpiCard(
                  title: 'التقييم وإجمالي التوصيلات',
                  value: '4.9 ★ (${shift.driver?.totalDeliveriesCompleted ?? 142})',
                  valueColor: AppColors.warning,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 4. Assigned Orders Quick List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'الطلبات المسندة الآن',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton(
                  onPressed: onNavigateToOrders,
                  child: Text(
                    'عرض الكل',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (myActiveOrders.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.surfaceBorder, width: 1),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 36, color: AppColors.success),
                    const SizedBox(height: 8),
                    Text(
                      'لا توجد طلبات معلقة حالياً!',
                      style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      'أنت جاهز لاستلام شحنات جديدة من مركز التوزيع.',
                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              )
            else
              ...myActiveOrders.map((order) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.surfaceBorder, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '#${order.id}',
                            style: GoogleFonts.sourceCodePro(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),
                          OrderStatusBadge(status: order.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${order.customerName} — ${Formatters.formatCurrency(order.codAmount)}',
                        style: GoogleFonts.cairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        order.deliveryAddress,
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (context) => DriverOrderDetailScreen(order: order),
                                  ),
                                );
                              },
                              child: Text(
                                'التفاصيل والتحديث',
                                style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                            ),
                            onPressed: () => NavigationService.callPhoneNumber(order.customerPhone),
                            child: Text(
                              'اتصال',
                              style: GoogleFonts.ibmPlexSansArabic(fontSize: 12, fontWeight: FontWeight.w600),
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
    );
  }

  Widget _buildKpiCard({
    required String title,
    required String value,
    required Color valueColor,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.surfaceBorder, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: GoogleFonts.cairo(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
