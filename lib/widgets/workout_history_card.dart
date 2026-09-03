import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../theme/app_theme.dart';

/// Modular card displaying a summary of a completed workout in the history tab.
class WorkoutHistoryCard extends StatelessWidget {
  final Workout workout;
  final String unit;
  final Map<String, Exercise> exercisesMap;
  final VoidCallback onTap;
  final VoidCallback onRepeat;

  const WorkoutHistoryCard({
    super.key,
    required this.workout,
    required this.unit,
    required this.exercisesMap,
    required this.onTap,
    required this.onRepeat,
  });

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('EEE, d MMM yyyy').format(workout.startTime);
    final completedSets = workout.sets.where((s) => s.isCompleted).length;

    // Collect unique exercise names for this workout
    final uniqueExercises = workout.sets
        .map((s) => exercisesMap[s.exerciseId]?.name ?? 'Exercise')
        .toSet()
        .take(4)
        .toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            workout.title ?? 'Workout',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: workout.workoutFocus.color.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: workout.workoutFocus.color.withValues(alpha: 0.5), width: 0.8),
                          ),
                          child: Text(
                            workout.workoutFocus.label,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: workout.workoutFocus.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    children: [
                      Text(
                        dateStr,
                        style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.replay_rounded, color: AppTheme.accentGreen, size: 20),
                        tooltip: 'Repeat this workout',
                        onPressed: onRepeat,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.timer_outlined, size: 14, color: AppTheme.textMuted),
                  const SizedBox(width: 4),
                  Text(workout.durationFormatted, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  const SizedBox(width: 12),
                  const Icon(Icons.fitness_center_outlined, size: 14, color: AppTheme.textMuted),
                  const SizedBox(width: 4),
                  Text('$completedSets sets', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  const SizedBox(width: 12),
                  Text(
                    '${workout.totalVolume.toStringAsFixed(1)} $unit',
                    style: const TextStyle(fontSize: 12, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (uniqueExercises.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: uniqueExercises.map((name) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        name,
                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
