import 'package:latlong2/latlong.dart';

class LocationLinkParser {
  /// Known Egyptian location landmarks for common address keywords
  static final Map<String, LatLng> _knownAreaPresets = {
    'dokki': const LatLng(30.0385, 31.2115),
    'الدقي': const LatLng(30.0385, 31.2115),
    'tahrir': const LatLng(30.0444, 31.2357),
    'التحرير': const LatLng(30.0444, 31.2357),
    'وسط البلد': const LatLng(30.0444, 31.2357),
    'downtown': const LatLng(30.0444, 31.2357),
    'nasr city': const LatLng(30.0561, 31.3301),
    'مدينة نصر': const LatLng(30.0561, 31.3301),
    'heliopolis': const LatLng(30.0866, 31.3218),
    'مصر الجديدة': const LatLng(30.0866, 31.3218),
    'maadi': const LatLng(29.9602, 31.2569),
    'المعادي': const LatLng(29.9602, 31.2569),
    'new cairo': const LatLng(30.0131, 31.4289),
    'التجمع': const LatLng(30.0131, 31.4289),
    'القاهرة الجديدة': const LatLng(30.0131, 31.4289),
    'giza': const LatLng(29.9870, 31.2118),
    'الجيزة': const LatLng(29.9870, 31.2118),
    'pyramids': const LatLng(29.9792, 31.1342),
    'الاهرامات': const LatLng(29.9792, 31.1342),
    'الأهرامات': const LatLng(29.9792, 31.1342),
    'october': const LatLng(29.9737, 30.9529),
    'أكتوبر': const LatLng(29.9737, 30.9529),
    '6 اكتوبر': const LatLng(29.9737, 30.9529),
    'zayed': const LatLng(30.0535, 30.9856),
    'الشيخ زايد': const LatLng(30.0535, 30.9856),
    'shubra': const LatLng(30.1067, 31.2483),
    'شبرا': const LatLng(30.1067, 31.2483),
    'alexandria': const LatLng(31.2001, 29.9187),
    'الاسكندرية': const LatLng(31.2001, 29.9187),
    'الإسكندرية': const LatLng(31.2001, 29.9187),
  };

  /// Parses latitude and longitude from a Google Maps link, raw coordinates, or address keywords
  static LatLng? parseLocation(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return null;

    // 1. Check for raw numeric coordinates like "30.0444, 31.2357" or "30.0444 31.2357"
    final rawCoordRegex = RegExp(r'^(-?\d{1,2}\.\d+)[,\s]+(-?\d{1,3}\.\d+)$');
    final rawMatch = rawCoordRegex.firstMatch(trimmed);
    if (rawMatch != null) {
      final lat = double.tryParse(rawMatch.group(1)!);
      final lng = double.tryParse(rawMatch.group(2)!);
      if (_isValidCoordinate(lat, lng)) {
        return LatLng(lat!, lng!);
      }
    }

    // 2. Check for URL patterns containing coordinates
    // Matches @lat,lng e.g. @30.044421,31.235712,15z
    final atRegex = RegExp(r'@(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)');
    final atMatch = atRegex.firstMatch(trimmed);
    if (atMatch != null) {
      final lat = double.tryParse(atMatch.group(1)!);
      final lng = double.tryParse(atMatch.group(2)!);
      if (_isValidCoordinate(lat, lng)) {
        return LatLng(lat!, lng!);
      }
    }

    // Matches ?q=lat,lng or &q=lat,lng or ?ll=lat,lng or query=lat,lng
    final queryRegex = RegExp(r'[?&](?:q|ll|query)=(-?\d{1,2}\.\d+)[,%20]+(-?\d{1,3}\.\d+)');
    final queryMatch = queryRegex.firstMatch(trimmed);
    if (queryMatch != null) {
      final lat = double.tryParse(queryMatch.group(1)!);
      final lng = double.tryParse(queryMatch.group(2)!);
      if (_isValidCoordinate(lat, lng)) {
        return LatLng(lat!, lng!);
      }
    }

    // Matches destination=lat,lng
    final destRegex = RegExp(r'destination=(-?\d{1,2}\.\d+)[,%20]+(-?\d{1,3}\.\d+)');
    final destMatch = destRegex.firstMatch(trimmed);
    if (destMatch != null) {
      final lat = double.tryParse(destMatch.group(1)!);
      final lng = double.tryParse(destMatch.group(2)!);
      if (_isValidCoordinate(lat, lng)) {
        return LatLng(lat!, lng!);
      }
    }

    // Matches geo:lat,lng
    final geoRegex = RegExp(r'geo:(-?\d{1,2}\.\d+),(-?\d{1,3}\.\d+)');
    final geoMatch = geoRegex.firstMatch(trimmed);
    if (geoMatch != null) {
      final lat = double.tryParse(geoMatch.group(1)!);
      final lng = double.tryParse(geoMatch.group(2)!);
      if (_isValidCoordinate(lat, lng)) {
        return LatLng(lat!, lng!);
      }
    }

    // 3. Any pair of decimal numbers within the string
    final looseRegex = RegExp(r'(-?\d{1,2}\.\d{4,})[,\s/]+(-?\d{1,3}\.\d{4,})');
    final looseMatch = looseRegex.firstMatch(trimmed);
    if (looseMatch != null) {
      final lat = double.tryParse(looseMatch.group(1)!);
      final lng = double.tryParse(looseMatch.group(2)!);
      if (_isValidCoordinate(lat, lng)) {
        return LatLng(lat!, lng!);
      }
    }

    // 4. Keyword matching for Egyptian zones
    final lower = trimmed.toLowerCase();
    for (final entry in _knownAreaPresets.entries) {
      if (lower.contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }

    return null;
  }

  static bool _isValidCoordinate(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }
}
