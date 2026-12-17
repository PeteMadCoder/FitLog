/// Value of the `type` field of diagnostics messages sent from the
/// background tracking isolate to the main isolate.
const String gpsDiagnosticsMessageType = 'gpsDiagnostics';

/// Snapshot of the GPS pipeline state during a workout, for developers.
///
/// Built in the background isolate and sent to the main isolate as JSON,
/// so it only contains plain values.
class GpsDiagnostics {
  const GpsDiagnostics({
    this.fixesReceived = 0,
    this.fixesAccepted = 0,
    this.droppedByReason = const {},
    this.acceptedBySource = const {},
    this.lastFixAccuracy,
    this.lastFixReceivedAt,
    this.satellitesInView,
    this.satellitesUsed,
    this.gpsProviderEnabled,
    this.gnssEngineRunning,
    this.lastError,
  });

  /// Location fixes delivered by the native plugin, before filtering.
  final int fixesReceived;

  /// Fixes accepted by the filter and recorded.
  final int fixesAccepted;

  /// Rejected fixes, keyed by the rejection reason (a GpsFixVerdict name).
  final Map<String, int> droppedByReason;

  /// Accepted fixes, keyed by source (a LocationSource name: gps, network).
  final Map<String, int> acceptedBySource;

  /// Reported accuracy in meters of the most recent fix, accepted or not.
  final double? lastFixAccuracy;

  /// Wall-clock time the most recent fix was received.
  final DateTime? lastFixReceivedAt;

  /// Satellites the GNSS receiver currently sees. Null until reported.
  final int? satellitesInView;

  /// Satellites currently used to compute a fix. Null until reported.
  final int? satellitesUsed;

  /// Whether the GPS location provider is switched on. Null until reported.
  final bool? gpsProviderEnabled;

  /// Whether the GNSS engine is running. Null until reported.
  final bool? gnssEngineRunning;

  /// Most recent error reported by the location stream.
  final String? lastError;

  Map<String, dynamic> toJson() => {
        'type': gpsDiagnosticsMessageType,
        'fixesReceived': fixesReceived,
        'fixesAccepted': fixesAccepted,
        'droppedByReason': droppedByReason,
        'acceptedBySource': acceptedBySource,
        'lastFixAccuracy': lastFixAccuracy,
        'lastFixReceivedAt': lastFixReceivedAt?.toIso8601String(),
        'satellitesInView': satellitesInView,
        'satellitesUsed': satellitesUsed,
        'gpsProviderEnabled': gpsProviderEnabled,
        'gnssEngineRunning': gnssEngineRunning,
        'lastError': lastError,
      };

  factory GpsDiagnostics.fromJson(Map<String, dynamic> json) {
    final receivedAt = json['lastFixReceivedAt'];
    return GpsDiagnostics(
      fixesReceived: (json['fixesReceived'] as num?)?.toInt() ?? 0,
      fixesAccepted: (json['fixesAccepted'] as num?)?.toInt() ?? 0,
      droppedByReason: _countsFromJson(json['droppedByReason']),
      acceptedBySource: _countsFromJson(json['acceptedBySource']),
      lastFixAccuracy: (json['lastFixAccuracy'] as num?)?.toDouble(),
      lastFixReceivedAt:
          receivedAt is String ? DateTime.tryParse(receivedAt) : null,
      satellitesInView: (json['satellitesInView'] as num?)?.toInt(),
      satellitesUsed: (json['satellitesUsed'] as num?)?.toInt(),
      gpsProviderEnabled: json['gpsProviderEnabled'] as bool?,
      gnssEngineRunning: json['gnssEngineRunning'] as bool?,
      lastError: json['lastError'] as String?,
    );
  }

  static Map<String, int> _countsFromJson(Object? value) {
    if (value is! Map) return const {};
    return {
      for (final entry in value.entries)
        if (entry.value is num)
          entry.key.toString(): (entry.value as num).toInt(),
    };
  }
}
