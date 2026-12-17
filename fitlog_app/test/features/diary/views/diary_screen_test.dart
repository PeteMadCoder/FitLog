import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitlog_app/features/diary/views/diary_screen.dart';
import 'package:fitlog_app/features/diary/providers/diary_providers.dart';
import 'package:fitlog_app/features/analytics/views/workout_detail_screen.dart';
import 'package:fitlog_app/features/analytics/providers/analytics_providers.dart';
import 'package:fitlog_app/features/tracking/models/workout.dart';

void main() {
  group('DiaryScreen Widget Tests', () {
    testWidgets('shows loading indicator initially', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutHistoryProvider.overrideWith(
              (ref) => const Stream<List<Workout>>.empty(),
            ),
          ],
          child: const MaterialApp(home: DiaryScreen()),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('shows empty state when no workouts are present', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutHistoryProvider.overrideWith(
              (ref) => Stream.value(<Workout>[]),
            ),
          ],
          child: const MaterialApp(home: DiaryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No Workouts Recorded'), findsOneWidget);
      expect(
        find.text(
          'Track a session in the tracker tab to view your activity history here.',
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.calendar_month_outlined), findsOneWidget);
    });

    testWidgets('renders workout cards when workouts are present', (
      WidgetTester tester,
    ) async {
      final now = DateTime(2026, 6, 14, 10, 0);
      final workout1 = Workout()
        ..id = 1
        ..sportType = 'running'
        ..startTime = now
        ..durationSeconds = 1200
        ..distanceMeters = 3000
        ..averageSpeed = 2.5
        ..isCompleted = true;

      final workout2 = Workout()
        ..id = 2
        ..sportType = 'cycling'
        ..startTime = now.subtract(const Duration(days: 1))
        ..durationSeconds = 3600
        ..distanceMeters = 20000
        ..averageSpeed = 5.55
        ..isCompleted = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutHistoryProvider.overrideWith(
              (ref) => Stream.value([workout1, workout2]),
            ),
          ],
          child: const MaterialApp(home: DiaryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Verify list items
      expect(find.text('RUNNING WORKOUT'), findsOneWidget);
      expect(find.text('CYCLING WORKOUT'), findsOneWidget);

      // Verify date formatting
      expect(find.text('Jun 14, 2026 at 10:00'), findsOneWidget);

      // Verify stats
      expect(find.text('3.00 km'), findsOneWidget);
      expect(find.text('20:00'), findsOneWidget); // 1200 seconds
      expect(find.text('6:40/km'), findsOneWidget);

      expect(find.text('20.00 km'), findsOneWidget);
      expect(find.text('1:00:00'), findsOneWidget); // 3600 seconds
      expect(find.text('20.0 km/h'), findsOneWidget); // 5.55 * 3.6 = 20.0 km/h
    });

    testWidgets('navigates to WorkoutDetailScreen when card is tapped', (
      WidgetTester tester,
    ) async {
      final now = DateTime(2026, 6, 14, 10, 0);
      final workout = Workout()
        ..id = 42
        ..sportType = 'running'
        ..startTime = now
        ..durationSeconds = 1200
        ..distanceMeters = 3000
        ..averageSpeed = 2.5
        ..isCompleted = true;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workoutHistoryProvider.overrideWith(
              (ref) => Stream.value([workout]),
            ),
            workoutDetailProvider(
              42,
            ).overrideWith((ref) => Stream.value(workout)),
          ],
          child: const MaterialApp(home: DiaryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on the card
      await tester.tap(find.text('RUNNING WORKOUT'));
      await tester.pumpAndSettle();

      // Verify detail screen is displayed
      expect(find.byType(WorkoutDetailScreen), findsOneWidget);
      expect(find.text('Workout Summary'), findsOneWidget);
    });
  
    group('list filters and pagination', () {
      /// Workouts named "Walk 1".."Walk N" (walking) or "Run 1".. (running),
      /// alternating, newest first.
      List<Workout> buildWorkouts(int count) => [
            for (var i = 1; i <= count; i++)
              Workout()
                ..id = i
                ..name = i.isEven ? 'Walk $i' : 'Run $i'
                ..sportType = i.isEven ? 'walking' : 'running'
                ..startTime =
                    DateTime(2026, 12, 1).subtract(Duration(days: i))
                ..durationSeconds = 600
                ..distanceMeters = 1000
                ..isCompleted = true,
          ];

      Future<void> pumpDiary(
        WidgetTester tester,
        List<Workout> workouts, {
        bool tallScreen = true,
      }) async {
        if (tallScreen) {
          // A tall screen so every card of a page is built.
          tester.view.physicalSize = const Size(1200, 6000);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
        }

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              workoutHistoryProvider.overrideWith(
                (ref) => Stream.value(workouts),
              ),
            ],
            child: const MaterialApp(home: DiaryScreen()),
          ),
        );
        await tester.pumpAndSettle();
      }

      int cardCount() => find.byType(Card).evaluate().length;

      testWidgets('shows 10 workouts per page by default and pages forward',
          (tester) async {
        await pumpDiary(tester, buildWorkouts(12));

        expect(cardCount(), 10);
        expect(find.text('Page 1 of 2'), findsOneWidget);

        await tester.tap(find.byTooltip('Next page'));
        await tester.pumpAndSettle();

        expect(cardCount(), 2);
        expect(find.text('Page 2 of 2'), findsOneWidget);
        expect(find.text('Run 11'), findsOneWidget);
        expect(find.text('Walk 12'), findsOneWidget);

        await tester.tap(find.byTooltip('Previous page'));
        await tester.pumpAndSettle();
        expect(find.text('Page 1 of 2'), findsOneWidget);
      });

      testWidgets('disables previous on the first and next on the last page',
          (tester) async {
        await pumpDiary(tester, buildWorkouts(3));

        final previous = tester.widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_left));
        final next = tester.widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right));
        expect(previous.onPressed, isNull);
        expect(next.onPressed, isNull);
        expect(find.text('Page 1 of 1'), findsOneWidget);
      });

      testWidgets('lets the user choose 20 workouts per page', (tester) async {
        await pumpDiary(tester, buildWorkouts(25));

        await tester.tap(find.text('10'));
        await tester.pumpAndSettle();
        for (final size in ['20', '50', '100']) {
          expect(find.text(size), findsWidgets);
        }
        await tester.tap(find.text('20').last);
        await tester.pumpAndSettle();

        expect(cardCount(), 20);
        expect(find.text('Page 1 of 2'), findsOneWidget);
      });

      testWidgets('searches workouts by name', (tester) async {
        await pumpDiary(tester, buildWorkouts(12));

        await tester.enterText(find.byType(TextField), 'walk 1');
        await tester.pumpAndSettle();

        // Matches "Walk 10" and "Walk 12".
        expect(cardCount(), 2);
        expect(find.text('Walk 10'), findsOneWidget);
        expect(find.text('Walk 12'), findsOneWidget);
        expect(find.text('Page 1 of 1'), findsOneWidget);

        await tester.tap(find.byTooltip('Clear search'));
        await tester.pumpAndSettle();
        expect(cardCount(), 10);
      });

      testWidgets('filters by sport type and can show all again',
          (tester) async {
        await pumpDiary(tester, buildWorkouts(12));

        expect(find.text('All types'), findsOneWidget);
        await tester.tap(find.text('All types'));
        await tester.pumpAndSettle();

        // Only the types the user has, plus "Show all".
        expect(find.text('Show all'), findsWidgets);
        expect(find.text('Walking'), findsWidgets);
        expect(find.text('Running'), findsWidgets);
        expect(find.text('Cycling'), findsNothing);

        await tester.tap(find.text('Walking').last);
        await tester.pumpAndSettle();

        expect(cardCount(), 6);
        expect(find.textContaining('Run '), findsNothing);

        await tester.tap(find.text('Walking').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show all').last);
        await tester.pumpAndSettle();

        expect(cardCount(), 10);
        expect(find.text('Page 1 of 2'), findsOneWidget);
      });

      testWidgets('shows a no-match state that clears the filters',
          (tester) async {
        await pumpDiary(tester, buildWorkouts(12));

        await tester.enterText(find.byType(TextField), 'nothing like this');
        await tester.pumpAndSettle();

        expect(cardCount(), 0);
        expect(find.text('No matching workouts'), findsOneWidget);

        await tester.tap(find.text('Clear filters'));
        await tester.pumpAndSettle();

        expect(cardCount(), 10);
        expect(find.text('No matching workouts'), findsNothing);
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.controller!.text, isEmpty);
      });

      testWidgets('search and filter scroll away with the list',
          (tester) async {
        await pumpDiary(tester, buildWorkouts(12), tallScreen: false);
        expect(find.byType(TextField).hitTestable(), findsOneWidget);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await tester.pumpAndSettle();

        // Not pinned: they are out of view once the list is scrolled.
        expect(find.byType(TextField).hitTestable(), findsNothing);
        expect(find.text('All types').hitTestable(), findsNothing);
        // The pagination bar stays available at the bottom.
        expect(find.text('Page 1 of 2').hitTestable(), findsOneWidget);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
        await tester.pumpAndSettle();
        expect(find.byType(TextField).hitTestable(), findsOneWidget);
      });

      testWidgets('changing page scrolls back to the top', (tester) async {
        await pumpDiary(tester, buildWorkouts(12), tallScreen: false);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(find.byType(TextField).hitTestable(), findsNothing);

        await tester.tap(find.byTooltip('Next page'));
        await tester.pumpAndSettle();

        expect(find.text('Page 2 of 2'), findsOneWidget);
        expect(find.byType(TextField).hitTestable(), findsOneWidget);
      });

      testWidgets('the search field keeps focus while typing', (tester) async {
        await pumpDiary(tester, buildWorkouts(12), tallScreen: false);

        await tester.enterText(find.byType(TextField), 'w');
        await tester.pump();
        await tester.enterText(find.byType(TextField), 'wa');
        await tester.pump();

        final editable =
            tester.state<EditableTextState>(find.byType(EditableText));
        expect(editable.widget.focusNode.hasFocus, isTrue);
        expect(editable.widget.controller.text, 'wa');
      });

      testWidgets('calendar view hides the search, filter and pagination',
          (tester) async {
        await pumpDiary(tester, buildWorkouts(12));

        await tester.tap(find.byTooltip('Show Calendar'));
        // The calendar loads through the database provider, which is not
        // overridden here, so it keeps animating a loader: no pumpAndSettle.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byType(TextField), findsNothing);
        expect(find.text('All types'), findsNothing);
        expect(find.textContaining('Page '), findsNothing);
      });
    });
  });
}
