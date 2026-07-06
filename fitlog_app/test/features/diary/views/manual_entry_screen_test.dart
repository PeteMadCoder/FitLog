import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitlog_app/features/diary/views/manual_entry_screen.dart';
import 'package:fitlog_app/features/diary/providers/manual_entry_provider.dart';

class FakeManualEntryController extends ManualEntryController {
  final bool saveResult;
  bool saveCalled = false;
  String? lastSportType;
  double? lastDurationMinutes;
  String? lastName;

  FakeManualEntryController({this.saveResult = true});

  @override
  Future<void> build() async {}

  @override
  Future<bool> saveWorkout({
    required String sportType,
    required DateTime startTime,
    required double durationMinutes,
    double? distanceKm,
    double? calories,
    String? name,
  }) async {
    saveCalled = true;
    lastSportType = sportType;
    lastDurationMinutes = durationMinutes;
    lastName = name;
    return saveResult;
  }
}

void main() {
  group('ManualEntryScreen Widget Tests', () {
    testWidgets('renders all form fields and labels', (WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ManualEntryScreen(),
          ),
        ),
      );

      expect(find.text('Log Workout Manually'), findsOneWidget);
      expect(find.text('Sport Type'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget); // Default sport
      expect(find.text('Date'), findsOneWidget);
      expect(find.text('Start Time'), findsOneWidget);
      expect(find.text('Duration (minutes) *'), findsOneWidget);
      expect(find.text('Distance (km) (optional)'), findsOneWidget);
      expect(find.text('Calories (kcal) (optional)'), findsOneWidget);
      expect(find.text('Workout Name / Notes (optional)'), findsOneWidget);
      expect(find.text('SAVE WORKOUT'), findsOneWidget);
    });

    testWidgets('shows validation error when duration is empty', (WidgetTester tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: ManualEntryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll and tap SAVE WORKOUT
      final saveBtn = find.text('SAVE WORKOUT');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Please enter a duration'), findsOneWidget);
    });

    testWidgets('submits the form successfully with valid data', (WidgetTester tester) async {
      final fakeController = FakeManualEntryController(saveResult: true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            manualEntryControllerProvider.overrideWith(() => fakeController),
          ],
          child: const MaterialApp(
            home: ManualEntryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enter duration
      final durationField = find.widgetWithText(TextFormField, 'Duration (minutes) *');
      await tester.ensureVisible(durationField);
      await tester.enterText(durationField, '45');

      // Enter workout name
      final nameField = find.widgetWithText(TextFormField, 'Workout Name / Notes (optional)');
      await tester.ensureVisible(nameField);
      await tester.enterText(nameField, 'Pilates Class');

      // Submit
      final saveBtn = find.text('SAVE WORKOUT');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(fakeController.saveCalled, isTrue);
      expect(fakeController.lastSportType, equals('running'));
      expect(fakeController.lastDurationMinutes, equals(45.0));
      expect(fakeController.lastName, equals('Pilates Class'));
    });
  });
}
