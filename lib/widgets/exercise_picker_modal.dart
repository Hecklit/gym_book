import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';

class ActiveWorkoutTimerText extends StatefulWidget {
  final DateTime startTime;
  final TextStyle? style;

  const ActiveWorkoutTimerText({
    super.key,
    required this.startTime,
    this.style,
  });

  @override
  State<ActiveWorkoutTimerText> createState() => _ActiveWorkoutTimerTextState();
}

class _ActiveWorkoutTimerTextState extends State<ActiveWorkoutTimerText> {
  Timer? _timer;
  late Duration _elapsed;

  @override
  void initState() {
    super.initState();
    _elapsed = DateTime.now().difference(widget.startTime);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsed = DateTime.now().difference(widget.startTime);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  @override
  Widget build(BuildContext context) {
    return Text(
      _formatDuration(_elapsed),
      style: widget.style ??
          const TextStyle(
            fontSize: 12,
            color: AppTheme.accentGreen,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
    );
  }
}

class ExercisePickerModal extends StatefulWidget {
  final List<String> alreadySelectedExerciseIds;
  final ValueChanged<Exercise> onExerciseSelected;

  const ExercisePickerModal({
    super.key,
    required this.alreadySelectedExerciseIds,
    required this.onExerciseSelected,
  });

  static Future<void> show({
    required BuildContext context,
    required List<String> alreadySelectedExerciseIds,
    required ValueChanged<Exercise> onExerciseSelected,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ExercisePickerModal(
        alreadySelectedExerciseIds: alreadySelectedExerciseIds,
        onExerciseSelected: onExerciseSelected,
      ),
    );
  }

  @override
  State<ExercisePickerModal> createState() => _ExercisePickerModalState();
}

class _ExercisePickerModalState extends State<ExercisePickerModal> {
  String _searchQuery = '';

  void _showCreateNewExerciseDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final settingsCtrl = TextEditingController();
    String category = 'Legs';
    String? errorMessage;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.surfaceBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.fitness_center, color: AppTheme.accentGreen, size: 20),
                SizedBox(width: 8),
                Text('Create Exercise'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                  final provider = context.read<WorkoutProvider>();
                  final messenger = ScaffoldMessenger.of(context);

                  try {
                    final ex = await provider.addExercise(
                      name,
                      machineSettings: settingsCtrl.text.trim(),
                      category: category,
                    );
                    if (dialogCtx.mounted) {
                      Navigator.pop(dialogCtx);
                    }
                    if (context.mounted) {
                      Navigator.pop(context); // Close picker bottom sheet
                    }
                    widget.onExerciseSelected(ex);
                    messenger.showSnackBar(
                      SnackBar(content: Text('Added "${ex.name}" to workout')),
                    );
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final allExercises = provider.exercises;

    final filtered = allExercises.where((e) {
      return e.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (e.category != null && e.category!.toLowerCase().contains(_searchQuery.toLowerCase()));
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
                    onPressed: () => _showCreateNewExerciseDialog(context),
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
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final ex = filtered[index];
                    final isAdded = widget.alreadySelectedExerciseIds.contains(ex.id);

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
                        Navigator.pop(context);
                        widget.onExerciseSelected(ex);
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
  }
}
