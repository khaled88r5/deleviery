import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/whatsapp_notification_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../providers/driver_shift_provider.dart';

class DeliveryStatusActionSheet extends StatefulWidget {
  final OrderEntity order;
  final Future<bool> Function() onMarkPickedUp;
  final Future<bool> Function() onMarkDelivered;
  final Future<bool> Function(String reason) onMarkFailed;
  final Future<bool> Function({
    required PaymentMethod paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
  })?
  onMarkDeliveredWithPod;

  const DeliveryStatusActionSheet({
    super.key,
    required this.order,
    required this.onMarkPickedUp,
    required this.onMarkDelivered,
    required this.onMarkFailed,
    this.onMarkDeliveredWithPod,
  });

  static Future<void> show(
    BuildContext context, {
    required OrderEntity order,
    required Future<bool> Function() onMarkPickedUp,
    required Future<bool> Function() onMarkDelivered,
    required Future<bool> Function(String reason) onMarkFailed,
    Future<bool> Function({
      required PaymentMethod paymentMethod,
      String? podReceiptUrl,
      String? driverNotes,
    })?
    onMarkDeliveredWithPod,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DeliveryStatusActionSheet(
        order: order,
        onMarkPickedUp: onMarkPickedUp,
        onMarkDelivered: onMarkDelivered,
        onMarkFailed: onMarkFailed,
        onMarkDeliveredWithPod: onMarkDeliveredWithPod,
      ),
    );
  }

  @override
  State<DeliveryStatusActionSheet> createState() =>
      _DeliveryStatusActionSheetState();
}

class _DeliveryStatusActionSheetState extends State<DeliveryStatusActionSheet> {
  bool _isLoading = false;
  bool _isFailing = false;
  bool _isDelivering = false;

  // Failure state
  String _selectedReason = 'Customer unreachable after 3 call attempts';
  final TextEditingController _customReasonCtrl = TextEditingController();

  final List<String> _failureReasons = const [
    'Customer unreachable after 3 call attempts',
    'Incorrect or incomplete delivery address',
    'Customer requested delivery reschedule',
    'Building security / gate access restricted',
    'Other reason (specified below)',
  ];

  // POD Delivery state
  PaymentMethod _selectedMethod = PaymentMethod.cash;
  final TextEditingController _notesCtrl = TextEditingController();
  String? _receiptImagePath;
  final ImagePicker _picker = ImagePicker();

  final List<String> _quickNoteChips = const [
    'التحويل تم على رقم مختلف',
    'الزبون سيء',
    'المكان مش مظبوط',
    'تم التسليم للبواب / الأمن',
    'تم استلام المبلغ بالكامل',
    'طلب فكة كاش',
  ];

