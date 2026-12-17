import 'package:flutter_test/flutter_test.dart';
import 'package:fitlog_app/features/diary/models/diary_filter.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';

/// Builds [count] workouts, newest first, named "Workout 1".."Workout N".
List<Workout> _workouts(int count, {String sportType = 'running'}) {
  final start = DateTime(2026, 12, 1);
  return [
    for (var i = 0; i < count; i++)
      Workout()
        ..id = i + 1
        ..name = 'Workout ${i + 1}'
        ..sportType = sportType
        ..startTime = start.subtract(Duration(days: i))
        ..isCompleted = true,
  ];
}

Workout _workout(int id, String sportType, {String? name}) => Workout()
  ..id = id
  ..name = name
  ..sportType = sportType
  ..startTime = DateTime(2026, 12, 1).subtract(Duration(days: id))
  ..isCompleted = true;

void main() {
  group('DiaryFilter Tests', () {
    test('defaults to no search, all types, first page of 10', () {
      const filter = DiaryFilter();
      expect(filter.query, isEmpty);
      expect(filter.sportType, isNull);
      expect(filter.pageSize, 10);
      expect(filter.page, 0);
      expect(filter.hasActiveFilters, isFalse);
      expect(DiaryFilter.pageSizeOptions, [10, 20, 50, 100]);
    });

    test('hasActiveFilters ignores blank searches', () {
      expect(const DiaryFilter(query: '   ').hasActiveFilters, isFalse);
      expect(const DiaryFilter(query: 'run').hasActiveFilters, isTrue);
      expect(const DiaryFilter(sportType: 'walking').hasActiveFilters, isTrue);
    });

    test('copyWith can clear the sport type', () {
      const filter = DiaryFilter(sportType: 'walking', page: 2);
      final cleared = filter.copyWith(clearSportType: true);
      expect(cleared.sportType, isNull);
      expect(cleared.page, 2);
    });
  });

  group('buildDiaryPage Tests', () {
    test('splits workouts into pages of the default size', () {
      final workouts = _workouts(25);

      final first = buildDiaryPage(workouts, const DiaryFilter());
      expect(first.workouts.map((w) => w.id), [for (var i = 1; i <= 10; i++) i]);
      expect(first.pageIndex, 0);
      expect(first.pageCount, 3);
      expect(first.totalMatches, 25);
      expect(first.hasPreviousPage, isFalse);
      expect(first.hasNextPage, isTrue);

      final last = buildDiaryPage(workouts, const DiaryFilter(page: 2));
      expect(last.workouts.map((w) => w.id), [21, 22, 23, 24, 25]);
      expect(last.hasPreviousPage, isTrue);
      expect(last.hasNextPage, isFalse);
    });

    test('respects every page size option', () {
      final workouts = _workouts(130);
      for (final size in DiaryFilter.pageSizeOptions) {
        final page = buildDiaryPage(workouts, DiaryFilter(pageSize: size));
        expect(page.workouts.length, size, reason: 'page size $size');
        expect(page.pageCount, (130 / size).ceil());
      }
    });

    test('clamps a page index beyond the last page', () {
      final page = buildDiaryPage(_workouts(12), const DiaryFilter(page: 9));
      expect(page.pageIndex, 1);
      expect(page.workouts.map((w) => w.id), [11, 12]);
    });

    test('has a single empty page when nothing matches', () {
      final page = buildDiaryPage(
        _workouts(5),
        const DiaryFilter(query: 'does not exist'),
      );
      expect(page.workouts, isEmpty);
      expect(page.pageIndex, 0);
      expect(page.pageCount, 1);
      expect(page.totalMatches, 0);
      expect(page.totalWorkouts, 5);
      expect(page.hasNextPage, isFalse);
      expect(page.hasPreviousPage, isFalse);
    });

    test('searches the given name, ignoring case and surrounding spaces', () {
      final workouts = [
        _workout(1, 'running', name: 'Morning Run'),
        _workout(2, 'running', name: 'Evening run by the river'),
        _workout(3, 'walking', name: 'Walk'),
      ];
      final page = buildDiaryPage(workouts, const DiaryFilter(query: '  RUN '));
      expect(page.workouts.map((w) => w.id), [1, 2]);
    });

    test('workouts without a name never match a search', () {
      final workouts = [
        _workout(1, 'running'),
        _workout(2, 'running', name: 'Running club'),
      ];
      final page =
          buildDiaryPage(workouts, const DiaryFilter(query: 'running'));
      expect(page.workouts.map((w) => w.id), [2]);
    });

    test('filters by sport type', () {
      final workouts = [
        _workout(1, 'running'),
        _workout(2, 'walking'),
        _workout(3, 'walking'),
      ];
      final page =
          buildDiaryPage(workouts, const DiaryFilter(sportType: 'walking'));
      expect(page.workouts.map((w) => w.id), [2, 3]);
      expect(page.totalMatches, 2);
    });

    test('combines the search and the type filter', () {
      final workouts = [
        _workout(1, 'running', name: 'Park loop'),
        _workout(2, 'walking', name: 'Park loop'),
        _workout(3, 'walking', name: 'Beach'),
      ];
      final page = buildDiaryPage(
        workouts,
        const DiaryFilter(query: 'park', sportType: 'walking'),
      );
      expect(page.workouts.map((w) => w.id), [2]);
    });

    test('offers the sport types of all workouts, sorted by name', () {
      final workouts = [
        _workout(1, 'walking'),
        _workout(2, 'cycling'),
        _workout(3, 'walking'),
        _workout(4, 'running'),
      ];
      // The type list ignores the active filter, so the user can switch.
      final page =
          buildDiaryPage(workouts, const DiaryFilter(sportType: 'walking'));
      expect(page.availableSportTypeIds, ['cycling', 'running', 'walking']);
    });

    test('keeps unknown sport type ids as they are', () {
      final workouts = [_workout(1, 'legacy_type'), _workout(2, 'running')];
      final page = buildDiaryPage(workouts, const DiaryFilter());
      expect(page.availableSportTypeIds, contains('legacy_type'));

      final filtered =
          buildDiaryPage(workouts, const DiaryFilter(sportType: 'legacy_type'));
      expect(filtered.workouts.map((w) => w.id), [1]);
    });
  });
}
