import 'package:fitlog_app/core/utils/geo_utils.dart';
import 'package:fitlog_app/features/tracking/models/gps_point.dart';

/// Outcome of evaluating a single location fix with [GpsPointFilter].
enum GpsFixVerdict {
  /// The fix is plausible and should be recorded.
  accepted,

  /// The coordinates are outside the valid range, non-finite or exactly (0, 0).
  invalidCoordinates,

  /// The reported horizontal accuracy is worse than the configured limit.
  lowAccuracy,

  /// The fix is not newer than the last accepted fix (duplicate or stale).
  outOfOrder,

  /// Reaching the fix from the last accepted one would require an
  /// impossible speed.
  implausibleJump,
}

/// Stateful filter that decides which location fixes are recorded in a
/// workout track.
///
/// Why this exists: when Android's battery saver turns GNSS off with the
/// screen off, location sources fall back to Wi-Fi and cell-tower positions.
/// Those can be kilometers away from the user, which made a 7.6 km walk show
/// up as 49.5 km. A plain accuracy threshold cannot tell those positions
/// apart reliably, and a strict one rejected every fix after the phone was
/// suspended.
///
/// The filter combines three checks against the last accepted fix:
///
/// 1. Accuracy: fixes reporting an accuracy worse than [maxAccuracyMeters]
///    are rejected. Fixes without an accuracy value are not rejected here.
/// 2. Ordering: a fix must be strictly newer than the last accepted fix.
/// 3. Speed: the distance travelled must be reachable in the elapsed time:
///
///        distance <= maxSpeed * elapsed + accuracyPrev + accuracyNew
///
///    The allowed distance grows with the elapsed time. After a long signal
///    gap the user may have moved far, and those fixes are still accepted.
///    If an accepted fix was itself wrong, later correct fixes become
///    reachable again within seconds, so the filter never locks out the
///    rest of the workout.
class GpsPointFilter {
  GpsPointFilter({
    this.maxAccuracyMeters = defaultMaxAccuracyMeters,
    this.maxSpeedMetersPerSecond = defaultMaxSpeedMetersPerSecond,
  });

  /// GNSS fixes outdoors are typically within 5-20 m, and under tree cover
  /// or between buildings within 30-50 m. A fix reporting worse than this
  /// adds more noise than information to a track.
  static const double defaultMaxAccuracyMeters = 50.0;

  /// 50 m/s (180 km/h) is well above any human-powered sport, including
  /// downhill skiing and cycling. It is deliberately generous: its purpose
  /// is to catch teleporting fixes, not to judge the sport.
  static const double defaultMaxSpeedMetersPerSecond = 50.0;

  /// Fixes reporting an accuracy worse than this (in meters) are rejected.
  final double maxAccuracyMeters;

  /// Upper bound of plausible movement speed, in meters per second.
  final double maxSpeedMetersPerSecond;

  GpsPoint? _lastAccepted;

  /// The most recent fix accepted by this filter, or null if none yet.
  GpsPoint? get lastAccepted => _lastAccepted;

  /// Evaluates [point] without changing the filter state.
  GpsFixVerdict evaluate(GpsPoint point) {
    if (!_hasValidCoordinates(point)) return GpsFixVerdict.invalidCoordinates;

    final accuracy = point.accuracy;
    if (accuracy != null && accuracy > maxAccuracyMeters) {
      return GpsFixVerdict.lowAccuracy;
    }

    final previous = _lastAccepted;
    if (previous == null) return GpsFixVerdict.accepted;

    final elapsedMs =
        point.timestamp.difference(previous.timestamp).inMilliseconds;
    if (elapsedMs <= 0) return GpsFixVerdict.outOfOrder;

    final distance = GeoUtils.distanceMeters(
      previous.latitude,
      previous.longitude,
      point.latitude,
      point.longitude,
    );
    final allowedDistance = maxSpeedMetersPerSecond * (elapsedMs / 1000.0) +
        (previous.accuracy ?? 0.0) +
        (accuracy ?? 0.0);
    if (distance > allowedDistance) return GpsFixVerdict.implausibleJump;

    return GpsFixVerdict.accepted;
  }

  /// Evaluates [point] and, if accepted, records it as the new reference.
  /// Returns true when the point should be recorded.
  bool accept(GpsPoint point) {
    if (evaluate(point) != GpsFixVerdict.accepted) return false;
    _lastAccepted = point;
    return true;
  }

  /// Forgets the last accepted fix, e.g. when a different workout starts.
  void reset() {
    _lastAccepted = null;
  }

  static bool _hasValidCoordinates(GpsPoint point) {
    final lat = point.latitude;
    final lon = point.longitude;
    if (!lat.isFinite || !lon.isFinite) return false;
    if (lat < -90.0 || lat > 90.0 || lon < -180.0 || lon > 180.0) return false;
    // (0, 0) is the classic "no fix" placeholder value.
    if (lat == 0.0 && lon == 0.0) return false;
    return true;
  }
}
