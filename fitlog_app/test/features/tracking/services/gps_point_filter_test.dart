import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog_app/features/tracking/models/gps_point.dart';
import 'package:fitlog_app/features/tracking/services/gps_point_filter.dart';

final _start = DateTime.utc(2026, 6, 27, 16, 32, 0);

GpsPoint _point(
  double lat,
  double lon, {
  required double seconds,
  double? accuracy = 5.0,
}) {
  return GpsPoint()
    ..timestamp = _start.add(Duration(milliseconds: (seconds * 1000).round()))
    ..latitude = lat
    ..longitude = lon
    ..accuracy = accuracy;
}

void main() {
  group('GpsPointFilter Tests', () {
    late GpsPointFilter filter;

    setUp(() {
      filter = GpsPointFilter();
    });

    test('accepts the first valid fix and remembers it', () {
      final p = _point(41.28, -8.62, seconds: 0);
      expect(filter.accept(p), isTrue);
      expect(filter.lastAccepted, same(p));
    });

    test('accepts a realistic walking track', () {
      // About 1.4 m/s northwards: 0.0000126 degrees of latitude per second.
      for (var i = 0; i < 60; i++) {
        final p = _point(41.28 + i * 0.0000126, -8.62, seconds: i.toDouble());
        expect(filter.accept(p), isTrue, reason: 'point $i');
      }
    });

    group('accuracy', () {
      test('rejects fixes worse than the accuracy limit', () {
        final p = _point(41.28, -8.62, seconds: 0, accuracy: 51.0);
        expect(filter.evaluate(p), GpsFixVerdict.lowAccuracy);
        expect(filter.accept(p), isFalse);
        expect(filter.lastAccepted, isNull);
      });

      test('accepts fixes exactly at the accuracy limit', () {
        final p = _point(41.28, -8.62, seconds: 0, accuracy: 50.0);
        expect(filter.accept(p), isTrue);
      });

      test('does not reject fixes without an accuracy value', () {
        final p = _point(41.28, -8.62, seconds: 0, accuracy: null);
        expect(filter.accept(p), isTrue);
      });

      test('respects a custom accuracy limit', () {
        filter = GpsPointFilter(maxAccuracyMeters: 10.0);
        expect(
          filter.evaluate(_point(41.28, -8.62, seconds: 0, accuracy: 11.0)),
          GpsFixVerdict.lowAccuracy,
        );
      });
    });

    group('coordinates', () {
      test('rejects (0, 0) placeholder fixes', () {
        expect(
          filter.evaluate(_point(0.0, 0.0, seconds: 0)),
          GpsFixVerdict.invalidCoordinates,
        );
      });

      test('rejects out-of-range and non-finite coordinates', () {
        expect(filter.evaluate(_point(91.0, 0.5, seconds: 0)),
            GpsFixVerdict.invalidCoordinates);
        expect(filter.evaluate(_point(10.0, -181.0, seconds: 0)),
            GpsFixVerdict.invalidCoordinates);
        expect(filter.evaluate(_point(double.nan, 1.0, seconds: 0)),
            GpsFixVerdict.invalidCoordinates);
        expect(filter.evaluate(_point(1.0, double.infinity, seconds: 0)),
            GpsFixVerdict.invalidCoordinates);
      });
    });

    group('ordering', () {
      test('rejects duplicate timestamps', () {
        filter.accept(_point(41.28, -8.62, seconds: 10));
        expect(
          filter.evaluate(_point(41.28, -8.62, seconds: 10)),
          GpsFixVerdict.outOfOrder,
        );
      });

      test('rejects fixes older than the last accepted one', () {
        filter.accept(_point(41.28, -8.62, seconds: 10));
        expect(
          filter.evaluate(_point(41.28, -8.62, seconds: 5)),
          GpsFixVerdict.outOfOrder,
        );
      });
    });

    group('speed plausibility', () {
      test('rejects a 1.2 km jump within 9 seconds', () {
        filter.accept(_point(41.2818737, -8.6253026, seconds: 0));
        final jump = _point(41.2840829, -8.610742, seconds: 8.758);
        expect(filter.evaluate(jump), GpsFixVerdict.implausibleJump);
        expect(filter.accept(jump), isFalse);
      });

      test('a rejected fix does not become the new reference', () {
        final anchor = _point(41.2818737, -8.6253026, seconds: 0);
        filter.accept(anchor);
        filter.accept(_point(41.2840829, -8.610742, seconds: 8.758));
        expect(filter.lastAccepted, same(anchor));
      });

      test('reported accuracies widen the allowed distance', () {
        // 300 m in 5 s exceeds 50 m/s * 5 s = 250 m on its own, but is
        // within the allowance once both 30 m accuracies are added.
        filter.accept(_point(41.28, -8.62, seconds: 0, accuracy: 30.0));
        final next = _point(41.28 + 300 / 111195, -8.62,
            seconds: 5, accuracy: 30.0);
        expect(filter.evaluate(next), GpsFixVerdict.accepted);
      });

      test('accepts a distant fix after a long signal gap', () {
        // 2 km after 5 minutes (6.7 m/s) is plausible, e.g. after a tunnel.
        filter.accept(_point(41.28, -8.62, seconds: 0));
        final afterGap = _point(41.28 + 2000 / 111195, -8.62, seconds: 300);
        expect(filter.accept(afterGap), isTrue);
      });

      test('recovers when the reference fix itself was wrong', () {
        // A wrong fix 1 km away was accepted as the first point. Correct
        // fixes must become reachable again instead of being rejected for
        // the rest of the workout.
        filter.accept(_point(41.29, -8.62, seconds: 0));
        final trueStart = 41.29 - 1000 / 111195;

        var recoveredAt = -1;
        for (var s = 1; s <= 60; s++) {
          if (filter.accept(_point(trueStart, -8.62, seconds: s.toDouble()))) {
            recoveredAt = s;
            break;
          }
        }
        expect(recoveredAt, inInclusiveRange(1, 25));
      });

      test('rejects the first cell-tower jump from a real broken recording',
          () {
        // Excerpt of a recording made with battery saver on: the walker was
        // standing still, then network fixes jumped between distant spots.
        filter.accept(_point(41.2818737, -8.6253026, seconds: 0, accuracy: null));

        final towerA = _point(41.2840829, -8.610742,
            seconds: 8.758, accuracy: null);
        final towerAgain = _point(41.2840829, -8.610742,
            seconds: 17.508, accuracy: null);

        expect(filter.accept(towerA), isFalse);
        expect(filter.accept(towerAgain), isFalse);
      });
    });

    group('location source', () {
      test('maps Android provider names to sources', () {
        expect(LocationSource.fromProviderName('gps'), LocationSource.gps);
        expect(LocationSource.fromProviderName(null), LocationSource.gps);
        expect(
            LocationSource.fromProviderName('network'), LocationSource.network);
        expect(LocationSource.fromProviderName('fused'), LocationSource.network);
      });

      test('accepts network fixes when no GPS fix was ever accepted', () {
        // Indoors: satellites never lock, Wi-Fi positions keep the track.
        expect(
          filter.accept(_point(41.28, -8.62, seconds: 0, accuracy: 20),
              source: LocationSource.network),
          isTrue,
        );
        expect(
          filter.accept(_point(41.28001, -8.62, seconds: 5, accuracy: 20),
              source: LocationSource.network),
          isTrue,
        );
      });

      test('refuses network fixes while GPS fixes are recent', () {
        filter.accept(_point(41.28, -8.62, seconds: 0));
        final network = _point(41.28001, -8.62, seconds: 9.9, accuracy: 20);
        expect(filter.evaluate(network, source: LocationSource.network),
            GpsFixVerdict.gpsPreferred);
        expect(filter.accept(network, source: LocationSource.network), isFalse);
      });

      test('falls back to network fixes after the GPS priority window', () {
        filter.accept(_point(41.28, -8.62, seconds: 0));
        final network = _point(41.28001, -8.62, seconds: 10, accuracy: 20);
        expect(filter.accept(network, source: LocationSource.network), isTrue);
      });

      test('network fixes do not extend the GPS priority window', () {
        filter.accept(_point(41.28, -8.62, seconds: 0));
        filter.accept(_point(41.28001, -8.62, seconds: 11, accuracy: 20),
            source: LocationSource.network);
        // Still no GPS for 12 s: the next network fix is accepted too.
        expect(
          filter.accept(_point(41.28002, -8.62, seconds: 12, accuracy: 20),
              source: LocationSource.network),
          isTrue,
        );
      });

      test('GPS fixes are accepted right after network fixes', () {
        filter.accept(_point(41.28, -8.62, seconds: 0, accuracy: 20),
            source: LocationSource.network);
        expect(filter.accept(_point(41.28001, -8.62, seconds: 1)), isTrue);
      });

      test('network fixes are still subject to accuracy and speed checks', () {
        expect(
          filter.evaluate(_point(41.28, -8.62, seconds: 0, accuracy: 600),
              source: LocationSource.network),
          GpsFixVerdict.lowAccuracy,
        );
        filter.accept(_point(41.2818737, -8.6253026, seconds: 0, accuracy: 20),
            source: LocationSource.network);
        expect(
          filter.evaluate(_point(41.2840829, -8.610742, seconds: 8.758,
              accuracy: 20), source: LocationSource.network),
          GpsFixVerdict.implausibleJump,
        );
      });

      test('reset also forgets the last GPS fix time', () {
        filter.accept(_point(41.28, -8.62, seconds: 0));
        filter.reset();
        expect(
          filter.accept(_point(41.28, -8.62, seconds: 1, accuracy: 20),
              source: LocationSource.network),
          isTrue,
        );
      });
    });

    test('reset forgets the reference fix', () {
      filter.accept(_point(41.28, -8.62, seconds: 0));
      filter.reset();
      expect(filter.lastAccepted, isNull);
      // A fix far away and at an earlier time is accepted after a reset.
      expect(filter.accept(_point(38.72, -9.14, seconds: -100)), isTrue);
    });
  });
}
