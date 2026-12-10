import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../core/services/whatsapp_notification_service.dart';
import '../../../../core/utils/geo_calculator.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../providers/driver_shift_provider.dart';
import '../widgets/delivery_status_action_sheet.dart';
import 'driver_daily_route_modal.dart';

class DriverMapView extends StatefulWidget {
  const DriverMapView({super.key});

  @override
  State<DriverMapView> createState() => _DriverMapViewState();
}

class _DriverMapViewState extends State<DriverMapView> {
  final MapController _mapController = MapController();
  bool _isMapReady = false;
  OrderEntity? _selectedOrder;
  List<LatLng> _routePoints = [];
  List<LatLng> _fullDayRoutePoints = [];
  String? _routeDurationLabel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final shift = context.read<DriverShiftProvider>();
      shift.getFreshestLocation().then((freshPos) {
        if (mounted && _isMapReady) {
          _mapController.move(freshPos, 14.0);
        }
      });
    });
  }

  String? _fullKey;
  String? _targetKey;
  String? _targetIdentity;
  String? _fullIdentity;

  void _queueRoutes(
    LatLng origin,
    OrderEntity? target,
    List<OrderEntity> active,
    bool hasRecentFix,
  ) {
    final originKey =
        '${origin.latitude.toStringAsFixed(3)},${origin.longitude.toStringAsFixed(3)}';
    String key(OrderEntity o) =>
        '${o.id}:${o.destinationLat},${o.destinationLng}';
    final ready =
        hasRecentFix && (origin.latitude != 0 || origin.longitude != 0);
    final targetIdentity = !ready || target == null ? null : key(target);
    final fullIdentity = !ready || active.length < 2
        ? null
        : active.map(key).join('|');
    final targetKey = targetIdentity == null
        ? null
        : '$originKey|$targetIdentity';
    final fullKey = fullIdentity == null ? null : '$originKey|$fullIdentity';
    final targetChanged = targetKey != _targetKey;
    final fullChanged = fullKey != _fullKey;
    if (!targetChanged && !fullChanged) return;
    _targetKey = targetKey;
    _fullKey = fullKey;
    final clearTarget = targetIdentity != _targetIdentity;
    final clearFull = fullIdentity != _fullIdentity;
    _targetIdentity = targetIdentity;
    _fullIdentity = fullIdentity;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _targetKey != targetKey || _fullKey != fullKey) return;
      if (clearTarget || clearFull) {
        setState(() {
          if (clearTarget) {
            _routePoints = [];
            _routeDurationLabel = null;
          }
          if (clearFull) _fullDayRoutePoints = [];
        });
      }
      if (targetChanged && targetKey != null && target != null) {
        _loadTarget(origin, target, targetKey);
      }
      if (fullChanged && fullKey != null) _loadFull(origin, active, fullKey);
    });
  }

  Future<void> _loadTarget(
    LatLng origin,
    OrderEntity target,
    String key,
  ) async {
    final route = await sl<RoutingService>().getRoute(
      origin: origin,
      destination: LatLng(target.destinationLat, target.destinationLng),
    );
    if (!mounted || _targetKey != key) return;
    setState(() {
      _routePoints = route.isRealRoad ? route.routeGeometry : [];
      _routeDurationLabel = route.isRealRoad
          ? route.formattedDuration
          : 'مسار الشوارع غير متاح';
    });
  }

  Future<void> _loadFull(
    LatLng origin,
    List<OrderEntity> active,
    String key,
  ) async {
    final route = await sl<RoutingService>().getMultiStopRoute(
      origin: origin,
      waypoints: active
          .map((order) => LatLng(order.destinationLat, order.destinationLng))
          .toList(),
    );
    if (!mounted || _fullKey != key) return;
    setState(
      () => _fullDayRoutePoints = route.isRealRoad ? route.routeGeometry : [],
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _fitAllStops(LatLng driverPos, List<OrderEntity> orders) {
    if (!_isMapReady) return;
    if (orders.isEmpty) {
      _mapController.move(driverPos, 14.0);
      return;
    }

    final allPoints = [
      driverPos,
      ...orders.map((o) => LatLng(o.destinationLat, o.destinationLng)),
    ];

    double minLat = allPoints.first.latitude;
    double maxLat = allPoints.first.latitude;
    double minLng = allPoints.first.longitude;
    double maxLng = allPoints.first.longitude;

    for (final p in allPoints) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    final bounds = LatLngBounds(LatLng(minLat, minLng), LatLng(maxLat, maxLng));

    _mapController.fitCamera(
      CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(48)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shift = context.watch<DriverShiftProvider>();
    final driverPos = LatLng(shift.currentLat, shift.currentLng);
    final activeOrders = shift.myActiveOrders;

    final selected = activeOrders
        .where((order) => order.id == _selectedOrder?.id)
        .firstOrNull;
    final currentTarget = selected ?? activeOrders.firstOrNull;
    _queueRoutes(driverPos, currentTarget, activeOrders, shift.hasRecentFix);

    final markers = <Marker>[
      // Driver Marker
      Marker(
        point: driverPos,
        width: 52,
        height: 52,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.4),
                blurRadius: 10,
                spreadRadius: 3,
              ),
            ],
          ),
          child: const Icon(
            Icons.navigation_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
      ),
    ];

    // Order Destination Markers with Ordered Stop Sequence Badges
    for (int i = 0; i < activeOrders.length; i++) {
      final order = activeOrders[i];
      final isSelected = currentTarget?.id == order.id;
      final stopNumber =
          (order.deliverySequence != null && order.deliverySequence! > 0)
          ? order.deliverySequence!
          : (i + 1);

      markers.add(
        Marker(
          point: LatLng(order.destinationLat, order.destinationLng),
          width: isSelected ? 48 : 42,
          height: isSelected ? 48 : 42,
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedOrder = order;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: isSelected ? Colors.black : const Color(0xFFEF4444),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? Colors.amber : Colors.white,
                  width: isSelected ? 3.5 : 2.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isSelected ? Colors.black : const Color(0xFFEF4444))
                        .withValues(alpha: 0.35),
                    blurRadius: isSelected ? 8 : 5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  '$stopNumber',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: isSelected ? 15 : 13,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: driverPos,
            initialZoom: 13.5,
            minZoom: 3.0,
            maxZoom: 18.5,
            cameraConstraint: const CameraConstraint.containLatitude(),
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
            onMapReady: () {
              setState(() => _isMapReady = true);
            },
            onTap: (tapPosition, point) {
              if (_selectedOrder != null) {
                setState(() => _selectedOrder = null);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              fallbackUrl: 'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.deleviery',
              minZoom: 3.0,
              maxZoom: 18.5,
              errorTileCallback: (tile, error, stackTrace) {
                debugPrint(
                  'Driver map tile load error: $error at ${tile.coordinates}',
                );
              },
            ),
            if (_fullDayRoutePoints.isNotEmpty || _routePoints.isNotEmpty)
              PolylineLayer(
                polylines: [
                  // Full Day Route connecting all stops in streets
                  if (_fullDayRoutePoints.isNotEmpty)
                    Polyline(
                      points: _fullDayRoutePoints,
                      strokeWidth: 4.5,
                      color: const Color(0xFF6366F1).withValues(alpha: 0.8),
                      borderColor: const Color(0xFF4338CA),
                      borderStrokeWidth: 1.5,
                    ),
                  // Immediate Target Leg (Highlighted)
                  if (_routePoints.isNotEmpty)
                    Polyline(
                      points: _routePoints,
                      strokeWidth: 6.0,
                      color: AppColors.primary,
                      borderColor: const Color(0xFF1D4ED8),
                      borderStrokeWidth: 1.8,
                    ),
                ],
              ),
            MarkerLayer(markers: markers),
          ],
        ),

        // Notice if GPS or permission is missing
        if (!shift.hasLocationPermission || !shift.isLocationServiceEnabled)
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                boxShadow: AppColors.cardShadow,
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFD97706),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      !shift.isLocationServiceEnabled
                          ? 'خدمة الموقع (GPS) مغلقة. يرجى تفعيل الموقع.'
                          : 'يرجى منح إذن الموقع لتتبع المسار المباشر.',
                      style: AppTypography.bodySmall.copyWith(
                        color: const Color(0xFF92400E),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    onPressed: () async {
                      if (!shift.isLocationServiceEnabled) {
                        await shift.openLocationSettings();
                      } else {
                        await shift.requestLocationPermission();
                      }
                    },
                    child: Text(
                      !shift.isLocationServiceEnabled
                          ? 'تفعيل GPS'
                          : 'منح الإذن',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          // Top Info Pill
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                boxShadow: AppColors.cardShadow,
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: shift.isOnShift
                          ? const Color(0xFF10B981)
                          : Colors.grey,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      shift.isOnShift
                          ? '${activeOrders.length} طلبات تسليم نشطة في خط سيرك'
                          : 'الشيفت متوقف. ابدأ الشيفت لبدء البث المباشر لموقعك.',
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (_routeDurationLabel != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'الوصول: $_routeDurationLabel',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

        // Floating Map Control Buttons (Route Optimize, Fit Stops, My Location)
        Positioned(
          top: 66,
          left: 16,
          child: Column(
            children: [
              _buildFloatingMapButton(
                icon: Icons.alt_route_rounded,
                tooltip: 'ترتيب مسار اليوم',
                onPressed: () => DriverDailyRouteModal.show(context),
              ),
              const SizedBox(height: 8),
              _buildFloatingMapButton(
                icon: Icons.zoom_out_map_rounded,
                tooltip: 'عرض جميع المحطات',
                onPressed: () => _fitAllStops(driverPos, activeOrders),
              ),
              const SizedBox(height: 8),
              _buildFloatingMapButton(
                icon: Icons.my_location_rounded,
                tooltip: 'موقعي الحالي',
                onPressed: () async {
                  final freshPos = await shift.getFreshestLocation();
                  if (_isMapReady) {
                    _mapController.move(freshPos, 14.5);
                  }
                },
              ),
            ],
          ),
        ),

        // Bottom Order Card if selected, or closest active order
        if (currentTarget != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: _buildRouteCard(currentTarget, shift, driverPos),
          ),
      ],
    );
  }

  Widget _buildFloatingMapButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Icon(icon, color: AppColors.primary, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _buildRouteCard(
    OrderEntity order,
    DriverShiftProvider shift,
    LatLng driverPos,
  ) {
    final distanceKm = GeoCalculator.distanceBetweenKm(
      driverPos.latitude,
      driverPos.longitude,
      order.destinationLat,
      order.destinationLng,
    );

    return CustomCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  order.customerName,
                  style: AppTypography.titleSmall.copyWith(fontSize: 15),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'المسافة: ${GeoCalculator.formatDistance(distanceKm)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            order.deliveryAddress,
            style: AppTypography.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'فتح الخريطة',
                  icon: Icons.navigation_rounded,
                  height: 38,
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
              const SizedBox(width: 8),
              Expanded(
                child: CustomButton(
                  text: 'اتصال بالعميل',
                  icon: Icons.phone_rounded,
                  height: 38,
                  onPressed: () =>
                      NavigationService.callPhoneNumber(order.customerPhone),
                  variant: ButtonVariant.outline,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'إشعار واتساب',
                  icon: Icons.chat_rounded,
                  backgroundColor: const Color(0xFF16A34A),
                  textColor: Colors.white,
                  height: 38,
                  onPressed: () async {
                    final custPos = LatLng(
                      order.destinationLat,
                      order.destinationLng,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'جاري فتح واتساب مع حساب المسافة ووقت الوصول...',
                        ),
                        duration: Duration(seconds: 2),
                      ),
                    );
                    final freshDriverPos = await shift.getFreshestLocation();
                    final result = await sl<WhatsAppNotificationService>()
                        .notifyCustomerViaWhatsApp(
                          recipientPhone: order.customerPhone,
                          orderNumber: order.trackingNumber,
                          driverLocation: freshDriverPos,
                          customerLocation: custPos,
                        );
                    if (!result.success && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            result.errorMessage ?? 'تعذر فتح تطبيق واتساب',
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  },
                  variant: ButtonVariant.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CustomButton(
                  text: 'تحديث الحالة',
                  icon: Icons.edit_note_rounded,
                  height: 38,
                  onPressed: () {
                    DeliveryStatusActionSheet.show(
                      context,
                      order: order,
                      onMarkPickedUp: () => shift.markOrderPickedUp(order.id),
                      onMarkDelivered: () => shift.markOrderDelivered(order.id),
                      onMarkDeliveredWithPod:
                          ({
                            required paymentMethod,
                            podReceiptUrl,
                            driverNotes,
                          }) => shift.markOrderDelivered(
                            order.id,
                            paymentMethod: paymentMethod,
                            podReceiptUrl: podReceiptUrl,
                            driverNotes: driverNotes,
                          ),
                      onMarkFailed: (reason) =>
                          shift.markOrderFailed(order.id, reason),
                    );
                  },
                  variant: ButtonVariant.secondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
