import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gym_book/database/db_helper.dart';
import 'package:gym_book/models/exercise.dart';
import 'package:gym_book/models/exercise_progress.dart';
import 'package:gym_book/models/workout.dart';
import 'package:gym_book/models/workout_set.dart';
import 'package:gym_book/constants/app_version.dart';
import 'package:gym_book/screens/home_screen.dart';
import 'package:gym_book/screens/sync_backup_screen.dart';
import 'package:gym_book/services/workout_provider.dart';
import 'package:gym_book/widgets/exercise_card_widget.dart';
import 'package:gym_book/widgets/numeric_stepper_field.dart';
import 'package:gym_book/widgets/set_note_dialog.dart';
import 'package:gym_book/widgets/workout_calendar_widget.dart';
import 'package:gym_book/widgets/workout_focus_selector.dart';
import 'package:gym_book/domain/progression_calculator.dart';
import 'package:gym_book/screens/active_workout_screen.dart';
import 'package:gym_book/screens/exercise_detail_screen.dart';
import 'package:gym_book/screens/workout_history_screen.dart';
import 'package:gym_book/services/backup_serializer.dart';
import 'package:gym_book/widgets/exercise_picker_modal.dart';
import 'package:gym_book/widgets/exercise_progress_tab.dart';
import 'package:gym_book/widgets/workout_history_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = createDatabaseFactoryFfi(noIsolate: true);
  });

  test('Workout model calculations for volume and duration', () {
    final now = DateTime.now();
    final set1 = WorkoutSet(
      id: '1',
      workoutId: 'w1',
      exerciseId: 'e1',
      setOrder: 1,
      weight: 50.0,
      reps: 10,
      createdAt: now,
    );
    final set2 = WorkoutSet(
      id: '2',
      workoutId: 'w1',
      exerciseId: 'e1',
      setOrder: 2,
      weight: 60.0,
      reps: 8,
      createdAt: now,
    );
    final warmup = WorkoutSet(
      id: '3',
      workoutId: 'w1',
      exerciseId: 'e1',
      setOrder: 0,
      weight: 20.0,
      reps: 15,
      isWarmup: true,
      createdAt: now,
    );

    final workout = Workout(
      id: 'w1',
      title: 'Leg Day',
      startTime: now.subtract(const Duration(minutes: 45)),
      endTime: now,
      sets: [warmup, set1, set2],
    );

    // Warmup sets excluded from volume calculation
    expect(workout.totalVolume, 50.0 * 10 + 60.0 * 8); // 500 + 480 = 980
    expect(workout.totalCompletedSets, 2);
    expect(workout.durationInMinutes, 45);
    expect(workout.durationFormatted, '45min');

    final workout90Min = workout.copyWith(
      endTime: workout.startTime.add(const Duration(hours: 1, minutes: 30)),
    );
    expect(workout90Min.durationInMinutes, 90);
    expect(workout90Min.durationFormatted, '1h 30min');

    final workout2h = workout.copyWith(
      endTime: workout.startTime.add(const Duration(hours: 2)),
    );
    expect(workout2h.durationInMinutes, 120);
    expect(workout2h.durationFormatted, '2h');
  });

  test('Exercise serialization and copyWith', () {
    final ex = Exercise(
      id: 'e1',
      name: 'Seated Leg Curl',
      category: 'Legs',
      machineSettings: 'Seat 3 Knee 14.5 Feet 4',
      createdAt: DateTime.now(),
    );

    final map = ex.toMap();
    final reconstructed = Exercise.fromMap(map);
    expect(reconstructed.name, 'Seated Leg Curl');
    expect(reconstructed.machineSettings, 'Seat 3 Knee 14.5 Feet 4');
    expect(reconstructed.category, 'Legs');

    final updated = ex.copyWith(machineSettings: 'Seat 4 Knee 15 Feet 4');
    expect(updated.machineSettings, 'Seat 4 Knee 15 Feet 4');
  });

  test('startWorkoutFromPrevious clones sets with uncompleted status and preserved weights/reps', () async {
    final provider = WorkoutProvider();
    final now = DateTime.now();

    final pastWorkout = Workout(
      id: 'past-1',
      title: 'Heavy Legs',
      startTime: now.subtract(const Duration(days: 2)),
      endTime: now.subtract(const Duration(days: 2, hours: -1)),
      sets: [
        WorkoutSet(
          id: 's1',
          workoutId: 'past-1',
          exerciseId: 'ex1',
          setOrder: 1,
          weight: 45.0,
          reps: 10,
          isCompleted: true,
          note: 'felt easy',
          createdAt: now,
        ),
        WorkoutSet(
          id: 's2',
          workoutId: 'past-1',
          exerciseId: 'ex1',
          setOrder: 2,
          weight: 49.5,
          reps: 5,
          isCompleted: true,
          note: 'not full ROM',
          createdAt: now,
        ),
      ],
    );

    await provider.startWorkoutFromPrevious(pastWorkout);

    expect(provider.isWorkoutActive, true);
    expect(provider.activeWorkout!.id != 'past-1', true);
    expect(provider.activeWorkout!.sets.length, 2);

    // Verify weights and reps were preserved as targets
    expect(provider.activeWorkout!.sets[0].weight, 45.0);
    expect(provider.activeWorkout!.sets[0].reps, 10);
    expect(provider.activeWorkout!.sets[0].note, 'felt easy');
    expect(provider.activeWorkout!.sets[0].isCompleted, false); // Ready to be checked off in gym

    expect(provider.activeWorkout!.sets[1].weight, 49.5);
    expect(provider.activeWorkout!.sets[1].reps, 5);
    expect(provider.activeWorkout!.sets[1].note, 'not full ROM');
    expect(provider.activeWorkout!.sets[1].isCompleted, false);

    // Verify progressive overload update during workout
    provider.updateSet(provider.activeWorkout!.sets[0].id, weight: 47.5, reps: 10, isCompleted: true);
    expect(provider.activeWorkout!.sets[0].weight, 47.5);
    expect(provider.activeWorkout!.sets[0].isCompleted, true);
  });

  test('Exercise creation and deletion persistence', () async {
    final provider = WorkoutProvider();
    await provider.loadExercises();
    final initialCount = provider.exercises.length;

    // Create a new custom exercise
    final uniqueName = 'Unique Cable Flyes ${DateTime.now().microsecondsSinceEpoch}';
    final created = await provider.addExercise(
      uniqueName,
      category: 'Chest',
      machineSettings: 'Bench 30 deg',
      notes: 'Controlled eccentric',
    );

    expect(created.name, uniqueName);
    expect(created.category, 'Chest');
    expect(created.machineSettings, 'Bench 30 deg');
    expect(provider.exercises.any((e) => e.id == created.id), true);
    expect(provider.exercises.length, initialCount + 1);

    // Delete the exercise
    await provider.deleteExercise(created.id);
    expect(provider.exercises.any((e) => e.id == created.id), false);
    expect(provider.exercises.length, initialCount);
  });

  test('Set reordering updates setOrder and list positions', () async {
    final provider = WorkoutProvider();
    await provider.startWorkout(title: 'Reorder Test');

    final ex = Exercise(id: 'ex-test', name: 'Leg Press', createdAt: DateTime.now());
    await provider.addExerciseToActiveWorkout(ex); // adds set 1 (default 20kg x 10)

    // Add set 2 and set 3
    provider.addSetToActiveWorkout('ex-test', weight: 40.0, reps: 8);
    provider.addSetToActiveWorkout('ex-test', weight: 60.0, reps: 5);

    expect(provider.activeWorkout!.sets.length, 3);
    expect(provider.activeWorkout!.sets[0].weight, 20.0);
    expect(provider.activeWorkout!.sets[0].setOrder, 1);
    expect(provider.activeWorkout!.sets[1].weight, 40.0);
    expect(provider.activeWorkout!.sets[1].setOrder, 2);
    expect(provider.activeWorkout!.sets[2].weight, 60.0);
    expect(provider.activeWorkout!.sets[2].setOrder, 3);

    // Reorder: Drag set 3 (index 2) to position 1 (index 0)
    provider.reorderActiveWorkoutSets('ex-test', 2, 0);

    expect(provider.activeWorkout!.sets[0].weight, 60.0);
    expect(provider.activeWorkout!.sets[0].setOrder, 1);
    expect(provider.activeWorkout!.sets[1].weight, 20.0);
    expect(provider.activeWorkout!.sets[1].setOrder, 2);
    expect(provider.activeWorkout!.sets[2].weight, 40.0);
    expect(provider.activeWorkout!.sets[2].setOrder, 3);
  });

  test('Update existing workout saves changes to database', () async {
    final provider = WorkoutProvider();
    final now = DateTime.now();

    final ex = await provider.addExercise('Squat Test');

    final workout = Workout(
      id: 'w-edit-1',
      title: 'Original Title',
      startTime: now.subtract(const Duration(hours: 2)),
      endTime: now.subtract(const Duration(hours: 1)),
      sets: [
        WorkoutSet(
          id: 's-edit-1',
          workoutId: 'w-edit-1',
          exerciseId: ex.id,
          setOrder: 1,
          weight: 50.0,
          reps: 10,
          isCompleted: true,
          createdAt: now,
        ),
      ],
    );

    // Save and load
    await provider.updateExistingWorkout(workout);
    expect(provider.workouts.any((w) => w.id == 'w-edit-1'), true);
    final saved = provider.workouts.firstWhere((w) => w.id == 'w-edit-1');
    expect(saved.title, 'Original Title');
    expect(saved.sets.length, 1);

    // Edit workout: add a set, rename title, change weight
    final edited = saved.copyWith(
      title: 'Updated Heavy Leg Day',
      sets: [
        saved.sets[0].copyWith(weight: 55.0),
        WorkoutSet(
          id: 's-edit-2',
          workoutId: 'w-edit-1',
          exerciseId: ex.id,
          setOrder: 2,
          weight: 65.0,
          reps: 6,
          isCompleted: true,
          createdAt: now,
        ),
      ],
    );

    await provider.updateExistingWorkout(edited);
    final updated = provider.workouts.firstWhere((w) => w.id == 'w-edit-1');
    expect(updated.title, 'Updated Heavy Leg Day');
    expect(updated.sets.length, 2);
    expect(updated.sets[0].weight, 55.0);
    expect(updated.sets[1].weight, 65.0);
  });

  test('ExerciseProgress model calculation metrics', () {
    final ex = Exercise(id: 'ex-prog', name: 'Bench Press', createdAt: DateTime.now());
    final d1 = DateTime.now().subtract(const Duration(days: 14));
    final d2 = DateTime.now().subtract(const Duration(days: 7));
    final d3 = DateTime.now();

    // Improved scenario
    final progressImproved = ExerciseProgress(
      exercise: ex,
      totalSessions: 3,
      allTimeMaxWeight: 80.0,
      allTimeMax1RM: 106.7,
      firstSession: SessionBest(date: d1, weight: 60.0, reps: 10, estimated1RM: 80.0),
      previousSession: SessionBest(date: d2, weight: 70.0, reps: 8, estimated1RM: 88.7),
      latestSession: SessionBest(date: d3, weight: 80.0, reps: 10, estimated1RM: 106.7),
    );

    expect(progressImproved.isImproved, true);
    expect(progressImproved.isLost, false);
    expect(progressImproved.isNeutral, false);
    expect(progressImproved.overallWeightDelta, 20.0);
    expect(progressImproved.overallPercentDelta.toStringAsFixed(1), '33.3');
    expect(progressImproved.recentWeightDelta, 10.0);

    // Lost scenario
    final progressLost = ExerciseProgress(
      exercise: ex,
      totalSessions: 2,
      allTimeMaxWeight: 80.0,
      allTimeMax1RM: 106.7,
      firstSession: SessionBest(date: d1, weight: 80.0, reps: 10, estimated1RM: 106.7),
      latestSession: SessionBest(date: d3, weight: 75.0, reps: 8, estimated1RM: 95.0),
    );

    expect(progressLost.isImproved, false);
    expect(progressLost.isLost, true);
    expect(progressLost.isNeutral, false);
    expect(progressLost.overallWeightDelta, -5.0);
    expect(progressLost.overallPercentDelta, -6.25);

    // Neutral scenario
    final progressNeutral = ExerciseProgress(
      exercise: ex,
      totalSessions: 2,
      allTimeMaxWeight: 80.0,
      allTimeMax1RM: 106.7,
      firstSession: SessionBest(date: d1, weight: 80.0, reps: 10, estimated1RM: 106.7),
      latestSession: SessionBest(date: d3, weight: 80.0, reps: 10, estimated1RM: 106.7),
    );

    expect(progressNeutral.isNeutral, true);
    expect(progressNeutral.overallWeightDelta, 0.0);
    expect(progressNeutral.overallPercentDelta, 0.0);
  });

  test('DBHelper.validateBackupData accepts valid backup and rejects invalid schemas', () {
    // Valid minimal backup
    final validData = {
      'app': 'GymBook',
      'exercises': [
        {'id': 'e1', 'name': 'Bench Press'}
      ],
      'workouts': [
        {'id': 'w1', 'start_time': 1700000000000}
      ],
      'workout_sets': [
        {'id': 's1', 'workout_id': 'w1', 'exercise_id': 'e1'}
      ],
    };
    expect(() => DBHelper.validateBackupData(validData), returnsNormally);

    // Empty backup throws
    expect(() => DBHelper.validateBackupData({}), throwsA(isA<FormatException>()));

    // Missing all tables throws
    expect(() => DBHelper.validateBackupData({'app': 'OtherApp'}), throwsA(isA<FormatException>()));

    // Malformed exercise record throws
    final invalidExerciseData = {
      'exercises': [{'id': 'e1' /* missing name */}]
    };
    expect(() => DBHelper.validateBackupData(invalidExerciseData), throwsA(isA<FormatException>()));

    // Malformed workout record throws
    final invalidWorkoutData = {
      'workouts': [{'id': 'w1' /* missing start_time */}]
    };
    expect(() => DBHelper.validateBackupData(invalidWorkoutData), throwsA(isA<FormatException>()));

    // Malformed set record throws
    final invalidSetData = {
      'workout_sets': [{'id': 's1' /* missing workout_id and exercise_id */}]
    };
    expect(() => DBHelper.validateBackupData(invalidSetData), throwsA(isA<FormatException>()));
  });

  test('DBHelper batched getWorkouts returns complete sets across multiple workouts', () async {
    final db = DBHelper.instance;
    final now = DateTime.now();

    final ex = await db.insertExercise(Exercise(id: 'batch-ex-1', name: 'Batched Exercise', createdAt: now));

    final w1 = Workout(
      id: 'w-batch-1',
      title: 'Batch Workout 1',
      startTime: now.subtract(const Duration(days: 1)),
      sets: [
        WorkoutSet(id: 's-b-1', workoutId: 'w-batch-1', exerciseId: ex.id, setOrder: 1, weight: 100, reps: 5, createdAt: now),
        WorkoutSet(id: 's-b-2', workoutId: 'w-batch-1', exerciseId: ex.id, setOrder: 2, weight: 105, reps: 3, createdAt: now),
      ],
    );

    final w2 = Workout(
      id: 'w-batch-2',
      title: 'Batch Workout 2',
      startTime: now,
      sets: [
        WorkoutSet(id: 's-b-3', workoutId: 'w-batch-2', exerciseId: ex.id, setOrder: 1, weight: 110, reps: 5, createdAt: now),
      ],
    );

    await db.insertWorkout(w1);
    await db.insertWorkout(w2);

    final fetched = await db.getWorkouts(limit: 100);
    expect(fetched.any((w) => w.id == 'w-batch-1'), true);
    expect(fetched.any((w) => w.id == 'w-batch-2'), true);

    final fetchedW1 = fetched.firstWhere((w) => w.id == 'w-batch-1');
    final fetchedW2 = fetched.firstWhere((w) => w.id == 'w-batch-2');

    expect(fetchedW1.sets.length, 2);
    expect(fetchedW1.sets[0].weight, 100.0);
    expect(fetchedW1.sets[1].weight, 105.0);

    expect(fetchedW2.sets.length, 1);
    expect(fetchedW2.sets[0].weight, 110.0);
  });

  test('Default rest duration can be set to 15s or 30s and triggers correctly', () async {
    final provider = WorkoutProvider();
    SharedPreferences.setMockInitialValues({});
    await provider.init();

    // Default is 90s
    expect(provider.defaultRestDuration, 90);

    // Update to 15s
    await provider.updateSettings(defaultRestDuration: 15);
    expect(provider.defaultRestDuration, 15);

    // Update to 30s
    await provider.updateSettings(defaultRestDuration: 30);
    expect(provider.defaultRestDuration, 30);

    // Test auto-start timer on completing a set
    await provider.startWorkout(title: 'Timer Test');
    final ex = await provider.addExercise('Timer Exercise');
    await provider.addExerciseToActiveWorkout(ex);

    final set = provider.activeWorkout!.sets.first;
    expect(provider.isTimerRunning, false);

    // Complete the set -> should trigger rest timer with 30s
    provider.updateSet(set.id, isCompleted: true);
    expect(provider.isTimerRunning, true);
    expect(provider.restTimerRemaining, 30);
    expect(provider.restTimerTotal, 30);

    // Change to 15s and trigger again
    provider.stopRestTimer();
    await provider.updateSettings(defaultRestDuration: 15);
    expect(provider.defaultRestDuration, 15);

    provider.startRestTimer(provider.defaultRestDuration);
    expect(provider.isTimerRunning, true);
    expect(provider.restTimerRemaining, 15);
    expect(provider.restTimerTotal, 15);

    // Quick add +15s
    provider.addTimerSeconds(15);
    expect(provider.restTimerRemaining, 30);

    // Quick add +30s
    provider.addTimerSeconds(30);
    expect(provider.restTimerRemaining, 60);

    provider.stopRestTimer();
    expect(provider.isTimerRunning, false);
  });

  group('ExerciseProgress Domain Model Tests', () {
    final now = DateTime.now();
    final exercise = Exercise(id: 'ex-prog-1', name: 'Bench Press', createdAt: now);

    test('correctly calculates progression metrics and formatted text', () {
      final first = SessionBest(date: now.subtract(const Duration(days: 14)), weight: 100, reps: 8, estimated1RM: 124.0);
      final prev = SessionBest(date: now.subtract(const Duration(days: 7)), weight: 105, reps: 8, estimated1RM: 130.0);
      final latest = SessionBest(date: now, weight: 110, reps: 8, estimated1RM: 136.0);

      final progress = ExerciseProgress(
        exercise: exercise,
        totalSessions: 3,
        allTimeMaxWeight: 110,
        allTimeMax1RM: 136,
        firstSession: first,
        previousSession: prev,
        latestSession: latest,
      );

      // Comparing against first
      expect(progress.isImprovedComparing(first), true);
      expect(progress.isLostComparing(first), false);
      expect(progress.formattedDeltaText(first, 'kg'), '+10 kg (+10.0%)');
      expect(progress.oneRmDeltaComparing(first), 12.0);

      // Comparing against prev
      expect(progress.isImprovedComparing(prev), true);
      expect(progress.isLostComparing(prev), false);
      expect(progress.formattedDeltaText(prev, 'kg'), '+5 kg (+4.8%)');
      expect(progress.oneRmDeltaComparing(prev), 6.0);
    });

    test('handles reps progression when weight is maintained', () {
      final first = SessionBest(date: now.subtract(const Duration(days: 7)), weight: 100, reps: 8, estimated1RM: 124.0);
      final latest = SessionBest(date: now, weight: 100, reps: 10, estimated1RM: 133.0);

      final progress = ExerciseProgress(
        exercise: exercise,
        totalSessions: 2,
        allTimeMaxWeight: 100,
        allTimeMax1RM: 133,
        firstSession: first,
        latestSession: latest,
      );

      expect(progress.isImprovedComparing(first), true);
      expect(progress.isLostComparing(first), false);
      expect(progress.formattedDeltaText(first, 'kg'), '+2 reps');
    });

    test('handles neutral / maintained session', () {
      final first = SessionBest(date: now.subtract(const Duration(days: 7)), weight: 100, reps: 8, estimated1RM: 124.0);
      final latest = SessionBest(date: now, weight: 100, reps: 8, estimated1RM: 124.0);

      final progress = ExerciseProgress(
        exercise: exercise,
        totalSessions: 2,
        allTimeMaxWeight: 100,
        allTimeMax1RM: 124,
        firstSession: first,
        latestSession: latest,
      );

      expect(progress.isImprovedComparing(first), false);
      expect(progress.isLostComparing(first), false);
      expect(progress.formattedDeltaText(first, 'kg'), 'Maintained');
    });
  });

  group('NumericStepperField Widget Tests', () {
    testWidgets('WeightStepperField increments and decrements by 2.5', (tester) async {
      double currentWeight = 50.0;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: WeightStepperField(
            initialWeight: currentWeight,
            onChanged: (w) => currentWeight = w,
          ),
        ),
      ));

      expect(find.text('50'), findsOneWidget);

      // Tap increment (plus icon on right)
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(currentWeight, 52.5);
      expect(find.text('52.5'), findsOneWidget);

      // Tap decrement (minus icon on left)
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();

      expect(currentWeight, 50.0);
      expect(find.text('50'), findsOneWidget);
    });

    testWidgets('RepsStepperField increments and decrements by 1', (tester) async {
      int currentReps = 10;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: RepsStepperField(
            initialReps: currentReps,
            onChanged: (r) => currentReps = r,
          ),
        ),
      ));

      expect(find.text('10'), findsOneWidget);

      // Tap increment (plus icon on right)
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(currentReps, 11);
      expect(find.text('11'), findsOneWidget);

      // Tap decrement (minus icon on left)
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pump();

      expect(currentReps, 10);
      expect(find.text('10'), findsOneWidget);
    });
  });

  group('SetNoteDialog Widget Tests', () {
    testWidgets('shows dialog and saves note with quick note chips', (tester) async {
      String? savedNote;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => SetNoteDialog.show(
                context,
                setOrder: 1,
                initialNote: null,
                onSave: (note) => savedNote = note,
              ),
              child: const Text('Open Note Dialog'),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('Open Note Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Set 1 Note'), findsOneWidget);
      expect(find.text('drop set'), findsOneWidget);

      // Tap quick note chip
      await tester.tap(find.text('drop set'));
      await tester.pumpAndSettle();

      // Tap save
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(savedNote, 'drop set');
    });
  });

  group('5-Day Backup Reminder Tests', () {
    test('isBackupOverdue is false when workouts list is empty', () {
      final provider = WorkoutProvider();
      expect(provider.workouts.isEmpty, true);
      expect(provider.isBackupOverdue, false);
      expect(provider.isBackupReminderVisible, false);
    });

    test('isBackupOverdue logic with workouts and timestamps', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = WorkoutProvider();
      await provider.init();

      // Existing workouts in test DB and no backup recorded -> overdue!
      expect(provider.workouts.isNotEmpty, true);
      expect(provider.lastBackupTime, null);
      expect(provider.hasWorkoutsAfterBackup, true);
      expect(provider.isBackupOverdue, true);
      expect(provider.isBackupReminderVisible, true);
      expect(provider.daysSinceLastBackup, -1);

      // Simulate backup done in the future (after all current workouts)
      final prefs = await SharedPreferences.getInstance();
      final afterWorkouts = DateTime.now().add(const Duration(minutes: 5));
      await prefs.setString('last_google_drive_sync', afterWorkouts.toIso8601String());
      await provider.loadBackupStatus();

      expect(provider.hasWorkoutsAfterBackup, false);
      expect(provider.isBackupOverdue, false);
      expect(provider.isBackupReminderVisible, false);

      // Simulate backup done 5 days ago with no workouts after -> overdue due to stale age
      final fiveDaysAgo = DateTime.now().subtract(const Duration(days: 5));
      await prefs.setString('last_google_drive_sync', fiveDaysAgo.toIso8601String());
      await provider.loadBackupStatus();

      expect(provider.isBackupOverdue, true);
      expect(provider.isBackupReminderVisible, true);
      expect(provider.daysSinceLastBackup, 5);

      // Dismiss reminder -> hidden for 24h
      await provider.dismissBackupReminder();
      expect(provider.isBackupOverdue, true);
      expect(provider.isBackupReminderVisible, false);

      // Simulate dismissed 25 hours ago -> visible again
      final twentyFiveHoursAgo = DateTime.now().subtract(const Duration(hours: 25));
      await prefs.setString('last_backup_reminder_dismissed', twentyFiveHoursAgo.toIso8601String());
      await provider.loadBackupStatus();

      expect(provider.isBackupReminderVisible, true);
    });

    testWidgets('HomeScreen renders backup banner when overdue and dismisses cleanly', (tester) async {
      SharedPreferences.setMockInitialValues({
        'last_google_drive_sync': DateTime.now().subtract(const Duration(days: 6)).toIso8601String(),
      });
      final provider = WorkoutProvider();
      await provider.init();
      await provider.startWorkout(title: 'Overdue Test');
      await provider.finishWorkout();

      expect(provider.isBackupReminderVisible, true);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(
            home: HomeScreen(),
          ),
        ),
      );
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Verify reminder card exists
      expect(find.byKey(const ValueKey('backup_reminder_card')), findsOneWidget);
      expect(find.text('Backup Recommended'), findsOneWidget);
      expect(find.text('New workouts logged since last backup'), findsOneWidget);
      expect(find.byKey(const ValueKey('backup_now_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('dismiss_backup_reminder_button')), findsOneWidget);

      // Dismiss it
      await tester.tap(find.byKey(const ValueKey('dismiss_backup_reminder_button')));
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(find.byKey(const ValueKey('backup_reminder_card')), findsNothing);
      expect(provider.isBackupReminderVisible, false);
    });
  });

  group('AppVersion and SyncBackupScreen Version Display Tests', () {
    test('AppVersion follows semantic versioning format', () {
      expect(AppVersion.version, matches(r'^\d+\.\d+\.\d+$'));
      expect(AppVersion.displayVersion, 'v${AppVersion.version}');
      expect(AppVersion.buildNumber, isPositive);
    });

    testWidgets('SyncBackupScreen displays app version badge and footer', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = WorkoutProvider();
      await provider.init();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(
            home: SyncBackupScreen(),
          ),
        ),
      );
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // App version in AppBar
      expect(find.text(AppVersion.displayVersion), findsOneWidget);

      // Scroll to footer in ListView
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('app_version_text')),
        500.0,
      );

      expect(find.text('GymBook ${AppVersion.displayVersion}'), findsOneWidget);
      expect(find.byKey(const ValueKey('app_version_text')), findsOneWidget);
    });
  });

  group('WorkoutCalendarWidget Tests', () {
    testWidgets('WorkoutCalendarWidget renders minimal 4-month grid with day letters on left', (tester) async {
      final now = DateTime.now();
      final workout1 = Workout(
        id: 'cal_w1',
        title: 'Morning Push',
        startTime: now,
        endTime: now.add(const Duration(minutes: 45)),
        isCompleted: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkoutCalendarWidget(
              workouts: [workout1],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify day letters on left side
      expect(find.text('M'), findsWidgets);
      expect(find.text('W'), findsWidgets);
      expect(find.text('F'), findsWidgets);

      // Verify no clutter/titles/buttons
      expect(find.text('Workout Calendar'), findsNothing);
      expect(find.byIcon(Icons.calendar_month), findsNothing);
    });

    testWidgets('WorkoutHistoryScreen embeds WorkoutCalendarWidget at top of Workouts tab', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = WorkoutProvider();
      await provider.init();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(
            home: WorkoutHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutCalendarWidget), findsOneWidget);
    });
  });

  group('WorkoutFocus and WorkoutFocusSelector Tests', () {
    test('WorkoutFocus enum mapping and defaults', () {
      expect(WorkoutFocus.fromKey('full_body'), WorkoutFocus.fullBody);
      expect(WorkoutFocus.fromKey('Full Body'), WorkoutFocus.fullBody);
      expect(WorkoutFocus.fromKey('upper_body'), WorkoutFocus.upperBody);
      expect(WorkoutFocus.fromKey('leg_day'), WorkoutFocus.legDay);
      expect(WorkoutFocus.fromKey('Leg day'), WorkoutFocus.legDay);
      expect(WorkoutFocus.fromKey('skill'), WorkoutFocus.skill);
      expect(WorkoutFocus.fromKey('unknown'), WorkoutFocus.fullBody);
      expect(WorkoutFocus.fromKey(null), WorkoutFocus.fullBody);
    });

    testWidgets('WorkoutFocusSelector renders all 4 options and responds to tap', (tester) async {
      String selected = 'full_body';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return WorkoutFocusSelector(
                  selectedFocus: selected,
                  onFocusChanged: (f) => setState(() => selected = f),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Full Body'), findsOneWidget);
      expect(find.text('Upper Body'), findsOneWidget);
      expect(find.text('Leg day'), findsOneWidget);
      expect(find.text('Skill'), findsOneWidget);

      // Tap Leg day
      await tester.tap(find.text('Leg day'));
      await tester.pumpAndSettle();
      expect(selected, 'leg_day');

      // Tap Skill
      await tester.tap(find.text('Skill'));
      await tester.pumpAndSettle();
      expect(selected, 'skill');
    });

    testWidgets('Active workout focus can be updated via WorkoutProvider', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = WorkoutProvider();
      await provider.init();

      await provider.startWorkout(title: 'Leg Blast');
      expect(provider.activeWorkout!.focus, 'full_body');

      provider.setActiveWorkoutFocus('leg_day');
      expect(provider.activeWorkout!.focus, 'leg_day');
      expect(provider.activeWorkout!.workoutFocus, WorkoutFocus.legDay);
    });
  });

  group('Read-Only Exercise Mode Tests', () {
    testWidgets('WorkoutProvider manages read-only exercise state correctly', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = WorkoutProvider();
      await provider.init();

      await provider.startWorkout(title: 'Lock Test');
      final ex1 = await provider.addExercise('Squat');
      final ex2 = await provider.addExercise('Bench');
      await provider.addExerciseToActiveWorkout(ex1);
      await provider.addExerciseToActiveWorkout(ex2);

      expect(provider.isExerciseReadOnly(ex1.id), false);
      expect(provider.isExerciseReadOnly(ex2.id), false);

      // Toggle lock on ex1
      provider.toggleExerciseReadOnly(ex1.id);
      expect(provider.isExerciseReadOnly(ex1.id), true);
      expect(provider.isExerciseReadOnly(ex2.id), false);

      // Explicit set
      provider.setExerciseReadOnly(ex2.id, true);
      expect(provider.isExerciseReadOnly(ex2.id), true);

      // Toggle off
      provider.toggleExerciseReadOnly(ex1.id);
      expect(provider.isExerciseReadOnly(ex1.id), false);

      // Reset when finishing workout
      provider.setExerciseReadOnly(ex1.id, true);
      await provider.finishWorkout();
      expect(provider.readOnlyExerciseIds.isEmpty, true);
    });

    testWidgets('ExerciseCardWidget reflects read-only toggle and protects fields against modification', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = WorkoutProvider();
      await provider.init();

      await provider.startWorkout(title: 'Live Lock Test');
      final ex = await provider.addExercise('Live Lock Exercise ${DateTime.now().microsecondsSinceEpoch}');
      await provider.addExerciseToActiveWorkout(ex);

      final sets = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: ChangeNotifierProvider.value(
              value: provider,
              child: ExerciseCardWidget(
                exercise: ex,
                sets: sets,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially editable
      expect(find.text(ex.name), findsOneWidget);
      expect(find.text('READ ONLY'), findsNothing);
      expect(find.text('Add Set'), findsOneWidget);
      expect(find.byIcon(Icons.lock_open_outlined), findsOneWidget);

      // Tap lock button in header
      await tester.tap(find.byIcon(Icons.lock_open_outlined));
      await tester.pumpAndSettle();

      // Should now be locked
      expect(provider.isExerciseReadOnly(ex.id), true);
      expect(find.text('READ ONLY'), findsOneWidget);
      expect(find.byIcon(Icons.lock), findsWidgets);
      expect(find.text('Exercise Locked (Read-Only)'), findsOneWidget);

      // Verify Steppers are disabled
      final weightStepperFinder = find.byType(WeightStepperField);
      expect(weightStepperFinder, findsOneWidget);
      final WeightStepperField weightStepper = tester.widget(weightStepperFinder);
      expect(weightStepper.enabled, false);

      final repsStepperFinder = find.byType(RepsStepperField);
      expect(repsStepperFinder, findsOneWidget);
      final RepsStepperField repsStepper = tester.widget(repsStepperFinder);
      expect(repsStepper.enabled, false);

      // Tap unlock button via tooltip
      await tester.tap(find.byTooltip('Unlock exercise (Read-Only)'));
      await tester.pumpAndSettle();

      // Should now be unlocked
      expect(provider.isExerciseReadOnly(ex.id), false);
      expect(find.text('READ ONLY'), findsNothing);
      expect(find.text('Add Set'), findsOneWidget);
    });
  });

  group('Exercise Progression Stats & 3-Tab Graphs', () {
    test('ProgressionCalculator.computeExerciseWorkoutStats calculates all 3 metrics accurately', () {
      final now = DateTime(2026, 9, 1, 10, 0);
      final rawSets = [
        // Workout 1
        {
          'workout_id': 'w1',
          'start_time': now.subtract(const Duration(days: 7)).millisecondsSinceEpoch,
          'weight': 60.0,
          'reps': 10,
          'is_warmup': 1, // Should be ignored
        },
        {
          'workout_id': 'w1',
          'start_time': now.subtract(const Duration(days: 7)).millisecondsSinceEpoch,
          'weight': 80.0,
          'reps': 8,
          'is_warmup': 0, // Vol = 640
        },
        {
          'workout_id': 'w1',
          'start_time': now.subtract(const Duration(days: 7)).millisecondsSinceEpoch,
          'weight': 90.0,
          'reps': 6,
          'is_warmup': 0, // Vol = 540
        },
        // Workout 2
        {
          'workout_id': 'w2',
          'start_time': now.millisecondsSinceEpoch,
          'weight': 85.0,
          'reps': 10,
          'is_warmup': 0, // Vol = 850
        },
        {
          'workout_id': 'w2',
          'start_time': now.millisecondsSinceEpoch,
          'weight': 100.0,
          'reps': 4,
          'is_warmup': 0, // Vol = 400
        },
      ];

      final stats = ProgressionCalculator.computeExerciseWorkoutStats(rawSets);

      expect(stats.length, 2);

      // Workout 1 Verification
      expect(stats[0].workoutId, 'w1');
      expect(stats[0].highestWeight, 90.0);
      expect(stats[0].highestWeightReps, 6);
      expect(stats[0].totalVolume, 1180.0); // 80*8 + 90*6 = 640 + 540 = 1180
      expect(stats[0].totalSets, 2);
      expect(stats[0].highestSetVolume, 640.0);
      expect(stats[0].highestSetVolumeWeight, 80.0);
      expect(stats[0].highestSetVolumeReps, 8);

      // Workout 2 Verification
      expect(stats[1].workoutId, 'w2');
      expect(stats[1].highestWeight, 100.0);
      expect(stats[1].highestWeightReps, 4);
      expect(stats[1].totalVolume, 1250.0); // 85*10 + 100*4 = 850 + 400 = 1250
      expect(stats[1].totalSets, 2);
      expect(stats[1].highestSetVolume, 850.0);
      expect(stats[1].highestSetVolumeWeight, 85.0);
      expect(stats[1].highestSetVolumeReps, 10);
    });

    testWidgets('ExerciseDetailScreen renders 3 tabs and switches graphs and stats', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final provider = WorkoutProvider();
      await provider.init();

      final ex = await provider.addExercise('Tab Test Exercise ${DateTime.now().microsecondsSinceEpoch}');

      // Log 2 workouts with completed sets to test tab switching and graphs
      await provider.startWorkout(title: 'Workout 1');
      await provider.addExerciseToActiveWorkout(ex);
      final set1 = provider.activeWorkout!.sets.firstWhere((s) => s.exerciseId == ex.id);
      provider.updateSet(set1.id, weight: 80.0, reps: 10, isCompleted: true);
      await provider.finishWorkout();

      await provider.startWorkout(title: 'Workout 2');
      await provider.addExerciseToActiveWorkout(ex);
      final set2 = provider.activeWorkout!.sets.firstWhere((s) => s.exerciseId == ex.id);
      provider.updateSet(set2.id, weight: 90.0, reps: 8, isCompleted: true);
      await provider.finishWorkout();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: ChangeNotifierProvider.value(
            value: provider,
            child: ExerciseDetailScreen(exercise: ex),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 3 tab buttons are present
      expect(find.text('Highest Weight'), findsWidgets);
      expect(find.text('Workout Volume'), findsWidgets);
      expect(find.text('Best Set Vol.'), findsWidgets);

      // Initially on Highest Weight Tab
      expect(find.text('ALL-TIME MAX WEIGHT'), findsOneWidget);
      expect(find.text('Highest Weight per Workout'), findsOneWidget);

      // Switch to Workout Volume Tab
      await tester.tap(find.text('Workout Volume'));
      await tester.pumpAndSettle();
      expect(find.text('PEAK WORKOUT VOLUME'), findsOneWidget);
      expect(find.text('Volume per Workout'), findsOneWidget);

      // Switch to Best Set Volume Tab
      await tester.tap(find.text('Best Set Vol.'));
      await tester.pumpAndSettle();
      expect(find.text('PEAK SET VOLUME'), findsOneWidget);
      expect(find.text('Highest Volume per Set'), findsOneWidget);

      // Switch back to Highest Weight Tab
      await tester.tap(find.text('Highest Weight').first);
      await tester.pumpAndSettle();
      expect(find.text('ALL-TIME MAX WEIGHT'), findsOneWidget);
      expect(find.text('Highest Weight per Workout'), findsOneWidget);
    });

    test('PRRecord.formattedAge formats relative age correctly', () {
      final now = DateTime(2026, 10, 12, 12, 0, 0);

      final recToday = PRRecord(value: 100, weight: 100, reps: 5, date: now);
      expect(recToday.formattedAge(now), 'Today');

      final recYesterday = PRRecord(value: 100, weight: 100, reps: 5, date: now.subtract(const Duration(days: 1)));
      expect(recYesterday.formattedAge(now), 'Yesterday');

      final rec3Days = PRRecord(value: 100, weight: 100, reps: 5, date: now.subtract(const Duration(days: 3)));
      expect(rec3Days.formattedAge(now), '3d ago');

      final rec2Weeks = PRRecord(value: 100, weight: 100, reps: 5, date: now.subtract(const Duration(days: 14)));
      expect(rec2Weeks.formattedAge(now), '2w ago');

      final rec3Months = PRRecord(value: 100, weight: 100, reps: 5, date: now.subtract(const Duration(days: 90)));
      expect(rec3Months.formattedAge(now), '3mo ago');

      final rec2Years = PRRecord(value: 100, weight: 100, reps: 5, date: now.subtract(const Duration(days: 730)));
      expect(rec2Years.formattedAge(now), '2y ago');
    });

    test('ProgressionCalculator.computePRTargets calculates Last Time and 6-Month PRs correctly', () {
      final now = DateTime(2026, 10, 12, 12, 0, 0);
      final workoutLastTime = now.subtract(const Duration(days: 4));
      final workout3MonthsAgo = now.subtract(const Duration(days: 90));
      final workout8MonthsAgo = now.subtract(const Duration(days: 240));

      final rawSets = [
        // Workout 8 months ago: 120kg x 1 (beyond 6 months)
        {
          'workout_id': 'w_old',
          'start_time': workout8MonthsAgo.millisecondsSinceEpoch,
          'weight': 120.0,
          'reps': 1,
          'is_warmup': 0,
        },
        // Workout 3 months ago: 100kg x 8 (100kg weight, 800kg set vol)
        {
          'workout_id': 'w_3m',
          'start_time': workout3MonthsAgo.millisecondsSinceEpoch,
          'weight': 100.0,
          'reps': 8,
          'is_warmup': 0,
        },
        // Workout 4 days ago (Last Time): 50kg warmup + 95kg x 6
        {
          'workout_id': 'w_last',
          'start_time': workoutLastTime.millisecondsSinceEpoch,
          'weight': 50.0,
          'reps': 10,
          'is_warmup': 1,
        },
        {
          'workout_id': 'w_last',
          'start_time': workoutLastTime.millisecondsSinceEpoch,
          'weight': 95.0,
          'reps': 6,
          'is_warmup': 0,
        },
      ];

      final targets = ProgressionCalculator.computePRTargets('ex1', rawSets, now: now);

      expect(targets.hasAnyTargets, isTrue);

      // Last Time should reflect w_last non-warmup
      expect(targets.lastMaxWeight?.value, 95.0);
      expect(targets.lastMaxWeight?.reps, 6);
      expect(targets.lastMaxSetVolume?.value, 570.0);

      // 6-Month PR should include w_3m, but exclude w_old (>180 days)
      expect(targets.sixMonthMaxWeight?.value, 100.0);
      expect(targets.sixMonthMaxWeight?.reps, 8);
      expect(targets.sixMonthMaxSetVolume?.value, 800.0);
    });

    test('ExercisePRTargets.oldestPRMetric identifies stale record', () {
      final now = DateTime(2026, 10, 12, 12, 0, 0);
      final oldDate = now.subtract(const Duration(days: 60));
      final recentDate = now.subtract(const Duration(days: 10));

      final weightStale = ExercisePRTargets(
        exerciseId: 'ex1',
        sixMonthMaxWeight: PRRecord(value: 100, weight: 100, reps: 5, date: oldDate),
        sixMonthMaxSetVolume: PRRecord(value: 800, weight: 80, reps: 10, date: recentDate),
      );
      expect(weightStale.oldestPRMetric, 'weight');

      final volumeStale = ExercisePRTargets(
        exerciseId: 'ex1',
        sixMonthMaxWeight: PRRecord(value: 100, weight: 100, reps: 5, date: recentDate),
        sixMonthMaxSetVolume: PRRecord(value: 800, weight: 80, reps: 10, date: oldDate),
      );
      expect(volumeStale.oldestPRMetric, 'set_volume');
    });

    testWidgets('ExerciseCardWidget displays unified 3-metric progression summary and counts all reps', (WidgetTester tester) async {
      final provider = WorkoutProvider();
      await provider.init();

      final ex = Exercise(id: 'ex_pr', name: 'Bench Press', category: 'Chest', createdAt: DateTime.now());

      // 2 sets: 1 completed (10 reps, 80kg = 800 volume), 1 uncompleted (6 reps, 85kg = 510 volume) -> Total Reps = 16, Total Vol = 1310
      final set1 = WorkoutSet(id: 's1', workoutId: 'w1', exerciseId: ex.id, setOrder: 1, weight: 80.0, reps: 10, isCompleted: true, createdAt: DateTime.now());
      final set2 = WorkoutSet(id: 's2', workoutId: 'w1', exerciseId: ex.id, setOrder: 2, weight: 85.0, reps: 6, isCompleted: false, createdAt: DateTime.now());

      final prTargets = ExercisePRTargets(
        exerciseId: ex.id,
        lastMaxWeight: PRRecord(value: 80.0, weight: 80.0, reps: 10, date: DateTime.now().subtract(const Duration(days: 3))),
        sixMonthMaxWeight: PRRecord(value: 90.0, weight: 90.0, reps: 5, date: DateTime.now().subtract(const Duration(days: 45))),
        lastMaxSetVolume: PRRecord(value: 800.0, weight: 80.0, reps: 10, date: DateTime.now().subtract(const Duration(days: 3))),
        sixMonthMaxSetVolume: PRRecord(value: 900.0, weight: 75.0, reps: 12, date: DateTime.now().subtract(const Duration(days: 60))),
        lastWorkoutVolume: PRRecord(value: 1200.0, weight: 0, reps: 0, date: DateTime.now().subtract(const Duration(days: 3))),
        sixMonthMaxWorkoutVolume: PRRecord(value: 1500.0, weight: 0, reps: 0, date: DateTime.now().subtract(const Duration(days: 60))),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: ChangeNotifierProvider.value(
            value: provider,
            child: Scaffold(
              body: SingleChildScrollView(
                child: ExerciseCardWidget(
                  exercise: ex,
                  sets: [set1, set2],
                  prTargets: prTargets,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Unified Performance Summary Container is rendered
      expect(find.byKey(const ValueKey('exercise_performance_summary_container')), findsOneWidget);
      expect(find.text('Workout Progression'), findsOneWidget);
      expect(find.text('METRIC'), findsOneWidget);
      expect(find.text('CURRENT'), findsOneWidget);
      expect(find.text('PREVIOUS'), findsOneWidget);
      expect(find.text('6M MAX'), findsOneWidget);

      // Verify all 3 metrics are displayed
      expect(find.text('Volume'), findsOneWidget);
      expect(find.text('Max Weight'), findsOneWidget);
      expect(find.text('Max Vol/Set'), findsOneWidget);

      // Verify Total Reps chip counts ALL reps (10 + 6 = 16)
      expect(find.text('Total Reps: 16'), findsOneWidget);
    });

    test('addExerciseToActiveWorkout pre-populates all sets and reps from previous session', () async {
      final provider = WorkoutProvider();
      await provider.init();

      final ex = await provider.addExercise('Incline DB Press ${DateTime.now().microsecondsSinceEpoch}');

      // 1. Log a previous workout with 3 distinct sets
      await provider.startWorkout(title: 'Chest Day');
      await provider.addExerciseToActiveWorkout(ex);
      final firstSet = provider.activeWorkout!.sets.firstWhere((s) => s.exerciseId == ex.id);
      provider.updateSet(firstSet.id, weight: 30.0, reps: 12, isCompleted: true);

      // Add set 2 & 3
      provider.addSetToActiveWorkout(ex.id, weight: 32.5, reps: 10, isCompleted: true);
      provider.addSetToActiveWorkout(ex.id, weight: 35.0, reps: 8, isCompleted: true, note: 'Drop set');

      await provider.finishWorkout();

      // 2. Start a NEW workout and add the exercise
      await provider.startWorkout(title: 'New Workout');
      await provider.addExerciseToActiveWorkout(ex);

      final newSets = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();

      // Should have all 3 sets pre-populated!
      expect(newSets.length, 3);
      expect(newSets[0].weight, 30.0);
      expect(newSets[0].reps, 12);
      expect(newSets[0].isCompleted, isFalse);

      expect(newSets[1].weight, 32.5);
      expect(newSets[1].reps, 10);
      expect(newSets[1].isCompleted, isFalse);

      expect(newSets[2].weight, 35.0);
      expect(newSets[2].reps, 8);
      expect(newSets[2].note, 'Drop set');
      expect(newSets[2].isCompleted, isFalse);

      provider.cancelWorkout();
    });

    test('deleteSet re-indexes setOrder and restoreSet recovers set with all properties intact', () async {
      final provider = WorkoutProvider();
      await provider.startWorkout(title: 'Undo Test');

      final ex = Exercise(id: 'ex-undo', name: 'Overhead Press', createdAt: DateTime.now());
      await provider.addExerciseToActiveWorkout(ex);
      provider.addSetToActiveWorkout(ex.id, weight: 45.0, reps: 8, isWarmup: true, note: 'Warmup set');
      provider.addSetToActiveWorkout(ex.id, weight: 50.0, reps: 6, isCompleted: true, note: 'Top set');

      final sets = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();
      expect(sets.length, 3);
      final set2 = sets[1];
      expect(set2.weight, 45.0);
      expect(set2.isWarmup, isTrue);
      expect(set2.note, 'Warmup set');

      // Delete set 2
      final originalIndex = provider.activeWorkout!.sets.indexOf(set2);
      provider.deleteSet(set2.id);

      final setsAfterDelete = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();
      expect(setsAfterDelete.length, 2);
      expect(setsAfterDelete[0].setOrder, 1);
      expect(setsAfterDelete[1].setOrder, 2);
      expect(setsAfterDelete[1].weight, 50.0);

      // Restore set 2 at original index
      provider.restoreSet(set2, atIndex: originalIndex);

      final setsAfterRestore = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();
      expect(setsAfterRestore.length, 3);
      expect(setsAfterRestore[0].setOrder, 1);
      expect(setsAfterRestore[1].setOrder, 2);
      expect(setsAfterRestore[1].weight, 45.0);
      expect(setsAfterRestore[1].isWarmup, isTrue);
      expect(setsAfterRestore[1].note, 'Warmup set');
      expect(setsAfterRestore[2].setOrder, 3);
      expect(setsAfterRestore[2].weight, 50.0);

      provider.cancelWorkout();
    });

    testWidgets('ExerciseCardWidget swipe-to-delete triggers Undo SnackBar and tapping Undo restores set', (tester) async {
      final provider = WorkoutProvider();
      await provider.startWorkout(title: 'Swipe Undo Widget Test');

      final ex = Exercise(id: 'ex-swipe-test', name: 'Barbell Row', createdAt: DateTime.now());
      await provider.addExerciseToActiveWorkout(ex);
      provider.addSetToActiveWorkout(ex.id, weight: 60.0, reps: 10);
      provider.addSetToActiveWorkout(ex.id, weight: 70.0, reps: 8);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangeNotifierProvider<WorkoutProvider>.value(
              value: provider,
              child: Consumer<WorkoutProvider>(
                builder: (context, prov, _) {
                  final activeWorkout = prov.activeWorkout!;
                  final sets = activeWorkout.sets.where((s) => s.exerciseId == ex.id).toList();
                  return ExerciseCardWidget(
                    exercise: ex,
                    sets: sets,
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Should display 3 Dismissible sets
      expect(find.byType(Dismissible), findsNWidgets(3));
      final setToDelete = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList()[1];

      // Swipe dismiss the second set (drag left from right edge past 65% width)
      final dismissibleFinder = find.byKey(Key('dismissible_${setToDelete.id}'));
      final startPoint = tester.getTopRight(dismissibleFinder) + const Offset(-20, 20);
      await tester.dragFrom(startPoint, const Offset(-700.0, 0.0));
      await tester.pumpAndSettle();

      // Set should be removed from view and provider
      expect(provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).length, 2);
      expect(find.byKey(Key('dismissible_${setToDelete.id}')), findsNothing);

      // SnackBar with UNDO action must be displayed
      expect(find.text('Set 2 deleted'), findsOneWidget);
      expect(find.text('UNDO'), findsOneWidget);

      // Tap UNDO
      await tester.tap(find.text('UNDO'));
      await tester.pumpAndSettle();

      // Set must be restored!
      expect(provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).length, 3);
      expect(find.byKey(Key('dismissible_${setToDelete.id}')), findsOneWidget);

      provider.cancelWorkout();
    });
  });

  group('History Tab PBs, Longest Unbroken Records & Pause Tests', () {
    test('ProgressionCalculator.computeWorkoutPRs detects strictly broken PBs per workout', () {
      final now = DateTime(2026, 11, 20);
      final ex = Exercise(id: 'ex-pb', name: 'Bench Press', createdAt: now);
      final exercisesMap = {'ex-pb': ex};

      final w1 = Workout(
        id: 'w1',
        title: 'Day 1',
        startTime: now.subtract(const Duration(days: 10)),
        isCompleted: true,
        sets: [
          WorkoutSet(id: 's1', workoutId: 'w1', exerciseId: 'ex-pb', setOrder: 1, weight: 80, reps: 10, isCompleted: true, createdAt: now),
        ],
      );

      final w2 = Workout(
        id: 'w2',
        title: 'Day 2 (Equal)',
        startTime: now.subtract(const Duration(days: 5)),
        isCompleted: true,
        sets: [
          WorkoutSet(id: 's2', workoutId: 'w2', exerciseId: 'ex-pb', setOrder: 1, weight: 80, reps: 10, isCompleted: true, createdAt: now),
        ],
      );

      final w3 = Workout(
        id: 'w3',
        title: 'Day 3 (New Weight & Set Vol)',
        startTime: now,
        isCompleted: true,
        sets: [
          WorkoutSet(id: 's3', workoutId: 'w3', exerciseId: 'ex-pb', setOrder: 1, weight: 85, reps: 10, isCompleted: true, createdAt: now),
        ],
      );

      final prs = ProgressionCalculator.computeWorkoutPRs(
        workouts: [w3, w1, w2],
        exercisesMap: exercisesMap,
      );

      // w1 is baseline -> no broken PBs
      expect(prs['w1'], isNull);
      // w2 matched w1 -> no broken PBs
      expect(prs['w2'], isNull);
      // w3 beat weight (85 > 80), volume (850 > 800), and set_volume (850 > 800)
      expect(prs['w3']?.length, 3);
      expect(prs['w3']!.map((p) => p.metric).toSet(), {'weight', 'volume', 'set_volume'});
    });

    test('ProgressionCalculator.computeExerciseRecordStatuses sorts longest unbroken first', () {
      final now = DateTime.now();
      final exOld = Exercise(id: 'ex-old', name: 'Squat', createdAt: now);
      final exNew = Exercise(id: 'ex-new', name: 'Deadlift', createdAt: now);

      final rawSets = [
        // Squat: max weight 100kg set 40 days ago; volume broken 5 days ago
        {
          'exercise_id': 'ex-old',
          'workout_id': 'w-sq-1',
          'start_time': now.subtract(const Duration(days: 40)).millisecondsSinceEpoch,
          'weight': 100.0,
          'reps': 5,
          'is_warmup': 0,
        },
        {
          'exercise_id': 'ex-old',
          'workout_id': 'w-sq-2',
          'start_time': now.subtract(const Duration(days: 5)).millisecondsSinceEpoch,
          'weight': 90.0,
          'reps': 10,
          'is_warmup': 0,
        },
        // Deadlift: all records set 10 days ago
        {
          'exercise_id': 'ex-new',
          'workout_id': 'w-dl-1',
          'start_time': now.subtract(const Duration(days: 10)).millisecondsSinceEpoch,
          'weight': 140.0,
          'reps': 5,
          'is_warmup': 0,
        },
      ];

      final statuses = ProgressionCalculator.computeExerciseRecordStatuses(
        exercises: [exOld, exNew],
        rawSets: rawSets,
      );

      expect(statuses.length, 2);
      // Squat has oldest unbroken record (40d ago vs 10d ago)
      expect(statuses.first.exercise.id, 'ex-old');
      expect(statuses.first.oldestMetric, 'weight');
      expect(statuses.last.exercise.id, 'ex-new');
    });

    test('BackupSerializer normalizes legacy exercises without is_paused and toggleExercisePaused persists', () async {
      final normalized = BackupSerializer.normalize({
        'exercises': [
          {'id': 'legacy-ex', 'name': 'Legacy Curl', 'created_at': 1700000000000},
        ],
        'workouts': [],
        'workout_sets': [],
      });
      expect(normalized.exercises.first['is_paused'], 0);

      final provider = WorkoutProvider();
      final ex = await provider.addExercise('Paused Press', category: 'Chest');
      expect(ex.isPaused, isFalse);

      await provider.toggleExercisePaused(ex.id);
      final reloaded = provider.exercises.firstWhere((e) => e.id == ex.id);
      expect(reloaded.isPaused, isTrue);

      await provider.toggleExercisePaused(ex.id);
      final unpaused = provider.exercises.firstWhere((e) => e.id == ex.id);
      expect(unpaused.isPaused, isFalse);
    });

    testWidgets('WorkoutHistoryCard renders PB count badge and broken PB details', (tester) async {
      final now = DateTime(2026, 11, 20);
      final ex = Exercise(id: 'ex-1', name: 'Leg Press', createdAt: now);
      final workout = Workout(
        id: 'w-card',
        title: 'Leg Day',
        startTime: now,
        endTime: now.add(const Duration(minutes: 45)),
        isCompleted: true,
        sets: [
          WorkoutSet(id: 's1', workoutId: 'w-card', exerciseId: 'ex-1', setOrder: 1, weight: 120, reps: 10, isCompleted: true, createdAt: now),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkoutHistoryCard(
              workout: workout,
              unit: 'kg',
              exercisesMap: {'ex-1': ex},
              personalBests: const [
                WorkoutPR(exerciseId: 'ex-1', exerciseName: 'Leg Press', metric: 'weight', value: 120, weight: 120, reps: 10),
                WorkoutPR(exerciseId: 'ex-1', exerciseName: 'Leg Press', metric: 'volume', value: 1200, weight: 0, reps: 0),
              ],
              onTap: () {},
              onRepeat: () {},
            ),
          ),
        ),
      );

      expect(find.text('2 PBs'), findsOneWidget);
      expect(find.textContaining('Leg Press:'), findsOneWidget);
      expect(find.textContaining('Max Weight (120 kg)'), findsOneWidget);
      expect(find.textContaining('Volume (1200 kg)'), findsOneWidget);
    });

    testWidgets('ExerciseProgressTab Next Targets shows longest unbroken records and supports pause/unpause', (tester) async {
      final now = DateTime.now();
      Exercise ex1 = Exercise(id: 'ex-1', name: 'Seated Leg Curl', category: 'Legs', createdAt: now);
      final ex2 = Exercise(id: 'ex-2', name: 'Leg Extension', category: 'Legs', createdAt: now);

      final progressList = [
        ExerciseProgress(
          exercise: ex1,
          totalSessions: 2,
          allTimeMaxWeight: 60,
          allTimeMax1RM: 80,
          firstSession: SessionBest(date: now.subtract(const Duration(days: 30)), weight: 55, reps: 10, estimated1RM: 73.3),
          latestSession: SessionBest(date: now.subtract(const Duration(days: 5)), weight: 60, reps: 10, estimated1RM: 80),
        ),
        ExerciseProgress(
          exercise: ex2,
          totalSessions: 1,
          allTimeMaxWeight: 70,
          allTimeMax1RM: 93.3,
          firstSession: SessionBest(date: now.subtract(const Duration(days: 2)), weight: 70, reps: 10, estimated1RM: 93.3),
          latestSession: SessionBest(date: now.subtract(const Duration(days: 2)), weight: 70, reps: 10, estimated1RM: 93.3),
        ),
      ];

      List<ExerciseRecordStatus> buildStatuses(bool ex1Paused) => [
        ExerciseRecordStatus(
          exercise: ex1.copyWith(isPaused: ex1Paused),
          maxWeight: PRRecord(value: 60, weight: 60, reps: 10, date: now.subtract(const Duration(days: 30))),
          maxSetVolume: PRRecord(value: 600, weight: 60, reps: 10, date: now.subtract(const Duration(days: 10))),
          maxWorkoutVolume: PRRecord(value: 1800, weight: 0, reps: 0, date: now.subtract(const Duration(days: 5))),
          oldestMetric: 'weight',
          oldestRecord: PRRecord(value: 60, weight: 60, reps: 10, date: now.subtract(const Duration(days: 30))),
        ),
        ExerciseRecordStatus(
          exercise: ex2,
          maxWeight: PRRecord(value: 70, weight: 70, reps: 10, date: now.subtract(const Duration(days: 2))),
          maxSetVolume: PRRecord(value: 700, weight: 70, reps: 10, date: now.subtract(const Duration(days: 2))),
          maxWorkoutVolume: PRRecord(value: 2100, weight: 0, reps: 0, date: now.subtract(const Duration(days: 2))),
          oldestMetric: 'weight',
          oldestRecord: PRRecord(value: 70, weight: 70, reps: 10, date: now.subtract(const Duration(days: 2))),
        ),
      ];

      bool isPaused = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return ExerciseProgressTab(
                  progressList: progressList,
                  recordStatuses: buildStatuses(isPaused),
                  unit: 'kg',
                  totalWorkouts: 3,
                  onTogglePause: (id) {
                    if (id == 'ex-1') {
                      setState(() => isPaused = !isPaused);
                    }
                  },
                );
              },
            ),
          ),
        ),
      );

      // Switch to Next Targets view
      await tester.tap(find.byKey(const ValueKey('progress_mode_next_targets')));
      await tester.pumpAndSettle();

      // Both active cards are visible initially
      expect(find.byKey(const ValueKey('next_target_card_ex-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('next_target_card_ex-2')), findsOneWidget);
      expect(find.text('Max Weight • 1mo ago'), findsOneWidget);

      // Tap pause on ex-1
      await tester.tap(find.byKey(const ValueKey('pause_toggle_ex-1')));
      await tester.pumpAndSettle();

      // ex-1 is hidden from active list and shown under Paused Exercises (1)
      expect(find.byKey(const ValueKey('next_target_card_ex-1')), findsNothing);
      expect(find.text('Paused Exercises (1)'), findsOneWidget);

      // Expand Paused Exercises and unpause ex-1
      await tester.tap(find.byKey(const ValueKey('toggle_paused_exercises_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('next_target_card_ex-1')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pause_toggle_ex-1')));
      await tester.pumpAndSettle();
      expect(find.text('Paused Exercises (1)'), findsNothing);
      expect(find.byKey(const ValueKey('next_target_card_ex-1')), findsOneWidget);
    });

    testWidgets('ActiveWorkoutScreen empty state shows Next Targets and 1-tap adds exercise', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final provider = WorkoutProvider();
      final ex1 = await provider.addExercise('Neglected Row', category: 'Back');
      final ex2 = await provider.addExercise('Paused Fly', category: 'Chest');
      await provider.setExercisePaused(ex2.id, true);

      // Log a completed workout 400 days ago for both exercises so Neglected Row is #1 at top
      final pastDate = DateTime.now().subtract(const Duration(days: 400));
      await DBHelper.instance.insertWorkout(
        Workout(
          id: 'w-neglected-1',
          title: 'Past Back',
          startTime: pastDate,
          endTime: pastDate.add(const Duration(minutes: 40)),
          isCompleted: true,
          sets: [
            WorkoutSet(
              id: 's-neg-1',
              workoutId: 'w-neglected-1',
              exerciseId: ex1.id,
              setOrder: 1,
              weight: 50,
              reps: 10,
              isCompleted: true,
              createdAt: pastDate,
            ),
            WorkoutSet(
              id: 's-neg-2',
              workoutId: 'w-neglected-1',
              exerciseId: ex2.id,
              setOrder: 1,
              weight: 30,
              reps: 12,
              isCompleted: true,
              createdAt: pastDate,
            ),
          ],
        ),
      );
      await provider.loadWorkouts();
      await provider.startWorkout(title: 'Empty Gym Session');

      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<WorkoutProvider>.value(
            value: provider,
            child: const ActiveWorkoutScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Should show Next Targets section with Neglected Row (active) and NOT Paused Fly
      expect(find.text('NEXT TARGETS TO BEAT'), findsOneWidget);
      expect(find.byKey(ValueKey('empty_workout_target_${ex1.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('empty_workout_target_${ex2.id}')), findsNothing);

      // 1-tap add Neglected Row
      await tester.tap(find.byKey(ValueKey('quick_add_target_${ex1.id}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(provider.activeExercises.any((e) => e.id == ex1.id), isTrue);
      expect(provider.activeWorkout!.sets.where((s) => s.exerciseId == ex1.id).length, 1);

      provider.cancelWorkout();
    });

    testWidgets('ExercisePickerModal shows Next Targets badges and supports Multi-Add', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final provider = WorkoutProvider();
      final exA = await provider.addExercise('Alpha Curl', category: 'Arms');
      final exZ = await provider.addExercise('Zeta Squat', category: 'Legs');

      final pastDate = DateTime.now().subtract(const Duration(days: 400));
      await DBHelper.instance.insertWorkout(
        Workout(
          id: 'w-picker-1',
          title: 'Past Legs',
          startTime: pastDate,
          endTime: pastDate.add(const Duration(minutes: 40)),
          isCompleted: true,
          sets: [
            WorkoutSet(
              id: 's-pick-1',
              workoutId: 'w-picker-1',
              exerciseId: exZ.id,
              setOrder: 1,
              weight: 100,
              reps: 8,
              isCompleted: true,
              createdAt: pastDate,
            ),
          ],
        ),
      );
      await provider.loadWorkouts();

      final addedIds = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangeNotifierProvider<WorkoutProvider>.value(
              value: provider,
              child: ExercisePickerModal(
                alreadySelectedExerciseIds: const [],
                onExerciseSelected: (ex) => addedIds.add(ex.id),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Zeta Squat has an unbroken record badge at the top of Next Targets
      expect(find.text('Max Weight • 1y ago'), findsWidgets);

      // Enable Multi-Add mode and tap both exercises
      await tester.tap(find.byKey(const ValueKey('picker_multi_add_chip')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Zeta Squat'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Alpha Curl');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alpha Curl').last);
      await tester.pumpAndSettle();

      expect(addedIds, [exZ.id, exA.id]);
      expect(find.byKey(const ValueKey('picker_done_button')), findsOneWidget);
    });

    testWidgets('ExerciseCardWidget preset chips switch sets between Last, Volume, Max Weight, and Max Vol/Set', (tester) async {
      final provider = WorkoutProvider();
      final ex = await provider.addExercise('Preset Bench ${DateTime.now().microsecondsSinceEpoch}', category: 'Chest');
      final now = DateTime.now();

      // Workout 1 (30d ago): High Volume (3x10 @ 60kg = 1800kg)
      await DBHelper.instance.insertWorkout(
        Workout(
          id: 'w-preset-vol-${ex.id}',
          title: 'Volume Day',
          startTime: now.subtract(const Duration(days: 30)),
          endTime: now.subtract(const Duration(days: 30)).add(const Duration(minutes: 40)),
          isCompleted: true,
          sets: [
            WorkoutSet(id: 'sv1-${ex.id}', workoutId: 'w-preset-vol-${ex.id}', exerciseId: ex.id, setOrder: 1, weight: 60, reps: 10, isCompleted: true, createdAt: now),
            WorkoutSet(id: 'sv2-${ex.id}', workoutId: 'w-preset-vol-${ex.id}', exerciseId: ex.id, setOrder: 2, weight: 60, reps: 10, isCompleted: true, createdAt: now),
            WorkoutSet(id: 'sv3-${ex.id}', workoutId: 'w-preset-vol-${ex.id}', exerciseId: ex.id, setOrder: 3, weight: 60, reps: 10, isCompleted: true, createdAt: now),
          ],
        ),
      );

      // Workout 2 (15d ago): Max Weight & Max Vol/Set (1x5 @ 100kg = 500kg vol, 100kg max weight) - wait let's make set vol 700 (7x100)
      await DBHelper.instance.insertWorkout(
        Workout(
          id: 'w-preset-wt-${ex.id}',
          title: 'Heavy Day',
          startTime: now.subtract(const Duration(days: 15)),
          endTime: now.subtract(const Duration(days: 15)).add(const Duration(minutes: 40)),
          isCompleted: true,
          sets: [
            WorkoutSet(id: 'sw1-${ex.id}', workoutId: 'w-preset-wt-${ex.id}', exerciseId: ex.id, setOrder: 1, weight: 100, reps: 7, isCompleted: true, note: 'Heavy PR', createdAt: now),
          ],
        ),
      );

      // Workout 3 (2d ago): Last Session (2x8 @ 70kg = 1120kg)
      await DBHelper.instance.insertWorkout(
        Workout(
          id: 'w-preset-last-${ex.id}',
          title: 'Light Day',
          startTime: now.subtract(const Duration(days: 2)),
          endTime: now.subtract(const Duration(days: 2)).add(const Duration(minutes: 40)),
          isCompleted: true,
          sets: [
            WorkoutSet(id: 'sl1-${ex.id}', workoutId: 'w-preset-last-${ex.id}', exerciseId: ex.id, setOrder: 1, weight: 70, reps: 8, isCompleted: true, createdAt: now),
            WorkoutSet(id: 'sl2-${ex.id}', workoutId: 'w-preset-last-${ex.id}', exerciseId: ex.id, setOrder: 2, weight: 70, reps: 8, isCompleted: true, createdAt: now),
          ],
        ),
      );

      await provider.startWorkout(title: 'Preset Session');
      await provider.addExerciseToActiveWorkout(ex);

      // Default is 'last' (2 sets @ 70kg)
      expect(provider.getSelectedPreset(ex.id), 'last');
      expect(provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).length, 2);
      expect(provider.activeWorkout!.sets.firstWhere((s) => s.exerciseId == ex.id).weight, 70);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangeNotifierProvider<WorkoutProvider>.value(
              value: provider,
              child: Consumer<WorkoutProvider>(
                builder: (context, prov, _) {
                  final sets = prov.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();
                  return SingleChildScrollView(
                    child: ExerciseCardWidget(
                      exercise: ex,
                      sets: sets,
                      previousSets: prov.previousSetsCache[ex.id],
                      prTargets: prov.prTargetsCache[ex.id],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap 'Volume' preset -> 3 sets @ 60kg
      await tester.tap(find.byKey(ValueKey('preset_chip_${ex.id}_volume')));
      await tester.pumpAndSettle();
      expect(provider.getSelectedPreset(ex.id), 'volume');
      var activeExSets = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();
      expect(activeExSets.length, 3);
      expect(activeExSets.first.weight, 60);

      // Tap 'Max Weight' preset -> 1 set @ 100kg x 7
      await tester.tap(find.byKey(ValueKey('preset_chip_${ex.id}_weight')));
      await tester.pumpAndSettle();
      expect(provider.getSelectedPreset(ex.id), 'weight');
      activeExSets = provider.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();
      expect(activeExSets.length, 1);
      expect(activeExSets.first.weight, 100);
      expect(activeExSets.first.reps, 7);
      expect(activeExSets.first.note, 'Heavy PR');

      provider.cancelWorkout();
    });

    test('computePRTargets and computeExerciseRecordStatuses agree on oldest unbroken metric', () {
      final now = DateTime.now();
      final ex = Exercise(id: 'ex-sync', name: 'Leg Extension Sync', createdAt: now);

      // 30d ago: Volume PR (4 sets x 50kg x 10 = 2000kg total, 500kg set vol)
      // 15d ago: Max Weight PR (60kg x 10), Max Vol/Set PR (600kg)
      // 5d ago: Matched Max Weight (60kg x 8)
      final rawSets = [
        {
          'exercise_id': ex.id,
          'workout_id': 'w1',
          'start_time': now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
          'weight': 50.0,
          'reps': 10,
          'is_warmup': 0,
        },
        {
          'exercise_id': ex.id,
          'workout_id': 'w1',
          'start_time': now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
          'weight': 50.0,
          'reps': 10,
          'is_warmup': 0,
        },
        {
          'exercise_id': ex.id,
          'workout_id': 'w1',
          'start_time': now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
          'weight': 50.0,
          'reps': 10,
          'is_warmup': 0,
        },
        {
          'exercise_id': ex.id,
          'workout_id': 'w1',
          'start_time': now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
          'weight': 50.0,
          'reps': 10,
          'is_warmup': 0,
        },
        {
          'exercise_id': ex.id,
          'workout_id': 'w2',
          'start_time': now.subtract(const Duration(days: 15)).millisecondsSinceEpoch,
          'weight': 60.0,
          'reps': 10,
          'is_warmup': 0,
        },
        {
          'exercise_id': ex.id,
          'workout_id': 'w3',
          'start_time': now.subtract(const Duration(days: 5)).millisecondsSinceEpoch,
          'weight': 60.0,
          'reps': 8,
          'is_warmup': 0,
        },
      ];

      final targets = ProgressionCalculator.computePRTargets(ex.id, rawSets, now: now);
      final statuses = ProgressionCalculator.computeExerciseRecordStatuses(exercises: [ex], rawSets: rawSets);

      expect(statuses.length, 1);
      expect(statuses.first.oldestMetric, 'volume');
      expect(targets.oldestPRMetric, 'volume');
    });

    testWidgets('ExerciseCardWidget displays working sets counter (N/5) and soft guardrail at 5+ working sets', (tester) async {
      final provider = WorkoutProvider();
      await provider.startWorkout(title: 'Set Cap Guardrail Test');
      final ex = Exercise(id: 'ex-cap', name: 'Leg Extension Cap', createdAt: DateTime.now());
      await provider.addExerciseToActiveWorkout(ex); // 1 working set

      // Add 1 warmup + 3 more working sets => 4 working sets, 1 warmup
      provider.addSetToActiveWorkout(ex.id, weight: 30, reps: 10, isWarmup: true);
      provider.addSetToActiveWorkout(ex.id, weight: 50, reps: 10);
      provider.addSetToActiveWorkout(ex.id, weight: 50, reps: 10);
      provider.addSetToActiveWorkout(ex.id, weight: 50, reps: 10);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangeNotifierProvider<WorkoutProvider>.value(
              value: provider,
              child: Consumer<WorkoutProvider>(
                builder: (context, prov, _) {
                  final sets = prov.activeWorkout!.sets.where((s) => s.exerciseId == ex.id).toList();
                  return SingleChildScrollView(
                    child: ExerciseCardWidget(exercise: ex, sets: sets),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 4 working sets (warmup excluded) -> standard Add Set button
      expect(find.text('Sets: 4/5'), findsOneWidget);
      expect(find.text('Add Set'), findsOneWidget);

      // Add 5th working set -> soft guardrail appears
      await tester.tap(find.text('Add Set'));
      await tester.pumpAndSettle();

      expect(find.text('Sets: 5/5'), findsOneWidget);
      expect(find.text('Add Extra Set (5+ — diminishing returns)'), findsOneWidget);

      provider.cancelWorkout();
    });

    test('Effective volume counts first 5 working sets at 100% and sets beyond 5 at 50% (warmups excluded)', () {
      final now = DateTime.now();
      final sets = <WorkoutSet>[
        // 1 warmup set (0% volume)
        WorkoutSet(id: 'w1', workoutId: 'w', exerciseId: 'e', setOrder: 1, weight: 50, reps: 10, isWarmup: true, isCompleted: true, createdAt: now),
        // 5 working sets @ 100kg x 10 = 1000 each -> 5000 total
        for (int i = 2; i <= 6; i++)
          WorkoutSet(id: 's$i', workoutId: 'w', exerciseId: 'e', setOrder: i, weight: 100, reps: 10, isWarmup: false, isCompleted: true, createdAt: now),
        // 6th & 7th working sets @ 100kg x 10 = 1000 * 0.5 = 500 each -> +1000
        WorkoutSet(id: 's7', workoutId: 'w', exerciseId: 'e', setOrder: 7, weight: 100, reps: 10, isWarmup: false, isCompleted: true, createdAt: now),
        WorkoutSet(id: 's8', workoutId: 'w', exerciseId: 'e', setOrder: 8, weight: 100, reps: 10, isWarmup: false, isCompleted: true, createdAt: now),
      ];

      expect(ProgressionCalculator.computeEffectiveWorkoutSetsVolume(sets), 6000.0);

      final rawSets = sets.map((s) => s.toMap()).toList();
      expect(ProgressionCalculator.computeEffectiveRawSetsVolume(rawSets), 6000.0);
    });
  });
}



