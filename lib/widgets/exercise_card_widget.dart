import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../models/workout_set.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import 'machine_settings_dialog.dart';
import 'numeric_stepper_field.dart';
import 'set_note_dialog.dart';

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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final unit = provider.weightUnit;
    final isReadOnly = provider.isExerciseReadOnly(exercise.id);

    final currentVolume = sets.fold<double>(0.0, (sum, s) => sum + (s.weight * s.reps));
    final previousVolume = previousSets != null && previousSets!.isNotEmpty
        ? previousSets!.fold<double>(0.0, (sum, s) => sum + (s.weight * s.reps))
        : null;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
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
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              exercise.name,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (isReadOnly) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.accentOrange.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppTheme.accentOrange.withValues(alpha: 0.4), width: 0.8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock, size: 10, color: AppTheme.accentOrange),
                                  SizedBox(width: 3),
                                  Text(
                                    'READ ONLY',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.accentOrange,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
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
                // Toggle Read-Only (Lock/Unlock) Button
                IconButton(
                  icon: Icon(
                    isReadOnly ? Icons.lock : Icons.lock_open_outlined,
                    size: 20,
                    color: isReadOnly ? AppTheme.accentOrange : AppTheme.textMuted,
                  ),
                  tooltip: isReadOnly ? 'Unlock exercise (Read-Only)' : 'Lock exercise (Make Read-Only)',
                  onPressed: () => provider.toggleExerciseReadOnly(exercise.id),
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
                              leading: Icon(
                                isReadOnly ? Icons.lock_open : Icons.lock,
                                color: isReadOnly ? AppTheme.accentCyan : AppTheme.accentOrange,
                              ),
                              title: Text(isReadOnly ? 'Unlock Exercise (Enable editing)' : 'Lock Exercise (Read-only)'),
                              onTap: () {
                                Navigator.pop(ctx);
                                provider.toggleExerciseReadOnly(exercise.id);
                              },
                            ),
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
              padding: EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Row(
                children: [
                  SizedBox(width: 16, child: Icon(Icons.drag_indicator, size: 14, color: AppTheme.textMuted)),
                  SizedBox(width: 2),
                  SizedBox(width: 24, child: Text('SET', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted), textAlign: TextAlign.center)),
                  SizedBox(width: 2),
                  SizedBox(width: 38, child: Text('PREV', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted), textAlign: TextAlign.center)),
                  SizedBox(width: 3),
                  Expanded(flex: 11, child: Text('WEIGHT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted), textAlign: TextAlign.center)),
                  SizedBox(width: 3),
                  Expanded(flex: 9, child: Text('REPS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted), textAlign: TextAlign.center)),
                  SizedBox(width: 3),
                  SizedBox(width: 30, child: Center(child: Icon(Icons.check, size: 15, color: AppTheme.textMuted))),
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
                if (isReadOnly) return;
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
                  isReadOnly: isReadOnly,
                  onNoteTap: () => SetNoteDialog.show(
                    context,
                    setOrder: set.setOrder,
                    initialNote: set.note,
                    onSave: (note) => provider.updateSet(set.id, note: note),
                  ),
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
                    onPressed: isReadOnly ? null : () => provider.addSetToActiveWorkout(exercise.id),
                    icon: Icon(isReadOnly ? Icons.lock_outline : Icons.add, size: 16),
                    label: Text(
                      isReadOnly ? 'Exercise Locked (Read-Only)' : 'Add Set',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      side: BorderSide(
                        color: isReadOnly ? AppTheme.cardBorder.withValues(alpha: 0.3) : AppTheme.cardBorder,
                      ),
                      foregroundColor: isReadOnly ? AppTheme.textMuted : null,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Exercise Volume Footer (Always 2 Lines)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.cardBorder.withValues(alpha: 0.6)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Line 1: Current / Expected Volume
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fitness_center, size: 13, color: AppTheme.textMuted),
                          SizedBox(width: 5),
                          Text(
                            'Current Volume (expected)',
                            style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                      Text(
                        '${_formatVolume(currentVolume)} $unit',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  // Line 2: Previous Volume & Progression
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Previous Volume',
                        style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                      ),
                      if (previousVolume != null && previousVolume > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${_formatVolume(previousVolume)} $unit',
                              style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondary),
                            ),
                            const SizedBox(width: 6),
                            _buildVolumeDeltaBadge(currentVolume, previousVolume),
                          ],
                        )
                      else
                        const Text(
                          '—',
                          style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _formatVolume(double volume) {
    if (volume % 1 == 0) {
      return volume.toInt().toString();
    }
    return volume.toStringAsFixed(1);
  }

  static Widget _buildVolumeDeltaBadge(double current, double prev) {
    final delta = current - prev;
    final percent = prev > 0 ? (delta / prev) * 100 : 0.0;
    final isPositive = delta > 0;
    final isNegative = delta < 0;

    final color = isPositive
        ? AppTheme.accentGreen
        : (isNegative ? Colors.orangeAccent : AppTheme.textMuted);

    final sign = isPositive ? '+' : '';
    final deltaStr = delta % 1 == 0 ? delta.toInt().toString() : delta.toStringAsFixed(1);
    final text = '$sign$deltaStr ($sign${percent.toStringAsFixed(1)}%)';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  final int setIndex;
  final WorkoutSet set;
  final WorkoutSet? prevSet;
  final String unit;
  final bool isReadOnly;
  final VoidCallback onNoteTap;
  final VoidCallback onDelete;

  const _SetRow({
    super.key,
    required this.setIndex,
    required this.set,
    this.prevSet,
    required this.unit,
    this.isReadOnly = false,
    required this.onNoteTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.read<WorkoutProvider>();
    final isCompleted = set.isCompleted;

    return Dismissible(
      key: Key(set.id),
      direction: isReadOnly ? DismissDirection.none : DismissDirection.endToStart,
      onDismissed: isReadOnly ? null : (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Colors.redAccent.withValues(alpha: 0.3),
        child: const Icon(Icons.delete, color: Colors.redAccent, size: 20),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
        decoration: BoxDecoration(
          color: isCompleted ? AppTheme.accentGreen.withValues(alpha: 0.08) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Row(
              children: [
                // Drag Handle
                if (isReadOnly)
                  const SizedBox(
                    width: 16,
                    height: 36,
                    child: Icon(Icons.drag_indicator, color: AppTheme.textMuted, size: 14),
                  )
                else
                  ReorderableDragStartListener(
                    index: setIndex,
                    child: const SizedBox(
                      width: 16,
                      height: 36,
                      child: Icon(Icons.drag_indicator, color: AppTheme.accentCyan, size: 14),
                    ),
                  ),
                const SizedBox(width: 2),
                // Set Number
                GestureDetector(
                  onTap: isReadOnly
                      ? null
                      : () {
                          provider.updateSet(set.id, isWarmup: !set.isWarmup);
                        },
                  child: SizedBox(
                    width: 24,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: set.isWarmup ? AppTheme.accentOrange.withValues(alpha: 0.2) : AppTheme.surfaceBg,
                        borderRadius: BorderRadius.circular(6),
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
                  ),
                ),

                const SizedBox(width: 2),

                // Previous Set info
                SizedBox(
                  width: 38,
                  child: Text(
                    prevSet != null
                        ? '${prevSet!.weight % 1 == 0 ? prevSet!.weight.toInt() : prevSet!.weight}x${prevSet!.reps}'
                        : '-',
                    style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                const SizedBox(width: 3),

                // Weight Input with - [num] +
                Expanded(
                  flex: 11,
                  child: WeightStepperField(
                    initialWeight: set.weight,
                    enabled: !isReadOnly,
                    onChanged: (w) => provider.updateSet(set.id, weight: w),
                  ),
                ),

                const SizedBox(width: 3),

                // Reps Input with - [num] +
                Expanded(
                  flex: 9,
                  child: RepsStepperField(
                    initialReps: set.reps,
                    enabled: !isReadOnly,
                    onChanged: (r) => provider.updateSet(set.id, reps: r),
                  ),
                ),

                const SizedBox(width: 3),

                // Checkmark / Complete Button
                SizedBox(
                  width: 30,
                  height: 30,
                  child: IconButton.filled(
                    onPressed: isReadOnly
                        ? null
                        : () {
                            provider.updateSet(set.id, isCompleted: !set.isCompleted);
                          },
                    style: IconButton.styleFrom(
                      backgroundColor: isCompleted
                          ? (isReadOnly ? AppTheme.accentGreen.withValues(alpha: 0.6) : AppTheme.accentGreen)
                          : (isReadOnly ? AppTheme.cardBg.withValues(alpha: 0.4) : AppTheme.cardBg),
                      foregroundColor: isCompleted ? Colors.black : AppTheme.textMuted,
                      padding: EdgeInsets.zero,
                    ),
                    icon: Icon(Icons.check, size: 15, color: isCompleted ? Colors.black : AppTheme.textMuted),
                  ),
                ),
              ],
            ),

            // Note tag if set has note or button to add note
            Row(
              children: [
                const SizedBox(width: 36),
                InkWell(
                  onTap: isReadOnly ? null : onNoteTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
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
                          set.note ?? (isReadOnly ? '' : 'add note'),
                          style: TextStyle(
                            fontSize: 10,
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
          ],
        ),
      ),
    );
  }
}
