import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:isar/isar.dart';
import 'package:fitlog_app/app/app_providers.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';
import 'package:fitlog_app/features/diary/models/diary_filter.dart';

part 'diary_providers.g.dart';

/// Provider exposing a real-time stream of all workouts from Isar sorted by date.
@riverpod
Stream<List<Workout>> workoutHistory(WorkoutHistoryRef ref) async* {
  final isar = await ref.watch(isarProvider.future);

  // Watch all workouts, sorted by startTime descending.
  final query = isar.workouts.where().sortByStartTimeDesc();
  yield* query.watch(fireImmediately: true);
}

/// Provider to track the currently viewed month in the calendar.
@riverpod
class CalendarMonth extends _$CalendarMonth {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void setMonth(DateTime month) {
    state = DateTime(month.year, month.month);
  }

  void nextMonth() {
    state = DateTime(state.year, state.month + 1);
  }

  void previousMonth() {
    state = DateTime(state.year, state.month - 1);
  }
}

/// Provider exposing workouts for a specific month.
@riverpod
Stream<List<Workout>> workoutsByMonth(
  WorkoutsByMonthRef ref,
  DateTime month,
) async* {
  final isar = await ref.watch(isarProvider.future);

  final startOfMonth = DateTime(month.year, month.month);
  final endOfMonth = DateTime(
    month.year,
    month.month + 1,
  ).subtract(const Duration(milliseconds: 1));

  final query = isar.workouts
      .filter()
      .startTimeBetween(startOfMonth, endOfMonth)
      .sortByStartTimeDesc();

  yield* query.watch(fireImmediately: true);
}

/// Provider to track the selected view mode (List vs Calendar).
@riverpod
class DiaryViewMode extends _$DiaryViewMode {
  @override
  bool build() => false; // false = List, true = Calendar

  void toggle() => state = !state;
}

/// Search, type filter and pagination state of the diary list.
/// Kept alive so the choices survive leaving and re-entering the screen.
@Riverpod(keepAlive: true)
class DiaryFilterState extends _$DiaryFilterState {
  @override
  DiaryFilter build() => const DiaryFilter();

  /// Changes the search text and returns to the first page.
  void setQuery(String query) {
    if (query == state.query) return;
    state = state.copyWith(query: query, page: 0);
  }

  /// Shows only [sportType], or all types when null; returns to page 1.
  void setSportType(String? sportType) {
    state = sportType == null
        ? state.copyWith(clearSportType: true, page: 0)
        : state.copyWith(sportType: sportType, page: 0);
  }

  /// Changes the page size and returns to the first page. Sizes that are
  /// not in [DiaryFilter.pageSizeOptions] are ignored.
  void setPageSize(int pageSize) {
    if (!DiaryFilter.pageSizeOptions.contains(pageSize)) return;
    state = state.copyWith(pageSize: pageSize, page: 0);
  }

  /// Moves to the zero-based [page]. Out-of-range pages are clamped when
  /// the page is built.
  void goToPage(int page) {
    state = state.copyWith(page: page < 0 ? 0 : page);
  }

  /// Clears the search and type filter, keeping the page size.
  void clearFilters() {
    state = DiaryFilter(pageSize: state.pageSize);
  }
}

/// The diary list page to display: [workoutHistory] filtered and paginated
/// according to [DiaryFilterState].
@riverpod
AsyncValue<DiaryPage> diaryPage(DiaryPageRef ref) {
  final filter = ref.watch(diaryFilterStateProvider);
  return ref
      .watch(workoutHistoryProvider)
      .whenData((workouts) => buildDiaryPage(workouts, filter));
}
