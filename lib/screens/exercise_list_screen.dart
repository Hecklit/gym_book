import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/create_exercise_dialog.dart';
import '../widgets/machine_settings_dialog.dart';
import 'exercise_detail_screen.dart';

class ExerciseListScreen extends StatefulWidget {
  const ExerciseListScreen({super.key});

  @override
  State<ExerciseListScreen> createState() => _ExerciseListScreenState();
}

class _ExerciseListScreenState extends State<ExerciseListScreen> {
  String _searchQuery = '';
  String _selectedCategory = 'All';

  final List<String> _categories = [
    'All',
    'Legs',
    'Chest',
    'Back',
    'Shoulders',
    'Arms',
    'Core',
    'General',
  ];

  void _showAddExerciseDialog(BuildContext screenContext) async {
    final created = await CreateExerciseDialog.show(
      screenContext,
      initialCategory: _selectedCategory,
    );
    if (created != null && screenContext.mounted) {
      ScaffoldMessenger.of(screenContext).showSnackBar(
        SnackBar(content: Text('Exercise "${created.name}" added!')),
      );
    }
  }

  void _confirmDeleteExercise(BuildContext screenContext, Exercise exercise) {
    final provider = screenContext.read<WorkoutProvider>();
    final scaffoldMessenger = ScaffoldMessenger.of(screenContext);

    showDialog(
      context: screenContext,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.surfaceBg,
        title: Text('Delete "${exercise.name}"?'),
        content: const Text(
          'Are you sure you want to delete this exercise? Any past logged sets and machine settings will be permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const ValueKey('confirm_delete_exercise_button'),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              await provider.deleteExercise(exercise.id);
              scaffoldMessenger.showSnackBar(
                SnackBar(content: Text('Deleted "${exercise.name}"')),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final exercises = provider.exercises;

    final filtered = exercises.where((e) {
      final matchesSearch = e.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (e.machineSettings != null && e.machineSettings!.toLowerCase().contains(_searchQuery.toLowerCase()));
      final matchesCategory = _selectedCategory == 'All' ||
          (e.category != null && e.category!.toLowerCase() == _selectedCategory.toLowerCase());
      return matchesSearch && matchesCategory;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exercise Library'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add_exercise_fab'),
        onPressed: () => _showAddExerciseDialog(context),
        backgroundColor: AppTheme.accentGreen,
        foregroundColor: Colors.black,
        icon: const Icon(Icons.add),
        label: const Text('Add Exercise', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // Search Box
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search exercises or machine settings...',
                prefixIcon: const Icon(Icons.search, color: AppTheme.textMuted),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () => setState(() => _searchQuery = ''),
                      )
                    : null,
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),

          // Categories Filter Chips
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = _categories[index];
                final isSelected = _selectedCategory == cat;

                return ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  selectedColor: AppTheme.accentGreen,
                  backgroundColor: AppTheme.cardBg,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.black : AppTheme.textSecondary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() => _selectedCategory = cat);
                    }
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // Exercise List
          Expanded(
            child: filtered.isEmpty
                ? const Center(
                    child: Text('No exercises found', style: TextStyle(color: AppTheme.textMuted)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final exercise = filtered[index];

                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          title: Text(
                            exercise.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  if (exercise.category != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppTheme.surfaceBg,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        exercise.category!,
                                        style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                                      ),
                                    ),
                                  if (exercise.isPaused) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppTheme.accentOrange.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: AppTheme.accentOrange.withValues(alpha: 0.4), width: 0.8),
                                      ),
                                      child: const Text(
                                        'PAUSED',
                                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.accentOrange),
                                      ),
                                    ),
                                  ],
                                  if (exercise.category != null &&
                                      exercise.machineSettings != null &&
                                      exercise.machineSettings!.isNotEmpty)
                                    const SizedBox(width: 8),
                                  if (exercise.machineSettings != null && exercise.machineSettings!.isNotEmpty)
                                    Expanded(
                                      child: Text(
                                        '⚙️ ${exercise.machineSettings!}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.accentCyan,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.tune, size: 20, color: AppTheme.accentCyan),
                                tooltip: 'Edit Machine Settings',
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (_) => MachineSettingsDialog(exercise: exercise),
                                  );
                                },
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert, size: 20, color: AppTheme.textMuted),
                                onSelected: (value) {
                                  if (value == 'pause') {
                                    provider.toggleExercisePaused(exercise.id);
                                  } else if (value == 'delete') {
                                    _confirmDeleteExercise(context, exercise);
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  PopupMenuItem(
                                    value: 'pause',
                                    child: Row(
                                      children: [
                                        Icon(
                                          exercise.isPaused ? Icons.play_circle_outline : Icons.pause_circle_outline,
                                          size: 18,
                                          color: exercise.isPaused ? AppTheme.accentGreen : AppTheme.accentOrange,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(exercise.isPaused ? 'Unpause Exercise' : 'Pause Exercise'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                                        SizedBox(width: 8),
                                        Text('Delete Exercise', style: TextStyle(color: Colors.redAccent)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ExerciseDetailScreen(exercise: exercise),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
