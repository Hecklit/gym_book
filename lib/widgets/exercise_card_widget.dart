import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../domain/progression_calculator.dart';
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
  final ExercisePRTargets? prTargets;

  const ExerciseCardWidget({
    super.key,
    required this.exercise,
    required this.sets,
    this.previousSets,
    this.prTargets,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final unit = provider.weightUnit;
    final isReadOnly = provider.isExerciseReadOnly(exercise.id);

    final activeTargets = prTargets ?? provider.getPRTargets(exercise.id);
    final recordStatus = provider.exerciseRecordStatuses.where((s) => s.exercise.id == exercise.id).firstOrNull;
    final oldestMetric = recordStatus?.oldestMetric ?? activeTargets?.oldestPRMetric;
    final presets = provider.getExercisePresets(exercise.id);
    final selectedPreset = provider.getSelectedPreset(exercise.id);

    final currentVolume = ProgressionCalculator.computeEffectiveWorkoutSetsVolume(sets);
    final previousVolume = previousSets != null && previousSets!.isNotEmpty
        ? ProgressionCalculator.computeEffectiveWorkoutSetsVolume(previousSets!)
        : activeTargets?.lastWorkoutVolume?.value;

    final totalReps = sets.fold<int>(0, (sum, s) => sum + s.reps);
    final workingSetsCount = sets.where((s) => !s.isWarmup).length;
    final isAtOrAboveSetCap = workingSetsCount >= 5;

    final currentMaxWeight = sets.fold<double>(0.0, (maxW, s) => s.weight > maxW ? s.weight : maxW);
    final previousMaxWeight = previousSets != null && previousSets!.isNotEmpty
        ? previousSets!.fold<double>(0.0, (maxW, s) => s.weight > maxW ? s.weight : maxW)
        : activeTargets?.lastMaxWeight?.value;

    final currentMaxSetVol = sets.fold<double>(0.0, (maxV, s) => (s.weight * s.reps) > maxV ? (s.weight * s.reps) : maxV);
    final previousMaxSetVol = previousSets != null && previousSets!.isNotEmpty
        ? previousSets!.fold<double>(0.0, (maxV, s) => (s.weight * s.reps) > maxV ? (s.weight * s.reps) : maxV)
        : activeTargets?.lastMaxSetVolume?.value;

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



            if (presets != null && presets.isNotEmpty) ...[
              const SizedBox(height: 10),
              _buildPresetSelector(context, provider, presets, selectedPreset, oldestMetric, isReadOnly),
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
                  onDelete: () => _handleDeleteSet(context, provider, set, index),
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
                    icon: Icon(
                      isReadOnly
                          ? Icons.lock_outline
                          : (isAtOrAboveSetCap ? Icons.warning_amber_rounded : Icons.add),
                      size: 16,
                    ),
                    label: Text(
                      isReadOnly
                          ? 'Exercise Locked (Read-Only)'
                          : (isAtOrAboveSetCap
                              ? 'Add Extra Set (5+ — diminishing returns)'
                              : 'Add Set'),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      side: BorderSide(
                        color: isReadOnly
                            ? AppTheme.cardBorder.withValues(alpha: 0.3)
                            : (isAtOrAboveSetCap
                                ? AppTheme.accentOrange.withValues(alpha: 0.7)
                                : AppTheme.cardBorder),
                      ),
                      foregroundColor: isReadOnly
                          ? AppTheme.textMuted
                          : (isAtOrAboveSetCap ? AppTheme.accentOrange : null),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Exercise Performance & Progression Summary Container
            Container(
              key: const ValueKey('exercise_performance_summary_container'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.surfaceBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.cardBorder.withValues(alpha: 0.6)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title row with Working Sets counter & Total Reps
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.fitness_center, size: 13, color: AppTheme.textMuted),
                            SizedBox(width: 5),
                            Text(
                              'Workout Progression',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondary,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              key: const ValueKey('exercise_working_sets_counter'),
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: (workingSetsCount > 5
                                        ? Colors.redAccent
                                        : (isAtOrAboveSetCap ? AppTheme.accentOrange : AppTheme.cardBorder))
                                    .withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: (workingSetsCount > 5
                                          ? Colors.redAccent
                                          : (isAtOrAboveSetCap ? AppTheme.accentOrange : AppTheme.textMuted))
                                      .withValues(alpha: 0.45),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                'Sets: $workingSetsCount/5',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: workingSetsCount > 5
                                      ? Colors.redAccent
                                      : (isAtOrAboveSetCap ? AppTheme.accentOrange : AppTheme.textSecondary),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.accentCyan.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: AppTheme.accentCyan.withValues(alpha: 0.4), width: 0.8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.repeat, size: 11, color: AppTheme.accentCyan),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Total Reps: $totalReps',
                                    key: const ValueKey('exercise_total_reps_counter'),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.accentCyan,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Column Headers
                  const Row(
                    children: [
                      Expanded(
                        flex: 8,
                        child: Text(
                          'METRIC',
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                        ),
                      ),
                      Expanded(
                        flex: 8,
                        child: Text(
                          'CURRENT',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          'PREVIOUS',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                        ),
                      ),
                      Expanded(
                        flex: 10,
                        child: Text(
                          '6M MAX',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Divider(height: 1, color: AppTheme.cardBorder.withValues(alpha: 0.5)),
                  const SizedBox(height: 6),

                  // 1. Volume Row
                  _buildMetricComparisonRow(
                    metricName: 'Volume',
                    current: currentVolume,
                    prev: previousVolume,
                    sixMRecord: activeTargets?.sixMonthMaxWorkoutVolume,
                    unit: unit,
                    isOldestPR: oldestMetric == 'volume',
                  ),
                  const SizedBox(height: 6),

                  // 2. Max Weight Row
                  _buildMetricComparisonRow(
                    metricName: 'Max Weight',
                    current: currentMaxWeight,
                    prev: previousMaxWeight,
                    sixMRecord: activeTargets?.sixMonthMaxWeight,
                    unit: unit,
                    isOldestPR: oldestMetric == 'weight',
                  ),
                  const SizedBox(height: 6),

                  // 3. Max Volume per Set Row
                  _buildMetricComparisonRow(
                    metricName: 'Max Vol/Set',
                    current: currentMaxSetVol,
                    prev: previousMaxSetVol,
                    sixMRecord: activeTargets?.sixMonthMaxSetVolume,
                    unit: unit,
                    isOldestPR: oldestMetric == 'set_volume',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _buildMetricComparisonRow({
    required String metricName,
    required double current,
    required double? prev,
    required PRRecord? sixMRecord,
    required String unit,
    bool isOldestPR = false,
  }) {
    final isHigherThanPrev = prev != null && prev > 0 && current > prev;
    final isHigherThan6M = sixMRecord != null && sixMRecord.value > 0 && current > sixMRecord.value;

    // Green color strictly when current is higher than previous or 6-month max
    final isGreen = isHigherThanPrev || isHigherThan6M;
    final currentColor = isGreen ? AppTheme.accentGreen : AppTheme.textPrimary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Column 1: METRIC
        Expanded(
          flex: 8,
          child: Text(
            metricName,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
        ),

        // Column 2: CURRENT
        Expanded(
          flex: 8,
          child: Text(
            current > 0 ? '${_formatValue(current)} $unit' : '—',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: currentColor,
            ),
          ),
        ),

        // Column 3: PREVIOUS (with delta)
        Expanded(
          flex: 10,
          child: prev != null && prev > 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_formatValue(prev)} $unit',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    if (current > 0) ...[
                      const SizedBox(height: 1),
                      _buildDeltaBadge(current, prev),
                    ],
                  ],
                )
              : const Text(
                  '—',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                ),
        ),

        // Column 4: 6M MAX (with age and oldest indicator)
        Expanded(
          flex: 10,
          child: sixMRecord != null && sixMRecord.value > 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${_formatValue(sixMRecord.value)} $unit',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isHigherThan6M ? FontWeight.bold : FontWeight.normal,
                        color: isHigherThan6M ? AppTheme.accentGreen : AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isOldestPR) ...[
                          const Icon(Icons.history, size: 9, color: AppTheme.accentOrange),
                          const SizedBox(width: 2),
                        ],
                        Text(
                          sixMRecord.formattedAge(),
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: isOldestPR ? FontWeight.bold : FontWeight.normal,
                            color: isOldestPR ? AppTheme.accentOrange : AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : const Text(
                  '—',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                ),
        ),
      ],
    );
  }

  static Widget _buildDeltaBadge(double current, double prev) {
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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.6),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }

  static String _formatValue(double value) {
    if (value % 1 == 0) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }

  void _handleDeleteSet(BuildContext context, WorkoutProvider provider, WorkoutSet set, int setIndex) {
    final originalIndex = provider.activeWorkout?.sets.indexOf(set) ?? -1;
    provider.deleteSet(set.id);
    HapticFeedback.mediumImpact();

    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('Set ${setIndex + 1} deleted'),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'UNDO',
          textColor: AppTheme.accentGreen,
          onPressed: () {
            provider.restoreSet(set, atIndex: originalIndex >= 0 ? originalIndex : null);
          },
        ),
      ),
    );
  }

  Widget _buildPresetSelector(
    BuildContext context,
    WorkoutProvider provider,
    Map<String, List<WorkoutSet>> presets,
    String selectedPreset,
    String? oldestMetric,
    bool isReadOnly,
  ) {
    final options = <({String key, String label})>[
      if (presets.containsKey('last')) (key: 'last', label: 'Last'),
      if (presets.containsKey('volume')) (key: 'volume', label: 'Volume'),
      if (presets.containsKey('weight')) (key: 'weight', label: 'Max Weight'),
      if (presets.containsKey('set_volume')) (key: 'set_volume', label: 'Max Vol/Set'),
    ];

    if (options.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((opt) {
          final isSelected = selectedPreset == opt.key;
          final isOldestTarget = oldestMetric == opt.key;
          final activeColor = isOldestTarget ? AppTheme.accentOrange : AppTheme.accentGreen;

          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: InkWell(
              key: ValueKey('preset_chip_${exercise.id}_${opt.key}'),
              borderRadius: BorderRadius.circular(8),
              onTap: isReadOnly || isSelected
                  ? null
                  : () async {
                      final hasCompleted = sets.any((s) => s.isCompleted);
                      if (hasCompleted) {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: AppTheme.surfaceBg,
                            title: Text('Switch to ${opt.label} preset?'),
                            content: const Text(
                              'This will replace your current sets for this exercise with the sets from that record-breaking workout.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
                                child: const Text('Switch'),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true) return;
                      }
                      provider.applyExercisePreset(exercise.id, opt.key);
                    },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: isSelected
                      ? activeColor.withValues(alpha: 0.16)
                      : AppTheme.surfaceBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? activeColor
                        : (isOldestTarget
                            ? AppTheme.accentOrange.withValues(alpha: 0.45)
                            : AppTheme.cardBorder),
                    width: isSelected ? 1.2 : 0.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isOldestTarget) ...[
                      Icon(
                        Icons.hourglass_bottom,
                        size: 11,
                        color: isSelected ? activeColor : AppTheme.accentOrange,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      opt.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected
                            ? activeColor
                            : (isOldestTarget ? AppTheme.accentOrange : AppTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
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
      key: Key('dismissible_${set.id}'),
      direction: isReadOnly ? DismissDirection.none : DismissDirection.endToStart,
      dismissThresholds: const {
        DismissDirection.endToStart: 0.65,
      },
      onDismissed: isReadOnly ? null : (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: Colors.redAccent.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'DELETE',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
          ],
        ),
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
