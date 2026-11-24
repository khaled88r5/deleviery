import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../data/models/order_model.dart';
import '../../domain/entities/order_entity.dart';

class CreateOrderDialog extends StatefulWidget {
  final Future<bool> Function(OrderModel order) onSave;

  const CreateOrderDialog({super.key, required this.onSave});

  static Future<bool?> show(
    BuildContext context, {
    required Future<bool> Function(OrderModel order) onSave,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => CreateOrderDialog(onSave: onSave),
    );
  }

  @override
  State<CreateOrderDialog> createState() => _CreateOrderDialogState();
}

class _CreateOrderDialogState extends State<CreateOrderDialog> {
  final _formKey = GlobalKey<FormState>();

  final _customerNameCtrl = TextEditingController();
  final _customerPhoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _packageDescCtrl = TextEditingController(text: 'Standard Merchandise Parcel');
  final _weightCtrl = TextEditingController(text: '1.5');
  final _codCtrl = TextEditingController(text: '0.0');

  double _latitude = 29.9792; // Default to Pyramids of Giza
  double _longitude = 31.1342;
  String _zone = 'Giza - Pyramids & West';
  bool _isLoading = false;

  final List<Map<String, dynamic>> _presetLocations = [
    {
      'title': 'Pyramids of Giza Plateau',
      'lat': 29.9792,
      'lng': 31.1342,
      'zone': 'Giza - Pyramids & West',
      'address': 'Pyramids Plateau, Nazlet El-Semman, Giza',
    },
    {
      'title': 'Cairo - Dokki Square',
      'lat': 30.0385,
      'lng': 31.2115,
      'zone': 'Cairo - Central & Giza',
      'address': '18 Dokki Street, Dokki, Giza',
    },
    {
      'title': 'Cairo - Zamalek District',
      'lat': 30.0610,
      'lng': 31.2210,
      'zone': 'Cairo - Central & Giza',
      'address': '26th of July St, Zamalek, Cairo',
    },
    {
      'title': 'Paris - Eiffel Tower (Champ de Mars)',
      'lat': 48.8584,
      'lng': 2.2945,
      'zone': 'International Dummy Test',
      'address': 'Champ de Mars, 5 Avenue Anatole France, 75007 Paris',
    },
    {
      'title': 'Paris - Musée du Louvre',
      'lat': 48.8606,
      'lng': 2.3376,
      'zone': 'International Dummy Test',
      'address': 'Rue de Rivoli, 75001 Paris',
    },
  ];

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    _packageDescCtrl.dispose();
    _weightCtrl.dispose();
    _codCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(Map<String, dynamic> preset) {
    setState(() {
      _latitude = preset['lat'] as double;
      _longitude = preset['lng'] as double;
      _zone = preset['zone'] as String;
      _addressCtrl.text = preset['address'] as String;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final now = DateTime.now();
    final tracking = 'ORD-${now.millisecondsSinceEpoch.toString().substring(7)}';

    final order = OrderModel(
      id: 'ORD-${now.millisecondsSinceEpoch}',
      trackingNumber: tracking,
      customerName: _customerNameCtrl.text.trim(),
      customerPhone: _customerPhoneCtrl.text.trim(),
      deliveryAddress: _addressCtrl.text.trim(),
      deliveryNotes: _notesCtrl.text.trim(),
      destinationLat: _latitude,
      destinationLng: _longitude,
      status: OrderStatus.pending,
      createdAt: now,
      updatedAt: now,
      packageDescription: _packageDescCtrl.text.trim(),
      packageWeightKg: double.tryParse(_weightCtrl.text.trim()) ?? 1.0,
      codAmount: double.tryParse(_codCtrl.text.trim()) ?? 0.0,
      zone: _zone,
    );

    final success = await widget.onSave(order);
    setState(() => _isLoading = false);

    if (success && mounted) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order $tracking registered and ready for dispatch!'),
          backgroundColor: AppColors.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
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
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.add_shopping_cart_rounded, color: AppColors.primary),
                          ),
                          const SizedBox(width: 12),
                          Text('Create Delivery Order', style: AppTypography.titleLarge),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 10),

                  // Quick Geographical Presets
                  Text(
                    'Quick Geographical Presets (Click to Auto-fill)',
                    style: AppTypography.labelMedium.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _presetLocations.map((p) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            label: Text(p['title'] as String),
                            avatar: const Icon(Icons.pin_drop_rounded, size: 16),
                            backgroundColor: AppColors.surfaceLightBlue,
                            side: const BorderSide(color: AppColors.surfaceBorder),
                            onPressed: () => _applyPreset(p),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Customer Name & Phone
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'Customer Name',
                          hint: 'e.g. Mahmoud Abbas',
                          controller: _customerNameCtrl,
                          prefixIcon: const Icon(Icons.person_outline, size: 20),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'Customer Phone',
                          hint: '+20 100 123 4567',
                          controller: _customerPhoneCtrl,
                          keyboardType: TextInputType.phone,
                          prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Delivery Address
                  CustomTextField(
                    label: 'Delivery Address',
                    hint: 'Street, Building, Flat / Landmark',
                    controller: _addressCtrl,
                    maxLines: 2,
                    prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Address is required' : null,
                  ),
                  const SizedBox(height: 14),

                  // Coordinates info
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLightBlue,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.explore_outlined, size: 16, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Target Coordinates: ${_latitude.toStringAsFixed(4)}, ${_longitude.toStringAsFixed(4)}',
                              style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                        Text(
                          _zone,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Package & COD row
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: CustomTextField(
                          label: 'Package Contents',
                          hint: 'e.g. Fragile Glassware',
                          controller: _packageDescCtrl,
                          prefixIcon: const Icon(Icons.inventory_2_outlined, size: 20),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'Weight (kg)',
                          hint: '1.5',
                          controller: _weightCtrl,
                          keyboardType: TextInputType.number,
                          prefixIcon: const Icon(Icons.scale_outlined, size: 20),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          label: 'COD (\$) (0 for paid)',
                          hint: '0.0',
                          controller: _codCtrl,
                          keyboardType: TextInputType.number,
                          prefixIcon: const Icon(Icons.payments_outlined, size: 20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Delivery Notes
                  CustomTextField(
                    label: 'Special Delivery Instructions (Optional)',
                    hint: 'e.g. Ring doorbell twice, leave with concierge',
                    controller: _notesCtrl,
                    maxLines: 2,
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
                        text: 'Create Order',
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
