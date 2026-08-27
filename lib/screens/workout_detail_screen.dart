import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import 'active_workout_screen.dart';
import 'workout_edit_screen.dart';

class WorkoutDetailScreen extends StatelessWidget {
  final Workout workout;

  const WorkoutDetailScreen({super.key, required this.workout});

  void _repeatWorkout(BuildContext context, Workout currentWorkout) {
    final provider = context.read<WorkoutProvider>();

    if (provider.isWorkoutActive) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceBg,
          title: const Text('Workout In Progress'),
          content: const Text(
            'You already have an active workout session. Starting this workout will replace your current unfinished workout. Proceed?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await provider.startWorkoutFromPrevious(currentWorkout);
                if (context.mounted) {
                  Navigator.pushReplacement(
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
      provider.startWorkoutFromPrevious(currentWorkout);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final unit = provider.weightUnit;
    final exercisesMap = {for (var e in provider.exercises) e.id: e};

    // Find the latest state of this workout from provider in case it was edited
    final liveWorkout = provider.workouts.firstWhere(
      (w) => w.id == workout.id,
      orElse: () => workout,
    );

    final dateStr = DateFormat('EEEE, d MMMM yyyy').format(liveWorkout.startTime);
    final timeStr = '${DateFormat('HH:mm').format(liveWorkout.startTime)}${liveWorkout.endTime != null ? ' - ${DateFormat('HH:mm').format(liveWorkout.endTime!)}' : ''}';

    // Group sets by exercise
    final Map<String, List<WorkoutSet>> groupedSets = {};
    for (final set in liveWorkout.sets) {
      groupedSets.putIfAbsent(set.exerciseId, () => []).add(set);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(liveWorkout.title ?? 'Workout Details'),
        actions: [
          IconButton(
            key: const ValueKey('edit_workout_button'),
            icon: const Icon(Icons.edit_outlined, color: AppTheme.accentCyan),
            tooltip: 'Edit Workout',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => WorkoutEditScreen(workout: liveWorkout)),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.replay, color: AppTheme.accentGreen),
            tooltip: 'Repeat This Workout',
            onPressed: () => _repeatWorkout(context, liveWorkout),
          ),
          IconButton(
            icon: const Icon(Icons.copy, size: 20),
            tooltip: 'Copy as Markdown Note',
            onPressed: () {
              final sb = StringBuffer();
              sb.writeln('# ${liveWorkout.title ?? "Workout"} - ${DateFormat("dd.MM.yy").format(liveWorkout.startTime)}');
              for (final entry in groupedSets.entries) {
                final ex = exercisesMap[entry.key];
                final name = ex?.name ?? 'Unknown Exercise';
                final settings = ex?.machineSettings;
                if (settings != null && settings.isNotEmpty) {
                  sb.writeln('## $name ($settings)');
                } else {
                  sb.writeln('## $name');
                }
                for (final s in entry.value) {
                  final noteStr = s.note != null && s.note!.isNotEmpty ? ' (${s.note})' : '';
                  final w = s.weight % 1 == 0 ? s.weight.toInt() : s.weight;
                  sb.writeln('- $w x ${s.reps}$noteStr');
                }
                sb.writeln();
              }
              Clipboard.setData(ClipboardData(text: sb.toString()));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Workout copied to clipboard as Markdown!')),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Delete Workout',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: AppTheme.surfaceBg,
                  title: const Text('Delete Workout?'),
                  content: const Text('This will permanently delete this workout session and all its sets.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () async {
                        await provider.deleteWorkout(liveWorkout.id);
                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                          Navigator.pop(context);
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(
          color: AppTheme.surfaceBg,
          border: Border(top: BorderSide(color: AppTheme.cardBorder)),
        ),
        child: SafeArea(
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => WorkoutEditScreen(workout: liveWorkout)),
                    );
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18, color: AppTheme.accentCyan),
                  label: const Text('Edit Workout', style: TextStyle(color: AppTheme.accentCyan)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppTheme.accentCyan),
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: () => _repeatWorkout(context, liveWorkout),
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: const Text('Repeat This Workout'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.accentGreen,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Workout Meta Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateStr,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                ),
                Text(
                  timeStr,
                  style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _MetricTile(label: 'DURATION', value: '${liveWorkout.durationInMinutes} min'),
                    _MetricTile(label: 'SETS', value: '${liveWorkout.sets.length}'),
                    _MetricTile(label: 'VOLUME', value: '${liveWorkout.totalVolume.toStringAsFixed(1)} $unit'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          const Text(
            'Exercises Performed',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          // Exercise breakdown cards
          ...groupedSets.entries.map((entry) {
            final exercise = exercisesMap[entry.key];
            final sets = entry.value;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise?.name ?? 'Unknown Exercise',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    if (exercise?.machineSettings != null && exercise!.machineSettings!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '⚙️ ${exercise.machineSettings!}',
                        style: const TextStyle(fontSize: 12, color: AppTheme.accentCyan, fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 8),

                    ...sets.map((set) {
                      final wStr = set.weight % 1 == 0 ? set.weight.toInt().toString() : set.weight.toString();

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: set.isWarmup ? AppTheme.accentOrange.withValues(alpha: 0.2) : AppTheme.surfaceBg,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Center(
                                child: Text(
                                  set.isWarmup ? 'W' : '${set.setOrder}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: set.isWarmup ? AppTheme.accentOrange : AppTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              '$wStr $unit  ×  ${set.reps} reps',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            if (set.note != null && set.note!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '(${set.note!})',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.accentOrange, fontStyle: FontStyle.italic),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.5),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
        ),
      ],
    );
  }
}
