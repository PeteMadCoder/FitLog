import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitlog_app/features/diary/models/diary_filter.dart';
import 'package:fitlog_app/features/diary/providers/diary_providers.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';

void main() {
  group('CalendarMonth Provider', () {
    test('initial state should be current month and year', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final now = DateTime.now();
      final currentMonth = container.read(calendarMonthProvider);

      expect(currentMonth.year, equals(now.year));
      expect(currentMonth.month, equals(now.month));
      expect(currentMonth.day, equals(1));
    });

    test('nextMonth should increment month correctly', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initialMonth = DateTime(2026, 1);
      container.read(calendarMonthProvider.notifier).setMonth(initialMonth);

      container.read(calendarMonthProvider.notifier).nextMonth();
      final nextMonth = container.read(calendarMonthProvider);

      expect(nextMonth.year, equals(2026));
      expect(nextMonth.month, equals(2));
    });

    test('nextMonth should roll over year', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initialMonth = DateTime(2026, 12);
      container.read(calendarMonthProvider.notifier).setMonth(initialMonth);

      container.read(calendarMonthProvider.notifier).nextMonth();
      final nextMonth = container.read(calendarMonthProvider);

      expect(nextMonth.year, equals(2027));
      expect(nextMonth.month, equals(1));
    });

    test('previousMonth should decrement month correctly', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initialMonth = DateTime(2026, 2);
      container.read(calendarMonthProvider.notifier).setMonth(initialMonth);

      container.read(calendarMonthProvider.notifier).previousMonth();
      final prevMonth = container.read(calendarMonthProvider);

      expect(prevMonth.year, equals(2026));
      expect(prevMonth.month, equals(1));
    });

    test('previousMonth should roll back year', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initialMonth = DateTime(2026, 1);
      container.read(calendarMonthProvider.notifier).setMonth(initialMonth);

      container.read(calendarMonthProvider.notifier).previousMonth();
      final prevMonth = container.read(calendarMonthProvider);

      expect(prevMonth.year, equals(2025));
      expect(prevMonth.month, equals(12));
    });
  });

  group('DiaryViewMode Provider', () {
    test('initial state should be false (List view)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(diaryViewModeProvider), isFalse);
    });

    test('toggle should change state', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(diaryViewModeProvider.notifier).toggle();
      expect(container.read(diaryViewModeProvider), isTrue);

      container.read(diaryViewModeProvider.notifier).toggle();
      expect(container.read(diaryViewModeProvider), isFalse);
    });
  });

  group('DiaryFilterState Provider', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    DiaryFilter read() => container.read(diaryFilterStateProvider);
    DiaryFilterState notifier() =>
        container.read(diaryFilterStateProvider.notifier);

    test('starts with the default filter', () {
      expect(read().query, isEmpty);
      expect(read().sportType, isNull);
      expect(read().pageSize, 10);
      expect(read().page, 0);
    });

    test('setQuery updates the search and returns to the first page', () {
      notifier().goToPage(3);
      notifier().setQuery('run');
      expect(read().query, 'run');
      expect(read().page, 0);
    });

    test('setSportType selects a type and null shows all again', () {
      notifier().goToPage(2);
      notifier().setSportType('walking');
      expect(read().sportType, 'walking');
      expect(read().page, 0);

      notifier().setSportType(null);
      expect(read().sportType, isNull);
    });

    test('setPageSize accepts only the offered sizes', () {
      notifier().goToPage(4);
      notifier().setPageSize(50);
      expect(read().pageSize, 50);
      expect(read().page, 0);

      notifier().setPageSize(7);
      expect(read().pageSize, 50);
    });

    test('goToPage never goes below the first page', () {
      notifier().goToPage(-1);
      expect(read().page, 0);
    });

    test('clearFilters keeps the chosen page size', () {
      notifier().setPageSize(20);
      notifier().setQuery('run');
      notifier().setSportType('running');
      notifier().clearFilters();
      expect(read().query, isEmpty);
      expect(read().sportType, isNull);
      expect(read().pageSize, 20);
    });
  });

  group('diaryPage Provider', () {
    test('pages and filters the workout history', () async {
      final workouts = [
        for (var i = 1; i <= 12; i++)
          Workout()
            ..id = i
            ..name = i.isEven ? 'Even $i' : 'Odd $i'
            ..sportType = i.isEven ? 'walking' : 'running'
            ..startTime = DateTime(2026, 12, 1).subtract(Duration(days: i))
            ..isCompleted = true,
      ];
      final container = ProviderContainer(
        overrides: [
          workoutHistoryProvider.overrideWith((ref) => Stream.value(workouts)),
        ],
      );
      addTearDown(container.dispose);
      container.listen(diaryPageProvider, (_, _) {});
      await container.read(workoutHistoryProvider.future);

      var page = container.read(diaryPageProvider).value!;
      expect(page.workouts.length, 10);
      expect(page.pageCount, 2);

      container.read(diaryFilterStateProvider.notifier).setSportType('walking');
      page = container.read(diaryPageProvider).value!;
      expect(page.workouts.map((w) => w.id), [2, 4, 6, 8, 10, 12]);
      expect(page.pageCount, 1);
    });
  });
}
