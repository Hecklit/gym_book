import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';

class WorkoutEditScreen extends StatefulWidget {
  final Workout workout;

  const WorkoutEditScreen({super.key, required this.workout});

  @override
  State<WorkoutEditScreen> createState() => _WorkoutEditScreenState();
}

class _WorkoutEditScreenState extends State<WorkoutEditScreen> {
  final _uuid = const Uuid();
  late TextEditingController _titleController;
  late DateTime _startTime;
  DateTime? _endTime;
  late List<WorkoutSet> _sets;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.workout.title ?? 'Workout');
    _startTime = widget.workout.startTime;
    _endTime = widget.workout.endTime;
    _sets = List<WorkoutSet>.from(widget.workout.sets);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _reorderSets(String exerciseId, int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final exerciseSets = _sets.where((s) => s.exerciseId == exerciseId).toList();
      final otherSets = _sets.where((s) => s.exerciseId != exerciseId).toList();

      if (oldIndex < 0 || oldIndex >= exerciseSets.length || newIndex < 0 || newIndex >= exerciseSets.length) {
        return;
      }

      final moved = exerciseSets.removeAt(oldIndex);
      exerciseSets.insert(newIndex, moved);

      // Re-index setOrder to 1, 2, 3...
      final updatedExerciseSets = <WorkoutSet>[];
      for (int i = 0; i < exerciseSets.length; i++) {
        updatedExerciseSets.add(exerciseSets[i].copyWith(setOrder: i + 1));
      }

      _sets = [...otherSets, ...updatedExerciseSets];
    });
  }

  void _addSet(String exerciseId) {
    setState(() {
      final existing = _sets.where((s) => s.exerciseId == exerciseId).toList();
      final nextOrder = existing.length + 1;
      final defaultWeight = existing.isNotEmpty ? existing.last.weight : 20.0;
      final defaultReps = existing.isNotEmpty ? existing.last.reps : 10;

      _sets.add(WorkoutSet(
        id: _uuid.v4(),
        workoutId: widget.workout.id,
        exerciseId: exerciseId,
        setOrder: nextOrder,
        weight: defaultWeight,
        reps: defaultReps,
        isWarmup: false,
        isCompleted: true,
        createdAt: DateTime.now(),
      ));
    });
  }

  void _deleteSet(String setId) {
    setState(() {
      final setToRemove = _sets.firstWhere((s) => s.id == setId);
      final exerciseId = setToRemove.exerciseId;
      _sets.removeWhere((s) => s.id == setId);

      // Re-index remaining sets for this exercise
      final exerciseSets = _sets.where((s) => s.exerciseId == exerciseId).toList();
      final otherSets = _sets.where((s) => s.exerciseId != exerciseId).toList();
      final updated = <WorkoutSet>[];
      for (int i = 0; i < exerciseSets.length; i++) {
        updated.add(exerciseSets[i].copyWith(setOrder: i + 1));
      }
      _sets = [...otherSets, ...updated];
    });
  }

  void _updateSet(String setId, {double? weight, int? reps, bool? isWarmup, String? note}) {
    setState(() {
      _sets = _sets.map((s) {
        if (s.id == setId) {
          return s.copyWith(
            weight: weight ?? s.weight,
            reps: reps ?? s.reps,
            isWarmup: isWarmup ?? s.isWarmup,
            note: note,
          );
        }
        return s;
      }).toList();
    });
  }

  void _removeExercise(String exerciseId, String exerciseName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceBg,
        title: Text('Remove "$exerciseName"?'),
        content: const Text('All sets for this exercise will be removed from this workout.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _sets.removeWhere((s) => s.exerciseId == exerciseId);
              });
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  void _showAddExerciseModal(BuildContext context) {
    final provider = context.read<WorkoutProvider>();
    final allExercises = provider.exercises;
    String searchQuery = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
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
                      const Text(
                        'Add Exercise to Workout',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Search exercises...',
                          prefixIcon: Icon(Icons.search, color: AppTheme.textMuted),
                        ),
                        onChanged: (val) => setModalState(() => searchQuery = val),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView.separated(
                          controller: scrollController,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final ex = filtered[index];
                            final alreadyAdded = _sets.any((s) => s.exerciseId == ex.id);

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
                              trailing: alreadyAdded
                                  ? const Icon(Icons.check, color: AppTheme.accentGreen)
                                  : const Icon(Icons.add_circle_outline, color: AppTheme.accentCyan),
                              onTap: () {
                                _addSet(ex.id);
                                Navigator.pop(sheetCtx);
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

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _startTime,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startTime),
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _startTime = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
      if (_endTime != null) {
        final duration = widget.workout.endTime!.difference(widget.workout.startTime);
        _endTime = _startTime.add(duration);
      }
    });
  }

  Future<void> _saveWorkout() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    final provider = context.read<WorkoutProvider>();
    final updated = widget.workout.copyWith(
      title: _titleController.text.trim().isEmpty ? 'Workout' : _titleController.text.trim(),
      startTime: _startTime,
      endTime: _endTime,
      sets: _sets,
    );

    await provider.updateExistingWorkout(updated);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workout updated successfully!')),
      );
      Navigator.pop(context, updated);
    }
  }

  void _showSetNoteDialog(WorkoutSet set) {
    final controller = TextEditingController(text: set.note ?? '');
    final quickNotes = ['but not full ROM', 'drop set', 'to failure', 'assisted', 'PR!', 'slow tempo'];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Set ${set.setOrder} Note'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'e.g. but not full ROM'),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: quickNotes.map((q) {
                return ActionChip(
                  label: Text(q),
                  onPressed: () => controller.text = q,
                  backgroundColor: AppTheme.cardBg,
                  labelStyle: const TextStyle(fontSize: 11, color: AppTheme.accentCyan),
                );
              }).toList(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              _updateSet(
                set.id,
                note: controller.text.trim().isEmpty ? null : controller.text.trim(),
              );
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final unit = provider.weightUnit;
    final exercisesMap = {for (var e in provider.exercises) e.id: e};

    // Identify distinct exercise IDs in the order they appear
    final exerciseIds = <String>[];
    for (final s in _sets) {
      if (!exerciseIds.contains(s.exerciseId)) {
        exerciseIds.add(s.exerciseId);
      }
    }

    final dateStr = DateFormat('EEE, d MMM yyyy • HH:mm').format(_startTime);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Workout'),
        actions: [
          TextButton.icon(
            key: const ValueKey('save_workout_edit_button'),
            onPressed: _isSaving ? null : _saveWorkout,
            icon: const Icon(Icons.check, color: AppTheme.accentGreen, size: 20),
            label: const Text('Save', style: TextStyle(color: AppTheme.accentGreen, fontWeight: FontWeight.bold)),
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
          child: ElevatedButton.icon(
            onPressed: _isSaving ? null : _saveWorkout,
            icon: _isSaving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined, size: 20),
            label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentGreen,
              foregroundColor: Colors.black,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Workout Metadata Header Card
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
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Workout Title',
                    isDense: true,
                  ),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickDateTime,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 16, color: AppTheme.accentCyan),
                            const SizedBox(width: 8),
                            Text(dateStr, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          ],
                        ),
                        const Icon(Icons.edit, size: 16, color: AppTheme.textMuted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Exercise blocks
          ...exerciseIds.map((exId) {
            final exercise = exercisesMap[exId] ?? Exercise(id: exId, name: 'Exercise', createdAt: DateTime.now());
            final exerciseSets = _sets.where((s) => s.exerciseId == exId).toList();

            return Card(
              margin: const EdgeInsets.only(bottom: 14),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Exercise Title Row
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                exercise.name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              if (exercise.machineSettings != null && exercise.machineSettings!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '⚙️ ${exercise.machineSettings!}',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.accentCyan, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                          tooltip: 'Remove Exercise',
                          onPressed: () => _removeExercise(exId, exercise.name),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),
                    const Divider(height: 1),
                    const SizedBox(height: 8),

                    // Table Header
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        children: [
                          const SizedBox(width: 28, child: Icon(Icons.drag_indicator, size: 16, color: AppTheme.textMuted)),
                          const SizedBox(width: 32, child: Text('SET', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted))),
                          Expanded(flex: 3, child: Text('WEIGHT ($unit)', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted))),
                          const SizedBox(width: 8),
                          const Expanded(flex: 2, child: Text('REPS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted))),
                          const SizedBox(width: 36),
                        ],
                      ),
                    ),

                    // Reorderable list of sets
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: exerciseSets.length,
                      onReorder: (oldIndex, newIndex) => _reorderSets(exId, oldIndex, newIndex),
                      itemBuilder: (context, index) {
                        final set = exerciseSets[index];

                        return Container(
                          key: ValueKey(set.id),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  // Drag Handle to reorder
                                  ReorderableDragStartListener(
                                    index: index,
                                    child: const SizedBox(
                                      width: 28,
                                      height: 36,
                                      child: Icon(Icons.drag_indicator, color: AppTheme.accentCyan, size: 20),
                                    ),
                                  ),

                                  // Set Number Badge (Tap to toggle warmup)
                                  GestureDetector(
                                    onTap: () => _updateSet(set.id, isWarmup: !set.isWarmup),
                                    child: SizedBox(
                                      width: 32,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 4),
                                        decoration: BoxDecoration(
                                          color: set.isWarmup ? AppTheme.accentOrange.withValues(alpha: 0.2) : AppTheme.cardBg,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Center(
                                          child: Text(
                                            set.isWarmup ? 'W' : '${set.setOrder}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: set.isWarmup ? AppTheme.accentOrange : AppTheme.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  const SizedBox(width: 6),

                                  // Weight input with quick steppers
                                  Expanded(
                                    flex: 3,
                                    child: _EditableWeightField(
                                      initialWeight: set.weight,
                                      onChanged: (w) => _updateSet(set.id, weight: w),
                                    ),
                                  ),

                                  const SizedBox(width: 6),

                                  // Reps input with quick steppers
                                  Expanded(
                                    flex: 2,
                                    child: _EditableRepsField(
                                      initialReps: set.reps,
                                      onChanged: (r) => _updateSet(set.id, reps: r),
                                    ),
                                  ),

                                  // Delete Set Button
                                  SizedBox(
                                    width: 36,
                                    child: IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                      tooltip: 'Delete Set',
                                      onPressed: () => _deleteSet(set.id),
                                    ),
                                  ),
                                ],
                              ),

                              // Note chip
                              Padding(
                                padding: const EdgeInsets.only(left: 32, bottom: 4),
                                child: InkWell(
                                  onTap: () => _showSetNoteDialog(set),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        set.note != null ? Icons.chat_bubble : Icons.add_comment_outlined,
                                        size: 11,
                                        color: set.note != null ? AppTheme.accentOrange : AppTheme.textMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        set.note ?? 'add note',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: set.note != null ? AppTheme.accentOrange : AppTheme.textMuted,
                                          fontStyle: set.note != null ? FontStyle.normal : FontStyle.italic,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 8),

                    // Add Set button for this exercise
                    OutlinedButton.icon(
                      onPressed: () => _addSet(exId),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add Set', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(38),
                        side: const BorderSide(color: AppTheme.cardBorder),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),

          const SizedBox(height: 8),

          // Add Exercise Button
          OutlinedButton.icon(
            onPressed: () => _showAddExerciseModal(context),
            icon: const Icon(Icons.add_circle_outline, size: 18, color: AppTheme.accentCyan),
            label: const Text('Add Exercise to Workout', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.accentCyan)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              side: const BorderSide(color: AppTheme.accentCyan),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class _EditableWeightField extends StatefulWidget {
  final double initialWeight;
  final ValueChanged<double> onChanged;

  const _EditableWeightField({required this.initialWeight, required this.onChanged});

  @override
  State<_EditableWeightField> createState() => _EditableWeightFieldState();
}

class _EditableWeightFieldState extends State<_EditableWeightField> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialWeight % 1 == 0 ? widget.initialWeight.toInt().toString() : widget.initialWeight.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant _EditableWeightField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialWeight != widget.initialWeight) {
      final text = widget.initialWeight % 1 == 0 ? widget.initialWeight.toInt().toString() : widget.initialWeight.toString();
      if (_controller.text != text) {
        _controller.text = text;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _adjust(double delta) {
    final cur = double.tryParse(_controller.text) ?? widget.initialWeight;
    final next = (cur + delta).clamp(0.0, 999.0);
    final text = next % 1 == 0 ? next.toInt().toString() : next.toString();
    _controller.text = text;
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              isDense: true,
            ),
            onChanged: (val) {
              final parsed = double.tryParse(val);
              if (parsed != null) widget.onChanged(parsed);
            },
          ),
        ),
        const SizedBox(width: 2),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => _adjust(2.5),
              child: const Icon(Icons.arrow_drop_up, size: 18, color: AppTheme.accentCyan),
            ),
            InkWell(
              onTap: () => _adjust(-2.5),
              child: const Icon(Icons.arrow_drop_down, size: 18, color: AppTheme.accentCyan),
            ),
          ],
        ),
      ],
    );
  }
}

