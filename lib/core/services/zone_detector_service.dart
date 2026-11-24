import 'package:latlong2/latlong.dart';
import '../utils/geo_calculator.dart';

class ZoneDefinition {
  final String name;
  final LatLng centroid;
  final double radiusKm;
  final String arabicDescription;

  const ZoneDefinition({
    required this.name,
    required this.centroid,
    required this.radiusKm,
    required this.arabicDescription,
  });
}

class ZoneDetectorService {
  static const List<ZoneDefinition> _knownZones = [
    ZoneDefinition(
      name: 'Cairo - Dokki & Mohandessin',
      centroid: LatLng(30.0450, 31.2100),
      radiusKm: 4.5,
      arabicDescription: 'الدقي، المهندسين، العجوزة، ميت عقبة',
    ),
    ZoneDefinition(
      name: 'Giza - Pyramids & West',
      centroid: LatLng(29.9800, 31.1350),
      radiusKm: 7.0,
      arabicDescription: 'هضبة الأهرامات، فيصل، الهرم، الرماية، نزلة السمان',
    ),
    ZoneDefinition(
      name: 'Cairo - Central & Giza',
      centroid: LatLng(30.0444, 31.2357),
      radiusKm: 5.0,
      arabicDescription: 'وسط البلد، ميدان التحرير، الزمالك، جاردن سيتي، بولاق',
    ),
    ZoneDefinition(
      name: 'Cairo - Nasr City & Heliopolis',
      centroid: LatLng(30.0650, 31.3350),
      radiusKm: 8.0,
      arabicDescription: 'مدينة نصر، مصر الجديدة، النزهة، شيراتون، العباسية',
    ),
    ZoneDefinition(
      name: 'Cairo - Maadi & Helwan',
      centroid: LatLng(29.9600, 31.2600),
      radiusKm: 9.0,
      arabicDescription: 'المعادي، دجلة، دار السلام، طرة، حلوان',
    ),
    ZoneDefinition(
      name: 'New Cairo & Fifth Settlement',
      centroid: LatLng(30.0150, 31.4300),
      radiusKm: 12.0,
      arabicDescription: 'القاهرة الجديدة، التجمع الخامس، التجمع الأول، الرحاب، مدينتي',
    ),
    ZoneDefinition(
      name: '6th of October & Zayed',
      centroid: LatLng(30.0100, 30.9700),
      radiusKm: 14.0,
      arabicDescription: 'مدينة 6 أكتوبر، الشيخ زايد، المحور، الحصري، التوسعات الشمالية',
    ),
    ZoneDefinition(
      name: 'Alexandria - Downtown & Corniche',
      centroid: LatLng(31.2001, 29.9187),
      radiusKm: 15.0,
      arabicDescription: 'الإسكندرية، محطة الرمل، الكورنيش، سموحة، سيدي جابر',
    ),
  ];

  static List<String> get allZoneNames => _knownZones.map((z) => z.name).toList();

  /// Automatically detects which zone an order belongs to based on destination GPS coordinates
  static String detectZone({
    required double latitude,
    required double longitude,
    String defaultFallback = 'Cairo - Central & Giza',
  }) {
    // Check if coordinates match international test coords
    if (latitude > 40.0) {
      return 'Long Distance Dummy Order';
    }

    final target = LatLng(latitude, longitude);
    ZoneDefinition? closestZone;
    double minDistanceKm = double.infinity;

    for (final zone in _knownZones) {
      final dist = GeoCalculator.distanceBetweenKm(
        target.latitude,
        target.longitude,
        zone.centroid.latitude,
        zone.centroid.longitude,
      );

      // If it falls within the zone's defined radius
      if (dist <= zone.radiusKm) {
        return zone.name;
      }

      if (dist < minDistanceKm) {
        minDistanceKm = dist;
        closestZone = zone;
      }
    }

    // Fallback to the nearest zone centroid
    return closestZone?.name ?? defaultFallback;
  }
}
