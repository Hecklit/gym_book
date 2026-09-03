import '../models/exercise.dart';
import '../models/exercise_progress.dart';

/// Aggregated stats for an exercise in a single workout session.
class ExerciseWorkoutStats {
  final String workoutId;
  final DateTime date;

  /// 1. Highest weight lifted in this workout session (regardless of reps).
  final double highestWeight;
  final int highestWeightReps;

  /// 2. Total volume performed in this workout session = sum(weight * reps).
  final double totalVolume;
  final int totalSets;

  /// 3. Highest volume achieved in a single set = max(weight * reps).
  final double highestSetVolume;
  final double highestSetVolumeWeight;
  final int highestSetVolumeReps;

  const ExerciseWorkoutStats({
    required this.workoutId,
    required this.date,
    required this.highestWeight,
    required this.highestWeightReps,
    required this.totalVolume,
    required this.totalSets,
    required this.highestSetVolume,
    required this.highestSetVolumeWeight,
    required this.highestSetVolumeReps,
  });
}

/// Pure domain calculation service for 1RM estimation, exercise progression metrics,
/// and session statistics. Decoupled from SQLite or platform dependencies for isolated unit testing.
class ProgressionCalculator {
  const ProgressionCalculator._();

  /// Calculates estimated One Rep Max (1RM) using the standard Epley formula:
  /// 1RM = weight * (1 + reps / 30)
  static double calculateEstimated1RM(double weight, int reps) {
    if (weight <= 0 || reps <= 0) return 0.0;
    if (reps == 1) return weight;
    return weight * (1.0 + (reps / 30.0));
  }

  /// Transforms raw sets for a single exercise into a chronologically ordered
  /// list of [ExerciseWorkoutStats].
  static List<ExerciseWorkoutStats> computeExerciseWorkoutStats(List<Map<String, dynamic>> rawSets) {
    if (rawSets.isEmpty) return [];

    // Group sets by workout_id
    final Map<String, List<Map<String, dynamic>>> byWorkout = {};
    for (final r in rawSets) {
      final wId = r['workout_id'] as String?;
      if (wId != null) {
        byWorkout.putIfAbsent(wId, () => []).add(r);
      }
    }

    final List<ExerciseWorkoutStats> statsList = [];

    for (final entry in byWorkout.entries) {
      final wId = entry.key;
      final sets = entry.value;
      if (sets.isEmpty) continue;

      final date = DateTime.fromMillisecondsSinceEpoch(sets.first['start_time'] as int);

      double highestWeight = 0;
      int highestWeightReps = 0;

      double totalVolume = 0;
      int totalSets = 0;

      double highestSetVolume = 0;
      double highestSetVolumeWeight = 0;
      int highestSetVolumeReps = 0;

      for (final s in sets) {
        final weight = (s['weight'] as num).toDouble();
        final reps = s['reps'] as int;
        final isWarmup = (s['is_warmup'] as int? ?? 0) == 1;

        // Skip warmup sets for core statistical progression
        if (isWarmup) continue;

        totalSets++;
        final setVolume = weight * reps;
        totalVolume += setVolume;

        // 1. Highest weight (no matter how many reps)
        if (weight > highestWeight || (weight == highestWeight && reps > highestWeightReps)) {
          highestWeight = weight;
          highestWeightReps = reps;
        }

        // 3. Highest volume per single set
        if (setVolume > highestSetVolume) {
          highestSetVolume = setVolume;
          highestSetVolumeWeight = weight;
          highestSetVolumeReps = reps;
        }
      }

      if (totalSets > 0) {
        statsList.add(ExerciseWorkoutStats(
          workoutId: wId,
          date: date,
          highestWeight: highestWeight,
          highestWeightReps: highestWeightReps,
          totalVolume: totalVolume,
          totalSets: totalSets,
          highestSetVolume: highestSetVolume,
          highestSetVolumeWeight: highestSetVolumeWeight,
          highestSetVolumeReps: highestSetVolumeReps,
        ));
      }
    }

    // Sort chronologically ascending (oldest to newest) for chart plotting
    statsList.sort((a, b) => a.date.compareTo(b.date));
    return statsList;
  }

  /// Transforms raw set records into aggregated [ExerciseProgress] domain models.
  static List<ExerciseProgress> computeProgression({
    required List<Exercise> exercises,
    required List<Map<String, dynamic>> rawSets,
  }) {
    if (rawSets.isEmpty || exercises.isEmpty) return [];

    final Map<String, List<Map<String, dynamic>>> byExercise = {};
    for (final r in rawSets) {
      final exId = r['exercise_id'] as String?;
      if (exId != null) {
        byExercise.putIfAbsent(exId, () => []).add(r);
      }
    }

    final exercisesMap = {for (var e in exercises) e.id: e};
    final List<ExerciseProgress> result = [];

    for (final entry in byExercise.entries) {
      final ex = exercisesMap[entry.key];
      if (ex == null) continue;

      final setRows = entry.value;

      // Group sets into distinct workout sessions
      final Map<String, List<Map<String, dynamic>>> byWorkout = {};
      for (final r in setRows) {
        final wId = r['workout_id'] as String;
        byWorkout.putIfAbsent(wId, () => []).add(r);
      }

      final List<SessionBest> sessionBests = [];
      double allTimeMaxWeight = 0;
      double allTimeMax1RM = 0;

      for (final wSets in byWorkout.values) {
        // Sort sets by heaviest weight, then max reps
        wSets.sort((a, b) {
          final wComp = (b['weight'] as num).compareTo(a['weight'] as num);
          if (wComp != 0) return wComp;
          return (b['reps'] as num).compareTo(a['reps'] as num);
        });

        final best = wSets.first;
        final date = DateTime.fromMillisecondsSinceEpoch(best['start_time'] as int);
        final weight = (best['weight'] as num).toDouble();
        final reps = best['reps'] as int;
        
        final e1rm = best['estimated_1rm'] != null
            ? (best['estimated_1rm'] as num).toDouble()
            : calculateEstimated1RM(weight, reps);

        if (weight > allTimeMaxWeight) allTimeMaxWeight = weight;
        if (e1rm > allTimeMax1RM) allTimeMax1RM = e1rm;

        sessionBests.add(SessionBest(
          date: date,
          weight: weight,
          reps: reps,
          estimated1RM: e1rm,
        ));
      }

      if (sessionBests.isEmpty) continue;

      // Sort sessions chronologically
      sessionBests.sort((a, b) => a.date.compareTo(b.date));

      final firstSession = sessionBests.first;
      final latestSession = sessionBests.last;
      final previousSession = sessionBests.length >= 2 ? sessionBests[sessionBests.length - 2] : null;

      result.add(ExerciseProgress(
        exercise: ex,
        totalSessions: sessionBests.length,
        allTimeMaxWeight: allTimeMaxWeight,
        allTimeMax1RM: allTimeMax1RM,
        firstSession: firstSession,
        latestSession: latestSession,
        previousSession: previousSession,
      ));
    }

    // Sort by most recently performed session
    result.sort((a, b) => b.latestSession.date.compareTo(a.latestSession.date));
    return result;
  }
}
