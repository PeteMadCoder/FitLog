import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:isar/isar.dart';
import 'package:fitlog_app/app/app_providers.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';
import 'package:fitlog_app/features/settings/providers/settings_provider.dart';

part 'manual_entry_provider.g.dart';

/// Controller for saving manual workout entries.
@riverpod
class ManualEntryController extends _$ManualEntryController {
  @override
  FutureOr<void> build() {}

  /// Saves a manually entered workout to the local Isar database.
  Future<bool> saveWorkout({
    required String sportType,
    required DateTime startTime,
    required double durationMinutes,
    double? distanceKm,
    double? calories,
    String? name,
  }) async {
    state = const AsyncLoading();
    try {
      final isar = await ref.read(isarProvider.future);
      final durationSeconds = durationMinutes * 60.0;
      final distanceMeters = (distanceKm ?? 0.0) * 1000.0;

      // Estimate calories if not provided
      double caloriesVal = 0.0;
      if (calories != null) {
        caloriesVal = calories;
      } else {
        double met = 8.0;
        if (sportType == 'cycling') {
          met = 7.5;
        } else if (sportType == 'walking') {
          met = 3.5;
        } else if (sportType == 'hiking') {
          met = 6.0;
        }

        double weightKg = 70.0;
        try {
          final settings = await ref.read(settingsStateProvider.future);
          if (settings.weight != null) {
            weightKg = settings.weight!;
          }
        } catch (_) {}
        caloriesVal = met * weightKg * (durationSeconds / 3600.0);
      }

      final workout = Workout()
        ..sportType = sportType
        ..startTime = startTime
        ..endTime = startTime.add(Duration(seconds: durationSeconds.toInt()))
        ..durationSeconds = durationSeconds
        ..distanceMeters = distanceMeters
        ..calories = caloriesVal
        ..name = (name != null && name.trim().isNotEmpty) ? name.trim() : null
        ..isCompleted = true
        ..isPaused = false;

      if (distanceMeters > 0 && durationSeconds > 0) {
        workout.averageSpeed = distanceMeters / durationSeconds;
      }

      await isar.writeTxn(() async {
        await isar.workouts.put(workout);
      });

      state = const AsyncData(null);
      return true;
    } catch (e, stack) {
      state = AsyncError(e, stack);
      return false;
    }
  }
}
