import 'package:fitlog_app/features/tracking/models/gps_diagnostics.dart';
import 'package:fitlog_app/features/tracking/models/gps_point.dart';
import 'gps_point_filter.dart';

/// Event types sent by the native LocationPlugin on the location channel.
class PlatformLocationEventType {
  static const String location = 'location';
  static const String providerState = 'providerState';
  static const String gnssEngine = 'gnssEngine';
  static const String gnssSatellites = 'gnssSatellites';
}

/// Accumulates GPS pipeline statistics in the background isolate and
/// produces [GpsDiagnostics] snapshots for the developer panel.
class GpsDiagnosticsRecorder {
  GpsDiagnosticsRecorder({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  int _fixesReceived = 0;
  int _fixesAccepted = 0;
  final Map<String, int> _droppedByReason = {};
  final Map<String, int> _acceptedBySource = {};
  double? _lastFixAccuracy;
  DateTime? _lastFixReceivedAt;
  int? _satellitesInView;
  int? _satellitesUsed;
  bool? _gpsProviderEnabled;
  bool? _gnssEngineRunning;
  String? _lastError;

  /// Records a location fix from [source] and the filter's verdict on it.
  void recordFix(
    GpsPoint point,
    GpsFixVerdict verdict, {
    LocationSource source = LocationSource.gps,
  }) {
    _fixesReceived++;
    _lastFixAccuracy = point.accuracy;
    _lastFixReceivedAt = _clock();
    if (verdict == GpsFixVerdict.accepted) {
      _fixesAccepted++;
      _acceptedBySource.update(source.name, (n) => n + 1, ifAbsent: () => 1);
    } else {
      _droppedByReason.update(verdict.name, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  /// Records a non-location status event from the native plugin.
  /// Returns false if [event] is not a recognised status event.
  bool recordStatusEvent(Map<dynamic, dynamic> event) {
    switch (event['type']) {
      case PlatformLocationEventType.providerState:
        final enabled = event['enabled'];
        if (enabled is! bool) return false;
        _gpsProviderEnabled = enabled;
        return true;
      case PlatformLocationEventType.gnssEngine:
        final running = event['running'];
        if (running is! bool) return false;
        _gnssEngineRunning = running;
        return true;
      case PlatformLocationEventType.gnssSatellites:
        final inView = event['satellitesInView'];
        final used = event['satellitesUsed'];
        if (inView is! int || used is! int) return false;
        _satellitesInView = inView;
        _satellitesUsed = used;
        return true;
      default:
        return false;
    }
  }

  /// Records an error reported by the location stream.
  void recordError(Object error) {
    _lastError = error.toString();
  }

  /// Returns the current statistics.
  GpsDiagnostics snapshot() => GpsDiagnostics(
        fixesReceived: _fixesReceived,
        fixesAccepted: _fixesAccepted,
        droppedByReason: Map.unmodifiable(_droppedByReason),
        acceptedBySource: Map.unmodifiable(_acceptedBySource),
        lastFixAccuracy: _lastFixAccuracy,
        lastFixReceivedAt: _lastFixReceivedAt,
        satellitesInView: _satellitesInView,
        satellitesUsed: _satellitesUsed,
        gpsProviderEnabled: _gpsProviderEnabled,
        gnssEngineRunning: _gnssEngineRunning,
        lastError: _lastError,
      );
}
