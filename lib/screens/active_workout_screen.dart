import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/active_workout_timer_text.dart';
import '../widgets/exercise_card_widget.dart';
import '../widgets/exercise_picker_modal.dart';
import '../widgets/rest_timer_widget.dart';
import '../widgets/workout_focus_selector.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  late TextEditingController _titleController;

  @override
  void initState() {
    super.initState();
    final provider = context.read<WorkoutProvider>();
    _titleController = TextEditingController(text: provider.activeWorkout?.title ?? 'Workout');
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  void _showAddExerciseModal(BuildContext screenContext) {
    final provider = screenContext.read<WorkoutProvider>();
    ExercisePickerModal.show(
      context: screenContext,
      alreadySelectedExerciseIds: provider.activeExercises.map((e) => e.id).toList(),
      onExerciseSelected: (exercise) {
        provider.addExerciseToActiveWorkout(exercise);
      },
    );
  }

  void _finishWorkoutDialog(BuildContext context) {
    final provider = context.read<WorkoutProvider>();
    final workout = provider.activeWorkout;
    if (workout == null) return;

    final completedSets = workout.sets.where((s) => s.isCompleted).length;
    final totalVol = workout.totalVolume;
    final unit = provider.weightUnit;

    final duration = DateTime.now().difference(workout.startTime);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.emoji_events_outlined, color: AppTheme.accentGreen),
            SizedBox(width: 10),
            Text('Finish Workout'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Duration: ${_formatDuration(duration)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Completed Sets: $completedSets sets'),
            const SizedBox(height: 4),
            Text('Total Volume: ${totalVol.toStringAsFixed(1)} $unit'),
            const SizedBox(height: 12),
            const Text('Workout Focus', style: TextStyle(fontSize: 12, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            StatefulBuilder(
              builder: (context, setDialogState) {
                return WorkoutFocusSelector(
                  compact: true,
                  selectedFocus: workout.focus,
                  onFocusChanged: (f) {
                    provider.setActiveWorkoutFocus(f);
                    setDialogState(() {});
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Workout Title'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Keep Training')),
          ElevatedButton(
            key: const ValueKey('confirm_finish_workout_button'),
            onPressed: () async {
              await provider.finishWorkout(workoutTitle: _titleController.text.trim());
              if (ctx.mounted) {
                Navigator.pop(ctx);
                Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
            child: const Text('Save Workout'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final activeWorkout = provider.activeWorkout;
    final activeExercises = provider.activeExercises;

    if (activeWorkout == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('No Active Workout')),
        body: Center(
          child: ElevatedButton(
            onPressed: () => provider.startWorkout(),
            child: const Text('Start New Workout'),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _titleController.text.isNotEmpty ? _titleController.text : 'Gym Session',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            ActiveWorkoutTimerText(startTime: activeWorkout.startTime),
          ],
        ),
        actions: [
          // Finish Button
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ElevatedButton(
              key: const ValueKey('finish_workout_button'),
              onPressed: () => _finishWorkoutDialog(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentGreen,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              ),
              child: const Text('Finish', style: TextStyle(fontSize: 14)),
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (val) {
              if (val == 'rest_timer') {
                provider.startRestTimer(provider.defaultRestDuration);
              } else if (val == 'discard') {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: AppTheme.surfaceBg,
                    title: const Text('Discard Workout?'),
                    content: const Text('All recorded sets in this active session will be discarded.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                      ElevatedButton(
                        onPressed: () {
                          provider.cancelWorkout();
                          Navigator.pop(ctx);
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                        child: const Text('Discard'),
                      ),
                    ],
                  ),
                );
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'rest_timer',
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, color: AppTheme.accentGreen, size: 18),
                    const SizedBox(width: 8),
                    Text('Start Rest Timer (${provider.defaultRestDuration}s)'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'discard',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: Colors.redAccent, size: 18),
                    SizedBox(width: 8),
                    Text('Discard Session', style: TextStyle(color: Colors.redAccent)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: WorkoutFocusSelector(
              compact: true,
              selectedFocus: activeWorkout.focus,
              onFocusChanged: (newFocus) {
                provider.setActiveWorkoutFocus(newFocus);
              },
            ),
          ),
          Expanded(
            child: activeExercises.isEmpty
                ? _buildEmptyWorkoutView(context, provider)
                : ListView(
                    padding: const EdgeInsets.only(bottom: 80),
                    children: [
                      ...activeExercises.map((exercise) {
                        final sets = activeWorkout.sets.where((s) => s.exerciseId == exercise.id).toList();
                        final prevSets = provider.previousSetsCache[exercise.id];

                        return ExerciseCardWidget(
                          exercise: exercise,
                          sets: sets,
                          previousSets: prevSets,
                          prTargets: provider.prTargetsCache[exercise.id],
                        );
                      }),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: OutlinedButton.icon(
                          onPressed: () => _showAddExerciseModal(context),
                          icon: const Icon(Icons.add, color: AppTheme.accentGreen),
                          label: const Text(
                            'Add Another Exercise',
                            style: TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppTheme.accentGreen, width: 1.5),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),

          // Rest Timer Bottom Banner
          const RestTimerBanner(),
        ],
      ),
    );
  }

  Widget _buildEmptyWorkoutView(BuildContext context, WorkoutProvider provider) {
    final nextTargets = provider.exerciseRecordStatuses.where((s) => !s.exercise.isPaused).toList();

    if (nextTargets.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.fitness_center_outlined, size: 64, color: AppTheme.textMuted),
            const SizedBox(height: 16),
            const Text(
              'No exercises in this workout yet',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 16),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              key: const ValueKey('add_first_exercise_button'),
              onPressed: () => _showAddExerciseModal(context),
              icon: const Icon(Icons.add),
              label: const Text('Add First Exercise'),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Column(
            children: [
              const Icon(Icons.fitness_center_outlined, size: 40, color: AppTheme.textMuted),
              const SizedBox(height: 8),
              const Text(
                'No exercises in this workout yet',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  key: const ValueKey('add_first_exercise_button'),
                  onPressed: () => _showAddExerciseModal(context),
                  icon: const Icon(Icons.add),
                  label: const Text('Add First Exercise'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Row(
          children: [
            Icon(Icons.hourglass_bottom, size: 15, color: AppTheme.accentOrange),
            SizedBox(width: 6),
            Text(
              'NEXT TARGETS TO BEAT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppTheme.accentOrange,
                letterSpacing: 0.7,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Exercises with the longest unbroken records — tap + to start with one',
          style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
        ),
        const SizedBox(height: 10),
        ...nextTargets.map((status) {
          final ex = status.exercise;
          return Card(
            key: ValueKey('empty_workout_target_${ex.id}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              title: Text(ex.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  children: [
                    const Icon(Icons.hourglass_bottom, size: 12, color: AppTheme.accentOrange),
                    const SizedBox(width: 4),
                    Text(
                      '${status.oldestMetricLabel} • ${status.oldestRecord.formattedAge()}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.accentOrange,
                      ),
                    ),
                    if (ex.category != null) ...[
                      const Text(' • ', style: TextStyle(color: AppTheme.textMuted, fontSize: 11)),
                      Flexible(
                        child: Text(
                          ex.category!,
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 11),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              trailing: IconButton(
                key: ValueKey('quick_add_target_${ex.id}'),
                icon: const Icon(Icons.add_circle, color: AppTheme.accentGreen, size: 28),
                tooltip: 'Add to workout',
                onPressed: () => provider.addExerciseToActiveWorkout(ex),
              ),
              onTap: () => provider.addExerciseToActiveWorkout(ex),
            ),
          );
        }),
      ],
    );
  }
}
