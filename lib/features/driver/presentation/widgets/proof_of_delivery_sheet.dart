import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../orders/domain/entities/order_entity.dart';

class ProofOfDeliverySheet extends StatefulWidget {
  final OrderEntity order;
  final Future<void> Function({
    required PaymentMethod paymentMethod,
    String? podReceiptUrl,
    String? driverNotes,
  }) onConfirmDelivery;

  const ProofOfDeliverySheet({
    super.key,
    required this.order,
    required this.onConfirmDelivery,
  });

  static Future<void> show(
    BuildContext context, {
    required OrderEntity order,
    required Future<void> Function({
      required PaymentMethod paymentMethod,
      String? podReceiptUrl,
      String? driverNotes,
    }) onConfirmDelivery,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ProofOfDeliverySheet(
        order: order,
        onConfirmDelivery: onConfirmDelivery,
      ),
    );
  }

  @override
  State<ProofOfDeliverySheet> createState() => _ProofOfDeliverySheetState();
}

class _ProofOfDeliverySheetState extends State<ProofOfDeliverySheet> {
  PaymentMethod _selectedMethod = PaymentMethod.cash;
  final TextEditingController _notesController = TextEditingController();
  String? _receiptImagePath;
  bool _isSubmitting = false;

  final List<String> _quickNoteChips = const [
    'التحويل تم على رقم مختلف',
    'الزبون سيء',
    'المكان مش مظبوط',
    'تم التسليم للبواب / الأمن',
    'تم استلام المبلغ بالكامل',
    'طلب فكة كاش',
  ];

  final ImagePicker _picker = ImagePicker();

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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
              title: const Text('التقاط صورة بالكاميرا الآن'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickReceiptImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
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

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _addQuickNote(String text) {
    final current = _notesController.text.trim();
    if (current.isEmpty) {
      _notesController.text = text;
    } else if (!current.contains(text)) {
      _notesController.text = '$current • $text';
    }
  }

  Future<void> _handleConfirm() async {
    setState(() => _isSubmitting = true);
    final nav = Navigator.of(context);
    try {
      await widget.onConfirmDelivery(
        paymentMethod: _selectedMethod,
        podReceiptUrl: _receiptImagePath,
        driverNotes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      );
      if (mounted) {
        nav.pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final isDigital = _selectedMethod == PaymentMethod.instaPay || _selectedMethod == PaymentMethod.bankWallet;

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
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('إثبات وتأكيد التسليم (POD)', style: AppTypography.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'الطلب: ${order.trackingNumber} • ${order.customerName}',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
                IconButton(
                  onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const Divider(height: 20),

            // Amount summary banner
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
                      const Text('المبلغ المطلوب تحصيله:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      Text(
                        Formatters.formatCurrency(order.codAmount),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.verified_rounded, size: 16, color: Color(0xFF16A34A)),
                        SizedBox(width: 4),
                        Text('تسليم نهائي', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF15803D))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 1. Payment Method Selection
            Text('اختر طريقة الدفع المحصلة من العميل:', style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),

            Row(
              children: [
                _buildPaymentMethodOption(
                  method: PaymentMethod.cash,
                  icon: Icons.payments_rounded,
                  title: 'كاش نقدي',
                  subtitle: 'استلام في اليد',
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

            // 2. Optional Receipt Image (For InstaPay & Mobile Wallets)
            if (isDigital) ...[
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
                            Icon(Icons.receipt_long_rounded, color: AppColors.primary, size: 18),
                            SizedBox(width: 6),
                            Text(
                              'صورة إيصال التحويل (اختياري):',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF1E40AF)),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF93C5FD)),
                          ),
                          child: const Text('اختياري', style: TextStyle(fontSize: 10, color: Color(0xFF1D4ED8), fontWeight: FontWeight.bold)),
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
                                side: const BorderSide(color: Color(0xFF93C5FD)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: _showImageSourceOptions,
                              icon: const Icon(Icons.add_a_photo_outlined, size: 20, color: AppColors.primary),
                              label: const Text('إرفاق صورة إيصال التحويل (كاميرا / معرض)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary)),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF86EFAC)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 18),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'تم اختيار صورة الإيصال بنجاح',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF15803D)),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: _showImageSourceOptions,
                                  icon: const Icon(Icons.sync_rounded, size: 14),
                                  label: const Text('تغيير', style: TextStyle(fontSize: 11)),
                                ),
                                IconButton(
                                  onPressed: () => setState(() => _receiptImagePath = null),
                                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 18),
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

            // 3. Driver Delivery Notes
            Text('ملاحظة السائق على الطلب (اختياري):', style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700)),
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  onPressed: () => _addQuickNote(chipText),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),

            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'اكتب ملاحظتك هنا (مثال: تم التحويل على رقم زوجته، مكان العمارة غير واضح)',
                hintStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.surfaceBorder),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 20),

            // Confirm Button
            CustomButton(
              text: 'تأكيد التسليم وحفظ التحصيل (${Formatters.formatCurrency(order.codAmount)})',
              icon: Icons.check_circle_rounded,
              isLoading: _isSubmitting,
              onPressed: _handleConfirm,
            ),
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
            color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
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
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? AppColors.primary : const Color(0xFF1E293B),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 10,
                  color: isSelected ? const Color(0xFF2563EB) : AppColors.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
