import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/exercise_picker_modal.dart';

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
    final alreadyAdded = _sets.map((s) => s.exerciseId).toSet().toList();
    ExercisePickerModal.show(
      context: context,
      alreadySelectedExerciseIds: alreadyAdded,
      onExerciseSelected: (ex) {
        _addSet(ex.id);
      },
    );
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes;
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0) {
      return m > 0 ? '${h}h ${m}min' : '${h}h';
    }
    return '${m}min';
  }

  Future<void> _editDuration() async {
    final currentDuration = _endTime != null
        ? _endTime!.difference(_startTime)
        : (widget.workout.endTime != null
            ? widget.workout.endTime!.difference(widget.workout.startTime)
            : const Duration(minutes: 60));

    final initialHours = currentDuration.inHours.clamp(0, 23);
    final initialMinutes = (currentDuration.inMinutes % 60).clamp(0, 59);

    final hoursCtrl = TextEditingController(text: initialHours.toString());
    final minsCtrl = TextEditingController(text: initialMinutes.toString());

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final h = int.tryParse(hoursCtrl.text) ?? 0;
          final m = int.tryParse(minsCtrl.text) ?? 0;
          final totalMins = (h * 60 + m).clamp(1, 1440);
          final previewEnd = _startTime.add(Duration(minutes: totalMins));
          final timeFmt = DateFormat('HH:mm');

          return AlertDialog(
            backgroundColor: AppTheme.surfaceBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.timer_outlined, color: AppTheme.accentGreen, size: 22),
                SizedBox(width: 8),
                Expanded(child: Text('Edit Workout Duration')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Specify the workout duration:',
                    style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      // Hours Input
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Hours', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                            const SizedBox(height: 4),
                            TextField(
                              key: const ValueKey('edit_duration_hours_input'),
                              controller: hoursCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              decoration: const InputDecoration(
                                suffixText: 'h',
                                contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                              ),
                              onChanged: (_) => setDialogState(() {}),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Minutes Input
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Minutes', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                            const SizedBox(height: 4),
                            TextField(
                              key: const ValueKey('edit_duration_minutes_input'),
                              controller: minsCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              decoration: const InputDecoration(
                                suffixText: 'min',
                                contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                              ),
                              onChanged: (_) => setDialogState(() {}),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Quick Presets', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      (h: 0, m: 30, label: '30m'),
                      (h: 0, m: 45, label: '45m'),
                      (h: 1, m: 0, label: '1h'),
                      (h: 1, m: 15, label: '1h 15m'),
                      (h: 1, m: 30, label: '1h 30m'),
                      (h: 1, m: 45, label: '1h 45m'),
                      (h: 2, m: 0, label: '2h'),
                    ].map((preset) {
                      final isSelected = h == preset.h && m == preset.m;
                      return ActionChip(
                        label: Text(preset.label),
                        backgroundColor: isSelected ? AppTheme.accentGreen.withValues(alpha: 0.2) : AppTheme.cardBg,
                        side: BorderSide(color: isSelected ? AppTheme.accentGreen : AppTheme.cardBorder),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: isSelected ? AppTheme.accentGreen : AppTheme.textSecondary,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onPressed: () {
                          hoursCtrl.text = preset.h.toString();
                          minsCtrl.text = preset.m.toString();
                          setDialogState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Session: ${timeFmt.format(_startTime)} ➔ ${timeFmt.format(previewEnd)} ($totalMins min)',
                      style: const TextStyle(fontSize: 12, color: AppTheme.accentCyan, fontWeight: FontWeight.w600),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
              ),
              ElevatedButton(
                key: const ValueKey('apply_duration_button'),
                onPressed: () {
                  final finalH = int.tryParse(hoursCtrl.text) ?? 0;
                  final finalM = int.tryParse(minsCtrl.text) ?? 0;
                  final totalDuration = Duration(hours: finalH, minutes: finalM);
                  setState(() {
                    _endTime = _startTime.add(totalDuration);
                  });
                  Navigator.pop(dialogCtx);
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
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

    final currentDuration = _endTime != null
        ? _endTime!.difference(_startTime)
        : (widget.workout.endTime != null
            ? widget.workout.endTime!.difference(widget.workout.startTime)
            : const Duration(minutes: 60));

    setState(() {
      _startTime = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
      _endTime = _startTime.add(currentDuration);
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
    final currentDuration = _endTime != null
        ? _endTime!.difference(_startTime)
        : (widget.workout.endTime != null
            ? widget.workout.endTime!.difference(widget.workout.startTime)
            : const Duration(minutes: 60));
    final durationStr = _formatDuration(currentDuration);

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
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 16, color: AppTheme.accentCyan),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  dateStr,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.edit, size: 16, color: AppTheme.textMuted),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  key: const ValueKey('edit_workout_duration_tile'),
                  onTap: _editDuration,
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
                        Expanded(
                          child: Row(
                            children: [
                              const Icon(Icons.timer_outlined, size: 16, color: AppTheme.accentGreen),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Duration: $durationStr${_endTime != null ? " (ends ${DateFormat('HH:mm').format(_endTime!)})" : ""}',
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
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
