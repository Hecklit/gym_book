import '../models/exercise.dart';
import '../models/exercise_progress.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';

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

/// Represents a personal record with value, weight, reps, and the date it was achieved.
class PRRecord {
  final double value; // either max weight (kg) or max set volume (kg)
  final double weight;
  final int reps;
  final DateTime date;

  const PRRecord({
    required this.value,
    required this.weight,
    required this.reps,
    required this.date,
  });

  /// Formats the elapsed age relative to [referenceDate] (defaults to DateTime.now())
  /// e.g. "Today", "Yesterday", "3d ago", "2w ago", "3mo ago", "1y ago"
  String formattedAge([DateTime? referenceDate]) {
    final now = referenceDate ?? DateTime.now();
    final diff = now.difference(date);
    final days = diff.inDays;

    if (days <= 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return '${days}d ago';
    if (days < 30) {
      final weeks = (days / 7).floor();
      return '${weeks}w ago';
    }
    if (days < 365) {
      final months = (days / 30).floor();
      return '${months}mo ago';
    }
    final years = (days / 365).floor();
    return '${years}y ago';
  }
}

/// Target records for an exercise during an active workout session.
class ExercisePRTargets {
  final String exerciseId;
  final PRRecord? lastMaxWeight;
  final PRRecord? sixMonthMaxWeight;
  final PRRecord? lastMaxSetVolume;
  final PRRecord? sixMonthMaxSetVolume;
  final PRRecord? lastWorkoutVolume;
  final PRRecord? sixMonthMaxWorkoutVolume;

  const ExercisePRTargets({
    required this.exerciseId,
    this.lastMaxWeight,
    this.sixMonthMaxWeight,
    this.lastMaxSetVolume,
    this.sixMonthMaxSetVolume,
    this.lastWorkoutVolume,
    this.sixMonthMaxWorkoutVolume,
  });

  /// Returns true if any targets are available.
  bool get hasAnyTargets =>
      lastMaxWeight != null ||
      sixMonthMaxWeight != null ||
      lastMaxSetVolume != null ||
      sixMonthMaxSetVolume != null ||
      lastWorkoutVolume != null ||
      sixMonthMaxWorkoutVolume != null;

  /// Compares the 6-month records (or last records if 6M not available) across all 3 metrics
  /// to identify which record has stood the longest without being broken.
  /// Returns 'weight', 'set_volume', 'volume', or null.
  String? get oldestPRMetric {
    final weightDate = sixMonthMaxWeight?.date ?? lastMaxWeight?.date;
    final setVolDate = sixMonthMaxSetVolume?.date ?? lastMaxSetVolume?.date;
    final volDate = sixMonthMaxWorkoutVolume?.date ?? lastWorkoutVolume?.date;

    DateTime? oldestDate;
    String? oldestMetric;

    if (weightDate != null) {
      oldestDate = weightDate;
      oldestMetric = 'weight';
    }
    if (setVolDate != null) {
      if (oldestDate == null || setVolDate.isBefore(oldestDate)) {
        oldestDate = setVolDate;
        oldestMetric = 'set_volume';
      }
    }
    if (volDate != null) {
      if (oldestDate == null || volDate.isBefore(oldestDate)) {
        oldestDate = volDate;
        oldestMetric = 'volume';
      }
    }
    return oldestMetric;
  }
}

/// Represents a personal best broken during a specific workout session.
class WorkoutPR {
  final String exerciseId;
  final String exerciseName;
  final String metric; // 'weight' | 'volume' | 'set_volume'
  final double value;
  final double weight;
  final int reps;

  const WorkoutPR({
    required this.exerciseId,
    required this.exerciseName,
    required this.metric,
    required this.value,
    required this.weight,
    required this.reps,
  });

  String get metricLabel {
    switch (metric) {
      case 'weight':
        return 'Max Weight';
      case 'set_volume':
        return 'Max Vol/Set';
      case 'volume':
        return 'Volume';
      default:
        return metric;
    }
  }
}

/// All-time record status for an exercise across the 3 core metrics,
/// highlighting which record has remained unbroken the longest.
class ExerciseRecordStatus {
  final Exercise exercise;
  final PRRecord maxWeight;
  final PRRecord maxSetVolume;
  final PRRecord maxWorkoutVolume;
  final String oldestMetric; // 'weight' | 'set_volume' | 'volume'
  final PRRecord oldestRecord;

