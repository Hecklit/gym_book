import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/progression_calculator.dart';
import '../models/exercise.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import 'create_exercise_dialog.dart';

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
  bool _sortByNextTargets = true;
  bool _multiAddMode = false;
  late Set<String> _selectedIds;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.alreadySelectedExerciseIds.toSet();
  }

  void _showCreateNewExerciseDialog(BuildContext context) async {
    final created = await CreateExerciseDialog.show(
      context,
      title: 'Create Exercise',
      confirmButtonText: 'Create & Add',
    );
    if (created != null && context.mounted) {
      setState(() => _selectedIds.add(created.id));
      widget.onExerciseSelected(created);
      if (!_multiAddMode) {
        Navigator.pop(context); // Close picker bottom sheet
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added "${created.name}" to workout')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final allExercises = provider.exercises;
    final recordStatuses = provider.exerciseRecordStatuses;
    final statusMap = <String, ExerciseRecordStatus>{
      for (final s in recordStatuses) s.exercise.id: s,
    };

    // Order index from recordStatuses (already sorted oldest unbroken first)
    final targetOrderMap = <String, int>{};
    for (int i = 0; i < recordStatuses.length; i++) {
      targetOrderMap[recordStatuses[i].exercise.id] = i;
    }

    final filtered = allExercises.where((e) {
      return e.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (e.category != null && e.category!.toLowerCase().contains(_searchQuery.toLowerCase()));
    }).toList();

    if (_sortByNextTargets) {
      filtered.sort((a, b) {
        // Paused exercises always sink to the bottom
        if (a.isPaused != b.isPaused) {
          return a.isPaused ? 1 : -1;
        }
        final orderA = targetOrderMap[a.id];
        final orderB = targetOrderMap[b.id];
        if (orderA != null && orderB != null) {
          return orderA.compareTo(orderB);
        }
        if (orderA != null) return -1;
        if (orderB != null) return 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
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
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Add Exercise',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilterChip(
                        key: const ValueKey('picker_multi_add_chip'),
                        label: const Text('Multi-Add', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        selected: _multiAddMode,
                        selectedColor: AppTheme.accentGreen.withValues(alpha: 0.2),
                        checkmarkColor: AppTheme.accentGreen,
                        side: BorderSide(color: _multiAddMode ? AppTheme.accentGreen : AppTheme.cardBorder),
                        visualDensity: VisualDensity.compact,
                        onSelected: (val) => setState(() => _multiAddMode = val),
                      ),
                      const SizedBox(width: 4),
                      TextButton.icon(
                        onPressed: () => _showCreateNewExerciseDialog(context),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('New'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                autofocus: false,
                decoration: const InputDecoration(
                  hintText: 'Search exercise...',
                  prefixIcon: Icon(Icons.search, color: AppTheme.textMuted),
                  isDense: true,
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
              const SizedBox(height: 10),
              // Sort toggle: Next Targets vs A-Z
              Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.cardBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              key: const ValueKey('picker_sort_next_targets'),
                              onTap: () => setState(() => _sortByNextTargets = true),
                              borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: _sortByNextTargets ? AppTheme.accentOrange.withValues(alpha: 0.16) : Colors.transparent,
                                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.hourglass_bottom,
                                      size: 13,
                                      color: _sortByNextTargets ? AppTheme.accentOrange : AppTheme.textMuted,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Next Targets',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: _sortByNextTargets ? AppTheme.accentOrange : AppTheme.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              key: const ValueKey('picker_sort_az'),
                              onTap: () => setState(() => _sortByNextTargets = false),
                              borderRadius: const BorderRadius.horizontal(right: Radius.circular(7)),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: !_sortByNextTargets ? AppTheme.accentCyan.withValues(alpha: 0.15) : Colors.transparent,
                                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(7)),
                                ),
                                child: Center(
                                  child: Text(
                                    'All (A–Z)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: !_sortByNextTargets ? AppTheme.accentCyan : AppTheme.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final ex = filtered[index];
                    final isAdded = _selectedIds.contains(ex.id);
                    final status = statusMap[ex.id];

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              ex.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: ex.isPaused ? AppTheme.textMuted : AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          if (ex.isPaused) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: AppTheme.textMuted.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'PAUSED',
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (ex.category != null || (ex.machineSettings != null && ex.machineSettings!.isNotEmpty))
                            Text(
                              [
                                if (ex.category != null) ex.category,
                                if (ex.machineSettings != null && ex.machineSettings!.isNotEmpty)
                                  '⚙️ ${ex.machineSettings}'
                              ].join(' • '),
                              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                            ),
                          if (status != null && !ex.isPaused) ...[
                            const SizedBox(height: 3),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.hourglass_bottom, size: 11, color: AppTheme.accentOrange),
                                const SizedBox(width: 4),
                                Text(
                                  '${status.oldestMetricLabel} • ${status.oldestRecord.formattedAge()}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.accentOrange,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                      trailing: isAdded
                          ? const Icon(Icons.check_circle, color: AppTheme.accentGreen)
                          : const Icon(Icons.add_circle_outline, color: AppTheme.accentCyan),
                      onTap: () {
                        if (!isAdded) {
                          setState(() => _selectedIds.add(ex.id));
                          widget.onExerciseSelected(ex);
                        }
                        if (!_multiAddMode) {
                          Navigator.pop(context);
                        }
                      },
                    );
                  },
                ),
              ),
              if (_multiAddMode) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    key: const ValueKey('picker_done_button'),
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentGreen,
                      foregroundColor: Colors.black,
                    ),
                    child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
