import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/services/location_link_parser.dart';
import '../../../../core/services/zone_detector_service.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/map_location_picker_dialog.dart';
import '../../domain/entities/order_entity.dart';
import '../providers/order_provider.dart';

class EditOrderModal extends StatefulWidget {
  final OrderEntity order;

  const EditOrderModal({super.key, required this.order});

  static Future<void> show(BuildContext context, {required OrderEntity order}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EditOrderModal(order: order),
    );
  }

  @override
  State<EditOrderModal> createState() => _EditOrderModalState();
}

class _EditOrderModalState extends State<EditOrderModal> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  final TextEditingController _linkController = TextEditingController();
  late TextEditingController _codController;
  late TextEditingController _notesController;

  late double _lat;
  late double _lng;
  late String _zone;
  bool _isSaving = false;
  String? _linkFeedbackMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.order.customerName);
    _phoneController = TextEditingController(text: widget.order.customerPhone);
    _addressController = TextEditingController(
      text: widget.order.deliveryAddress,
    );
    _codController = TextEditingController(
      text: widget.order.codAmount.toString(),
    );
    _notesController = TextEditingController(text: widget.order.deliveryNotes);
    _lat = widget.order.destinationLat;
    _lng = widget.order.destinationLng;
    _zone = widget.order.zone;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _linkController.dispose();
    _codController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _parseAndSetFromLink() {
    final text = _linkController.text.trim();
    if (text.isEmpty) return;

    final parsed = LocationLinkParser.parseLocation(text);
    if (parsed != null) {
      final detectedZone = ZoneDetectorService.detectZone(
        latitude: parsed.latitude,
        longitude: parsed.longitude,
      );
      setState(() {
        _lat = parsed.latitude;
        _lng = parsed.longitude;
        _zone = detectedZone;
        _linkFeedbackMessage =
            'تم استخراج الإحداثيات وتحديث المنطقة تلقائياً: $detectedZone';
        if (_addressController.text.trim().isEmpty) {
          _addressController.text =
              'موقع مستخرج من الرابط (${_lat.toStringAsFixed(3)}, ${_lng.toStringAsFixed(3)})';
        }
      });
    } else {
      setState(() {
        _linkFeedbackMessage = 'تعذر استخراج الإحداثيات من هذا الرابط. يمكنك التحديد على الخريطة مباشرة.';
      });
    }
  }

  Future<void> _pickOnMap() async {
    final picked = await MapLocationPickerDialog.show(
      context,
      initialLocation: LatLng(_lat, _lng),
      title: 'تعديل موقع تسليم الطلب ${widget.order.trackingNumber}',
    );

    if (picked != null) {
      final detectedZone = ZoneDetectorService.detectZone(
        latitude: picked.latitude,
        longitude: picked.longitude,
      );
      setState(() {
        _lat = picked.latitude;
        _lng = picked.longitude;
        _zone = detectedZone;
      });
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'يرجى التأكد من ملء الحقول الإلزامية (اسم العميل، رقم الهاتف، العنوان).',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final orderProvider = context.read<OrderProvider>();
      final codParsed =
          double.tryParse(_codController.text.trim()) ?? widget.order.codAmount;
      final phone = _phoneController.text.trim();
      final name = _nameController.text.trim();
      final address = _addressController.text.trim();

      if (phone.isEmpty || name.isEmpty || address.isEmpty) {
        throw Exception('البيانات الإلزامية غير مكتملة');
      }

      final success = await orderProvider.updateOrderDetails(
        orderId: widget.order.id,
        customerName: name,
        customerPhone: phone,
        deliveryAddress: address,
        destinationLat: _lat,
        destinationLng: _lng,
        codAmount: codParsed,
        deliveryNotes: _notesController.text.trim(),
        zone: _zone,
      );

      if (!mounted) return;

      if (success) Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'تم حفظ وتحديث بيانات الطلب ${widget.order.trackingNumber} بنجاح ✓'
                : 'لم يتم حفظ التغيير. تحقق من الاتصال وحاول تاني.',
          ),
          backgroundColor: success
              ? AppColors.statusDelivered
              : const Color(0xFFD97706),
        ),
      );
    } catch (e) {
      debugPrint('Error saving order edits: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تعذر إتمام التعديل: $e. يرجى مراجعة البيانات والمحاولة مجدداً.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
      child: Form(
        key: _formKey,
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
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.edit_location_alt_rounded,
                    color: Color(0xFFD97706),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تعديل بيانات العميل والموقع',
                        style: AppTypography.titleLarge,
                      ),
                      Text(
                        'الطلب: ${widget.order.trackingNumber} ${widget.order.assignedDriverName != null ? "• السائق: ${widget.order.assignedDriverName}" : ""}',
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
            const Divider(height: 20),

            // Notice about driver notification
            if (widget.order.assignedDriverId != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: Color(0xFF2563EB),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'سيتم إرسال إشعار فوري إلى السائق (${widget.order.assignedDriverName}) فور حفظ التعديل.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF1E40AF),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Editable Fields
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Customer Name & Phone
                    CustomTextField(
                      label: 'اسم العميل',
                      controller: _nameController,
                      prefixIcon: const Icon(
                        Icons.person_outline_rounded,
                        size: 20,
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'مطلوب' : null,
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      label: 'رقم هاتف العميل',
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'مطلوب' : null,
                    ),
                    const SizedBox(height: 16),

                    // Delivery Address Section
                    Text(
                      'العنوان والموقع الجغرافي',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // 1. Text address
                    CustomTextField(
                      label: 'العنوان المكتوب',
                      controller: _addressController,
                      prefixIcon: const Icon(
                        Icons.home_work_outlined,
                        size: 20,
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'يرجى إدخال العنوان'
                          : null,
                    ),
                    const SizedBox(height: 10),

                    // 2. Link paste
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'تعديل عبر رابط جوجل ماب أو إحداثيات',
                            hint: 'رابط الخريطة أو الإحداثيات',
                            controller: _linkController,
                            prefixIcon: const Icon(
                              Icons.link_rounded,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 22),
                          child: CustomButton(
                            text: 'تطبيق الرابط',
                            icon: Icons.check_rounded,
                            height: 48,
                            onPressed: _parseAndSetFromLink,
                            variant: ButtonVariant.secondary,
                          ),
                        ),
                      ],
                    ),
                    if (_linkFeedbackMessage != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _linkFeedbackMessage!,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _linkFeedbackMessage!.contains('بنجاح')
                              ? const Color(0xFF16A34A)
                              : AppColors.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),

                    // 3. Interactive Map Picker
                    InkWell(
                      onTap: _pickOnMap,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppColors.primaryLight.withValues(
                              alpha: 0.6,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.pin_drop_rounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'تحديد الموقع بدقة على الخريطة',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    'الإحداثيات الحالية: ${_lat.toStringAsFixed(4)}, ${_lng.toStringAsFixed(4)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // COD & Notes
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'المبلغ المطلوب تحصيله (COD - ج.م)',
                            controller: _codController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            prefixIcon: const Icon(
                              Icons.payments_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    CustomTextField(
                      label: 'ملاحظات إضافية للتوصيل',
                      controller: _notesController,
                      prefixIcon: const Icon(Icons.notes_rounded, size: 20),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Submit Buttons
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    text: 'إلغاء',
                    onPressed: () => Navigator.of(context).pop(),
                    variant: ButtonVariant.outline,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: CustomButton(
                    text: 'حفظ التعديلات وإشعار السائق',
                    icon: Icons.save_rounded,
                    isLoading: _isSaving,
                    onPressed: _saveChanges,
                    variant: ButtonVariant.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
