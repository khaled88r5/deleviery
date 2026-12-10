import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../utils/geo_calculator.dart';

class RouteResult {
  final double distanceMeters;
  final int durationSeconds;
  final List<LatLng> routeGeometry;
  final DateTime estimatedArrivalTime;
  final bool isTrafficAware;
  final String estimateType;

  /// True only when [routeGeometry] is a real street-level polyline returned by
  /// a routing engine. False means the numbers are a straight-line estimate and
  /// the map must not draw the geometry as if it were a road.
  final bool isRealRoad;

  const RouteResult({
    required this.distanceMeters,
    required this.durationSeconds,
    required this.routeGeometry,
    required this.estimatedArrivalTime,
    this.isTrafficAware = false,
    required this.estimateType,
    this.isRealRoad = true,
  });

  double get distanceKm => distanceMeters / 1000.0;

  List<LatLng> get polylineCoordinates => routeGeometry;

  String get formattedDistance => GeoCalculator.formatDistance(distanceKm);

  String get formattedDuration {
    final minutes = (durationSeconds / 60).round();
    if (minutes < 60) {
      return '$minutes min${minutes == 1 ? '' : 's'}';
    }
    final hours = minutes ~/ 60;
    final remainingMins = minutes % 60;
    return '${hours}h ${remainingMins}m';
  }
}

abstract class RoutingService {
  Future<RouteResult> getRoute({
    required LatLng origin,
    required LatLng destination,
  });

  Future<RouteResult> getMultiStopRoute({
    required LatLng origin,
    required List<LatLng> waypoints,
  });
}

/// Helper that generates a synthetic street-like geometry for offline demos and
/// tests only. It is NOT real road data and must never be drawn on the map as a
/// driving route.
List<LatLng> generateRealisticUrbanRoadGeometry(LatLng start, LatLng end) {
  final straightKm = GeoCalculator.distanceBetweenKm(
    start.latitude,
    start.longitude,
    end.latitude,
    end.longitude,
  );

  if (straightKm < 0.05) {
    return [start, end];
  }

  final points = <LatLng>[start];

  final deltaLat = end.latitude - start.latitude;
  final deltaLng = end.longitude - start.longitude;

  final cornerLat = start.latitude + (deltaLat * 0.65);
  final cornerLng = start.longitude + (deltaLng * 0.35);

  final approach1 = LatLng(
    start.latitude + (deltaLat * 0.25),
    start.longitude + (deltaLng * 0.12),
  );
  points.add(approach1);

  final cornerEntry = LatLng(
    start.latitude + (deltaLat * 0.58),
    start.longitude + (deltaLng * 0.30),
  );
  final cornerApex = LatLng(cornerLat, cornerLng);
  final cornerExit = LatLng(
    start.latitude + (deltaLat * 0.72),
    start.longitude + (deltaLng * 0.45),
  );

  const cornerSteps = 6;
  for (int step = 0; step <= cornerSteps; step++) {
    final t = step / cornerSteps;
    final bLat =
        (1 - t) * (1 - t) * cornerEntry.latitude +
        2 * (1 - t) * t * cornerApex.latitude +
        t * t * cornerExit.latitude;
    final bLng =
        (1 - t) * (1 - t) * cornerEntry.longitude +
        2 * (1 - t) * t * cornerApex.longitude +
        t * t * cornerExit.longitude;
    points.add(LatLng(bLat, bLng));
  }

  final approach2 = LatLng(
    start.latitude + (deltaLat * 0.88),
    start.longitude + (deltaLng * 0.75),
  );
  points.add(approach2);

  points.add(end);
  return points;
}

/// Routing service backed by public OSRM instances.
///
/// When the routing service is unavailable, the result is marked [RouteResult.isRealRoad] = false so the UI can show
/// an honest estimate instead of a fake street line.
class OsrmRoutingService implements RoutingService {
  final http.Client _client;
  final Map<String, RouteResult> _cache = {};
  final Map<String, Future<RouteResult>> _inFlight = {};

  static const Duration _timeout = Duration(milliseconds: 5000);
  static const double _urbanRoadDetourFactor = 1.28;
  static const double _averageCourierSpeedKmh = 32.0;
  static const int _maxCacheEntries = 120;

  /// Public OSRM endpoints, tried in order.
  static const List<String> _hosts = [
    'https://router.project-osrm.org/route/v1/driving',
  ];

