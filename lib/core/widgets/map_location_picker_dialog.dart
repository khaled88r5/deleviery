import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../constants/app_colors.dart';
import '../constants/app_typography.dart';
import 'custom_button.dart';

class MapLocationPickerDialog extends StatefulWidget {
  final LatLng initialLocation;
  final String? title;

  const MapLocationPickerDialog({
    super.key,
    required this.initialLocation,
    this.title,
  });

  static Future<LatLng?> show(
    BuildContext context, {
    LatLng? initialLocation,
    String? title,
  }) {
    return showDialog<LatLng>(
      context: context,
      barrierDismissible: false,
      builder: (context) => MapLocationPickerDialog(
        initialLocation: initialLocation ?? const LatLng(30.0444, 31.2357),
        title: title,
      ),
    );
  }

  @override
  State<MapLocationPickerDialog> createState() => _MapLocationPickerDialogState();
}

class _MapLocationPickerDialogState extends State<MapLocationPickerDialog> {
  final MapController _mapController = MapController();
  late LatLng _selectedLocation;
  bool _isMapReady = false;

  final List<({String name, LatLng point})> _quickPresets = const [
    (name: 'وسط البلد', point: LatLng(30.0444, 31.2357)),
    (name: 'الدقي', point: LatLng(30.0385, 31.2115)),
    (name: 'مدينة نصر', point: LatLng(30.0561, 31.3301)),
    (name: 'المعادي', point: LatLng(29.9602, 31.2569)),
    (name: 'التجمع / New Cairo', point: LatLng(30.0131, 31.4289)),
    (name: 'الأهرامات / الجيزة', point: LatLng(29.9792, 31.1342)),
    (name: '6 أكتوبر', point: LatLng(29.9737, 30.9529)),
    (name: 'الشيخ زايد', point: LatLng(30.0535, 30.9856)),
    (name: 'الإسكندرية', point: LatLng(31.2001, 29.9187)),
  ];

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialLocation;
  }

  void _moveToPoint(LatLng point) {
    setState(() => _selectedLocation = point);
    if (_isMapReady) {
      _mapController.move(point, 14.5);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: size.width > 600 ? 560 : size.width * 0.94,
        height: size.height * 0.82,
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: AppColors.surface,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.pin_drop_rounded, color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title ?? 'تحديد موقع التوصيل على الخريطة',
                          style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'اضغط على الخريطة أو اختر منطقة لتحريك الدبوس',
                          style: AppTypography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Quick Zone Presets Bar
            Container(
              height: 44,
              color: const Color(0xFFF8FAFC),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _quickPresets.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final preset = _quickPresets[index];
                  final isCurrent = (_selectedLocation.latitude - preset.point.latitude).abs() < 0.01 &&
                      (_selectedLocation.longitude - preset.point.longitude).abs() < 0.01;

                  return InkWell(
                    onTap: () => _moveToPoint(preset.point),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: isCurrent ? AppColors.primary : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isCurrent ? AppColors.primary : AppColors.surfaceBorder,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        preset.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                          color: isCurrent ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Map Area
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selectedLocation,
                      initialZoom: 14.0,
                      minZoom: 3.0,
                      maxZoom: 18.5,
                      cameraConstraint: const CameraConstraint.containLatitude(),
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                      onMapReady: () => setState(() => _isMapReady = true),
                      onTap: (tapPosition, point) {
                        setState(() => _selectedLocation = point);
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        fallbackUrl: 'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.deleviery',
                        minZoom: 3.0,
                        maxZoom: 18.5,
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selectedLocation,
                            width: 50,
                            height: 50,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: Color(0xFFEF4444),
                              size: 46,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // Center Pin Guide Hint Pill
                  Positioned(
                    top: 10,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'المس أي نقطة على الخريطة لتثبيت الموقع',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),

                  // Coordinates Indicator Card
                  Positioned(
                    bottom: 12,
                    left: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: AppColors.cardShadow,
                        border: Border.all(color: AppColors.surfaceBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Icon(Icons.my_location_rounded, size: 16, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'إحداثيات النقطة: ${_selectedLocation.latitude.toStringAsFixed(5)}, ${_selectedLocation.longitude.toStringAsFixed(5)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Footer Actions
            Container(
              padding: const EdgeInsets.all(16),
              color: AppColors.surface,
              child: Row(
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
                      text: 'تأكيد هذا الموقع',
                      icon: Icons.check_circle_rounded,
                      onPressed: () => Navigator.of(context).pop(_selectedLocation),
                      variant: ButtonVariant.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
