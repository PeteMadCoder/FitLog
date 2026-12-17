import 'package:fitlog_app/features/tracking/models/sport_type.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';

/// Search, type filter and pagination settings of the diary list.
class DiaryFilter {
  const DiaryFilter({
    this.query = '',
    this.sportType,
    this.pageSize = defaultPageSize,
    this.page = 0,
  });

  /// Page sizes the user can choose from.
  static const List<int> pageSizeOptions = [10, 20, 50, 100];

  /// Page size used until the user picks another one.
  static const int defaultPageSize = 10;

  /// Text searched for in the workout names. Empty means no search.
  final String query;

  /// Sport type id to show, or null to show all types.
  final String? sportType;

  /// Workouts per page; one of [pageSizeOptions].
  final int pageSize;

  /// Zero-based index of the requested page.
  final int page;

  /// Whether a search or type filter is active.
  bool get hasActiveFilters => query.trim().isNotEmpty || sportType != null;

  DiaryFilter copyWith({
    String? query,
    String? sportType,
    bool clearSportType = false,
    int? pageSize,
    int? page,
  }) {
    return DiaryFilter(
      query: query ?? this.query,
      sportType: clearSportType ? null : (sportType ?? this.sportType),
      pageSize: pageSize ?? this.pageSize,
      page: page ?? this.page,
    );
  }
}

/// One page of the filtered diary list, ready to display.
class DiaryPage {
  const DiaryPage({
    required this.workouts,
    required this.pageIndex,
    required this.pageCount,
    required this.totalMatches,
    required this.totalWorkouts,
    required this.availableSportTypeIds,
  });

  /// Workouts on this page, newest first.
  final List<Workout> workouts;

  /// Zero-based index of this page, clamped to the existing pages.
  final int pageIndex;

  /// Number of pages; at least 1, even when nothing matches.
  final int pageCount;

  /// Number of workouts matching the search and type filter.
  final int totalMatches;

  /// Number of workouts before filtering.
  final int totalWorkouts;

  /// Sport type ids present in the workouts (unfiltered), sorted by display
  /// name. These are the choices offered by the type filter. Raw ids are
  /// kept (rather than resolved SportTypes) because SportType.fromId maps
  /// unknown ids to a shared fallback, which would then match nothing.
  final List<String> availableSportTypeIds;

  bool get hasPreviousPage => pageIndex > 0;
  bool get hasNextPage => pageIndex < pageCount - 1;
}

/// Applies [filter] to [workouts] and returns the requested page.
///
/// Filtering is done in memory on the list the diary already streams from
/// Isar: it is a simple pass over lightweight objects (GPS points are not
/// loaded), and keeps the logic a pure, easily tested function.
///
/// The search matches the name the user gave the workout, ignoring case.
/// Workouts without a name never match a search.
DiaryPage buildDiaryPage(List<Workout> workouts, DiaryFilter filter) {
  final query = filter.query.trim().toLowerCase();

  final matches = workouts.where((w) {
    if (filter.sportType != null && w.sportType != filter.sportType) {
      return false;
    }
    if (query.isEmpty) return true;
    final name = w.name;
    return name != null && name.toLowerCase().contains(query);
  }).toList();

  final pageSize = filter.pageSize < 1
      ? DiaryFilter.defaultPageSize
      : filter.pageSize;
  final pageCount = matches.isEmpty ? 1 : (matches.length / pageSize).ceil();
  // Clamp so that deleting workouts or narrowing the filter never leaves
  // the user on a page that no longer exists.
  final pageIndex = filter.page.clamp(0, pageCount - 1);
  final start = pageIndex * pageSize;
  final end = (start + pageSize).clamp(0, matches.length);

  String displayName(String id) => SportType.fromId(id).name.toLowerCase();
  final typeIds = workouts.map((w) => w.sportType).toSet().toList()
    ..sort((a, b) {
      final byName = displayName(a).compareTo(displayName(b));
      return byName != 0 ? byName : a.compareTo(b);
    });

  return DiaryPage(
    workouts: matches.sublist(start, end),
    pageIndex: pageIndex,
    pageCount: pageCount,
    totalMatches: matches.length,
    totalWorkouts: workouts.length,
    availableSportTypeIds: typeIds,
  );
}
