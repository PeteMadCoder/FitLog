import 'package:flutter/material.dart';
import 'package:fitlog_app/features/tracking/models/gps_diagnostics.dart';

/// Developer-only overlay showing the live state of the GPS pipeline.
///
/// It answers the questions needed to debug missing or broken tracks:
/// is GPS switched on, is the GNSS engine running, how many satellites are
/// seen and used, do fixes arrive, and why are they dropped.
class GpsDiagnosticsPanel extends StatelessWidget {
  const GpsDiagnosticsPanel({super.key, required this.diagnostics, this.now});

  /// Latest diagnostics, or null if none have arrived yet.
  final GpsDiagnostics? diagnostics;

  /// Reference time for "seconds ago". Defaults to the current time.
  final DateTime? now;

  /// Builds the text lines shown in the panel.
  static List<String> describe(GpsDiagnostics? d, DateTime now) {
    if (d == null) return const ['Waiting for diagnostics...'];

    String flag(bool? value, String on, String off) =>
        value == null ? 'unknown' : (value ? on : off);

    final satellites = d.satellitesInView == null
        ? 'unknown'
        : '${d.satellitesUsed} used / ${d.satellitesInView} in view';

    final String lastFix;
    final receivedAt = d.lastFixReceivedAt;
    if (receivedAt == null) {
      lastFix = 'none';
    } else {
      final accuracy = d.lastFixAccuracy == null
          ? 'accuracy unknown'
          : '${d.lastFixAccuracy!.toStringAsFixed(0)} m';
      final ago = now.difference(receivedAt).inSeconds;
      lastFix = '$accuracy, ${ago < 0 ? 0 : ago} s ago';
    }

    final bySource = d.acceptedBySource.isEmpty
        ? ''
        : ' (${d.acceptedBySource.entries.map((e) => '${e.key} ${e.value}').join(', ')})';

    final dropped = d.droppedByReason.isEmpty
        ? 'none'
        : d.droppedByReason.entries
            .map((e) => '${e.key} ${e.value}')
            .join(', ');

    return [
      'GPS: ${flag(d.gpsProviderEnabled, 'on', 'off')}'
          ' | Engine: ${flag(d.gnssEngineRunning, 'running', 'stopped')}',
      'Satellites: $satellites',
      'Fixes: ${d.fixesReceived} received, ${d.fixesAccepted} accepted'
          '$bySource',
      'Last fix: $lastFix',
      'Dropped: $dropped',
      if (d.lastError != null) 'Error: ${d.lastError}',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final lines = describe(diagnostics, now ?? DateTime.now());
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'GPS DIAGNOSTICS (DEV)',
            style: TextStyle(
              color: Colors.amberAccent,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          for (final line in lines)
            Text(
              line,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
        ],
      ),
    );
  }
}