  @override
  void dispose() {
    _customReasonCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _addQuickNote(String text) {
    final current = _notesCtrl.text.trim();
    if (current.isEmpty) {
      _notesCtrl.text = text;
    } else if (!current.contains(text)) {
      _notesCtrl.text = '$current • $text';
    }
  }

  Future<void> _pickReceiptImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _receiptImagePath = picked.path;
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذر الوصول إلى الصور أو الكاميرا'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showImageSourceOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(
                Icons.camera_alt_rounded,
                color: AppColors.primary,
              ),
              title: const Text('التقاط صورة بالكاميرا الآن'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickReceiptImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library_rounded,
                color: AppColors.primary,
              ),
              title: const Text('اختيار لقطة شاشة من المعرض'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickReceiptImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelivery(DriverShiftProvider shift) async {
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isLoading = true);

    try {
      final ok =
          await (widget.onMarkDeliveredWithPod?.call(
                paymentMethod: _selectedMethod,
                podReceiptUrl: _receiptImagePath,
                driverNotes: _notesCtrl.text.trim().isEmpty
                    ? null
                    : _notesCtrl.text.trim(),
              ) ??
              shift.markOrderDelivered(
                widget.order.id,
                paymentMethod: _selectedMethod,
                podReceiptUrl: _receiptImagePath,
                driverNotes: _notesCtrl.text.trim().isEmpty
                    ? null
                    : _notesCtrl.text.trim(),
              ));
      if (!ok) throw StateError(shift.statusError ?? 'لم يتأكد حفظ التسليم.');

      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'تم تأكيد تسليم الطلب ${widget.order.trackingNumber} بنجاح!',
            ),
            backgroundColor: AppColors.statusDelivered,
          ),
        );
        nav.pop();
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('حدث خطأ أثناء حفظ حالة التسليم: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final shift = context.watch<DriverShiftProvider>();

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
      child: SingleChildScrollView(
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
            const SizedBox(height: 16),

            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    if (_isFailing || _isDelivering)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => setState(() {
                          _isFailing = false;
                          _isDelivering = false;
                        }),
                      ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isDelivering
                              ? 'إثبات وتأكيد التسليم (POD)'
                              : (_isFailing
                                    ? 'إبلاغ عن تعذر التسليم'
                                    : 'تحديث حالة الشحنة'),
                          style: AppTypography.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${order.trackingNumber} • ${order.customerName}',
                          style: AppTypography.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const Divider(height: 20),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 36),
                child: Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('جاري تحديث وتأكيد حالة الطلب في النظام...'),
                    ],
                  ),
                ),
              )
            else if (_isDelivering) ...[
              // --- POD FORM IN-PLACE ---
              // Amount summary
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'المبلغ المطلوب تحصيله:',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          Formatters.formatCurrency(order.codAmount),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: Color(0xFF16A34A),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'تسليم نهائي',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF15803D),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Payment Method Selection
              Text(
                'اختر طريقة الدفع المحصلة:',
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  _buildPaymentMethodOption(
                    method: PaymentMethod.cash,
                    icon: Icons.payments_rounded,
                    title: 'كاش نقدي',
                    subtitle: 'استلام باليد',
                  ),
                  const SizedBox(width: 8),
                  _buildPaymentMethodOption(
                    method: PaymentMethod.instaPay,
                    icon: Icons.send_to_mobile_rounded,
                    title: 'إنستاباي',
                    subtitle: 'تحويل لحظي',
                  ),
                  const SizedBox(width: 8),
                  _buildPaymentMethodOption(
                    method: PaymentMethod.bankWallet,
                    icon: Icons.account_balance_wallet_rounded,
                    title: 'محفظة بنكية',
                    subtitle: 'فودافون/محافظ',
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Optional Receipt Image for Digital Transfers
              if (_selectedMethod == PaymentMethod.instaPay ||
                  _selectedMethod == PaymentMethod.bankWallet) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.receipt_long_rounded,
                                color: AppColors.primary,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'صورة إيصال التحويل (اختياري):',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Color(0xFF1E40AF),
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFF93C5FD),
                              ),
                            ),
                            child: const Text(
                              'اختياري',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFF1D4ED8),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      if (_receiptImagePath == null) ...[
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: Color(0xFF93C5FD),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: _showImageSourceOptions,
                                icon: const Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 20,
                                  color: AppColors.primary,
                                ),
                                label: const Text(
                                  'إرفاق صورة إيصال التحويل (كاميرا / معرض)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFF86EFAC),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: Color(0xFF16A34A),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'تم اختيار صورة الإيصال بنجاح',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: _showImageSourceOptions,
                                    icon: const Icon(
                                      Icons.sync_rounded,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'تغيير',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => setState(
                                      () => _receiptImagePath = null,
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      color: AppColors.error,
                                      size: 18,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (File(_receiptImagePath!).existsSync())
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  File(_receiptImagePath!),
                                  height: 110,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Driver Delivery Notes
              Text(
                'ملاحظة السائق على الطلب (اختياري):',
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'ملاحظات تشغيلية (التحويل تم على رقم مختلف، الزبون سيء، المكان مش مظبوط، إلخ)',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),

              // Quick Chips
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _quickNoteChips.map((chipText) {
                  return ActionChip(
                    label: Text(chipText, style: const TextStyle(fontSize: 11)),
                    backgroundColor: const Color(0xFFF1F5F9),
                    onPressed: () => _addQuickNote(chipText),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),

              // Notes Text Field
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'اكتب ملاحظتك على التوصيل أو اضغط على الاقتراحات أعلاه...',
                  hintStyle: const TextStyle(fontSize: 12),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: AppColors.surfaceBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      color: AppColors.surfaceBorder,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Confirm Delivery Action Button
              CustomButton(
                text: 'تأكيد واستلام المبلغ وإنهاء التوصيل',
                icon: Icons.check_circle_rounded,
                variant: ButtonVariant.primary,
                height: 50,
                onPressed: () => _confirmDelivery(shift),
              ),
            ] else if (!_isFailing) ...[
              // --- MAIN STATUS SELECTION MENU ---
              if (order.isAssigned) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.statusPickedUpBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.local_shipping_rounded,
                      color: AppColors.statusPickedUp,
                    ),
                  ),
                  title: const Text(
                    'استلام الشحنة وبدء التوصيل (In Transit)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'تأكيد استلام الطرد من التاجر أو المركز',
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                  ),
                  onTap: () async {
                    final navigator = Navigator.of(context);
                    final messenger = ScaffoldMessenger.of(context);
                    setState(() => _isLoading = true);
                    try {
                      if (!await widget.onMarkPickedUp()) {
                        throw StateError('لم يتأكد حفظ الاستلام.');
                      }
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              'الطلب ${order.trackingNumber} الآن قيد التوصيل مع السائق ✓',
                            ),
                            backgroundColor: AppColors.statusPickedUp,
                          ),
                        );
                        navigator.pop();
                      }
                    } catch (e) {
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('حدث خطأ أثناء استلام الشحنة: $e'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _isLoading = false);
                    }
                  },
                ),
                const Divider(),
              ],

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.statusDeliveredBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.statusDelivered,
                  ),
                ),
                title: const Text(
                  'تسجيل تسليم الطلب (POD)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  order.codAmount > 0
                      ? 'اختيار طريقة الدفع: كاش أو إنستاباي أو محفظة (${Formatters.formatCurrency(order.codAmount)})'
                      : 'تأكيد استلام العميل للشحنة وإثبات التسليم',
                ),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                onTap: () {
                  setState(() => _isDelivering = true);
                },
              ),
              const Divider(),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.statusFailedBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.statusFailed,
                  ),
                ),
                title: const Text(
                  'إبلاغ عن مشكلة / تعذر التسليم (Failed)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.statusFailed,
                  ),
                ),
                subtitle: const Text('العميل لا يرد، العنوان غير صحيح، إلخ'),
                trailing: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: AppColors.statusFailed,
                ),
                onTap: () => setState(() => _isFailing = true),
              ),
              const Divider(),

              // WhatsApp Notification
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.chat_rounded,
                    color: Color(0xFF16A34A),
                  ),
                ),
                title: const Text(
                  'إشعار العميل عبر واتساب',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF16A34A),
                  ),
                ),
                subtitle: const Text(
                  'إرسال وقت الوصول المتوقع ورقم الطلب بالعربية',
                ),
                trailing: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: Color(0xFF16A34A),
                ),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text(
                        'جاري حساب وقت الوصول والمسافة وإرسال رسالة الواتساب...',
                      ),
                      duration: Duration(seconds: 2),
                    ),
                  );
                  final driverPos = await shift.getFreshestLocation();
                  final custPos = LatLng(
                    order.destinationLat,
                    order.destinationLng,
                  );
                  final result = await sl<WhatsAppNotificationService>()
                      .notifyCustomerViaWhatsApp(
                        recipientPhone: order.customerPhone,
                        orderNumber: order.trackingNumber,
                        driverLocation: driverPos,
                        customerLocation: custPos,
                      );
                  if (!result.success && mounted) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          result.errorMessage ??
                              'تعذر فتح تطبيق واتساب على الجهاز',
                        ),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                },
              ),
            ] else ...[
              // --- FAILURE REASON SELECTION FORM ---
              Text(
                'حدد سبب تعذر التسليم:',
                style: AppTypography.titleSmall.copyWith(
                  color: AppColors.statusFailed,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),

              ...List.generate(_failureReasons.length, (index) {
                final reason = _failureReasons[index];
                return RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: reason,
                  groupValue: _selectedReason,
                  title: Text(reason, style: AppTypography.bodyMedium),
                  onChanged: (val) => setState(() => _selectedReason = val!),
                  activeColor: AppColors.statusFailed,
                );
              }),

              if (_selectedReason.contains('Other')) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _customReasonCtrl,
                  decoration: const InputDecoration(
                    labelText: 'توضيح سبب الفشل بالتفصيل',
                    hintText:
                        'اكتب المشكلة التي واجهتك مع العميل أو العنوان...',
                  ),
                ),
              ],
              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(
                    child: CustomButton(
                      text: 'رجوع',
                      variant: ButtonVariant.outline,
                      onPressed: () => setState(() => _isFailing = false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CustomButton(
                      text: 'تأكيد تعذر التسليم',
                      variant: ButtonVariant.danger,
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        final messenger = ScaffoldMessenger.of(context);
                        setState(() => _isLoading = true);
                        try {
                          final reason = _selectedReason.contains('Other')
                              ? (_customReasonCtrl.text.isNotEmpty
                                    ? _customReasonCtrl.text.trim()
                                    : 'سبب غير محدد')
                              : _selectedReason;
                          if (!await widget.onMarkFailed(reason)) {
                            throw StateError('لم يتأكد حفظ الحالة.');
                          }
                          if (mounted) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'تم تسجيل تعذر تسليم الطلب ${order.trackingNumber} بنجاح',
                                ),
                                backgroundColor: AppColors.statusFailed,
                              ),
                            );
                            navigator.pop();
                          }
                        } catch (e) {
                          if (mounted) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'حدث خطأ أثناء تسجيل تعذر التسليم: $e',
                                ),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _isLoading = false);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodOption({
    required PaymentMethod method,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _selectedMethod == method;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedMethod = method),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primarySoft : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.surfaceBorder,
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected ? AppColors.primary : AppColors.textSecondary,
                size: 24,
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  color: isSelected ? AppColors.primary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
