import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:gym_book/models/exercise.dart';
import 'package:gym_book/models/workout.dart';
import 'package:gym_book/models/workout_set.dart';
import 'package:gym_book/services/workout_provider.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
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
    final created = await provider.addExercise(
      'Incline Dumbbell Press',
      category: 'Chest',
      machineSettings: 'Bench 30 deg',
      notes: 'Controlled eccentric',
    );

    expect(created.name, 'Incline Dumbbell Press');
    expect(created.category, 'Chest');
    expect(created.machineSettings, 'Bench 30 deg');
    expect(provider.exercises.any((e) => e.id == created.id), true);
    expect(provider.exercises.length, initialCount + 1);

    // Delete the exercise
    await provider.deleteExercise(created.id);
    expect(provider.exercises.any((e) => e.id == created.id), false);
    expect(provider.exercises.length, initialCount);
  });
}
