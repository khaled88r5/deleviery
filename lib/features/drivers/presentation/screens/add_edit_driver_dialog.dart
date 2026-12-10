import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../domain/entities/driver_entity.dart';
import '../../data/models/driver_model.dart';

class AddEditDriverDialog extends StatefulWidget {
  final DriverEntity? driver;
  final Future<bool> Function(DriverModel driver) onSave;

  const AddEditDriverDialog({super.key, this.driver, required this.onSave});

  static Future<bool?> show(
    BuildContext context, {
    DriverEntity? driver,
    required Future<bool> Function(DriverModel driver) onSave,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AddEditDriverDialog(driver: driver, onSave: onSave),
    );
  }

  @override
  State<AddEditDriverDialog> createState() => _AddEditDriverDialogState();
}

class _AddEditDriverDialogState extends State<AddEditDriverDialog> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;
  late TextEditingController _plateController;

  String _vehicleType = 'Motorcycle (150cc)';
  String _zone = 'Cairo - Central & Giza';
  int _maxOrders = 5;
  bool _isLoading = false;

  final List<String> _vehicleOptions = [
    'Motorcycle (150cc)',
    'Delivery Van (Ford Transit)',
    'Cargo E-Bike (Urban Arrow)',
    'Compact Car (Toyota Yaris)',
  ];

  final List<String> _zoneOptions = [
    'Cairo - Central & Giza',
    'Giza - Pyramids & West',
    'Cairo - East & New Cairo',
    'Cairo - South Zone',
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.driver;
    _nameController = TextEditingController(text: d?.name ?? '');
    _phoneController = TextEditingController(text: d?.phone ?? '');
    _emailController = TextEditingController(text: d?.email ?? '');
    _plateController = TextEditingController(text: d?.licensePlate ?? '');

    if (d != null) {
      if (_vehicleOptions.contains(d.vehicleType)) {
        _vehicleType = d.vehicleType;
      }
      if (_zoneOptions.contains(d.assignedZone)) {
        _zone = d.assignedZone;
      }
      _maxOrders = d.maxConcurrentOrders;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _plateController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'يرجى التأكد من ملء الحقول الإلزامية (اسم السائق، الهاتف، ورقم اللوحة).',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    final isEdit = widget.driver != null;

    try {
      final model = DriverModel(
        id:
            widget.driver?.id ??
            'DRV-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        vehicleType: _vehicleType,
        licensePlate: _plateController.text.trim(),
        status: widget.driver?.status ?? DriverStatus.offDuty,
        currentLatitude: widget.driver?.currentLatitude ?? 30.0385,
        currentLongitude: widget.driver?.currentLongitude ?? 31.2115,
        maxConcurrentOrders: _maxOrders,
        rating: widget.driver?.rating ?? 5.0,
        totalDeliveriesCompleted: widget.driver?.totalDeliveriesCompleted ?? 0,
        shiftStartedAt: widget.driver?.shiftStartedAt,
        assignedZone: _zone,
        lastLocationUpdate: widget.driver?.lastLocationUpdate ?? DateTime.now(),
      );

      final success = await widget.onSave(model);

      if (!mounted) return;

      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (isEdit
                      ? 'تم تحديث بيانات السائق بنجاح ✓'
                      : 'تم تسجيل وإضافة السائق الجديد بنجاح ✓')
                : 'لم يتم حفظ التغيير. تحقق من الاتصال وحاول تاني.',
          ),
          backgroundColor: success
              ? AppColors.statusDelivered
              : const Color(0xFFD97706),
        ),
      );
    } catch (e) {
      debugPrint('Error saving driver: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'حدث خطأ أثناء حفظ بيانات السائق: $e. يرجى المحاولة مرة أخرى.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.driver != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isEdit ? 'Edit Driver' : 'Register New Driver',
                        style: AppTypography.titleLarge,
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 12),

                  // Name
                  CustomTextField(
                    label: 'Full Name',
                    hint: 'e.g. Karim Mansour',
                    controller: _nameController,
                    prefixIcon: const Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Name is required'
                        : null,
                  ),
                  const SizedBox(height: 14),

                  // Phone & Email Row
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'Phone Number',
                          hint: '+20 100...',
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          prefixIcon: const Icon(
                            Icons.phone_outlined,
                            size: 20,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Phone is required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'Email',
                          hint: 'driver@delivery.com',
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          prefixIcon: const Icon(
                            Icons.email_outlined,
                            size: 20,
                          ),
                          validator: (v) => (v == null || !v.contains('@'))
                              ? 'Valid email required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Vehicle Type Dropdown
                  Text(
                    'Vehicle Type',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _vehicleType,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.two_wheeler_rounded, size: 20),
                      isDense: true,
                    ),
                    items: _vehicleOptions
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                    onChanged: (val) => setState(() => _vehicleType = val!),
                  ),
                  const SizedBox(height: 14),

                  // License Plate & Max Concurrent Orders
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'License Plate',
                          hint: 'CA-1234',
                          controller: _plateController,
                          prefixIcon: const Icon(
                            Icons.badge_outlined,
                            size: 20,
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Plate is required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Max Orders ($_maxOrders)',
                              style: AppTypography.labelMedium.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                IconButton.outlined(
                                  onPressed: _maxOrders > 1
                                      ? () => setState(() => _maxOrders--)
                                      : null,
                                  icon: const Icon(Icons.remove, size: 16),
                                  visualDensity: VisualDensity.compact,
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      '$_maxOrders',
                                      style: AppTypography.titleMedium,
                                    ),
                                  ),
                                ),
                                IconButton.outlined(
                                  onPressed: _maxOrders < 15
                                      ? () => setState(() => _maxOrders++)
                                      : null,
                                  icon: const Icon(Icons.add, size: 16),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Assigned Zone
                  Text(
                    'Assigned Delivery Zone',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _zone,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.map_outlined, size: 20),
                      isDense: true,
                    ),
                    items: _zoneOptions
                        .map((z) => DropdownMenuItem(value: z, child: Text(z)))
                        .toList(),
                    onChanged: (val) => setState(() => _zone = val!),
                  ),
                  const SizedBox(height: 24),

                  // Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      CustomButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.of(context).pop(),
                        variant: ButtonVariant.outline,
                      ),
                      const SizedBox(width: 12),
                      CustomButton(
                        text: isEdit ? 'Save Changes' : 'Register Driver',
                        isLoading: _isLoading,
                        onPressed: _submit,
                        variant: ButtonVariant.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
