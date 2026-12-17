import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog_app/core/utils/geo_utils.dart';

void main() {
  group('GeoUtils Tests', () {
    test('distance between identical points is zero', () {
      expect(GeoUtils.distanceMeters(41.28, -8.62, 41.28, -8.62), 0.0);
    });

    test('0.001 degree of latitude is about 111 meters', () {
      final distance =
          GeoUtils.distanceMeters(40.7128, -74.0060, 40.7138, -74.0060);
      expect(distance, closeTo(111.2, 0.5));
    });

    test('long distances are computed correctly (New York to Los Angeles)',
        () {
      final distance =
          GeoUtils.distanceMeters(40.7128, -74.0060, 34.0522, -118.2437);
      expect(distance, closeTo(3936000, 10000));
    });

    test('distance is symmetric', () {
      final ab = GeoUtils.distanceMeters(41.2818737, -8.6253026, 41.2840829,
          -8.610742);
      final ba = GeoUtils.distanceMeters(41.2840829, -8.610742, 41.2818737,
          -8.6253026);
      expect(ab, closeTo(ba, 1e-6));
    });
  });
}
