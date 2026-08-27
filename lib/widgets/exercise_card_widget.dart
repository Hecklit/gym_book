import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../models/workout_set.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import 'machine_settings_dialog.dart';

class ExerciseCardWidget extends StatelessWidget {
  final Exercise exercise;
  final List<WorkoutSet> sets;
  final List<WorkoutSet>? previousSets;

  const ExerciseCardWidget({
    super.key,
    required this.exercise,
    required this.sets,
    this.previousSets,
  });

  void _showSetNoteDialog(BuildContext context, WorkoutSet set) {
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
              decoration: const InputDecoration(
                hintText: 'e.g. but not full ROM',
              ),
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
              context.read<WorkoutProvider>().updateSet(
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

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Exercise Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Machine Settings Chip
                      InkWell(
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => MachineSettingsDialog(exercise: exercise),
                        ),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: exercise.machineSettings != null && exercise.machineSettings!.isNotEmpty
                                ? AppTheme.accentCyan.withValues(alpha: 0.15)
                                : AppTheme.cardBorder.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: exercise.machineSettings != null && exercise.machineSettings!.isNotEmpty
                                  ? AppTheme.accentCyan.withValues(alpha: 0.4)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.tune,
                                size: 12,
                                color: exercise.machineSettings != null && exercise.machineSettings!.isNotEmpty
                                    ? AppTheme.accentCyan
                                    : AppTheme.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  exercise.machineSettings != null && exercise.machineSettings!.isNotEmpty
                                      ? exercise.machineSettings!
                                      : 'Set machine pin/seat',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: exercise.machineSettings != null && exercise.machineSettings!.isNotEmpty
                                        ? AppTheme.accentCyan
                                        : AppTheme.textMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.more_vert, size: 20, color: AppTheme.textMuted),
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      backgroundColor: AppTheme.surfaceBg,
                      builder: (ctx) => SafeArea(
                        child: Wrap(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.tune, color: AppTheme.accentCyan),
                              title: const Text('Edit Machine Settings'),
                              onTap: () {
                                Navigator.pop(ctx);
                                showDialog(
                                  context: context,
                                  builder: (_) => MachineSettingsDialog(exercise: exercise),
                                );
                              },
                            ),
                            ListTile(
                              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                              title: const Text('Remove from Workout'),
                              onTap: () {
                                Navigator.pop(ctx);
                                provider.removeExerciseFromActiveWorkout(exercise.id);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),

            // Previous Workout Summary (if available)
            if (previousSets != null && previousSets!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.history, size: 14, color: AppTheme.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Last: ${previousSets!.map((s) => '${s.weight % 1 == 0 ? s.weight.toInt() : s.weight}x${s.reps}${s.note != null ? " (${s.note})" : ""}').join(', ')}',
                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Table Header
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  SizedBox(width: 24, child: Icon(Icons.drag_indicator, size: 16, color: AppTheme.textMuted)),
                  SizedBox(width: 32, child: Text('SET', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted))),
                  SizedBox(width: 56, child: Text('PREV', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted))),
                  Expanded(flex: 3, child: Text('WEIGHT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted))),
                  SizedBox(width: 8),
                  Expanded(flex: 2, child: Text('REPS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted))),
                  SizedBox(width: 36, child: Center(child: Icon(Icons.check, size: 16, color: AppTheme.textMuted))),
                ],
              ),
            ),
            const Divider(height: 8),

            // Reorderable Set Rows
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: sets.length,
              onReorder: (oldIndex, newIndex) {
                provider.reorderActiveWorkoutSets(exercise.id, oldIndex, newIndex);
              },
              itemBuilder: (context, index) {
                final set = sets[index];
                final prevSet = previousSets != null && index < previousSets!.length ? previousSets![index] : null;

                return _SetRow(
                  key: ValueKey(set.id),
                  setIndex: index,
                  set: set,
                  prevSet: prevSet,
                  unit: unit,
                  onNoteTap: () => _showSetNoteDialog(context, set),
                  onDelete: () => provider.deleteSet(set.id),
                );
              },
            ),

            const SizedBox(height: 8),

            // Add Set Button
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => provider.addSetToActiveWorkout(exercise.id),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Add Set', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      side: const BorderSide(color: AppTheme.cardBorder),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SetRow extends StatefulWidget {
  final int setIndex;
  final WorkoutSet set;
  final WorkoutSet? prevSet;
  final String unit;
  final VoidCallback onNoteTap;
  final VoidCallback onDelete;

  const _SetRow({
    super.key,
    required this.setIndex,
    required this.set,
    this.prevSet,
    required this.unit,
    required this.onNoteTap,
    required this.onDelete,
  });

  @override
  State<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends State<_SetRow> {
  late TextEditingController _weightController;
  late TextEditingController _repsController;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(
      text: widget.set.weight % 1 == 0 ? widget.set.weight.toInt().toString() : widget.set.weight.toString(),
    );
    _repsController = TextEditingController(text: widget.set.reps.toString());
  }

  @override
  void didUpdateWidget(covariant _SetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.set.weight != widget.set.weight) {
      final text = widget.set.weight % 1 == 0 ? widget.set.weight.toInt().toString() : widget.set.weight.toString();
      if (_weightController.text != text) {
        _weightController.text = text;
      }
    }
    if (oldWidget.set.reps != widget.set.reps) {
      if (_repsController.text != widget.set.reps.toString()) {
        _repsController.text = widget.set.reps.toString();
      }
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    super.dispose();
  }

  void _adjustWeight(double delta) {
    final current = double.tryParse(_weightController.text) ?? widget.set.weight;
    final next = (current + delta).clamp(0.0, 999.0);
    final text = next % 1 == 0 ? next.toInt().toString() : next.toString();
    _weightController.text = text;
    context.read<WorkoutProvider>().updateSet(widget.set.id, weight: next);
  }

  void _adjustReps(int delta) {
    final current = int.tryParse(_repsController.text) ?? widget.set.reps;
    final next = (current + delta).clamp(0, 999);
    _repsController.text = next.toString();
    context.read<WorkoutProvider>().updateSet(widget.set.id, reps: next);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<WorkoutProvider>();
    final isCompleted = widget.set.isCompleted;

    return Dismissible(
      key: Key(widget.set.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => widget.onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Colors.redAccent.withValues(alpha: 0.3),
        child: const Icon(Icons.delete, color: Colors.redAccent, size: 20),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          color: isCompleted ? AppTheme.accentGreen.withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Row(
              children: [
                // Drag Handle
                ReorderableDragStartListener(
                  index: widget.setIndex,
                  child: const SizedBox(
                    width: 24,
                    height: 36,
                    child: Icon(Icons.drag_indicator, color: AppTheme.accentCyan, size: 18),
                  ),
                ),
                // Set Number
                GestureDetector(
                  onTap: () {
                    provider.updateSet(widget.set.id, isWarmup: !widget.set.isWarmup);
                  },
                  child: SizedBox(
                    width: 32,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: widget.set.isWarmup ? AppTheme.accentOrange.withValues(alpha: 0.2) : AppTheme.surfaceBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          widget.set.isWarmup ? 'W' : '${widget.set.setOrder}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: widget.set.isWarmup ? AppTheme.accentOrange : AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 4),

                // Previous Set info
                SizedBox(
                  width: 56,
                  child: Text(
                    widget.prevSet != null
                        ? '${widget.prevSet!.weight % 1 == 0 ? widget.prevSet!.weight.toInt() : widget.prevSet!.weight}x${widget.prevSet!.reps}'
                        : '-',
                    style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                    maxLines: 1,
                  ),
                ),

                // Weight Input
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _weightController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            final w = double.tryParse(val);
                            if (w != null) {
                              provider.updateSet(widget.set.id, weight: w);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 2),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () => _adjustWeight(2.5),
                            child: const Icon(Icons.arrow_drop_up, size: 18, color: AppTheme.accentCyan),
                          ),
                          InkWell(
                            onTap: () => _adjustWeight(-2.5),
                            child: const Icon(Icons.arrow_drop_down, size: 18, color: AppTheme.accentCyan),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),

                // Reps Input
                Expanded(
                  flex: 2,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _repsController,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            final r = int.tryParse(val);
                            if (r != null) {
                              provider.updateSet(widget.set.id, reps: r);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 2),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () => _adjustReps(1),
                            child: const Icon(Icons.arrow_drop_up, size: 18, color: AppTheme.accentCyan),
                          ),
                          InkWell(
                            onTap: () => _adjustReps(-1),
                            child: const Icon(Icons.arrow_drop_down, size: 18, color: AppTheme.accentCyan),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 6),

                // Checkmark / Complete Button
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton.filled(
                    onPressed: () {
                      provider.updateSet(widget.set.id, isCompleted: !widget.set.isCompleted);
                    },
                    style: IconButton.styleFrom(
                      backgroundColor: isCompleted ? AppTheme.accentGreen : AppTheme.cardBg,
                      foregroundColor: isCompleted ? Colors.black : AppTheme.textMuted,
                      padding: EdgeInsets.zero,
                    ),
                    icon: Icon(Icons.check, size: 18, color: isCompleted ? Colors.black : AppTheme.textMuted),
                  ),
                ),
              ],
            ),

            // Note tag if set has note or button to add note
            Row(
              children: [
                const SizedBox(width: 36),
                InkWell(
                  onTap: widget.onNoteTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.set.note != null ? Icons.chat_bubble : Icons.add_comment_outlined,
                          size: 11,
                          color: widget.set.note != null ? AppTheme.accentOrange : AppTheme.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.set.note ?? 'add note',
                          style: TextStyle(
                            fontSize: 10,
                            color: widget.set.note != null ? AppTheme.accentOrange : AppTheme.textMuted,
                            fontStyle: widget.set.note != null ? FontStyle.normal : FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
