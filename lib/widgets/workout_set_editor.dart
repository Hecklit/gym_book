import 'package:flutter/material.dart';
import '../models/exercise.dart';
import '../models/workout_set.dart';
import '../theme/app_theme.dart';
import 'numeric_stepper_field.dart';
import 'set_note_dialog.dart';

/// Modular card for editing an exercise and its sets within WorkoutEditScreen.
class WorkoutSetEditor extends StatelessWidget {
  final Exercise exercise;
  final List<WorkoutSet> sets;
  final String unit;
  final Function(int oldIndex, int newIndex) onReorder;
  final Function(String setId, {double? weight, int? reps, bool? isWarmup, String? note}) onUpdateSet;
  final Function(String setId) onDeleteSet;
  final VoidCallback onAddSet;
  final VoidCallback onRemoveExercise;

  const WorkoutSetEditor({
    super.key,
    required this.exercise,
    required this.sets,
    required this.unit,
    required this.onReorder,
    required this.onUpdateSet,
    required this.onDeleteSet,
    required this.onAddSet,
    required this.onRemoveExercise,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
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
                  onPressed: onRemoveExercise,
                ),
              ],
            ),

            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),

            // Table Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Row(
                children: [
                  const SizedBox(width: 16, child: Icon(Icons.drag_indicator, size: 14, color: AppTheme.textMuted)),
                  const SizedBox(width: 2),
                  const SizedBox(width: 24, child: Text('SET', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted), textAlign: TextAlign.center)),
                  const SizedBox(width: 3),
                  Expanded(flex: 11, child: Text('WEIGHT ($unit)', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted), textAlign: TextAlign.center)),
                  const SizedBox(width: 3),
                  const Expanded(flex: 9, child: Text('REPS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted), textAlign: TextAlign.center)),
                  const SizedBox(width: 3),
                  const SizedBox(width: 30),
                ],
              ),
            ),

            // Reorderable list of sets
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: sets.length,
              onReorder: onReorder,
              itemBuilder: (context, index) {
                final set = sets[index];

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
                              width: 16,
                              height: 36,
                              child: Icon(Icons.drag_indicator, color: AppTheme.accentCyan, size: 14),
                            ),
                          ),
                          const SizedBox(width: 2),

                          // Set Number Badge (Tap to toggle warmup)
                          GestureDetector(
                            onTap: () => onUpdateSet(set.id, isWarmup: !set.isWarmup),
                            child: SizedBox(
                              width: 24,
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
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: set.isWarmup ? AppTheme.accentOrange : AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(width: 3),

                          // Weight input with quick steppers
                          Expanded(
                            flex: 11,
                            child: WeightStepperField(
                              initialWeight: set.weight,
                              onChanged: (w) => onUpdateSet(set.id, weight: w),
                            ),
                          ),

                          const SizedBox(width: 3),

                          // Reps input with quick steppers
                          Expanded(
                            flex: 9,
                            child: RepsStepperField(
                              initialReps: set.reps,
                              onChanged: (r) => onUpdateSet(set.id, reps: r),
                            ),
                          ),

                          const SizedBox(width: 3),

                          // Delete Set Button
                          SizedBox(
                            width: 30,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                              tooltip: 'Delete Set',
                              onPressed: () => onDeleteSet(set.id),
                            ),
                          ),
                        ],
                      ),

                      // Note chip
                      Padding(
                        padding: const EdgeInsets.only(left: 32, bottom: 4),
                        child: InkWell(
                          onTap: () => SetNoteDialog.show(
                            context,
                            setOrder: set.setOrder,
                            initialNote: set.note,
                            onSave: (note) => onUpdateSet(set.id, note: note),
                          ),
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
              onPressed: onAddSet,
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
  }
}
