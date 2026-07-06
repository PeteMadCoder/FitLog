import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';
import 'package:fitlog_app/features/tracking/models/gps_point.dart';
import 'package:fitlog_app/features/tracking/models/sensor_data.dart';
import 'package:fitlog_app/app/app_providers.dart';
import 'package:fitlog_app/features/settings/models/user_settings.dart';
import 'package:fitlog_app/features/settings/providers/settings_provider.dart';
import 'package:fitlog_app/features/diary/providers/manual_entry_provider.dart';
import 'package:isar/isar.dart';

class FakeIsar extends Fake implements Isar {
  final collections = <Type, FakeIsarCollection<dynamic>>{};

  @override
  Future<T> writeTxn<T>(Future<T> Function() callback, {bool silent = false}) {
    return callback();
  }

  @override
  IsarCollection<T> collection<T>() {
    return collections.putIfAbsent(T, () => FakeIsarCollection<T>())
        as IsarCollection<T>;
  }
}

class FakeIsarCollection<T> extends Fake implements IsarCollection<T> {
  final List<T> items = [];

  @override
  Future<Id> put(T object) async {
    if (object is Workout) {
      if (object.id == Isar.autoIncrement) {
        object.id = items.length + 1;
      }
    }
    items.add(object);
    return items.length;
  }
}

class FakeSettingsState extends SettingsState {
  final UserSettings _value;

  FakeSettingsState(this._value);

  @override
  Future<UserSettings> build() async {
    return _value;
  }
}

void main() {
  group('ManualEntryController Tests', () {
    late FakeIsar fakeIsar;

    setUp(() {
      fakeIsar = FakeIsar();
    });

    test('saveWorkout correctly saves a complete manual workout', () async {
      final container = ProviderContainer(
        overrides: [
          isarProvider.overrideWith((ref) => Future.value(fakeIsar)),
          settingsStateProvider.overrideWith(
            () => FakeSettingsState(UserSettings(weight: 80.0)),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(manualEntryControllerProvider.notifier);

      final startTime = DateTime(2026, 7, 6, 12, 0);
      final success = await controller.saveWorkout(
        sportType: 'running',
        startTime: startTime,
        durationMinutes: 30.0,
        distanceKm: 5.0,
        calories: 400.0,
        name: 'Lunch Run',
      );

      expect(success, isTrue);

      final workoutCollection = fakeIsar.collection<Workout>() as FakeIsarCollection<Workout>;
      expect(workoutCollection.items.length, equals(1));

      final saved = workoutCollection.items.first;
      expect(saved.sportType, equals('running'));
      expect(saved.startTime, equals(startTime));
      expect(saved.durationSeconds, equals(1800.0));
      expect(saved.endTime, equals(startTime.add(const Duration(minutes: 30))));
      expect(saved.distanceMeters, equals(5000.0));
      expect(saved.calories, equals(400.0));
      expect(saved.name, equals('Lunch Run'));
      expect(saved.averageSpeed, closeTo(5000.0 / 1800.0, 0.01));
      expect(saved.isCompleted, isTrue);
    });

    test('saveWorkout estimates calories when not provided', () async {
      final container = ProviderContainer(
        overrides: [
          isarProvider.overrideWith((ref) => Future.value(fakeIsar)),
          settingsStateProvider.overrideWith(
            () => FakeSettingsState(UserSettings(weight: 80.0)),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(manualEntryControllerProvider.notifier);

      final startTime = DateTime(2026, 7, 6, 12, 0);
      // Let's log walking (MET = 3.5). For weight = 80kg and 60 minutes:
      // calories = 3.5 * 80.0 * 1.0 hr = 280 kcal.
      final success = await controller.saveWorkout(
        sportType: 'walking',
        startTime: startTime,
        durationMinutes: 60.0,
      );

      expect(success, isTrue);

      final workoutCollection = fakeIsar.collection<Workout>() as FakeIsarCollection<Workout>;
      final saved = workoutCollection.items.first;
      
      expect(saved.sportType, equals('walking'));
      expect(saved.durationSeconds, equals(3600.0));
      expect(saved.calories, closeTo(280.0, 0.01));
      expect(saved.distanceMeters, equals(0.0));
      expect(saved.averageSpeed, isNull);
    });

    test('saveWorkout handles DB write errors gracefully', () async {
      final errorIsar = FakeIsar();
      // Throw exception on collection retrieval to simulate DB write error
      final badIsar = FakeIsar();
      
      final container = ProviderContainer(
        overrides: [
          // Provoking error by forcing the collection retrieval to fail
          isarProvider.overrideWith((ref) => throw Exception('Isar failed')),
          settingsStateProvider.overrideWith(
            () => FakeSettingsState(UserSettings(weight: 80.0)),
          ),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(manualEntryControllerProvider.notifier);

      final success = await controller.saveWorkout(
        sportType: 'running',
        startTime: DateTime.now(),
        durationMinutes: 30.0,
      );

      expect(success, isFalse);
      expect(container.read(manualEntryControllerProvider), isA<AsyncError>());
    });
  });
}
