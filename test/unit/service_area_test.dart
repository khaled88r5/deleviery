import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:deleviery/core/utils/geo_calculator.dart';
import 'package:deleviery/features/drivers/domain/entities/driver_service_area.dart';

void main() {
  group('Service Area & Geo Polygon Containment Tests', () {
    test('isPointInCircle accurately detects points within and outside radius', () {
      // Cairo Downtown center
      const centerLat = 30.0444;
      const centerLng = 31.2357;
      const radiusMeters = 3000.0; // 3 km

      // Point ~1.2 km away (Tahrir / Opera) -> Inside
      const insideLat = 30.0420;
      const insideLng = 31.2250;
      expect(
        GeoCalculator.isPointInCircle(
          pointLat: insideLat,
          pointLng: insideLng,
          centerLat: centerLat,
          centerLng: centerLng,
          radiusMeters: radiusMeters,
        ),
        isTrue,
      );

      // Point ~12 km away (Pyramids of Giza) -> Outside
      const outsideLat = 29.9792;
      const outsideLng = 31.1342;
      expect(
        GeoCalculator.isPointInCircle(
          pointLat: outsideLat,
          pointLng: outsideLng,
          centerLat: centerLat,
          centerLng: centerLng,
          radiusMeters: radiusMeters,
        ),
        isFalse,
      );
    });

    test('isPointInPolygon uses ray-casting to accurately test polygon containment', () {
      // Triangle / Quadrilateral around Central Cairo
      final polygon = [
        const LatLng(30.0600, 31.2100), // North West
        const LatLng(30.0600, 31.2500), // North East
        const LatLng(30.0300, 31.2500), // South East
        const LatLng(30.0300, 31.2100), // South West
      ];

      // Point strictly inside
      const insideLat = 30.0450;
      const insideLng = 31.2300;
      expect(GeoCalculator.isPointInPolygon(pointLat: insideLat, pointLng: insideLng, polygon: polygon), isTrue);

      // Point outside (Far East)
      const outsideLat = 30.0450;
      const outsideLng = 31.3500;
      expect(GeoCalculator.isPointInPolygon(pointLat: outsideLat, pointLng: outsideLng, polygon: polygon), isFalse);

      // Point outside (North)
      const outsideNorthLat = 30.1000;
      const outsideNorthLng = 31.2300;
      expect(GeoCalculator.isPointInPolygon(pointLat: outsideNorthLat, pointLng: outsideNorthLng, polygon: polygon), isFalse);
    });

    test('DriverServiceArea entity delegates to GeoCalculator', () {
      final now = DateTime.now();
      final circleArea = DriverServiceArea(
        id: 'AREA-01',
        name: 'Dokki Circle',
        driverId: 'DRV-01',
        areaType: ServiceAreaType.circle,
        centerLatitude: 30.0385,
        centerLongitude: 31.2115,
        radiusMeters: 4000,
        createdAt: now,
        updatedAt: now,
      );

      // Inside Dokki circle
      expect(circleArea.containsCoordinate(30.0400, 31.2150), isTrue);

      // Outside Dokki circle (Heliopolis)
      expect(circleArea.containsCoordinate(30.1100, 31.3400), isFalse);
    });

    test('computePolygonCentroid calculates valid average coordinate', () {
      final points = [
        const LatLng(10.0, 20.0),
        const LatLng(20.0, 20.0),
        const LatLng(20.0, 40.0),
        const LatLng(10.0, 40.0),
      ];

      final centroid = GeoCalculator.computePolygonCentroid(points);
      expect(centroid.latitude, closeTo(15.0, 0.001));
      expect(centroid.longitude, closeTo(30.0, 0.001));
    });
  });
}
