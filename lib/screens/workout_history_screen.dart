import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/workout.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import 'active_workout_screen.dart';
import 'workout_detail_screen.dart';

class WorkoutHistoryScreen extends StatelessWidget {
  const WorkoutHistoryScreen({super.key});

  void _repeatWorkout(BuildContext context, Workout workout) {
    final provider = context.read<WorkoutProvider>();

    if (provider.isWorkoutActive) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceBg,
          title: const Text('Workout In Progress'),
          content: const Text(
            'You already have an active workout. Starting this workout will replace your current unfinished session. Proceed?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await provider.startWorkoutFromPrevious(workout);
                if (context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
              child: const Text('Start New Session'),
            ),
          ],
        ),
      );
    } else {
      provider.startWorkoutFromPrevious(workout);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final workouts = provider.workouts;
    final unit = provider.weightUnit;
    final exercisesMap = {for (var e in provider.exercises) e.id: e};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout History'),
      ),
      body: workouts.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.history_outlined, size: 64, color: AppTheme.textMuted),
                  const SizedBox(height: 16),
                  const Text('No workout history yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
                  const SizedBox(height: 8),
                  const Text('Completed workouts will appear here', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              itemCount: workouts.length,
              itemBuilder: (context, index) {
                final workout = workouts[index];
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
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkoutDetailScreen(workout: workout),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                workout.title ?? 'Workout',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                              ),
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
                                    onPressed: () => _repeatWorkout(context, workout),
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
                              Text('${workout.durationInMinutes} min', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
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
              },
            ),
    );
  }
}