  const ExerciseRecordStatus({
    required this.exercise,
    required this.maxWeight,
    required this.maxSetVolume,
    required this.maxWorkoutVolume,
    required this.oldestMetric,
    required this.oldestRecord,
  });

  String get oldestMetricLabel {
    switch (oldestMetric) {
      case 'weight':
        return 'Max Weight';
      case 'set_volume':
        return 'Max Vol/Set';
      case 'volume':
        return 'Volume';
      default:
        return oldestMetric;
    }
  }
}

/// Pure domain calculation service for 1RM estimation, exercise progression metrics,
/// and session statistics. Decoupled from SQLite or platform dependencies for isolated unit testing.
class ProgressionCalculator {
  const ProgressionCalculator._();

  static const int optimalWorkingSetCap = 5;
  static const double overCapVolumeMultiplier = 0.5;

  /// Computes effective volume for a list of [WorkoutSet]s of a single exercise.
  /// Warmup sets are excluded; the first 5 working sets count at 100%,
  /// and any working sets beyond 5 count at 50%.
  static double computeEffectiveWorkoutSetsVolume(List<WorkoutSet> sets) {
    double total = 0.0;
    int workingIdx = 0;
    for (final s in sets) {
      if (s.isWarmup) continue;
      final mult = workingIdx < optimalWorkingSetCap ? 1.0 : overCapVolumeMultiplier;
      total += s.weight * s.reps * mult;
      workingIdx++;
    }
    return total;
  }

  /// Computes effective volume for raw DB set maps of a single exercise in a workout.
  static double computeEffectiveRawSetsVolume(List<Map<String, dynamic>> rawSets) {
    double total = 0.0;
    int workingIdx = 0;
    for (final s in rawSets) {
      final isWarmup = (s['is_warmup'] as int? ?? 0) == 1;
      if (isWarmup) continue;
      final weight = (s['weight'] as num).toDouble();
      final reps = s['reps'] as int;
      final mult = workingIdx < optimalWorkingSetCap ? 1.0 : overCapVolumeMultiplier;
      total += weight * reps * mult;
      workingIdx++;
    }
    return total;
  }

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

      final double totalVolume = computeEffectiveRawSetsVolume(sets);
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

