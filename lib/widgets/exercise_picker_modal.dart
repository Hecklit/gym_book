import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

  void _showCreateNewExerciseDialog(BuildContext context) async {
    final created = await CreateExerciseDialog.show(
      context,
      title: 'Create Exercise',
      confirmButtonText: 'Create & Add',
    );
    if (created != null && context.mounted) {
      Navigator.pop(context); // Close picker bottom sheet
      widget.onExerciseSelected(created);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added "${created.name}" to workout')),
      );
    }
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
