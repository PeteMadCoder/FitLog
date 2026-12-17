import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitlog_app/features/diary/models/diary_filter.dart';
import 'package:fitlog_app/features/diary/providers/diary_providers.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';
import 'package:fitlog_app/features/analytics/views/workout_detail_screen.dart';
import 'package:fitlog_app/features/diary/views/workout_calendar.dart';
import 'package:fitlog_app/shared/extensions/duration_extensions.dart';
import 'package:fitlog_app/core/utils/pace_calculator.dart';
import 'package:fitlog_app/features/tracking/models/sport_type.dart';
import 'package:fitlog_app/features/diary/views/manual_entry_screen.dart';

/// Screen displaying a chronological list or calendar of all recorded workout sessions.
class DiaryScreen extends ConsumerWidget {
  const DiaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workoutsAsync = ref.watch(workoutHistoryProvider);
    final isCalendarView = ref.watch(diaryViewModeProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final showPagination =
        !isCalendarView && (workoutsAsync.valueOrNull?.isNotEmpty ?? false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout Diary'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(isCalendarView ? Icons.view_list : Icons.calendar_month),
            onPressed: () => ref.read(diaryViewModeProvider.notifier).toggle(),
            tooltip: isCalendarView ? 'Show List' : 'Show Calendar',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: workoutsAsync.when(
        data: (workouts) {
          if (workouts.isEmpty) {
            return _buildEmptyState(context);
          }
          return isCalendarView
              ? const SingleChildScrollView(child: WorkoutCalendar())
              : const _DiaryListView();
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Text(
            'Error loading workouts: $err',
            style: TextStyle(color: colorScheme.error),
          ),
        ),
      ),
      // Placed in the bottom bar slot so the FAB floats above the controls.
      bottomNavigationBar: showPagination ? const _DiaryPaginationBar() : null,
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ManualEntryScreen()),
          );
        },
        tooltip: 'Log Manual Workout',
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: colorScheme.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.calendar_month_outlined,
                size: 64,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No Workouts Recorded',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Track a session in the tracker tab to view your activity history here.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ManualEntryScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Log Manual Workout'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Summary card of a single workout in the diary list.