  /// Computes [ExercisePRTargets] for an exercise given raw set history rows.
  /// Expects maps with: 'workout_id', 'start_time', 'weight', 'reps', 'is_warmup'.
  static ExercisePRTargets computePRTargets(
    String exerciseId,
    List<Map<String, dynamic>> rawSets, {
    DateTime? now,
  }) {
    if (rawSets.isEmpty) {
      return ExercisePRTargets(exerciseId: exerciseId);
    }

    final referenceNow = now ?? DateTime.now();
    final sixMonthsCutoff = referenceNow.subtract(const Duration(days: 180));

    // Group sets by workout_id
    final Map<String, List<Map<String, dynamic>>> byWorkout = {};
    for (final r in rawSets) {
      final wId = r['workout_id'] as String?;
      if (wId != null) {
        byWorkout.putIfAbsent(wId, () => []).add(r);
      }
    }

    // Sort workouts descending by start_time (most recent first)
    final workoutList = byWorkout.entries.toList();
    workoutList.sort((a, b) {
      final tA = a.value.first['start_time'] as int? ?? 0;
      final tB = b.value.first['start_time'] as int? ?? 0;
      return tB.compareTo(tA);
    });

    PRRecord? lastMaxWeight;
    PRRecord? sixMonthMaxWeight;
    PRRecord? lastMaxSetVolume;
    PRRecord? sixMonthMaxSetVolume;
    PRRecord? lastWorkoutVolume;
    PRRecord? sixMonthMaxWorkoutVolume;

    bool foundLast = false;

    for (final entry in workoutList) {
      final sets = entry.value;
      // Filter out warmups
      final nonWarmupSets = sets.where((s) => (s['is_warmup'] as int? ?? 0) == 0).toList();
      if (nonWarmupSets.isEmpty) continue;

      final sessionDate = DateTime.fromMillisecondsSinceEpoch(nonWarmupSets.first['start_time'] as int);

      // 1. Session Max Weight
      double sessionMaxWeight = 0;
      int sessionMaxWeightReps = 0;

      // 2. Session Max Set Volume
      double sessionMaxSetVolume = 0;
      double sessionMaxSetVolumeWeight = 0;
      int sessionMaxSetVolumeReps = 0;

      // 3. Session Total Volume (sets > 5 counted at 50%)
      final double sessionTotalVolume = computeEffectiveRawSetsVolume(nonWarmupSets);

      for (final s in nonWarmupSets) {
        final weight = (s['weight'] as num).toDouble();
        final reps = s['reps'] as int;
        final setVol = weight * reps;

        if (weight > sessionMaxWeight || (weight == sessionMaxWeight && reps > sessionMaxWeightReps)) {
          sessionMaxWeight = weight;
          sessionMaxWeightReps = reps;
        }

        if (setVol > sessionMaxSetVolume) {
          sessionMaxSetVolume = setVol;
          sessionMaxSetVolumeWeight = weight;
          sessionMaxSetVolumeReps = reps;
        }
      }

      // If this is the most recent completed workout, assign "Last Time" records
      if (!foundLast) {
        foundLast = true;
        if (sessionMaxWeight > 0) {
          lastMaxWeight = PRRecord(
            value: sessionMaxWeight,
            weight: sessionMaxWeight,
            reps: sessionMaxWeightReps,
            date: sessionDate,
          );
        }
        if (sessionMaxSetVolume > 0) {
          lastMaxSetVolume = PRRecord(
            value: sessionMaxSetVolume,
            weight: sessionMaxSetVolumeWeight,
            reps: sessionMaxSetVolumeReps,
            date: sessionDate,
          );
        }
        if (sessionTotalVolume > 0) {
          lastWorkoutVolume = PRRecord(
            value: sessionTotalVolume,
            weight: 0,
            reps: 0,
            date: sessionDate,
          );
        }
      }

      // Check if session falls within 6 months (we will re-evaluate 6M records chronologically ascending below)
      if (sessionDate.isAfter(sixMonthsCutoff)) {
        // Keep track for ascending pass
      }
    }

    // Evaluate 6-month records in chronological ASCENDING order (oldest to newest)
    // using strict `>` so dates match the exact session each record was first broken.
    final ascendingWorkouts = workoutList.reversed;
    for (final entry in ascendingWorkouts) {
      final sets = entry.value;
      final nonWarmupSets = sets.where((s) => (s['is_warmup'] as int? ?? 0) == 0).toList();
      if (nonWarmupSets.isEmpty) continue;

      final sessionDate = DateTime.fromMillisecondsSinceEpoch(nonWarmupSets.first['start_time'] as int);
      if (!sessionDate.isAfter(sixMonthsCutoff)) continue;

      double sessionMaxWeight = 0;
      int sessionMaxWeightReps = 0;
      double sessionMaxSetVolume = 0;
      double sessionMaxSetVolumeWeight = 0;
      int sessionMaxSetVolumeReps = 0;
      final double sessionTotalVolume = computeEffectiveRawSetsVolume(nonWarmupSets);

      for (final s in nonWarmupSets) {
        final weight = (s['weight'] as num).toDouble();
        final reps = s['reps'] as int;
        final setVol = weight * reps;

        if (weight > sessionMaxWeight || (weight == sessionMaxWeight && reps > sessionMaxWeightReps)) {
          sessionMaxWeight = weight;
          sessionMaxWeightReps = reps;
        }
        if (setVol > sessionMaxSetVolume) {
          sessionMaxSetVolume = setVol;
          sessionMaxSetVolumeWeight = weight;
          sessionMaxSetVolumeReps = reps;
        }
      }

      if (sessionMaxWeight > 0 && (sixMonthMaxWeight == null || sessionMaxWeight > sixMonthMaxWeight.value)) {
        sixMonthMaxWeight = PRRecord(
          value: sessionMaxWeight,
          weight: sessionMaxWeight,
          reps: sessionMaxWeightReps,
          date: sessionDate,
        );
      }
      if (sessionMaxSetVolume > 0 && (sixMonthMaxSetVolume == null || sessionMaxSetVolume > sixMonthMaxSetVolume.value)) {
        sixMonthMaxSetVolume = PRRecord(
          value: sessionMaxSetVolume,
          weight: sessionMaxSetVolumeWeight,
          reps: sessionMaxSetVolumeReps,
          date: sessionDate,
        );
      }
      if (sessionTotalVolume > 0 && (sixMonthMaxWorkoutVolume == null || sessionTotalVolume > sixMonthMaxWorkoutVolume.value)) {
        sixMonthMaxWorkoutVolume = PRRecord(
          value: sessionTotalVolume,
          weight: 0,
          reps: 0,
          date: sessionDate,
        );
      }
    }

    return ExercisePRTargets(
      exerciseId: exerciseId,
      lastMaxWeight: lastMaxWeight,
      sixMonthMaxWeight: sixMonthMaxWeight,
      lastMaxSetVolume: lastMaxSetVolume,
      sixMonthMaxSetVolume: sixMonthMaxSetVolume,
      lastWorkoutVolume: lastWorkoutVolume,
      sixMonthMaxWorkoutVolume: sixMonthMaxWorkoutVolume,
    );
  }

