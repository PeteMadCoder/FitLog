import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog_app/features/tracking/models/gps_point.dart';
import 'package:fitlog_app/features/tracking/services/gps_diagnostics_recorder.dart';
import 'package:fitlog_app/features/tracking/services/gps_point_filter.dart';

GpsPoint _point({double? accuracy}) => GpsPoint()
  ..timestamp = DateTime.utc(2026, 12, 17, 10)
  ..latitude = 41.28
  ..longitude = -8.62
  ..accuracy = accuracy;

void main() {
  group('GpsDiagnosticsRecorder Tests', () {
    final clockTime = DateTime.utc(2026, 12, 17, 10, 0, 30);
    late GpsDiagnosticsRecorder recorder;

    setUp(() {
      recorder = GpsDiagnosticsRecorder(clock: () => clockTime);
    });

    test('starts empty', () {
      final d = recorder.snapshot();
      expect(d.fixesReceived, 0);
      expect(d.fixesAccepted, 0);
      expect(d.droppedByReason, isEmpty);
      expect(d.lastFixReceivedAt, isNull);
      expect(d.satellitesInView, isNull);
      expect(d.gpsProviderEnabled, isNull);
      expect(d.gnssEngineRunning, isNull);
      expect(d.lastError, isNull);
    });

    test('counts accepted and dropped fixes per reason', () {
      recorder.recordFix(_point(accuracy: 5), GpsFixVerdict.accepted);
      recorder.recordFix(_point(accuracy: 80), GpsFixVerdict.lowAccuracy);
      recorder.recordFix(_point(accuracy: 90), GpsFixVerdict.lowAccuracy);
      recorder.recordFix(_point(accuracy: 6), GpsFixVerdict.implausibleJump);

      final d = recorder.snapshot();
      expect(d.fixesReceived, 4);
      expect(d.fixesAccepted, 1);
      expect(d.droppedByReason, {'lowAccuracy': 2, 'implausibleJump': 1});
      expect(d.lastFixAccuracy, 6);
      expect(d.lastFixReceivedAt, clockTime);
    });

    test('counts accepted fixes per source', () {
      recorder.recordFix(_point(accuracy: 5), GpsFixVerdict.accepted);
      recorder.recordFix(_point(accuracy: 20), GpsFixVerdict.accepted,
          source: LocationSource.network);
      recorder.recordFix(_point(accuracy: 20), GpsFixVerdict.gpsPreferred,
          source: LocationSource.network);

      final d = recorder.snapshot();
      expect(d.acceptedBySource, {'gps': 1, 'network': 1});
      expect(d.droppedByReason, {'gpsPreferred': 1});
    });

    test('records provider, engine and satellite status events', () {
      expect(
        recorder.recordStatusEvent({'type': 'providerState', 'enabled': true}),
        isTrue,
      );
      expect(
        recorder.recordStatusEvent({'type': 'gnssEngine', 'running': false}),
        isTrue,
      );
      expect(
        recorder.recordStatusEvent({
          'type': 'gnssSatellites',
          'satellitesInView': 14,
          'satellitesUsed': 0,
        }),
        isTrue,
      );

      final d = recorder.snapshot();
      expect(d.gpsProviderEnabled, isTrue);
      expect(d.gnssEngineRunning, isFalse);
      expect(d.satellitesInView, 14);
      expect(d.satellitesUsed, 0);
    });

    test('does not consume location events or malformed status events', () {
      expect(
        recorder.recordStatusEvent(
            {'type': 'location', 'latitude': 41.0, 'longitude': -8.0}),
        isFalse,
      );
      expect(
        recorder.recordStatusEvent({'latitude': 41.0, 'longitude': -8.0}),
        isFalse,
      );
      expect(
        recorder.recordStatusEvent({'type': 'providerState', 'enabled': 'yes'}),
        isFalse,
      );
      expect(
        recorder.recordStatusEvent({'type': 'gnssSatellites'}),
        isFalse,
      );
    });

    test('keeps the most recent error', () {
      recorder.recordError(Exception('first'));
      recorder.recordError(Exception('second'));
      expect(recorder.snapshot().lastError, 'Exception: second');
    });

    test('snapshot is not affected by later recordings', () {
      final before = recorder.snapshot();
      recorder.recordFix(_point(accuracy: 80), GpsFixVerdict.lowAccuracy);
      expect(before.fixesReceived, 0);
      expect(before.droppedByReason, isEmpty);
    });
  });
}
