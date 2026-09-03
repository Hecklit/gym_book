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
import '../widgets/workout_duration_dialog.dart';
import '../widgets/workout_focus_selector.dart';
import '../widgets/workout_set_editor.dart';

/// Screen allowing full editing of a completed workout session, its sets, timings, and focus.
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
  late String _selectedFocus;
  late List<WorkoutSet> _sets;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.workout.title ?? 'Workout');
    _startTime = widget.workout.startTime;
    _endTime = widget.workout.endTime;
    _selectedFocus = widget.workout.focus;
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

    final newDuration = await WorkoutDurationDialog.show(
      context: context,
      startTime: _startTime,
      initialDuration: currentDuration,
    );

    if (newDuration != null && mounted) {
      setState(() {
        _endTime = _startTime.add(newDuration);
      });
    }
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
      focus: _selectedFocus,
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final unit = provider.weightUnit;
    final exercisesMap = {for (var e in provider.exercises) e.id: e};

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
                const Text('Workout Focus', style: TextStyle(fontSize: 12, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                WorkoutFocusSelector(
                  selectedFocus: _selectedFocus,
                  onFocusChanged: (f) {
                    setState(() => _selectedFocus = f);
                  },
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

            return WorkoutSetEditor(
              key: ValueKey(exId),
              exercise: exercise,
              sets: exerciseSets,
              unit: unit,
              onReorder: (oldIndex, newIndex) => _reorderSets(exId, oldIndex, newIndex),
              onUpdateSet: _updateSet,
              onDeleteSet: _deleteSet,
              onAddSet: () => _addSet(exId),
              onRemoveExercise: () => _removeExercise(exId, exercise.name),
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