  /// Computes which personal bests (strictly exceeding all prior sessions)
  /// were broken in each workout. Returns a map keyed by workout ID.
  static Map<String, List<WorkoutPR>> computeWorkoutPRs({
    required List<Workout> workouts,
    required Map<String, Exercise> exercisesMap,
  }) {
    if (workouts.isEmpty) return {};

    // Process chronologically from oldest to newest
    final sortedWorkouts = workouts.where((w) => w.isCompleted).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final Map<String, double> bestWeight = {};
    final Map<String, double> bestVolume = {};
    final Map<String, double> bestSetVolume = {};
    final Set<String> seenExercises = {};

    final Map<String, List<WorkoutPR>> result = {};

    for (final w in sortedWorkouts) {
      final List<WorkoutPR> workoutPRs = [];

      // Group completed non-warmup sets by exercise
      final Map<String, List<dynamic>> byExercise = {};
      for (final s in w.sets) {
        if (!s.isCompleted || s.isWarmup) continue;
        byExercise.putIfAbsent(s.exerciseId, () => []).add(s);
      }

      for (final entry in byExercise.entries) {
        final exId = entry.key;
        final sets = entry.value;
        if (sets.isEmpty) continue;

        final exName = exercisesMap[exId]?.name ?? 'Exercise';

        double sessionMaxWeight = 0;
        int sessionMaxWeightReps = 0;
        final double sessionTotalVolume = computeEffectiveWorkoutSetsVolume(sets.cast<WorkoutSet>());
        double sessionMaxSetVolume = 0;
        double sessionMaxSetVolWeight = 0;
        int sessionMaxSetVolReps = 0;

        for (final s in sets) {
          final double weight = s.weight;
          final int reps = s.reps;
          final setVol = weight * reps;

          if (weight > sessionMaxWeight || (weight == sessionMaxWeight && reps > sessionMaxWeightReps)) {
            sessionMaxWeight = weight;
            sessionMaxWeightReps = reps;
          }
          if (setVol > sessionMaxSetVolume) {
            sessionMaxSetVolume = setVol;
            sessionMaxSetVolWeight = weight;
            sessionMaxSetVolReps = reps;
          }
        }

        final hasPrior = seenExercises.contains(exId);
        if (hasPrior) {
          if (sessionMaxWeight > (bestWeight[exId] ?? 0)) {
            workoutPRs.add(WorkoutPR(
              exerciseId: exId,
              exerciseName: exName,
              metric: 'weight',
              value: sessionMaxWeight,
              weight: sessionMaxWeight,
              reps: sessionMaxWeightReps,
            ));
          }
          if (sessionTotalVolume > (bestVolume[exId] ?? 0)) {
            workoutPRs.add(WorkoutPR(
              exerciseId: exId,
              exerciseName: exName,
              metric: 'volume',
              value: sessionTotalVolume,
              weight: 0,
              reps: 0,
            ));
          }
          if (sessionMaxSetVolume > (bestSetVolume[exId] ?? 0)) {
            workoutPRs.add(WorkoutPR(
              exerciseId: exId,
              exerciseName: exName,
              metric: 'set_volume',
              value: sessionMaxSetVolume,
              weight: sessionMaxSetVolWeight,
              reps: sessionMaxSetVolReps,
            ));
          }
        }

        // Update all-time bests
        if (sessionMaxWeight > (bestWeight[exId] ?? 0)) {
          bestWeight[exId] = sessionMaxWeight;
        }
        if (sessionTotalVolume > (bestVolume[exId] ?? 0)) {
          bestVolume[exId] = sessionTotalVolume;
        }
        if (sessionMaxSetVolume > (bestSetVolume[exId] ?? 0)) {
          bestSetVolume[exId] = sessionMaxSetVolume;
        }
        seenExercises.add(exId);
      }

      if (workoutPRs.isNotEmpty) {
        result[w.id] = workoutPRs;
      }
    }

    return result;
  }

