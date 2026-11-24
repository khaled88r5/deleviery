import 'package:flutter_test/flutter_test.dart';
import 'package:deleviery/core/utils/geo_calculator.dart';

void main() {
  group('GeoCalculator Tests', () {
    test('Calculates distance between Cairo Dokki and Pyramids of Giza accurately', () {
      // Cairo Dokki: 30.0385, 31.2115
      // Pyramids of Giza: 29.9792, 31.1342
      final distance = GeoCalculator.distanceBetweenKm(30.0385, 31.2115, 29.9792, 31.1342);

      // Distance should be approximately 9.9 - 10.5 km
      expect(distance, greaterThan(8.0));
      expect(distance, lessThan(12.0));
      expect(GeoCalculator.formatDistance(distance), contains('km'));
    });

    test('Calculates distance in Paris between Eiffel Tower and Louvre', () {
      // Eiffel Tower: 48.8584, 2.2945
      // Musée du Louvre: 48.8606, 2.3376
      final distance = GeoCalculator.distanceBetweenKm(48.8584, 2.2945, 48.8606, 2.3376);

      // Distance is ~3.1 km across the Seine
      expect(distance, greaterThan(2.5));
      expect(distance, lessThan(4.0));
      expect(GeoCalculator.formatDistance(distance), '3.2 km');
    });

    test('Formats short distances in meters', () {
      expect(GeoCalculator.formatDistance(0.45), '450 m');
      expect(GeoCalculator.formatDistance(0.08), '80 m');
    });
  });
}
