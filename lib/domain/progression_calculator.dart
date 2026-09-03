import '../models/exercise.dart';
import '../models/exercise_progress.dart';

/// Pure domain calculation service for 1RM estimation and exercise progression metrics.
/// Decoupled from SQLite or platform dependencies for isolated unit testing.
class ProgressionCalculator {
  const ProgressionCalculator._();

  /// Calculates estimated One Rep Max (1RM) using the standard Epley formula:
  /// 1RM = weight * (1 + reps / 30)
  static double calculateEstimated1RM(double weight, int reps) {
    if (weight <= 0 || reps <= 0) return 0.0;
    if (reps == 1) return weight;
    return weight * (1.0 + (reps / 30.0));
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