class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final duration = Duration(seconds: workout.durationSeconds.toInt());
    final distanceKm = workout.distanceMeters / 1000.0;

    // Choose icon and colors dynamically from sport type model
    final sport = SportType.fromId(workout.sportType);
    final sportIcon = sport.icon;
    final iconColor = sport.color;
    Color iconBgColor = sport.color.withOpacity(0.12);

    if (theme.brightness == Brightness.dark) {
      iconBgColor = iconColor.withOpacity(0.2);
    }

    final formattedDate = _formatDateTime(workout.startTime);

    // Calculate pace or speed
    String speedOrPaceValue;
    String speedOrPaceLabel;
    if (workout.sportType.toLowerCase() == 'cycling') {
      final speedKmH = workout.averageSpeed != null
          ? workout.averageSpeed! * 3.6
          : 0.0;
      speedOrPaceValue = '${speedKmH.toStringAsFixed(1)} km/h';
      speedOrPaceLabel = 'Speed';
    } else {
      final pace = PaceCalculator.calculateAveragePaceMinPerKm(
        duration,
        workout.distanceMeters,
      );
      speedOrPaceValue = '${PaceCalculator.formatPace(pace)}/km';
      speedOrPaceLabel = 'Pace';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: colorScheme.outlineVariant.withOpacity(0.4),
          width: 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => WorkoutDetailScreen(workoutId: workout.id),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              // Icon Container
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(sportIcon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 16),

              // Details & Summary Columns
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workout.name ?? '${sport.name.toUpperCase()} WORKOUT',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formattedDate,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Inline stats row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildMiniMetric(
                          context,
                          'Distance',
                          '${distanceKm.toStringAsFixed(2)} km',
                        ),
                        _buildMiniMetric(
                          context,
                          'Duration',
                          duration.toHoursMinutesSeconds(),
                        ),
                        _buildMiniMetric(
                          context,
                          speedOrPaceLabel,
                          speedOrPaceValue,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Navigation Arrow
              Icon(
                Icons.chevron_right,
                color: colorScheme.onSurface.withOpacity(0.3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMiniMetric(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
            color: colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  String _formatDateTime(DateTime dt) {
    final monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = monthNames[dt.month - 1];
    final minuteStr = dt.minute.toString().padLeft(2, '0');
    final hourStr = dt.hour.toString().padLeft(2, '0');
    return '$month ${dt.day}, ${dt.year} at $hourStr:$minuteStr';
  }
}

/// List view of the diary. The search and type filter are the first item of
/// the scrolling content, so they scroll away with the workouts; the user
/// scrolls back to the top to change them.
class _DiaryListView extends ConsumerStatefulWidget {
  const _DiaryListView();

  @override
  ConsumerState<_DiaryListView> createState() => _DiaryListViewState();
}

class _DiaryListViewState extends ConsumerState<_DiaryListView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Start each new page at the top. Search changes are excluded: the user
    // is typing at the top already, and the scroll view must not be
    // rebuilt or reset while the search field has focus.
    ref.listen<DiaryFilter>(diaryFilterStateProvider, (previous, next) {
      final pageChanged =
          previous == null ||
          previous.page != next.page ||
          previous.pageSize != next.pageSize ||
          previous.sportType != next.sportType;
      if (pageChanged && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });

    final page = ref.watch(diaryPageProvider).valueOrNull;
    if (page == null) return const SizedBox.shrink();

    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        SliverToBoxAdapter(
          child: _DiaryFilterBar(sportTypeIds: page.availableSportTypeIds),
        ),
        if (page.workouts.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: _NoMatchingWorkouts(),
          )
        else
          SliverPadding(
            // Bottom padding keeps the last card clear of the FAB.
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
            sliver: SliverList.builder(
              itemCount: page.workouts.length,
              itemBuilder: (context, index) =>
                  _WorkoutCard(workout: page.workouts[index]),
            ),
          ),
      ],
    );
  }
}

/// Search field and sport type filter box at the top of the diary list.
class _DiaryFilterBar extends ConsumerStatefulWidget {
  const _DiaryFilterBar({required this.sportTypeIds});

  /// Sport type ids offered by the type filter.
  final List<String> sportTypeIds;

  @override
  ConsumerState<_DiaryFilterBar> createState() => _DiaryFilterBarState();
}

class _DiaryFilterBarState extends ConsumerState<_DiaryFilterBar> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(diaryFilterStateProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    ref.read(diaryFilterStateProvider.notifier).setQuery(value);
    setState(() {}); // Show or hide the clear button.
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final filter = ref.watch(diaryFilterStateProvider);

    // Keep the field in sync when the filter is cleared elsewhere.
    if (filter.query != _searchController.text) {
      _searchController.text = filter.query;
    }

    final fieldDecoration = BoxDecoration(
      color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(16),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onQueryChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search by name',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          _onQueryChanged('');
                        },
                      ),
                isDense: true,
                filled: true,
                fillColor: fieldDecoration.color,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 48,
            padding: const EdgeInsets.only(left: 12, right: 4),
            decoration: fieldDecoration,
            child: _SportTypeDropdown(
              sportTypeIds: widget.sportTypeIds,
              selected: filter.sportType,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact dropdown choosing which sport type the diary shows.
class _SportTypeDropdown extends ConsumerWidget {
  const _SportTypeDropdown({
    required this.sportTypeIds,
    required this.selected,
  });

  final List<String> sportTypeIds;
  final String? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The selected type must be an item even if its last workout was just
    // deleted, otherwise DropdownButton fails.
    final ids = [
      ...sportTypeIds,
      if (selected != null && !sportTypeIds.contains(selected)) selected!,
    ];

    Widget label(IconData icon, String text, {Color? color}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 96),
          child: Text(text, overflow: TextOverflow.ellipsis),
        ),
      ],
    );

    Widget sportLabel(String id) {
      final sport = SportType.fromId(id);
      return label(sport.icon, sport.name, color: sport.color);
    }

    return Semantics(
      label: 'Filter by type',
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: selected,
          borderRadius: BorderRadius.circular(16),
          onChanged: (value) =>
              ref.read(diaryFilterStateProvider.notifier).setSportType(value),
          // Compact closed state: the selected type only.
          selectedItemBuilder: (context) => [
            label(Icons.filter_list, 'All types'),
            for (final id in ids) sportLabel(id),
          ],
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: label(Icons.filter_list, 'Show all'),
            ),
            for (final id in ids)
              DropdownMenuItem<String?>(value: id, child: sportLabel(id)),
          ],
        ),
      ),
    );
  }
}

/// Shown when the search and type filter match no workout.
class _NoMatchingWorkouts extends ConsumerWidget {
  const _NoMatchingWorkouts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 48,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              'No matching workouts',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try a different name or type.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () =>
                  ref.read(diaryFilterStateProvider.notifier).clearFilters(),
              child: const Text('Clear filters'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page size selector and previous/next controls below the diary list.
class _DiaryPaginationBar extends ConsumerWidget {
  const _DiaryPaginationBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(diaryPageProvider).valueOrNull;
    final filter = ref.watch(diaryFilterStateProvider);
    if (page == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final notifier = ref.read(diaryFilterStateProvider.notifier);
    final mutedStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
    );

    return SafeArea(
      top: false,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
        ),
        child: Row(
          children: [
            Text('Per page', style: mutedStyle),
            const SizedBox(width: 8),
            DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: filter.pageSize,
                borderRadius: BorderRadius.circular(12),
                onChanged: (size) {
                  if (size != null) notifier.setPageSize(size);
                },
                items: [
                  for (final size in DiaryFilter.pageSizeOptions)
                    DropdownMenuItem(value: size, child: Text('$size')),
                ],
              ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous page',
              onPressed: page.hasPreviousPage
                  ? () => notifier.goToPage(page.pageIndex - 1)
                  : null,
            ),
            Text(
              'Page ${page.pageIndex + 1} of ${page.pageCount}',
              style: theme.textTheme.bodyMedium,
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Next page',
              onPressed: page.hasNextPage
                  ? () => notifier.goToPage(page.pageIndex + 1)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
