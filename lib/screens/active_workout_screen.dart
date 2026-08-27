import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/exercise_card_widget.dart';
import '../widgets/rest_timer_widget.dart';

class ActiveWorkoutScreen extends StatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  late Timer _durationTimer;
  Duration _elapsed = Duration.zero;
  late TextEditingController _titleController;

  @override
  void initState() {
    super.initState();
    final provider = context.read<WorkoutProvider>();
    _titleController = TextEditingController(text: provider.activeWorkout?.title ?? 'Workout');

    _updateElapsed();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateElapsed();
    });
  }

  void _updateElapsed() {
    final provider = context.read<WorkoutProvider>();
    if (provider.activeWorkout != null) {
      setState(() {
        _elapsed = DateTime.now().difference(provider.activeWorkout!.startTime);
      });
    }
  }

  @override
  void dispose() {
    _durationTimer.cancel();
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
    final allExercises = provider.exercises;
    String searchQuery = '';

    showModalBottomSheet(
      context: screenContext,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetCtx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            final filtered = allExercises.where((e) {
              return e.name.toLowerCase().contains(searchQuery.toLowerCase()) ||
                  (e.category != null && e.category!.toLowerCase().contains(searchQuery.toLowerCase()));
            }).toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.75,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              expand: false,
              builder: (_, scrollController) {
                return Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.cardBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Add Exercise',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(bottomSheetCtx);
                              _showCreateNewExerciseDialog(screenContext);
                            },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Create New'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Search exercise...',
                          prefixIcon: Icon(Icons.search, color: AppTheme.textMuted),
                        ),
                        onChanged: (val) {
                          setModalState(() {
                            searchQuery = val;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollController,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final ex = filtered[index];
                            final isAdded = provider.activeExercises.any((e) => e.id == ex.id);

                            return ListTile(
                              title: Text(ex.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                [
                                  if (ex.category != null) ex.category,
                                  if (ex.machineSettings != null && ex.machineSettings!.isNotEmpty)
                                    '⚙️ ${ex.machineSettings}'
                                ].join(' • '),
                                style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                              ),
                              trailing: isAdded
                                  ? const Icon(Icons.check_circle, color: AppTheme.accentGreen)
                                  : const Icon(Icons.add_circle_outline, color: AppTheme.accentCyan),
                              onTap: () {
                                provider.addExerciseToActiveWorkout(ex);
                                Navigator.pop(bottomSheetCtx);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _showCreateNewExerciseDialog(BuildContext screenContext) {
    final nameCtrl = TextEditingController();
    final settingsCtrl = TextEditingController();
    String category = 'Legs';
    String? errorMessage;

    showDialog(
      context: screenContext,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.surfaceBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('New Exercise'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Exercise Name (e.g. Incline Press)',
                      labelText: 'Exercise Name *',
                      errorText: errorMessage,
                    ),
                    onChanged: (val) {
                      if (errorMessage != null) {
                        setDialogState(() => errorMessage = null);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: settingsCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Machine Settings (e.g. Seat 3 Knee 14.5)',
                      labelText: 'Machine Settings (Optional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Muscle Group'),
                    items: ['Legs', 'Chest', 'Back', 'Shoulders', 'Arms', 'Core', 'Cardio', 'General']
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (val) => category = val ?? 'General',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    setDialogState(() => errorMessage = 'Exercise name is required');
                    return;
                  }
                  final provider = screenContext.read<WorkoutProvider>();
                  final scaffoldMessenger = ScaffoldMessenger.of(screenContext);

                  try {
                    final ex = await provider.addExercise(
                      name,
                      machineSettings: settingsCtrl.text.trim(),
                      category: category,
                    );
                    provider.addExerciseToActiveWorkout(ex);
                    if (dialogCtx.mounted) {
                      Navigator.pop(dialogCtx);
                    }
                    if (screenContext.mounted) {
                      scaffoldMessenger.showSnackBar(
                        SnackBar(content: Text('Added "$name" to workout')),
                      );
                    }
                  } catch (e) {
                    setDialogState(() => errorMessage = 'Failed to create: $e');
                  }
                },
                child: const Text('Create & Add'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _finishWorkoutDialog(BuildContext context) {
    final provider = context.read<WorkoutProvider>();
    final workout = provider.activeWorkout;
    if (workout == null) return;

    final completedSets = workout.sets.where((s) => s.isCompleted).length;
    final totalVol = workout.totalVolume;
    final unit = provider.weightUnit;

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
            Text('Duration: ${_formatDuration(_elapsed)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Completed Sets: $completedSets sets'),
            const SizedBox(height: 4),
            Text('Total Volume: ${totalVol.toStringAsFixed(1)} $unit'),
            const SizedBox(height: 14),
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
            Text(
              _formatDuration(_elapsed),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.accentGreen,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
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
              if (val == 'discard') {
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
          Expanded(
            child: activeExercises.isEmpty
                ? Center(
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
                  )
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
}
