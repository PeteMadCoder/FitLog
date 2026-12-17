import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog_app/features/tracking/models/gps_point.dart';
import 'package:fitlog_app/features/tracking/services/tracking_task_handler.dart';

void main() {
  group('TrackingTaskHandler helpers Tests', () {
    group('gpsPointFromPlatformEvent', () {
      test('parses a complete native location event', () {
        final point = gpsPointFromPlatformEvent({
          'timestamp': 1782577941435,
          'latitude': 41.2807555,
          'longitude': -8.6190426,
          'altitude': 172.3,
          'accuracy': 4.5,
          'speed': 1.25,
          'provider': 'gps',
        });

        expect(point, isNotNull);
        expect(point!.timestamp,
            DateTime.fromMillisecondsSinceEpoch(1782577941435));
        expect(point.latitude, 41.2807555);
        expect(point.longitude, -8.6190426);
        expect(point.altitude, 172.3);
        expect(point.accuracy, 4.5);
        expect(point.speed, 1.25);
      });

      test('keeps missing optional values as null', () {
        final point = gpsPointFromPlatformEvent({
          'timestamp': 1782577941435,
          'latitude': 41,
          'longitude': -8,
          'altitude': null,
          'accuracy': null,
          'speed': null,
        });

        expect(point, isNotNull);
        expect(point!.latitude, 41.0);
        expect(point.longitude, -8.0);
        expect(point.altitude, isNull);
        expect(point.accuracy, isNull);
        expect(point.speed, isNull);
      });

      test('falls back to the current time without a timestamp', () {
        final before = DateTime.now();
        final point =
            gpsPointFromPlatformEvent({'latitude': 41.0, 'longitude': -8.0});
        expect(point, isNotNull);
        expect(point!.timestamp.isBefore(before), isFalse);
      });

      test('accepts events explicitly typed as location', () {
        final point = gpsPointFromPlatformEvent({
          'type': 'location',
          'timestamp': 1782577941435,
          'latitude': 41.0,
          'longitude': -8.0,
        });
        expect(point, isNotNull);
      });

      test('returns null for status events', () {
        expect(
          gpsPointFromPlatformEvent({'type': 'providerState', 'enabled': true}),
          isNull,
        );
        expect(
          gpsPointFromPlatformEvent({
            'type': 'gnssSatellites',
            'latitude': 41.0,
            'longitude': -8.0,
          }),
          isNull,
        );
      });

      test('returns null for malformed events', () {
        expect(gpsPointFromPlatformEvent(null), isNull);
        expect(gpsPointFromPlatformEvent('not a map'), isNull);
        expect(gpsPointFromPlatformEvent({'latitude': 41.0}), isNull);
        expect(
          gpsPointFromPlatformEvent({'latitude': '41', 'longitude': -8.0}),
          isNull,
        );
      });
    });

    test('gpsPointToMainIsolateMessage produces the JSON the notifier reads',
        () {
      final point = GpsPoint()
        ..timestamp = DateTime.utc(2026, 6, 27, 16, 32, 21, 435)
        ..latitude = 41.2807555
        ..longitude = -8.6190426
        ..altitude = 172.3
        ..accuracy = 4.5
        ..speed = null;

      final json =
          jsonDecode(gpsPointToMainIsolateMessage(point)) as Map<String, dynamic>;

      expect(json['type'], 'gpsPoint');
      expect(DateTime.parse(json['timestamp'] as String), point.timestamp);
      expect(json['latitude'], 41.2807555);
      expect(json['longitude'], -8.6190426);
      expect(json['altitude'], 172.3);
      expect(json['accuracy'], 4.5);
      expect(json['speed'], isNull);
    });
  });
}
