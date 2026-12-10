import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/services/location_link_parser.dart';
import '../../../../core/services/zone_detector_service.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/map_location_picker_dialog.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';
import '../../data/models/order_model.dart';
import '../../domain/entities/order_entity.dart';
import '../providers/order_provider.dart';

class CreateOrderModal extends StatefulWidget {
  const CreateOrderModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const CreateOrderModal(),
    );
  }

  @override
  State<CreateOrderModal> createState() => _CreateOrderModalState();
}

class _CreateOrderModalState extends State<CreateOrderModal> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _trackingController;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _linkController = TextEditingController();
  final TextEditingController _codController = TextEditingController(
    text: '0.0',
  );
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _descController = TextEditingController(
    text: 'طرد قياسي',
  );

  double _lat = 30.0444;
  double _lng = 31.2357;
  String _selectedZone = 'Cairo - Central & Giza';
  bool _showManualZoneOverride = false;
  String? _selectedDriverId;
  bool _isSubmitting = false;
  String? _linkFeedbackMessage;

  final List<String> _zones = ZoneDetectorService.allZoneNames;

  @override
  void initState() {
    super.initState();
    final randomSuffix = (DateTime.now().millisecondsSinceEpoch % 1000)
        .toString()
        .padLeft(3, '0');
    _trackingController = TextEditingController(
      text: 'TRK-2026-CAI-$randomSuffix',
    );
    _selectedZone = ZoneDetectorService.detectZone(
      latitude: _lat,
      longitude: _lng,
    );
  }

  @override
  void dispose() {
    _trackingController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _linkController.dispose();
    _codController.dispose();
    _notesController.dispose();
    _descController.dispose();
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
        _selectedZone = detectedZone;
        _linkFeedbackMessage =
            'تم استخراج الإحداثيات وتحديد المنطقة تلقائياً: $detectedZone';
        if (_addressController.text.trim().isEmpty) {
          _addressController.text =
              'موقع مستخرج من الرابط (${_lat.toStringAsFixed(3)}, ${_lng.toStringAsFixed(3)})';
        }
      });
    } else {
      setState(() {
        _linkFeedbackMessage = 'تعذر استخراج الإحداثيات من هذا الرابط. يمكنك استخدام التحديد على الخريطة.';
      });
    }
  }

  Future<void> _pickOnMap() async {
    final picked = await MapLocationPickerDialog.show(
      context,
      initialLocation: LatLng(_lat, _lng),
      title: 'تحديد عنوان العميل للطلب الجديد',
    );

    if (picked != null) {
      final detectedZone = ZoneDetectorService.detectZone(
        latitude: picked.latitude,
        longitude: picked.longitude,
      );
      setState(() {
        _lat = picked.latitude;
        _lng = picked.longitude;
        _selectedZone = detectedZone;
        if (_addressController.text.trim().isEmpty) {
          _addressController.text =
              'موقع محدد على الخريطة (${_lat.toStringAsFixed(4)}, ${_lng.toStringAsFixed(4)})';
        }
      });
    }
  }

  Future<void> _submitOrder() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'يرجى ملء الحقول الإلزامية: رقم التتبع، اسم العميل، الهاتف، والعنوان.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final orderProvider = context.read<OrderProvider>();
      final driverProvider = context.read<DriverProvider>();

      String? driverName;
      if (_selectedDriverId != null) {
        final match = driverProvider.drivers
            .where((d) => d.id == _selectedDriverId)
            .toList();
        if (match.isNotEmpty) {
          driverName = match.first.name;
        }
      }

      final tracking = _trackingController.text.trim();
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      final address = _addressController.text.trim().isNotEmpty
          ? _addressController.text.trim()
          : 'العنوان المحدد (${_lat.toStringAsFixed(4)}, ${_lng.toStringAsFixed(4)})';

      final newOrder = OrderModel(
        id: const Uuid().v4(),
        trackingNumber: tracking,
        customerName: name,
        customerPhone: phone,
        deliveryAddress: address,
        deliveryNotes: _notesController.text.trim(),
        destinationLat: _lat,
        destinationLng: _lng,
        status: _selectedDriverId != null
            ? OrderStatus.assigned
            : OrderStatus.pending,
        assignedDriverId: _selectedDriverId,
        assignedDriverName: driverName,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        assignedAt: _selectedDriverId != null ? DateTime.now() : null,
        packageDescription: _descController.text.trim().isNotEmpty
            ? _descController.text.trim()
            : 'طرد قياسي',
        codAmount: double.tryParse(_codController.text.trim()) ?? 0.0,
        zone: _selectedZone,
      );

      final success = await orderProvider.createOrder(newOrder);

      if (!mounted) return;

      if (success) Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'تم إنشاء الطلب $tracking بنجاح وإدراجه في قائمة الشحنات ✓'
                : 'لم يتم حفظ التغيير. تحقق من الاتصال وحاول تاني.',
          ),
          backgroundColor: success
              ? AppColors.statusDelivered
              : const Color(0xFFD97706),
        ),
      );
    } catch (e) {
      debugPrint('Error submitting new order: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'حدث خطأ أثناء حفظ الطلب: $e. تأكد من صحة البيانات والمحاولة مجدداً.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final driverProvider = context.watch<DriverProvider>();
    final activeDrivers = driverProvider.drivers
        .where((d) => !d.isInactive)
        .toList();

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

            // Modal Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_shopping_cart_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'إنشاء طلب جديد يدوياً',
                        style: AppTypography.titleLarge,
                      ),
                      Text(
                        'إضافة بيانات العميل وموقع التسليم وإسناد السائق',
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

            // Form Fields Scrollable
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tracking Number
                    CustomTextField(
                      label: 'رقم التتبع (Tracking Number)',
                      controller: _trackingController,
                      prefixIcon: const Icon(Icons.qr_code_rounded, size: 20),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'مطلوب' : null,
                    ),
                    const SizedBox(height: 10),

                    // Auto-detected Zone Banner
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBBF7D0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                color: Color(0xFF16A34A),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'منطقة التوزيع (محددة تلقائياً حسب الإحداثيات):',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF15803D),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () => setState(
                                  () => _showManualZoneOverride =
                                      !_showManualZoneOverride,
                                ),
                                child: Text(
                                  _showManualZoneOverride
                                      ? 'إخفاء'
                                      : 'تعديل يدوي',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _selectedZone,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF14532D),
                            ),
                          ),
                          if (_showManualZoneOverride) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.surfaceBorder,
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedZone,
                                  isExpanded: true,
                                  items: _zones
                                      .map(
                                        (z) => DropdownMenuItem(
                                          value: z,
                                          child: Text(
                                            z,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _selectedZone = val);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Customer Name & Phone
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'اسم العميل',
                            hint: 'اسم العميل',
                            controller: _nameController,
                            prefixIcon: const Icon(
                              Icons.person_outline_rounded,
                              size: 20,
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'يرجى كتابة اسم العميل'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CustomTextField(
                            label: 'رقم هاتف العميل',
                            hint: '01xxxxxxxxx',
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            prefixIcon: const Icon(
                              Icons.phone_outlined,
                              size: 20,
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'يرجى كتابة رقم الهاتف'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Location / Address Selection Section
                    Text(
                      'موقع وعنوان التسليم',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),

                    // 1. Written address
                    CustomTextField(
                      label: 'العنوان المكتوب',
                      hint: 'العنوان بالتفصيل',
                      controller: _addressController,
                      prefixIcon: const Icon(
                        Icons.home_work_outlined,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 2. Google Maps link paste & parse
                    Row(
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'أو الصق رابط موقع من خرائط جوجل / إحداثيات',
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
                            text: 'استخراج',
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

                    // 3. Pin on Map action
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
                              Icons.map_rounded,
                              color: AppColors.primary,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'تحديد الموقع تفاعلياً على الخريطة',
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

                    // COD & Description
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
                        const SizedBox(width: 12),
                        Expanded(
                          child: CustomTextField(
                            label: 'وصف الشحنة',
                            controller: _descController,
                            prefixIcon: const Icon(
                              Icons.inventory_2_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Notes
                    CustomTextField(
                      label: 'ملاحظات إضافية للتوصيل',
                      hint: 'ملاحظات للتوصيل (اختياري)',
                      controller: _notesController,
                      prefixIcon: const Icon(Icons.notes_rounded, size: 20),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 14),

                    // Driver Assignment Dropdown
                    Text(
                      'إسناد لسائق (اختياري)',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.surfaceBorder),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: _selectedDriverId,
                          isExpanded: true,
                          hint: const Text(
                            'ترك الطلب معلقاً (Pending - بدون سائق)',
                            style: TextStyle(fontSize: 13),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text(
                                'ترك الطلب معلقاً (Pending - بدون سائق)',
                              ),
                            ),
                            ...activeDrivers.map(
                              (d) => DropdownMenuItem<String?>(
                                value: d.id,
                                child: Text(
                                  '${d.name} (${d.vehicleType} • ${d.assignedZone})',
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) {
                            setState(() => _selectedDriverId = val);
                          },
                        ),
                      ),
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
                    text: 'إنشاء وحفظ الطلب',
                    icon: Icons.check_circle_rounded,
                    isLoading: _isSubmitting,
                    onPressed: _submitOrder,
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