class _EditableRepsField extends StatefulWidget {
  final int initialReps;
  final ValueChanged<int> onChanged;

  const _EditableRepsField({required this.initialReps, required this.onChanged});

  @override
  State<_EditableRepsField> createState() => _EditableRepsFieldState();
}

class _EditableRepsFieldState extends State<_EditableRepsField> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialReps.toString());
  }

  @override
  void didUpdateWidget(covariant _EditableRepsField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialReps != widget.initialReps) {
      if (_controller.text != widget.initialReps.toString()) {
        _controller.text = widget.initialReps.toString();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _adjust(int delta) {
    final cur = int.tryParse(_controller.text) ?? widget.initialReps;
    final next = (cur + delta).clamp(0, 999);
    _controller.text = next.toString();
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              isDense: true,
            ),
            onChanged: (val) {
              final parsed = int.tryParse(val);
              if (parsed != null) widget.onChanged(parsed);
            },
          ),
        ),
        const SizedBox(width: 2),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () => _adjust(1),
              child: const Icon(Icons.arrow_drop_up, size: 18, color: AppTheme.accentCyan),
            ),
            InkWell(
              onTap: () => _adjust(-1),
              child: const Icon(Icons.arrow_drop_down, size: 18, color: AppTheme.accentCyan),
            ),
          ],
        ),
      ],
    );
  }
}
