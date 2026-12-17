import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:fitlog_app/features/tracking/models/gps_point.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';
import 'package:fitlog_app/features/tracking/models/sensor_data.dart';
import 'package:fitlog_app/core/config/dev_flags.dart';
import 'gps_diagnostics_recorder.dart';
import 'gps_point_filter.dart';

/// Entry point for the background foreground service isolate.
@pragma('vm:entry-point')
void startTrackingService() {
  FlutterForegroundTask.setTaskHandler(TrackingTaskHandler());
}

/// Converts a location event sent by the native LocationPlugin into a
/// [GpsPoint]. Returns null when the event is malformed or is a status
/// event rather than a location fix.
@visibleForTesting
GpsPoint? gpsPointFromPlatformEvent(Object? data) {
  if (data is! Map) return null;
  final type = data['type'];
  if (type != null && type != PlatformLocationEventType.location) return null;
  final lat = data['latitude'];
  final lon = data['longitude'];
  if (lat is! num || lon is! num) return null;

  final timestamp = data['timestamp'];
  return GpsPoint()
    ..timestamp = timestamp is int
        ? DateTime.fromMillisecondsSinceEpoch(timestamp)
        : DateTime.now()
    ..latitude = lat.toDouble()
    ..longitude = lon.toDouble()
    ..altitude = (data['altitude'] as num?)?.toDouble()
    ..accuracy = (data['accuracy'] as num?)?.toDouble()
    ..speed = (data['speed'] as num?)?.toDouble();
}

/// Serialises a [GpsPoint] into the JSON message understood by
/// TrackingNotifier in the main isolate.
@visibleForTesting
String gpsPointToMainIsolateMessage(GpsPoint point) {
  return jsonEncode({
    'type': 'gpsPoint',
    'timestamp': point.timestamp.toIso8601String(),
    'latitude': point.latitude,
    'longitude': point.longitude,
    'altitude': point.altitude,
    'accuracy': point.accuracy,
    'speed': point.speed,
  });
}

/// Handles GPS collection and duration tracking in the background isolate.
/// Uses a native EventChannel (LocationPlugin) to receive location updates,
/// bypassing the MethodChannel plugin registration issue with Flutter packages.
///
/// This isolate is the single place where fixes are filtered and persisted.
/// The main isolate only receives the fixes accepted here.
class TrackingTaskHandler extends TaskHandler {
  static const _locationChannel =
      EventChannel('com.example.fitlog_app/location');

  StreamSubscription? _locationSub;
  Future<Isar>? _isarFuture;
  int? _activeWorkoutId;
  final GpsPointFilter _filter = GpsPointFilter();
  final GpsDiagnosticsRecorder _diagnostics = GpsDiagnosticsRecorder();

  // Each location event awaits database I/O. Chaining them on this future
  // processes events strictly in arrival order, which the filter relies on.
  // It also prevents a slow write from letting events overlap.
  Future<void> _locationQueue = Future.value();

  /// Opens the Isar instance once. The future is cached rather than the
  /// instance, so two overlapping callers cannot both try to open it.
  Future<Isar> _openIsar() {
    final pending = _isarFuture;
    if (pending != null) return pending;

    final opening = () async {
      final dir = await getApplicationDocumentsDirectory();
      return Isar.open(
        [WorkoutSchema, GpsPointSchema, SensorDataSchema],
        directory: dir.path,
      );
    }();
    _isarFuture = opening;
    // Allow a retry on the next call if opening failed. Callers awaiting
    // `opening` still receive the error.
    opening.then<void>((_) {}, onError: (Object _) {
      if (identical(_isarFuture, opening)) _isarFuture = null;
    });
    return opening;
  }

  /// Returns the active (uncompleted) workout. The id is cached so the
  /// per-second callers do a primary key lookup instead of a full scan.
  Future<Workout?> _activeWorkout(Isar isar) async {
    final cachedId = _activeWorkoutId;
    if (cachedId != null) {
      final cached = await isar.workouts.get(cachedId);
      if (cached != null && !cached.isCompleted) return cached;
    }

    final workout =
        await isar.workouts.filter().isCompletedEqualTo(false).findFirst();
    if (workout?.id != _activeWorkoutId) {
      // A different workout: fixes from the previous one are no reference.
      _filter.reset();
    }
    _activeWorkoutId = workout?.id;
    return workout;
  }

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _locationSub = _locationChannel
        .receiveBroadcastStream({'gnssStatus': DevFlags.devMode}).listen(
      (dynamic data) {
        if (data is Map && _diagnostics.recordStatusEvent(data)) return;
        _locationQueue = _locationQueue.then((_) => _handleLocation(data));
      },
      onError: (Object error) {
        _diagnostics.recordError(error);
        debugPrint('FitLog: location stream error: $error');
      },
    );
  }

  Future<void> _handleLocation(Object? data) async {
    try {
      final point = gpsPointFromPlatformEvent(data);
      if (point == null) return;

      final isar = await _openIsar();
      final workout = await _activeWorkout(isar);
      if (workout == null) return;

      final source = LocationSource.fromProviderName(
          data is Map ? data['provider'] : null);
      final verdict = _filter.evaluate(point, source: source);
      _diagnostics.recordFix(point, verdict, source: source);
      if (verdict != GpsFixVerdict.accepted) {
        debugPrint('FitLog: dropped ${source.name} location fix '
            '(${verdict.name}), accuracy=${point.accuracy}');
        return;
      }
      _filter.accept(point, source: source);

      // Send to main isolate for live UI updates.
      FlutterForegroundTask.sendDataToMain(gpsPointToMainIsolateMessage(point));

      // Only the new link is written. The workout object is not put back:
      // it was read outside this transaction, and writing it would overwrite
      // isPaused and durationSeconds changed by the main isolate or by
      // onRepeatEvent in the meantime.
      await isar.writeTxn(() async {
        await isar.gpsPoints.put(point);
        await workout.gpsPoints.update(link: [point]);
      });
    } catch (e) {
      _diagnostics.recordError(e);
      debugPrint('FitLog: failed to record location fix: $e');
    }
  }

  /// Fires every second. Increments durationSeconds in the DB and updates
  /// the notification text so elapsed time is visible even when app is closed.
  @override
  void onRepeatEvent(DateTime timestamp) async {
    if (DevFlags.devMode) {
      FlutterForegroundTask.sendDataToMain(
          jsonEncode(_diagnostics.snapshot().toJson()));
    }

    try {
      final isar = await _openIsar();
      double? durationSeconds;

      // Read and write in the same transaction so a pause written by the
      // main isolate cannot be overwritten with a stale copy.
      await isar.writeTxn(() async {
        final workout = await _activeWorkout(isar);
        if (workout == null || workout.isPaused) return;
        workout.durationSeconds += 1.0;
        await isar.workouts.put(workout);
        durationSeconds = workout.durationSeconds;
      });

      final elapsed = durationSeconds;
      if (elapsed == null) return;

      final secs = elapsed.toInt();
      final h = secs ~/ 3600;
      final m = (secs % 3600) ~/ 60;
      final s = secs % 60;
      final timeStr = h > 0
          ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
          : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
      FlutterForegroundTask.updateService(
          notificationText: 'Elapsed: $timeStr');
    } catch (e) {
      debugPrint('FitLog: failed to update workout duration: $e');
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    await _locationSub?.cancel();
    _locationSub = null;
    await _locationQueue;
    final isarFuture = _isarFuture;
    _isarFuture = null;
    if (isarFuture != null) {
      try {
        await (await isarFuture).close();
      } catch (_) {}
    }
  }
}
