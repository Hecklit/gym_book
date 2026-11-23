import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../domain/progression_calculator.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../theme/app_theme.dart';

/// Modular card displaying a summary of a completed workout in the history tab.
class WorkoutHistoryCard extends StatelessWidget {
  final Workout workout;
  final String unit;
  final Map<String, Exercise> exercisesMap;
  final List<WorkoutPR> personalBests;
  final VoidCallback onTap;
  final VoidCallback onRepeat;

  const WorkoutHistoryCard({
    super.key,
    required this.workout,
    required this.unit,
    required this.exercisesMap,
    this.personalBests = const [],
    required this.onTap,
    required this.onRepeat,
  });

  String _formatVal(double val) => val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(1);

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
                  if (personalBests.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Container(
                      key: ValueKey('workout_pb_badge_${workout.id}'),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.amber.withValues(alpha: 0.5), width: 0.8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.emoji_events, size: 12, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text(
                            '${personalBests.length} ${personalBests.length == 1 ? 'PB' : 'PBs'}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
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
              if (personalBests.isNotEmpty) ...[
                const SizedBox(height: 10),
                _buildPersonalBestsSection(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPersonalBestsSection() {
    // Group PBs by exercise name preserving order
    final Map<String, List<WorkoutPR>> grouped = {};
    for (final pr in personalBests) {
      grouped.putIfAbsent(pr.exerciseName, () => []).add(pr);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: grouped.entries.map((entry) {
          final metricsText = entry.value.map((pr) {
            return '${pr.metricLabel} (${_formatVal(pr.value)} $unit)';
          }).join(', ');

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 1.5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.emoji_events_outlined, size: 12, color: Colors.amber),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                      children: [
                        TextSpan(
                          text: '${entry.key}: ',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                        ),
                        TextSpan(
                          text: metricsText,
                          style: const TextStyle(color: Colors.amber),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
