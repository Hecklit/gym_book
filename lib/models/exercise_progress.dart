import 'exercise.dart';

class SessionBest {
  final DateTime date;
  final double weight;
  final int reps;
  final double estimated1RM;

  const SessionBest({
    required this.date,
    required this.weight,
    required this.reps,
    required this.estimated1RM,
  });
}

class ExerciseProgress {
  final Exercise exercise;
  final int totalSessions;
  final double allTimeMaxWeight;
  final double allTimeMax1RM;
  final SessionBest firstSession;
  final SessionBest latestSession;
  final SessionBest? previousSession;

  const ExerciseProgress({
    required this.exercise,
    required this.totalSessions,
    required this.allTimeMaxWeight,
    required this.allTimeMax1RM,
    required this.firstSession,
    required this.latestSession,
    this.previousSession,
  });

  // Overall progression (first session vs latest session)
  double get overallWeightDelta => latestSession.weight - firstSession.weight;
  
  double get overallPercentDelta {
    if (firstSession.weight <= 0) return 0.0;
    return (overallWeightDelta / firstSession.weight) * 100;
  }

  double get overall1RMDelta => latestSession.estimated1RM - firstSession.estimated1RM;

  // Recent progression (previous session vs latest session)
  double? get recentWeightDelta {
    if (previousSession == null) return null;
    return latestSession.weight - previousSession!.weight;
  }

  double? get recentPercentDelta {
    if (previousSession == null || previousSession!.weight <= 0) return null;
    return (recentWeightDelta! / previousSession!.weight) * 100;
  }

  double? get recent1RMDelta {
    if (previousSession == null) return null;
    return latestSession.estimated1RM - previousSession!.estimated1RM;
  }

  bool get isImproved => overallWeightDelta > 0 || (overallWeightDelta == 0 && latestSession.reps > firstSession.reps);
  bool get isLost => overallWeightDelta < 0 || (overallWeightDelta == 0 && latestSession.reps < firstSession.reps);
  bool get isNeutral => overallWeightDelta == 0 && latestSession.reps == firstSession.reps;

  bool isImprovedComparing(SessionBest start) =>
      latestSession.weight > start.weight ||
      (latestSession.weight == start.weight && latestSession.reps > start.reps);

  bool isLostComparing(SessionBest start) =>
      latestSession.weight < start.weight ||
      (latestSession.weight == start.weight && latestSession.reps < start.reps);

  double oneRmDeltaComparing(SessionBest start) =>
      latestSession.estimated1RM - start.estimated1RM;

  String formattedDeltaText(SessionBest startSession, String unit) {
    final weightDelta = latestSession.weight - startSession.weight;
    final percentDelta = startSession.weight > 0 ? (weightDelta / startSession.weight) * 100 : 0.0;
    final deltaSign = weightDelta > 0 ? '+' : '';
    if (weightDelta != 0) {
      final formattedWeight = weightDelta % 1 == 0 ? weightDelta.toInt() : weightDelta.toStringAsFixed(1);
      return '$deltaSign$formattedWeight $unit ($deltaSign${percentDelta.toStringAsFixed(1)}%)';
    } else if (latestSession.reps != startSession.reps) {
      final repsDiff = latestSession.reps - startSession.reps;
      return '${repsDiff > 0 ? "+" : ""}$repsDiff reps';
    }
    return 'Maintained';
  }
}