  OsrmRoutingService({http.Client? client}) : _client = client ?? http.Client();

  @override
  Future<RouteResult> getRoute({
    required LatLng origin,
    required LatLng destination,
  }) {
    final straightLineKm = GeoCalculator.distanceBetweenKm(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );

    if (straightLineKm < 0.01) {
      return Future.value(
        RouteResult(
          distanceMeters: 0,
          durationSeconds: 0,
          routeGeometry: const [],
          estimatedArrivalTime: DateTime.now(),
          estimateType: 'Arrived at Destination',
        ),
      );
    }

    // Snap the origin to ~100 m so a moving driver reuses the same road geometry
    // instead of hammering the routing service on every GPS fix.
    final cacheKey = '${_snap(origin, 3)}>${_snap(destination, 4)}';
    final cached = _cache[cacheKey];
    if (cached != null) return Future.value(cached);

    final pending = _inFlight[cacheKey];
    if (pending != null) return pending;

    final future =
        _requestRoute(
              coords: [
                '${origin.longitude},${origin.latitude}',
                '${destination.longitude},${destination.latitude}',
              ],
              estimateType: 'OSRM Real Road Network',
            )
            .then((result) {
              if (result.isRealRoad) _store(cacheKey, result);
              return result;
            })
            .whenComplete(() {
              _inFlight.remove(cacheKey);
            });

    _inFlight[cacheKey] = future;
    return future;
  }

  @override
  Future<RouteResult> getMultiStopRoute({
    required LatLng origin,
    required List<LatLng> waypoints,
  }) async {
    if (waypoints.isEmpty) {
      return getRoute(origin: origin, destination: origin);
    }

    final cacheKey =
        'M|${_snap(origin, 3)}|${waypoints.map((w) => _snap(w, 4)).join('|')}';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    final stops = [origin, ...waypoints];
    final geometry = <LatLng>[];
    double distance = 0;
    int duration = 0;
    var complete = true;
    // Bound requests: each contiguous chunk shares exactly one boundary point.
    for (int first = 0; first + 1 < stops.length; first += 25) {
      final last = math.min(stops.length, first + 26);
      final chunk = await _requestRoute(
        coords: stops
            .sublist(first, last)
            .map((p) => '${p.longitude},${p.latitude}')
            .toList(),
        estimateType: 'OSRM Multi-Stop Road Network',
      );
      distance += chunk.distanceMeters;
      duration += chunk.durationSeconds;
      if (!chunk.isRealRoad ||
          (geometry.isNotEmpty && geometry.last != chunk.routeGeometry.first)) {
        complete = false;
      } else if (complete) {
        geometry.addAll(chunk.routeGeometry.skip(geometry.isEmpty ? 0 : 1));
      }
    }
    final result = RouteResult(
      distanceMeters: distance,
      durationSeconds: duration,
      routeGeometry: complete ? geometry : const [],
      estimatedArrivalTime: DateTime.now().add(Duration(seconds: duration)),
      estimateType: complete
          ? 'OSRM Multi-Stop Road Network'
          : 'Multi-Stop Estimate',
      isRealRoad: complete,
    );
    if (complete) _store(cacheKey, result);
    return result;
  }

