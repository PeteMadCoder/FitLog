import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog_app/features/tracking/models/gps_diagnostics.dart';
import 'package:fitlog_app/features/tracking/widgets/gps_diagnostics_panel.dart';

void main() {
  group('GpsDiagnosticsPanel Tests', () {
    final now = DateTime.utc(2026, 12, 17, 10, 0, 30);

    test('describes the waiting state before any diagnostics arrive', () {
      expect(GpsDiagnosticsPanel.describe(null, now),
          ['Waiting for diagnostics...']);
    });

    test('describes the "searching, no fix yet" situation', () {
      const d = GpsDiagnostics(
        satellitesInView: 14,
        satellitesUsed: 0,
        gpsProviderEnabled: true,
        gnssEngineRunning: true,
      );
      expect(GpsDiagnosticsPanel.describe(d, now), [
        'GPS: on | Engine: running',
        'Satellites: 0 used / 14 in view',
        'Fixes: 0 received, 0 accepted',
        'Last fix: none',
        'Dropped: none',
      ]);
    });

    test('describes received fixes, drops and errors', () {
      final d = GpsDiagnostics(
        fixesReceived: 10,
        fixesAccepted: 3,
        droppedByReason: const {'lowAccuracy': 7},
        lastFixAccuracy: 64.4,
        lastFixReceivedAt: now.subtract(const Duration(seconds: 2)),
        lastError: 'boom',
      );
      expect(GpsDiagnosticsPanel.describe(d, now), [
        'GPS: unknown | Engine: unknown',
        'Satellites: unknown',
        'Fixes: 10 received, 3 accepted',
        'Last fix: 64 m, 2 s ago',
        'Dropped: lowAccuracy 7',
        'Error: boom',
      ]);
    });

    test('shows accepted fixes per source', () {
      const d = GpsDiagnostics(
        fixesReceived: 9,
        fixesAccepted: 8,
        acceptedBySource: {'gps': 5, 'network': 3},
      );
      expect(GpsDiagnosticsPanel.describe(d, now),
          contains('Fixes: 9 received, 8 accepted (gps 5, network 3)'));
    });

    testWidgets('renders the title and every line', (tester) async {
      const d = GpsDiagnostics(gpsProviderEnabled: false);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: GpsDiagnosticsPanel(diagnostics: d, now: now)),
      ));

      expect(find.text('GPS DIAGNOSTICS (DEV)'), findsOneWidget);
      expect(find.text('GPS: off | Engine: unknown'), findsOneWidget);
      expect(find.text('Last fix: none'), findsOneWidget);
    });
  });
}
