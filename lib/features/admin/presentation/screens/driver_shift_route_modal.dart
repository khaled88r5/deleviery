import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../driver/domain/entities/shift_record_entity.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/providers/order_provider.dart';

class DriverShiftRouteModal extends StatefulWidget {
  final ShiftRecordEntity shift;
  final List<OrderEntity> orders;

  const DriverShiftRouteModal({
    super.key,
    required this.shift,
    this.orders = const [],
  });

  static Future<void> show(
    BuildContext context, {
    required ShiftRecordEntity shift,
    List<OrderEntity> orders = const [],
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DriverShiftRouteModal(shift: shift, orders: orders),
    );
  }

  @override
  State<DriverShiftRouteModal> createState() => _DriverShiftRouteModalState();
}

class _DriverShiftRouteModalState extends State<DriverShiftRouteModal> {
  late final MapController _mapController;
  List<LatLng> _roadGeometry = [];
  bool _isLoadingRoad = true;
  OrderEntity? _selectedOrder;
  List<OrderEntity> _displayOrders = [];

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _displayOrders = List.from(widget.orders);
    _initRoadGeometry();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initRoadGeometry() async {
    final shift = widget.shift;
    final points = shift.routePoints;

    // If orders were not passed, find them from OrderProvider
    if (_displayOrders.isEmpty && mounted) {
      final orderProvider = context.read<OrderProvider>();
      final matchedOrders = orderProvider.orders.where((o) {
        if (o.assignedDriverId != shift.driverId) return false;
        final orderDate = o.deliveredAt ?? o.createdAt;
        return orderDate.year == shift.shiftDate.year &&
            orderDate.month == shift.shiftDate.month &&
            orderDate.day == shift.shiftDate.day;
      }).toList();
      if (matchedOrders.isNotEmpty) {
        _displayOrders = matchedOrders;
      }
    }

    if (points.isEmpty) {
      if (mounted) {
        setState(() {
          _roadGeometry = [];
          _isLoadingRoad = false;
        });
      }
      return;
    }

    if (points.length < 2) {
      _isLoadingRoad = false;
      return;
    }

    try {
      final routing = sl<RoutingService>();
      final result = await routing.getMultiStopRoute(
        origin: points.first,
        waypoints: _sampleHistory(points),
      );

      if (mounted) {
        setState(() {
          _roadGeometry = result.isRealRoad ? result.routeGeometry : [];
          _isLoadingRoad = false;
        });
        _fitMapBounds();
      }
    } catch (e) {
      debugPrint('⚠️ Error calculating shift road geometry: $e');
      if (mounted) {
        setState(() => _isLoadingRoad = false);
      }
    }
  }

  List<LatLng> _sampleHistory(List<LatLng> points) {
    final count = points.length < 26 ? points.length : 26;
    return [
      for (int i = 1; i < count; i++)
        points[(i * (points.length - 1) / (count - 1)).round()],
    ];
  }

