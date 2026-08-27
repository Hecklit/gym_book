import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gym_book/main.dart';
import 'package:gym_book/models/workout.dart';
import 'package:gym_book/models/workout_set.dart';
import 'package:gym_book/services/workout_provider.dart';
import 'package:gym_book/database/db_helper.dart';

Widget createTestApp(WorkoutProvider provider) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<WorkoutProvider>.value(value: provider),
    ],
    child: const GymBookApp(),
  );
}

Future<void> pumpUntilStable(WidgetTester tester, [int maxPumps = 8]) async {
  for (int i = 0; i < maxPumps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = createDatabaseFactoryFfi(noIsolate: true);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: DBHelper.instance.createDBForTesting,
        onConfigure: DBHelper.instance.onConfigureForTesting,
      ),
    );
    DBHelper.setDatabaseForTesting(db);
  });

  tearDown(() async {
    final db = await DBHelper.instance.database;
    await db.close();
    DBHelper.setDatabaseForTesting(null);
  });

  group('E2E Core User Paths Suite', () {
    testWidgets('User Path 1: Complete Workout Session Lifecycle', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = WorkoutProvider();
      await provider.init();

      await tester.pumpWidget(createTestApp(provider));
      await pumpUntilStable(tester);

      // 1. Verify Home screen loads
      expect(find.text('GymBook'), findsOneWidget);
      expect(find.text('Ready to train?'), findsOneWidget);

      // 2. Tap "Start Empty Workout"
      final startBtn = find.byKey(const ValueKey('start_empty_workout_button'));
      expect(startBtn, findsOneWidget);
      await tester.tap(startBtn);
      await pumpUntilStable(tester);

      // 3. Verify Active Workout screen opened
      expect(provider.isWorkoutActive, true);
      expect(find.text('No exercises in this workout yet'), findsOneWidget);

      // 4. Tap "Add First Exercise"
      final addExBtn = find.byKey(const ValueKey('add_first_exercise_button'));
      expect(addExBtn, findsOneWidget);
      await tester.tap(addExBtn);
      await pumpUntilStable(tester);

      // 5. Select Leg Press from bottom sheet
      expect(find.textContaining('Leg Press'), findsWidgets);
      await tester.tap(find.textContaining('Leg Press').first);
      await pumpUntilStable(tester);

      // 6. Verify Leg Press added to active workout
      expect(provider.activeExercises.any((e) => e.name.contains('Leg Press')), true);
      expect(find.textContaining('Leg Press'), findsWidgets);

      // 7. Complete the set
      final firstSetId = provider.activeWorkout!.sets.first.id;
      provider.updateSet(firstSetId, weight: 120.0, reps: 10, isCompleted: true);
      await pumpUntilStable(tester);

      expect(provider.activeWorkout!.sets.first.weight, 120.0);
      expect(provider.activeWorkout!.sets.first.reps, 10);
      expect(provider.activeWorkout!.sets.first.isCompleted, true);

      // 8. Tap "Finish" button
      final finishBtn = find.byKey(const ValueKey('finish_workout_button'));
      expect(finishBtn, findsOneWidget);
      await tester.tap(finishBtn);
      await pumpUntilStable(tester);

      // 9. Confirm in dialog
      expect(find.text('Finish Workout'), findsOneWidget);
      final confirmBtn = find.byKey(const ValueKey('confirm_finish_workout_button'));
      expect(confirmBtn, findsOneWidget);
      await tester.tap(confirmBtn);
      await pumpUntilStable(tester);

      // 10. Verify workout saved and active session reset
      expect(provider.isWorkoutActive, false);
      expect(provider.workouts.length, 1);
      expect(provider.workouts.first.sets.first.weight, 120.0);
    });

    testWidgets('User Path 2: Repeat Workout for Progressive Overload', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = WorkoutProvider();
      await provider.init();

      // Seed a completed workout
      final ex = provider.exercises.firstWhere((e) => e.name.contains('Leg Press'));
      const wId = 'past-w-1';
      final pastWorkout = Workout(
        id: wId,
        title: 'Heavy Legs Session',
        startTime: DateTime.now().subtract(const Duration(days: 3)),
        endTime: DateTime.now().subtract(const Duration(days: 3, hours: -1)),
        isCompleted: true,
        sets: [
          WorkoutSet(
            id: 's-past-1',
            workoutId: wId,
            exerciseId: ex.id,
            setOrder: 1,
            weight: 100.0,
            reps: 10,
            isCompleted: true,
            createdAt: DateTime.now().subtract(const Duration(days: 3)),
          ),
        ],
      );
      await DBHelper.instance.insertWorkout(pastWorkout);
      await provider.loadWorkouts();

      await tester.pumpWidget(createTestApp(provider));
      await pumpUntilStable(tester);

      // 1. Navigate to History Tab
      await tester.tap(find.text('History'));
      await pumpUntilStable(tester);

      expect(find.text('Heavy Legs Session'), findsOneWidget);

      // 2. Tap Repeat button
      final repeatIcon = find.byIcon(Icons.replay_rounded);
      expect(repeatIcon, findsOneWidget);
      await tester.tap(repeatIcon);
      await pumpUntilStable(tester);

      // 3. Verify Active Workout opened with cloned uncompleted set and preserved weight
      expect(provider.isWorkoutActive, true);
      expect(provider.activeWorkout!.sets.length, 1);
      expect(provider.activeWorkout!.sets.first.weight, 100.0);
      expect(provider.activeWorkout!.sets.first.reps, 10);
      expect(provider.activeWorkout!.sets.first.isCompleted, false);

      // 4. Progressive Overload: Increment weight to 105 kg and complete
      final newSetId = provider.activeWorkout!.sets.first.id;
      provider.updateSet(newSetId, weight: 105.0, reps: 10, isCompleted: true);
      await pumpUntilStable(tester);

      // 5. Finish and save workout
      await tester.tap(find.byKey(const ValueKey('finish_workout_button')));
      await pumpUntilStable(tester);
      await tester.tap(find.byKey(const ValueKey('confirm_finish_workout_button')));
      await pumpUntilStable(tester);

      // 6. Verify 2 workouts now exist in history with progressive overload tracked
      expect(provider.isWorkoutActive, false);
      expect(provider.workouts.length, 2);
      expect(provider.workouts.first.sets.first.weight, 105.0);
    });

    testWidgets('User Path 3: Edit Past Workout & Persist Changes', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = WorkoutProvider();
      await provider.init();

      final ex = provider.exercises.first;
      const wId = 'edit-test-w';
      final workout = Workout(
        id: wId,
        title: 'Original Title',
        startTime: DateTime.now().subtract(const Duration(days: 1)),
        isCompleted: true,
        sets: [
          WorkoutSet(
            id: 's-orig-1',
            workoutId: wId,
            exerciseId: ex.id,
            setOrder: 1,
            weight: 50.0,
            reps: 8,
            isCompleted: true,
            createdAt: DateTime.now(),
          ),
        ],
      );
      await DBHelper.instance.insertWorkout(workout);
      await provider.loadWorkouts();

      await tester.pumpWidget(createTestApp(provider));
      await pumpUntilStable(tester);

      // 1. Navigate to History
      await tester.tap(find.text('History'));
      await pumpUntilStable(tester);

      // 2. Open workout details
      await tester.tap(find.text('Original Title'));
      await pumpUntilStable(tester);

      // 3. Tap Edit button
      final editBtn = find.byKey(const ValueKey('edit_workout_button'));
      expect(editBtn, findsOneWidget);
      await tester.tap(editBtn);
      await pumpUntilStable(tester);

      // 4. Edit title and duration (e.g. 1h 30min), then tap Save
      await tester.enterText(find.byType(TextField).first, 'Edited Power Session');
      await pumpUntilStable(tester);

      // Open duration editor modal
      final durationTile = find.byKey(const ValueKey('edit_workout_duration_tile'));
      expect(durationTile, findsOneWidget);
      await tester.tap(durationTile);
      await pumpUntilStable(tester);

      // Tap 1h 30m quick preset chip
      await tester.tap(find.text('1h 30m'));
      await pumpUntilStable(tester);

      // Apply duration
      final applyDurationBtn = find.byKey(const ValueKey('apply_duration_button'));
      expect(applyDurationBtn, findsOneWidget);
      await tester.tap(applyDurationBtn);
      await pumpUntilStable(tester);

      final saveBtn = find.byKey(const ValueKey('save_workout_edit_button'));
      expect(saveBtn, findsOneWidget);
      await tester.tap(saveBtn);
      await pumpUntilStable(tester);

      // 5. Verify title and duration updated in detail screen and database
      expect(find.text('Edited Power Session'), findsOneWidget);
      expect(find.text('1h 30min'), findsOneWidget);
      final liveWorkout = provider.workouts.firstWhere((w) => w.id == wId);
      expect(liveWorkout.title, 'Edited Power Session');
      expect(liveWorkout.durationInMinutes, 90);
      expect(liveWorkout.durationFormatted, '1h 30min');
    });

    testWidgets('User Path 4: Exercise Management & Machine Settings', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = WorkoutProvider();
      await provider.init();

      await tester.pumpWidget(createTestApp(provider));
      await pumpUntilStable(tester);

      // 1. Navigate to Exercises Tab
      await tester.tap(find.text('Exercises'));
      await pumpUntilStable(tester);

      expect(find.text('Exercise Library'), findsOneWidget);

      // 2. Tap Add Exercise FAB
      final fab = find.byKey(const ValueKey('add_exercise_fab'));
      expect(fab, findsOneWidget);
      await tester.tap(fab);
      await pumpUntilStable(tester);

      // 3. Fill in Exercise details
      expect(find.byKey(const ValueKey('confirm_add_exercise_button')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('add_exercise_name_field')), 'Hack Squat Custom');
      await tester.enterText(find.byKey(const ValueKey('add_exercise_settings_field')), 'Footplate 3 Backrest 45');
      await tester.enterText(find.byKey(const ValueKey('add_exercise_notes_field')), 'Go below parallel');
      await pumpUntilStable(tester);

      // 4. Tap Confirm Add Exercise
      await tester.tap(find.byKey(const ValueKey('confirm_add_exercise_button')));
      await pumpUntilStable(tester);

      // 5. Verify newly created exercise appears in provider and UI
      expect(provider.exercises.any((e) => e.name == 'Hack Squat Custom'), true);
      expect(find.text('Hack Squat Custom'), findsOneWidget);

      // 6. Delete the exercise
      final createdEx = provider.exercises.firstWhere((e) => e.name == 'Hack Squat Custom');
      await provider.deleteExercise(createdEx.id);
      await pumpUntilStable(tester);

      // 7. Verify exercise removed
      expect(provider.exercises.any((e) => e.name == 'Hack Squat Custom'), false);
    });

    testWidgets('User Path 5: Exercise Progression & Analytics Tab Navigation', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = WorkoutProvider();
      await provider.init();

      // Seed 2 progressive workouts for first exercise (e.g. Seated Leg Curl)
      final ex = provider.exercises.first;
      final w1 = Workout(
        id: 'w-prog-1',
        title: 'Session 1',
        startTime: DateTime.now().subtract(const Duration(days: 7)),
        isCompleted: true,
        sets: [
          WorkoutSet(
            id: 's-p-1',
            workoutId: 'w-prog-1',
            exerciseId: ex.id,
            setOrder: 1,
            weight: 50.0,
            reps: 10,
            isCompleted: true,
            createdAt: DateTime.now().subtract(const Duration(days: 7)),
          ),
        ],
      );
      final w2 = Workout(
        id: 'w-prog-2',
        title: 'Session 2',
        startTime: DateTime.now().subtract(const Duration(days: 1)),
        isCompleted: true,
        sets: [
          WorkoutSet(
            id: 's-p-2',
            workoutId: 'w-prog-2',
            exerciseId: ex.id,
            setOrder: 1,
            weight: 55.0,
            reps: 10,
            isCompleted: true,
            createdAt: DateTime.now().subtract(const Duration(days: 1)),
          ),
        ],
      );
      await DBHelper.instance.insertWorkout(w1);
      await DBHelper.instance.insertWorkout(w2);
      await provider.loadWorkouts();

      await tester.pumpWidget(createTestApp(provider));
      await pumpUntilStable(tester);

      // 1. Navigate to History
      await tester.tap(find.text('History'));
      await pumpUntilStable(tester);

      // 2. Switch to Exercise Progress Tab
      await tester.tap(find.text('Exercise Progress'));
      await pumpUntilStable(tester);

      // 3. Verify Overview Statistics rendered
      expect(find.text('PROGRESSION OVERVIEW'), findsOneWidget);
      expect(find.text('IMPROVED'), findsOneWidget);
      expect(find.text('MAINTAINED'), findsOneWidget);
      expect(find.text('LOST'), findsOneWidget);

      // 4. Verify progression card displays +5.0 kg gain
      expect(find.text(ex.name), findsWidgets);
      expect(find.text('+5 kg (+10.0%)'), findsOneWidget);

      // 5. Toggle comparison mode to Recent
      await tester.tap(find.text('Recent (Last 2 Sessions)'));
      await pumpUntilStable(tester);
      expect(find.text('+5 kg (+10.0%)'), findsOneWidget);

      // 6. Test search filter
      final searchInput = find.byType(TextField);
      expect(searchInput, findsOneWidget);
      await tester.enterText(searchInput, ex.name.substring(0, 4));
      await pumpUntilStable(tester);
      expect(find.text(ex.name), findsWidgets);
    });

    testWidgets('User Path 6: Backup & Offline Data Integrity', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final provider = WorkoutProvider();
      await provider.init();

      await tester.pumpWidget(createTestApp(provider));
      await pumpUntilStable(tester);

      // 1. Navigate to Cloud & Sync Tab
      await tester.tap(find.text('Cloud & Sync'));
      await pumpUntilStable(tester);

      // 2. Verify Cloud & Sync screen loaded
      expect(find.text('Google Drive & Settings'), findsWidgets);
      expect(find.text('Google Drive Backup'), findsOneWidget);

      // 3. Verify exportAllToJson JSON schema integrity
      final exportData = await DBHelper.instance.exportAllToJson();
      expect(exportData['app'], 'GymBook');
      expect(exportData['version'], 1);
      expect(exportData['exported_at'], isNotNull);
      expect(exportData['exercises'], isA<List>());
      expect(exportData['workouts'], isA<List>());
      expect(exportData['workout_sets'], isA<List>());
    });
  });
}