  /// Computes all-time record statuses for all exercises that have completed history,
  /// sorted by the oldest unbroken record first (longest time since a record was broken).
  static List<ExerciseRecordStatus> computeExerciseRecordStatuses({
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
    final List<ExerciseRecordStatus> statuses = [];

    for (final entry in byExercise.entries) {
      final ex = exercisesMap[entry.key];
      if (ex == null) continue;

      // Group sets by workout_id
      final Map<String, List<Map<String, dynamic>>> byWorkout = {};
      for (final r in entry.value) {
        final wId = r['workout_id'] as String?;
        if (wId != null) {
          byWorkout.putIfAbsent(wId, () => []).add(r);
        }
      }

      // Sort workouts chronologically ascending (oldest to newest)
      final workoutEntries = byWorkout.entries.toList()
        ..sort((a, b) {
          final tA = a.value.first['start_time'] as int? ?? 0;
          final tB = b.value.first['start_time'] as int? ?? 0;
          return tA.compareTo(tB);
        });

      PRRecord? maxWeight;
      PRRecord? maxSetVolume;
      PRRecord? maxWorkoutVolume;

      for (final wEntry in workoutEntries) {
        final sets = wEntry.value;
        if (sets.isEmpty) continue;
        final sessionDate = DateTime.fromMillisecondsSinceEpoch(sets.first['start_time'] as int);

        double sessionMaxWeight = 0;
        int sessionMaxWeightReps = 0;
        double sessionMaxSetVolume = 0;
        double sessionMaxSetVolWeight = 0;
        int sessionMaxSetVolReps = 0;
        final double sessionTotalVolume = computeEffectiveRawSetsVolume(sets);

        for (final s in sets) {
          final isWarmup = (s['is_warmup'] as int? ?? 0) == 1;
          if (isWarmup) continue;

          final weight = (s['weight'] as num).toDouble();
          final reps = s['reps'] as int;
          final setVol = weight * reps;

          if (weight > sessionMaxWeight || (weight == sessionMaxWeight && reps > sessionMaxWeightReps)) {
            sessionMaxWeight = weight;
            sessionMaxWeightReps = reps;
          }
          if (setVol > sessionMaxSetVolume) {
            sessionMaxSetVolume = setVol;
            sessionMaxSetVolWeight = weight;
            sessionMaxSetVolReps = reps;
          }
        }

        if (sessionMaxWeight > 0 && (maxWeight == null || sessionMaxWeight > maxWeight.value)) {
          maxWeight = PRRecord(
            value: sessionMaxWeight,
            weight: sessionMaxWeight,
            reps: sessionMaxWeightReps,
            date: sessionDate,
          );
        }
        if (sessionMaxSetVolume > 0 && (maxSetVolume == null || sessionMaxSetVolume > maxSetVolume.value)) {
          maxSetVolume = PRRecord(
            value: sessionMaxSetVolume,
            weight: sessionMaxSetVolWeight,
            reps: sessionMaxSetVolReps,
            date: sessionDate,
          );
        }
        if (sessionTotalVolume > 0 && (maxWorkoutVolume == null || sessionTotalVolume > maxWorkoutVolume.value)) {
          maxWorkoutVolume = PRRecord(
            value: sessionTotalVolume,
            weight: 0,
            reps: 0,
            date: sessionDate,
          );
        }
      }

      if (maxWeight == null || maxSetVolume == null || maxWorkoutVolume == null) continue;

      // Determine which of the 3 records has the oldest date (unbroken the longest)
      String oldestMetric = 'weight';
      PRRecord oldestRecord = maxWeight;

      if (maxSetVolume.date.isBefore(oldestRecord.date)) {
        oldestMetric = 'set_volume';
        oldestRecord = maxSetVolume;
      }
      if (maxWorkoutVolume.date.isBefore(oldestRecord.date)) {
        oldestMetric = 'volume';
        oldestRecord = maxWorkoutVolume;
      }

      statuses.add(ExerciseRecordStatus(
        exercise: ex,
        maxWeight: maxWeight,
        maxSetVolume: maxSetVolume,
        maxWorkoutVolume: maxWorkoutVolume,
        oldestMetric: oldestMetric,
        oldestRecord: oldestRecord,
      ));
    }

    // Sort ascending by oldestRecord.date (longest unbroken at top)
    statuses.sort((a, b) => a.oldestRecord.date.compareTo(b.oldestRecord.date));
    return statuses;
  }
}