  void _fitMapBounds() {
    final allPoints = <LatLng>[
      ..._roadGeometry,
      ..._displayOrders.map((o) => LatLng(o.destinationLat, o.destinationLng)),
    ];

    if (allPoints.isEmpty) return;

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

    // Add safe margin
    final bounds = LatLngBounds(LatLng(minLat, minLng), LatLng(maxLat, maxLng));

    try {
      _mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(48)),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final shift = widget.shift;
    final points = shift.routePoints;
    final initialCenter = points.isNotEmpty
        ? points.first
        : const LatLng(30.0444, 31.2357);

    final markers = <Marker>[];

    // 1. Shift Start Location Marker
    if (points.isNotEmpty) {
      markers.add(
        Marker(
          point: points.first,
          width: 48,
          height: 48,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      );
    }

    // 2. Order Delivery Location Markers
    for (int i = 0; i < _displayOrders.length; i++) {
      final order = _displayOrders[i];
      final isSelected = _selectedOrder?.id == order.id;
      final isDelivered = order.status == OrderStatus.delivered;
      final isFailed = order.status == OrderStatus.failed;

      final markerColor = isDelivered
          ? const Color(0xFF16A34A)
          : isFailed
          ? const Color(0xFFDC2626)
          : const Color(0xFFD97706);

      markers.add(
        Marker(
          point: LatLng(order.destinationLat, order.destinationLng),
          width: isSelected ? 50 : 42,
          height: isSelected ? 50 : 42,
          child: GestureDetector(
            onTap: () {
              setState(() => _selectedOrder = order);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: markerColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? Colors.amber : Colors.white,
                  width: isSelected ? 3.5 : 2.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: markerColor.withValues(alpha: 0.4),
                    blurRadius: isSelected ? 10 : 5,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Center(
                child: isDelivered
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 22,
                      )
                    : isFailed
                    ? const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 22,
                      )
                    : Text(
                        '${i + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    }

    // 3. Shift Finish or Current Location Marker
    if (points.length > 1) {
      markers.add(
        Marker(
          point: points.last,
          width: 48,
          height: 48,
          child: Container(
            decoration: BoxDecoration(
              color: shift.isActive
                  ? AppColors.primary
                  : const Color(0xFFDC2626),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black38,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              shift.isActive ? Icons.navigation_rounded : Icons.flag_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      );
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.surfaceBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.route_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'مسار عمل السائق: ${shift.driverName}',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'تاريخ الشيفت: ${Formatters.formatDate(shift.shiftDate)} • المدة: ${shift.formattedDuration}',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(height: 16),

          // Stats Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                _buildStatBadge(
                  icon: Icons.speed_rounded,
                  label: 'مسار تقديري من نقاط GPS',
                  value: '${shift.distanceKm.toStringAsFixed(1)} كم',
                  color: const Color(0xFF2563EB),
                  bgColor: const Color(0xFFEFF6FF),
                ),
                const SizedBox(width: 8),
                _buildStatBadge(
                  icon: Icons.check_circle_rounded,
                  label: 'طلبات اليوم',
                  value:
                      '${_displayOrders.isNotEmpty ? _displayOrders.length : shift.completedOrdersCount} طلب',
                  color: const Color(0xFF16A34A),
                  bgColor: const Color(0xFFDCFCE7),
                ),
                const SizedBox(width: 8),
                _buildStatBadge(
                  icon: Icons.payments_rounded,
                  label: 'كاش / إلكتروني',
                  value:
                      '${shift.totalCashCollected.toStringAsFixed(0)} / ${shift.totalDigitalCollected.toStringAsFixed(0)} ج',
                  color: const Color(0xFFD97706),
                  bgColor: const Color(0xFFFEF3C7),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Interactive Map with Polyline and Markers
          Expanded(
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(24),
                  ),
                  child: FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: initialCenter,
                      initialZoom: 13.5,
                      minZoom: 3.0,
                      maxZoom: 18.5,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                      onTap: (tapPosition, point) {
                        if (_selectedOrder != null) {
                          setState(() => _selectedOrder = null);
                        }
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        fallbackUrl: 'https://basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.deleviery',
                        maxNativeZoom: 19,
                      ),

                      // Realistic Road Polyline following actual streets
                      if (_roadGeometry.length > 1)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _roadGeometry,
                              strokeWidth: 5.0,
                              color: const Color(0xFF2563EB),
                              borderColor: const Color(0xFF1D4ED8),
                              borderStrokeWidth: 1.8,
                            ),
                          ],
                        ),

                      // Markers (Start + Orders + End)
                      MarkerLayer(markers: markers),
                    ],
                  ),
                ),

                // Indicator if computing OSRM road geometry
                if (_isLoadingRoad)
                  Positioned(
                    top: 12,
                    left: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 4),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'جاري إعادة بناء المسار من نقاط GPS...',
                            style: TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Recenter / Fit All Button
                Positioned(
                  top: 12,
                  right: 16,
                  child: FloatingActionButton.small(
                    heroTag: 'shift_fit_btn',
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primary,
                    onPressed: _fitMapBounds,
                    child: const Icon(Icons.fit_screen_rounded),
                  ),
                ),

                // Selected Order Details Overlay Card
                if (_selectedOrder != null)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: _buildOrderDetailsCard(_selectedOrder!),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderDetailsCard(OrderEntity order) {
    final isDelivered = order.status == OrderStatus.delivered;
    final isFailed = order.status == OrderStatus.failed;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: isDelivered
              ? const Color(0xFF16A34A)
              : isFailed
              ? const Color(0xFFDC2626)
              : AppColors.primary,
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    isDelivered
                        ? Icons.check_circle_rounded
                        : isFailed
                        ? Icons.cancel_rounded
                        : Icons.local_shipping_rounded,
                    color: isDelivered
                        ? const Color(0xFF16A34A)
                        : isFailed
                        ? const Color(0xFFDC2626)
                        : AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    order.customerName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => setState(() => _selectedOrder = null),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'العنوان: ${order.deliveryAddress}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDelivered
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isDelivered
                      ? 'تم التسليم بنجاح'
                      : (isFailed ? 'فشل التسليم' : 'قيد التوصيل'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isDelivered
                        ? const Color(0xFF15803D)
                        : const Color(0xFF991B1B),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (order.codAmount > 0)
                Text(
                  'المبلغ: ${Formatters.formatCurrency(order.codAmount)} (${order.paymentMethod?.name.toUpperCase() ?? 'CASH'})',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                )
              else
                const Text(
                  'مدفوع مسبقاً',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
            ],
          ),
          if (order.driverNotes != null && order.driverNotes!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'ملاحظة السائق: ${order.driverNotes}',
              style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: AppColors.textMuted,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      NavigationService.callPhoneNumber(order.customerPhone),
                  icon: const Icon(Icons.phone_rounded, size: 16),
                  label: const Text(
                    'اتصال بالعميل',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () {
                    NavigationService.openGoogleMapsNavigation(
                      destinationLat: order.destinationLat,
                      destinationLng: order.destinationLng,
                      destinationLabel: order.customerName,
                    );
                  },
                  icon: const Icon(Icons.navigation_rounded, size: 16),
                  label: const Text(
                    'موقع التسليم',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBadge({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required Color bgColor,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      color: color,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