  Future<RouteResult> _requestRoute({
    required List<String> coords,
    required String estimateType,
  }) async {
    final path = coords.join(';');
    for (final host in _hosts) {
      try {
        final url = Uri.parse(
          '$host/$path?overview=full&geometries=geojson&alternatives=false',
        );
        final response = await _client
            .get(
              url,
              headers: {
                'User-Agent': 'DelevieryDMS/1.0 (delivery dispatch app)',
                'Accept': 'application/json',
              },
            )
            .timeout(_timeout);

        if (response.statusCode == 429) {
          debugPrint('OSRM rate limited');
          continue;
        }
        if (response.statusCode != 200) {
          debugPrint('OSRM ${response.statusCode} on $host, trying next host');
          continue;
        }

        final data = jsonDecode(response.body);
        if (data is! Map || data['code'] != 'Ok') {
          debugPrint(
            'OSRM bad payload from $host: ${data is Map ? data['code'] : data}',
          );
          continue;
        }
        final routes = data['routes'];
        if (routes is! List || routes.isEmpty) continue;

        final firstRoute = routes.first as Map;
        final distanceMeters = (firstRoute['distance'] as num).toDouble();
        final durationSeconds = math.max(
          60,
          (firstRoute['duration'] as num).round(),
        );
        final rawCoords = firstRoute['geometry']['coordinates'] as List;

        final geometry = rawCoords.map<LatLng>((c) {
          final lng = (c[0] as num).toDouble();
          final lat = (c[1] as num).toDouble();
          return LatLng(lat, lng);
        }).toList();

        if (geometry.length < 2) continue;

        return RouteResult(
          distanceMeters: distanceMeters,
          durationSeconds: durationSeconds,
          routeGeometry: geometry,
          estimatedArrivalTime: DateTime.now().add(
            Duration(seconds: durationSeconds),
          ),
          isTrafficAware: false,
          estimateType: estimateType,
          isRealRoad: true,
        );
      } catch (e) {
        debugPrint('OSRM request failed');
      }
    }

    // Keep the numerical estimate, but never draw a guessed road.
    final first = coords.first.split(',');
    final last = coords.last.split(',');
    final origin = LatLng(double.parse(first[1]), double.parse(first[0]));
    final destination = LatLng(double.parse(last[1]), double.parse(last[0]));
    final straightLineKm = GeoCalculator.distanceBetweenKm(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );
    final roadDistanceKm = straightLineKm * _urbanRoadDetourFactor;
    final hours = roadDistanceKm / _averageCourierSpeedKmh;

    return RouteResult(
      distanceMeters: roadDistanceKm * 1000,
      durationSeconds: math.max(60, (hours * 3600).round()),
      routeGeometry: const [],
      estimatedArrivalTime: DateTime.now().add(
        Duration(seconds: math.max(60, (hours * 3600).round())),
      ),
      isTrafficAware: false,
      estimateType: 'Direct estimate (routing unavailable)',
      isRealRoad: false,
    );
  }

  void _store(String key, RouteResult result) {
    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = result;
  }

  String _snap(LatLng p, int decimals) =>
      '${p.latitude.toStringAsFixed(decimals)},${p.longitude.toStringAsFixed(decimals)}';
}

/// Offline routing used by tests and demo builds. Produces a synthetic
/// street-like geometry, never used by the production wiring.
class MockRoutingService implements RoutingService {
  static const double _urbanRoadDetourFactor = 1.28;
  static const double _averageCourierSpeedKmh = 32.0;

  @override
  Future<RouteResult> getRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    await Future.delayed(const Duration(milliseconds: 20));

    final straightLineKm = GeoCalculator.distanceBetweenKm(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );

    final roadDistanceKm = straightLineKm * _urbanRoadDetourFactor;
    final distanceMeters = roadDistanceKm * 1000;
    final hours = roadDistanceKm / _averageCourierSpeedKmh;
    final durationSeconds = math.max(60, (hours * 3600).round());
    final arrivalTime = DateTime.now().add(Duration(seconds: durationSeconds));

    final geometry = generateRealisticUrbanRoadGeometry(origin, destination);

    return RouteResult(
      distanceMeters: distanceMeters,
      durationSeconds: durationSeconds,
      routeGeometry: geometry,
      estimatedArrivalTime: arrivalTime,
      isTrafficAware: false,
      estimateType: 'Road Network Model (32 km/h Urban Avg)',
      isRealRoad: false,
    );
  }

  @override
  Future<RouteResult> getMultiStopRoute({
    required LatLng origin,
    required List<LatLng> waypoints,
  }) async {
    if (waypoints.isEmpty) {
      return getRoute(origin: origin, destination: origin);
    }

    double totalDistanceMeters = 0;
    int totalDurationSeconds = 0;
    final allGeometry = <LatLng>[origin];
    LatLng current = origin;

    for (final stop in waypoints) {
      final leg = await getRoute(origin: current, destination: stop);
      totalDistanceMeters += leg.distanceMeters;
      totalDurationSeconds += leg.durationSeconds;
      if (leg.routeGeometry.isNotEmpty) {
        allGeometry.addAll(leg.routeGeometry.skip(1));
      }
      current = stop;
    }

    return RouteResult(
      distanceMeters: totalDistanceMeters,
      durationSeconds: totalDurationSeconds,
      routeGeometry: allGeometry,
      estimatedArrivalTime: DateTime.now().add(
        Duration(seconds: totalDurationSeconds),
      ),
      isTrafficAware: false,
      estimateType: 'Multi-Stop Urban Route Model',
      isRealRoad: false,
    );
  }
}
