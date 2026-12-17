import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog_app/features/tracking/models/gps_diagnostics.dart';

void main() {
  group('GpsDiagnostics Tests', () {
    test('survives a JSON round trip through the isolate message format', () {
      final original = GpsDiagnostics(
        fixesReceived: 12,
        fixesAccepted: 9,
        droppedByReason: const {'lowAccuracy': 2, 'implausibleJump': 1},
        acceptedBySource: const {'gps': 7, 'network': 2},
        lastFixAccuracy: 7.5,
        lastFixReceivedAt: DateTime.utc(2026, 12, 17, 10, 0, 5),
        satellitesInView: 14,
        satellitesUsed: 6,
        gpsProviderEnabled: true,
        gnssEngineRunning: true,
        lastError: 'PlatformException(PERMISSION_DENIED)',
      );

      final message = jsonEncode(original.toJson());
      final decoded = jsonDecode(message) as Map<String, dynamic>;
      expect(decoded['type'], gpsDiagnosticsMessageType);

      final restored = GpsDiagnostics.fromJson(decoded);
      expect(restored.fixesReceived, 12);
      expect(restored.fixesAccepted, 9);
      expect(restored.droppedByReason,
          {'lowAccuracy': 2, 'implausibleJump': 1});
      expect(restored.acceptedBySource, {'gps': 7, 'network': 2});
      expect(restored.lastFixAccuracy, 7.5);
      expect(restored.lastFixReceivedAt, DateTime.utc(2026, 12, 17, 10, 0, 5));
      expect(restored.satellitesInView, 14);
      expect(restored.satellitesUsed, 6);
      expect(restored.gpsProviderEnabled, isTrue);
      expect(restored.gnssEngineRunning, isTrue);
      expect(restored.lastError, 'PlatformException(PERMISSION_DENIED)');
    });

    test('fromJson falls back to defaults for missing or malformed values', () {
      final restored = GpsDiagnostics.fromJson({
        'type': gpsDiagnosticsMessageType,
        'droppedByReason': 'not a map',
        'lastFixReceivedAt': 'not a date',
      });
      expect(restored.fixesReceived, 0);
      expect(restored.fixesAccepted, 0);
      expect(restored.droppedByReason, isEmpty);
      expect(restored.acceptedBySource, isEmpty);
      expect(restored.lastFixReceivedAt, isNull);
      expect(restored.satellitesInView, isNull);
      expect(restored.gpsProviderEnabled, isNull);
      expect(restored.lastError, isNull);
    });
  });
}
