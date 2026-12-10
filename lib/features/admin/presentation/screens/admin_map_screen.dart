import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/services/navigation_service.dart';
import '../../../../core/services/routing_service.dart';
import '../../../../core/services/shift_history_service.dart';
import '../../../../core/services/stationary_detection_service.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_card.dart';
import '../providers/distribution_hub_provider.dart';
import '../../../drivers/domain/entities/driver_entity.dart';
import '../../../drivers/presentation/providers/driver_provider.dart';
import '../../../drivers/presentation/providers/service_area_provider.dart';
import '../../../orders/domain/entities/order_entity.dart';
import '../../../orders/presentation/providers/order_provider.dart';
import '../../../orders/presentation/screens/order_detail_screen.dart';
import '../../../orders/presentation/widgets/order_status_badge.dart';
import 'driver_shift_route_modal.dart';

class AdminMapScreen extends StatefulWidget {
  const AdminMapScreen({super.key});

  @override
  State<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends State<AdminMapScreen> {
  final MapController _mapController = MapController();

  bool _showDrivers = true;
  bool _showOrders = true;
  bool _showServiceAreas = true;
  final bool _showHub = true;

  // Selected item for bottom preview sheet
  DriverEntity? _selectedDriver;
  OrderEntity? _selectedOrder;
  List<LatLng> _liveRoutePoints = [];
  String? _lastRoutedTargetKey;

  // Regional jump presets (Strictly Cairo / Giza operational sectors, France Branch removed)
  static const LatLng _cairoHubPos = LatLng(30.0444, 31.2357);
  static const LatLng _dokkiGiza = LatLng(30.0385, 31.2115);
  static const LatLng _pyramidsGiza = LatLng(29.9792, 31.1342);
  static const LatLng _newCairo = LatLng(30.0131, 31.4289);

  LatLng _currentCenter = _cairoHubPos;
  double _currentZoom = 12.5;

  void _moveTo(LatLng target, double zoom) {
    setState(() {
      _currentCenter = target;
      _currentZoom = zoom;
    });
    _mapController.move(target, zoom);
  }

  void _updateLiveRoute(
    DriverEntity? driver,
    OrderEntity? order,
    OrderProvider orderProvider,
    DriverProvider driverProvider,
  ) async {
    String? currentKey;
    LatLng? origin;
    List<LatLng> waypoints = [];

    if (driver != null && _hasRecentShiftFix(driver)) {
      origin = LatLng(driver.currentLatitude, driver.currentLongitude);
      final activeOrders = orderProvider.getActiveOrdersForDriver(driver.id);
      if (activeOrders.isNotEmpty) {
        currentKey =
            'DRV_${driver.id}_${driver.currentLatitude.toStringAsFixed(3)},${driver.currentLongitude.toStringAsFixed(3)}_${activeOrders.map((o) => '${o.id}:${o.destinationLat},${o.destinationLng}').join('|')}';
        waypoints = activeOrders
            .map((o) => LatLng(o.destinationLat, o.destinationLng))
            .toList();
      }
    } else if (order != null && order.assignedDriverId != null) {
      final assignedDriver = driverProvider.getDriverById(
        order.assignedDriverId!,
      );
      if (assignedDriver != null && _hasRecentShiftFix(assignedDriver)) {
        currentKey =
            'ORD_${order.id}_${assignedDriver.currentLatitude.toStringAsFixed(3)},${assignedDriver.currentLongitude.toStringAsFixed(3)}_${order.destinationLat},${order.destinationLng}';
        origin = LatLng(
          assignedDriver.currentLatitude,
          assignedDriver.currentLongitude,
        );
        waypoints = [LatLng(order.destinationLat, order.destinationLng)];
      }
    }

    if (currentKey == null || origin == null || waypoints.isEmpty) {
      _lastRoutedTargetKey = null;
      if (_liveRoutePoints.isNotEmpty) {
        setState(() {
          _liveRoutePoints = [];
        });
      }
      return;
    }

    if (_lastRoutedTargetKey == currentKey) return;
    _lastRoutedTargetKey = currentKey;

    try {
      final route = await sl<RoutingService>().getMultiStopRoute(
        origin: origin,
        waypoints: waypoints,
      );
      if (mounted &&
          _lastRoutedTargetKey == currentKey &&
          _selectedDriver?.id == driver?.id &&
          _selectedOrder?.id == order?.id) {
        setState(() {
          _liveRoutePoints = route.isRealRoad ? route.routeGeometry : [];
        });
      }
    } catch (_) {}
  }

  bool _hasRecentShiftFix(DriverEntity d) =>
      d.status == DriverStatus.onShift &&
      DateTime.now().difference(d.lastLocationUpdate) <
          const Duration(minutes: 3) &&
      (d.currentLatitude != 0 || d.currentLongitude != 0);

  void _focusActiveDriver(List<DriverEntity> drivers) {
    DriverEntity? active;
    for (final d in drivers) {
      if (d.status == DriverStatus.onShift) {
        active = d;
        break;
      }
    }
    active ??= drivers.isNotEmpty ? drivers.first : null;
    if (active != null) {
      _moveTo(LatLng(active.currentLatitude, active.currentLongitude), 14.5);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم الانتقال لموقع ${active.name} (${active.currentLatitude.toStringAsFixed(4)}, ${active.currentLongitude.toStringAsFixed(4)})',
            ),
            duration: const Duration(seconds: 2),
            backgroundColor: AppColors.primary,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final driverProvider = context.watch<DriverProvider>();
    final orderProvider = context.watch<OrderProvider>();
    final hubProvider = context.watch<DistributionHubProvider>();
    final serviceAreaProvider = context.watch<ServiceAreaProvider>();
    final stationaryService = sl<StationaryDetectionService>();

    final drivers = driverProvider.drivers;
    final orders = orderProvider.orders;
    final hub = hubProvider.hub;
    final activeAlerts = stationaryService.activeAlerts;

    final selectedDriver = _selectedDriver == null
        ? null
        : driverProvider.getDriverById(_selectedDriver!.id);
    final selectedOrder = orders
        .where((order) => order.id == _selectedOrder?.id)
        .firstOrNull;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateLiveRoute(
          selectedDriver,
          selectedOrder,
          orderProvider,
          driverProvider,
        );
      }
    });

    final markers = <Marker>[];

    // Build Distribution Hub Marker
    if (_showHub && hub != null) {
      final hubPos = LatLng(hub.latitude, hub.longitude);
      markers.add(
        Marker(
          point: hubPos,
          width: 54,
          height: 54,
          child: GestureDetector(
            onTap: () => _showHubBottomSheet(context, hubProvider),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFD97706), // Warm Amber / Logistics Gold
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD97706).withValues(alpha: 0.45),
                    blurRadius: 10,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.warehouse_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
          ),
        ),
      );
    }

    // Build Order Destination Markers
    if (_showOrders) {
      for (final order in orders) {
        final isSelected = _selectedOrder?.id == order.id;
        markers.add(
          Marker(
            point: LatLng(order.destinationLat, order.destinationLng),
            width: 44,
            height: 44,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedOrder = order;
                  _selectedDriver = null;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: _getOrderMarkerColor(order.status),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? Colors.black : Colors.white,
                    width: isSelected ? 3.5 : 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  _getOrderIcon(order.status),
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ),
        );
      }
    }

    // Build Driver Markers
    if (_showDrivers) {
      for (final driver in drivers) {
        if (driver.currentLatitude == 0.0 && driver.currentLongitude == 0.0) {
          continue;
        }

        final isSelected = _selectedDriver?.id == driver.id;
        final hasStationaryAlert = activeAlerts.any(
          (a) => a.driverId == driver.id,
        );
        final isOffline =
            driver.status != DriverStatus.onShift ||
            DateTime.now().difference(driver.lastLocationUpdate).inMinutes >= 3;

        markers.add(
          Marker(
            point: LatLng(driver.currentLatitude, driver.currentLongitude),
            width: 58,
            height: 66,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedDriver = driver;
                  _selectedOrder = null;
                });
              },
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: hasStationaryAlert
                          ? AppColors.statusFailed
                          : (isOffline
                                ? const Color(0xFF64748B)
                                : AppColors.primary),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? Colors.amber
                            : (hasStationaryAlert
                                  ? const Color(0xFFFEE2E2)
                                  : Colors.white),
                        width: isSelected ? 3.5 : 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (hasStationaryAlert
                                      ? AppColors.statusFailed
                                      : Colors.black)
                                  .withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Icon(
                        isOffline
                            ? Icons.location_off_rounded
                            : (driver.status == DriverStatus.onShift
                                  ? Icons.two_wheeler_rounded
                                  : Icons.person_outline_rounded),
                        color: isOffline
                            ? const Color(0xFFE2E8F0)
                            : Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                  if (hasStationaryAlert)
                    Positioned(
                      top: -2,
                      right: 2,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Color(0xFFDC2626),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.white,
                          size: 13,
                        ),
                      ),
                    )
                  else if (isOffline)
                    Positioned(
                      top: -2,
                      right: 2,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Color(0xFF475569),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.wifi_off_rounded,
                          color: Colors.white,
                          size: 11,
                        ),
                      ),
                    )
                  else
                    Positioned(
                      top: 0,
                      right: 4,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                  Positioned(
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: isOffline
                            ? const Color(0xFF334155)
                            : const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: isOffline
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF38BDF8),
                          width: 0.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.3),
                            blurRadius: 3,
                          ),
                        ],
                      ),
                      child: Text(
                        isOffline ? 'غير متصل' : driver.id,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }

    // Service Area Layers (Circles and Polygons)
    final circleMarkers = <CircleMarker>[];
    final polygons = <Polygon>[];

    if (_showServiceAreas) {
      for (final area in serviceAreaProvider.serviceAreas) {
        if (!area.isActive) continue;
        final areaColor = Color(area.colorValue);

        if (area.isCircle &&
            area.centerLatitude != null &&
            area.centerLongitude != null &&
            area.radiusMeters != null) {
          circleMarkers.add(
            CircleMarker(
              point: LatLng(area.centerLatitude!, area.centerLongitude!),
              radius: area.radiusMeters!,
              useRadiusInMeter: true,
              color: areaColor.withValues(alpha: 0.16),
              borderColor: areaColor,
              borderStrokeWidth: 2.0,
            ),
          );
        } else if (area.isPolygon && area.polygonPoints.isNotEmpty) {
          polygons.add(
            Polygon(
              points: area.polygonPoints,
              color: areaColor.withValues(alpha: 0.16),
              borderColor: areaColor,
              borderStrokeWidth: 2.0,
            ),
          );
        }
      }
    }

    // Draft Drawing Layer
    if (serviceAreaProvider.isDrawing) {
      if (serviceAreaProvider.drawingMode == AreaDrawingMode.circle &&
          serviceAreaProvider.drawingCenter != null) {
        circleMarkers.add(
          CircleMarker(
            point: serviceAreaProvider.drawingCenter!,
            radius: serviceAreaProvider.drawingRadiusMeters,
            useRadiusInMeter: true,
            color: AppColors.primary.withValues(alpha: 0.25),
            borderColor: AppColors.primary,
            borderStrokeWidth: 3.0,
          ),
        );
      } else if (serviceAreaProvider.drawingMode == AreaDrawingMode.polygon &&
          serviceAreaProvider.drawingPolygonPoints.isNotEmpty) {
        polygons.add(
          Polygon(
            points: serviceAreaProvider.drawingPolygonPoints,
            color: AppColors.primary.withValues(alpha: 0.22),
            borderColor: AppColors.primary,
            borderStrokeWidth: 2.5,
          ),
        );

        // Marker for each polygon vertex
        for (
          int i = 0;
          i < serviceAreaProvider.drawingPolygonPoints.length;
          i++
        ) {
          final pt = serviceAreaProvider.drawingPolygonPoints[i];
          markers.add(
            Marker(
              point: pt,
              width: 22,
              height: 22,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Center(
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
      }
    }

    return Scaffold(
      body: Stack(
        children: [
          // OpenStreetMap Layer
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentCenter,
              initialZoom: _currentZoom,
              minZoom: 3.0,
              maxZoom: 18.5,
              cameraConstraint: const CameraConstraint.containLatitude(),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onTap: (tapPosition, point) {
                if (serviceAreaProvider.isDrawing) {
                  if (serviceAreaProvider.drawingMode ==
                      AreaDrawingMode.circle) {
                    serviceAreaProvider.setDrawingCenter(point);
                  } else if (serviceAreaProvider.drawingMode ==
                      AreaDrawingMode.polygon) {
                    serviceAreaProvider.addPolygonPoint(point);
                  }
                  return;
                }

                if (_selectedDriver != null || _selectedOrder != null) {
                  setState(() {
                    _selectedDriver = null;
                    _selectedOrder = null;
                  });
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
                    'Admin map tile load error: $error at ${tile.coordinates}',
                  );
                },
              ),
              if (circleMarkers.isNotEmpty) CircleLayer(circles: circleMarkers),
              if (polygons.isNotEmpty) PolygonLayer(polygons: polygons),
              if (_liveRoutePoints.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _liveRoutePoints,
                      strokeWidth: 5.0,
                      color: const Color(0xFF2563EB),
                      borderColor: const Color(0xFF1D4ED8),
                      borderStrokeWidth: 1.8,
                    ),
                  ],
                ),
              MarkerLayer(markers: markers),
            ],
          ),

          // Top Floating Filter Bar (or Drawing Action Bar)
          if (driverProvider.liveFeedError != null)
            Positioned(
              top: 60,
              left: 12,
              right: 12,
              child: Material(
                borderRadius: BorderRadius.circular(8),
                color: AppColors.surface,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    driverProvider.liveFeedError!,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          if (serviceAreaProvider.isDrawing)
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: _buildDrawingControlBar(serviceAreaProvider),
            )
          else
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildQuickJumpPill(
                      label: '📍 موقع السائق المباشر',
                      icon: Icons.my_location_rounded,
                      isActive: true,
                      onTap: () => _focusActiveDriver(drivers),
                    ),
                    const SizedBox(width: 8),
                    _buildQuickJumpPill(
                      label: 'المركز الرئيسي',
                      icon: Icons.warehouse_rounded,
                      isActive:
                          hub != null &&
                          _currentCenter == LatLng(hub.latitude, hub.longitude),
                      onTap: () {
                        if (hub != null) {
                          _moveTo(LatLng(hub.latitude, hub.longitude), 13.5);
                        } else {
                          _moveTo(_cairoHubPos, 13.0);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    _buildQuickJumpPill(
                      label: 'القاهرة والدقي',
                      icon: Icons.location_city_rounded,
                      isActive: _currentCenter == _dokkiGiza,
                      onTap: () => _moveTo(_dokkiGiza, 14.0),
                    ),
                    const SizedBox(width: 8),
                    _buildQuickJumpPill(
                      label: 'الأهرامات والجيزة',
                      icon: Icons.landscape_rounded,
                      isActive: _currentCenter == _pyramidsGiza,
                      onTap: () => _moveTo(_pyramidsGiza, 14.0),
                    ),
                    const SizedBox(width: 8),
                    _buildQuickJumpPill(
                      label: 'القاهرة الجديدة',
                      icon: Icons.apartment_rounded,
                      isActive: _currentCenter == _newCairo,
                      onTap: () => _moveTo(_newCairo, 13.5),
                    ),
                    const SizedBox(width: 12),
                    // Toggles
                    FilterChip(
                      avatar: const Icon(Icons.two_wheeler_rounded, size: 16),
                      label: Text(
                        'السائقون (${drivers.where((d) => !d.isInactive).length})',
                      ),
                      selected: _showDrivers,
                      onSelected: (val) => setState(() => _showDrivers = val),
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.primarySoft,
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      avatar: const Icon(Icons.inventory_2_rounded, size: 16),
                      label: Text('الطلبات (${orders.length})'),
                      selected: _showOrders,
                      onSelected: (val) => setState(() => _showOrders = val),
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.primarySoft,
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      avatar: const Icon(Icons.layers_rounded, size: 16),
                      label: Text(
                        'النطاقات (${serviceAreaProvider.serviceAreas.where((a) => a.isActive).length})',
                      ),
                      selected: _showServiceAreas,
                      onSelected: (val) =>
                          setState(() => _showServiceAreas = val),
                      backgroundColor: AppColors.surface,
                      selectedColor: AppColors.primarySoft,
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'إضافة نطاق جغرافي جديد',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.surface,
                        padding: const EdgeInsets.all(6),
                        minimumSize: const Size(32, 32),
                      ),
                      icon: const Icon(
                        Icons.add_location_alt_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      onPressed: () => _openAddServiceAreaDialog(
                        context,
                        driverProvider,
                        serviceAreaProvider,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Bottom Preview Card for Selected Driver or Order
          if (_selectedOrder != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 20,
              child: _buildOrderPreviewCard(_selectedOrder!),
            )
          else if (_selectedDriver != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 20,
              child: _buildDriverPreviewCard(
                _selectedDriver!,
                orderProvider,
                stationaryService,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDrawingControlBar(ServiceAreaProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.floatingShadow,
        border: Border.all(color: AppColors.primary, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_location_alt_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Drawing "${provider.drawingAreaName}" (${provider.drawingMode == AreaDrawingMode.circle ? 'Circle Zone' : 'Polygon Zone'})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: provider.cancelDrawing,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (provider.drawingMode == AreaDrawingMode.circle) ...[
            Row(
              children: [
                const Text('Radius: ', style: TextStyle(fontSize: 12)),
                Text(
                  '${(provider.drawingRadiusMeters / 1000).toStringAsFixed(1)} km',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: provider.drawingRadiusMeters,
                    min: 1000,
                    max: 20000,
                    divisions: 19,
                    onChanged: (val) => provider.setDrawingRadiusMeters(val),
                  ),
                ),
              ],
            ),
            const Text(
              'Tap anywhere on the map to set zone center',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ] else ...[
            Text(
              'Vertices added: ${provider.drawingPolygonPoints.length} (minimum 3 required)',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (provider.drawingPolygonPoints.isNotEmpty)
                  TextButton.icon(
                    onPressed: provider.removeLastPolygonPoint,
                    icon: const Icon(Icons.undo_rounded, size: 16),
                    label: const Text('Undo Last'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'Cancel',
                  height: 36,
                  variant: ButtonVariant.outline,
                  onPressed: provider.cancelDrawing,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CustomButton(
                  text: 'Save Service Area',
                  height: 36,
                  variant: ButtonVariant.primary,
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final success = await provider.saveDrawingArea();
                    if (success) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Service area saved successfully!'),
                          backgroundColor: AppColors.statusDelivered,
                        ),
                      );
                    } else {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            provider.errorMessage ?? 'Could not save area. Ensure at least 3 points exist.',
                          ),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openAddServiceAreaDialog(
    BuildContext context,
    DriverProvider driverProvider,
    ServiceAreaProvider areaProvider,
  ) {
    final activeDrivers = driverProvider.activeDrivers;
    if (activeDrivers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No active drivers available to assign a service area to.',
          ),
        ),
      );
      return;
    }

    String selectedDriverId = activeDrivers.first.id;
    final nameCtrl = TextEditingController(
      text: '${activeDrivers.first.name} Sector',
    );
    AreaDrawingMode mode = AreaDrawingMode.circle;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('New Service Area'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Assign to Driver:',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: selectedDriverId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    items: activeDrivers.map((d) {
                      return DropdownMenuItem(
                        value: d.id,
                        child: Text('${d.name} (${d.assignedZone})'),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          selectedDriverId = val;
                          final d = activeDrivers.firstWhere(
                            (x) => x.id == val,
                          );
                          nameCtrl.text = '${d.name} Zone';
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Service Area Name:',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      hintText: 'e.g., Dokki & Mohandessin',
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Area Shape Geometry:',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          avatar: const Icon(Icons.circle_outlined, size: 16),
                          label: const Text('Circle (Radius)'),
                          selected: mode == AreaDrawingMode.circle,
                          onSelected: (val) => setDialogState(
                            () => mode = AreaDrawingMode.circle,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          avatar: const Icon(Icons.polyline_rounded, size: 16),
                          label: const Text('Custom Polygon'),
                          selected: mode == AreaDrawingMode.polygon,
                          onSelected: (val) => setDialogState(
                            () => mode = AreaDrawingMode.polygon,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  Navigator.of(ctx).pop();

                  if (mode == AreaDrawingMode.circle) {
                    areaProvider.startDrawingCircle(
                      driverId: selectedDriverId,
                      areaName: name,
                      center: _currentCenter,
                    );
                  } else {
                    areaProvider.startDrawingPolygon(
                      driverId: selectedDriverId,
                      areaName: name,
                    );
                  }
                },
                child: const Text('Start Drawing on Map'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showHubBottomSheet(
    BuildContext context,
    DistributionHubProvider hubProvider,
  ) {
    final hub = hubProvider.hub;
    if (hub == null) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.warehouse_rounded,
                    color: Color(0xFFD97706),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(hub.name, style: AppTypography.titleMedium),
                      const SizedBox(height: 2),
                      Text(hub.address, style: AppTypography.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Default Package Handling Time:'),
                Text(
                  '${hub.defaultPickupHandlingMinutes} mins',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Coordinates:'),
                Text(
                  '${hub.latitude.toStringAsFixed(4)}, ${hub.longitude.toStringAsFixed(4)}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    text: 'Close',
                    variant: ButtonVariant.outline,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    text: 'Open in Maps',
                    icon: Icons.navigation_rounded,
                    variant: ButtonVariant.primary,
                    onPressed: () {
                      NavigationService.openGoogleMapsNavigation(
                        destinationLat: hub.latitude,
                        destinationLng: hub.longitude,
                        destinationLabel: hub.name,
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickJumpPill({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? AppColors.primary : AppColors.surfaceBorder,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isActive ? Colors.white : AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isActive ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderPreviewCard(OrderEntity order) {
    return CustomCard(
      padding: const EdgeInsets.all(16),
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
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.pin_drop_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    order.trackingNumber,
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            order.customerName,
            style: AppTypography.titleSmall.copyWith(fontSize: 14),
          ),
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
                  text: 'Open Google Maps',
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
                  text: 'View Details',
                  height: 38,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            OrderDetailScreen(orderId: order.id),
                      ),
                    );
                  },
                  variant: ButtonVariant.outline,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDriverPreviewCard(
    DriverEntity driver,
    OrderProvider orderProvider,
    StationaryDetectionService stationaryService,
  ) {
    final activeOrders = orderProvider.getActiveOrdersForDriver(driver.id);
    final activeAlert = stationaryService.activeAlerts
        .where((a) => a.driverId == driver.id)
        .firstOrNull;
    final isOffline =
        driver.status != DriverStatus.onShift ||
        DateTime.now().difference(driver.lastLocationUpdate).inMinutes >= 3;

    return CustomCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activeAlert != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFDC2626),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Stationary Alert: Idle for ${activeAlert.formattedDuration} with ${activeAlert.activeOrdersCount} order(s)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF991B1B),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        stationaryService.dismissAlert(activeAlert.id),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text(
                      'Dismiss',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (isOffline) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    color: Color(0xFF64748B),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'السائق غير متصل حالياً • آخر موقع مسجل له (${_formatTimeAgo(driver.lastLocationUpdate)})',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: isOffline
                        ? const Color(0xFFE2E8F0)
                        : AppColors.primarySoft,
                    child: Icon(
                      isOffline
                          ? Icons.location_off_rounded
                          : Icons.two_wheeler_rounded,
                      color: isOffline
                          ? const Color(0xFF64748B)
                          : AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        driver.name,
                        style: AppTypography.titleSmall.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${driver.vehicleType} • ${driver.licensePlate}',
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isOffline
                      ? const Color(0xFFF1F5F9)
                      : const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isOffline
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFFA7F3D0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isOffline
                          ? Icons.wifi_off_rounded
                          : Icons.sensors_rounded,
                      size: 13,
                      color: isOffline
                          ? const Color(0xFF64748B)
                          : const Color(0xFF047857),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isOffline ? 'غير متصل (آخر موقع)' : 'متصل وفي الشيفت',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isOffline
                            ? const Color(0xFF475569)
                            : const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Assigned Zone: ${driver.assignedZone} • Active Deliveries: ${activeOrders.length} / ${driver.maxConcurrentOrders}',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: CustomButton(
                  text: 'Navigate to Location',
                  icon: Icons.navigation_rounded,
                  height: 38,
                  onPressed: () {
                    NavigationService.openGoogleMapsNavigation(
                      destinationLat: driver.currentLatitude,
                      destinationLng: driver.currentLongitude,
                      destinationLabel: '${driver.name} Current Location',
                    );
                  },
                  variant: ButtonVariant.primary,
                ),
              ),
              const SizedBox(width: 8),
              CustomButton(
                text: 'Call',
                icon: Icons.phone_rounded,
                height: 38,
                onPressed: () =>
                    NavigationService.callPhoneNumber(driver.phone),
                variant: ButtonVariant.outline,
              ),
            ],
          ),
          const SizedBox(height: 8),
          CustomButton(
            text: 'خط سير الشيفت ومواقع الطلبات',
            icon: Icons.alt_route_rounded,
            height: 38,
            onPressed: () {
              final shiftService = sl<ShiftHistoryService>();
              final shifts = shiftService.records
                  .where((s) => s.driverId == driver.id)
                  .toList();
              if (shifts.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('لا يوجد سجل GPS للشيفت على هذا الجهاز.'),
                  ),
                );
                return;
              }
              shifts.sort((a, b) => b.startTime.compareTo(a.startTime));
              final shift = shifts.first;
              DriverShiftRouteModal.show(
                context,
                shift: shift,
                orders: activeOrders,
              );
            },
            variant: ButtonVariant.secondary,
          ),
        ],
      ),
    );
  }

  Color _getOrderMarkerColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return AppColors.statusPending;
      case OrderStatus.assigned:
        return AppColors.statusAssigned;
      case OrderStatus.pickedUp:
        return AppColors.statusPickedUp;
      case OrderStatus.delivered:
        return AppColors.statusDelivered;
      case OrderStatus.failed:
        return AppColors.statusFailed;
    }
  }

  IconData _getOrderIcon(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Icons.hourglass_empty_rounded;
      case OrderStatus.assigned:
        return Icons.person_pin_circle_rounded;
      case OrderStatus.pickedUp:
        return Icons.local_shipping_rounded;
      case OrderStatus.delivered:
        return Icons.check_circle_rounded;
      case OrderStatus.failed:
        return Icons.cancel_rounded;
    }
  }

  String _formatTimeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) return 'منذ لحظات';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    return 'منذ ${diff.inDays} يوم';
  }
}
