import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';

class CreateExerciseDialog {
  static const List<String> defaultCategories = [
    'Legs',
    'Chest',
    'Back',
    'Shoulders',
    'Arms',
    'Core',
    'Cardio',
    'General',
  ];

  static Future<Exercise?> show(
    BuildContext context, {
    String? initialCategory,
    String? title,
    String? confirmButtonText,
  }) async {
    final nameCtrl = TextEditingController();
    final settingsCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String category = (initialCategory != null && initialCategory != 'All') ? initialCategory : 'Legs';
    String? errorMessage;

    return showDialog<Exercise>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: AppTheme.surfaceBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.fitness_center, color: AppTheme.accentGreen, size: 20),
                const SizedBox(width: 8),
                Text(title ?? 'Add Exercise'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    key: const ValueKey('add_exercise_name_field'),
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Exercise Name *',
                      hintText: 'e.g. Incline Bench Press',
                      errorText: errorMessage,
                    ),
                    onChanged: (val) {
                      if (errorMessage != null) {
                        setDialogState(() => errorMessage = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('add_exercise_settings_field'),
                    controller: settingsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Machine Setup (Optional)',
                      hintText: 'e.g. Seat 3 Knee 14.5 Feet 4',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    decoration: const InputDecoration(labelText: 'Muscle Group / Category'),
                    items: defaultCategories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (val) {
                      setDialogState(() {
                        category = val ?? 'General';
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('add_exercise_notes_field'),
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Form Notes / Cues (Optional)',
                      hintText: 'e.g. Pause at bottom',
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
                key: const ValueKey('confirm_add_exercise_button'),
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) {
                    setDialogState(() => errorMessage = 'Exercise name is required');
                    return;
                  }

                  final provider = context.read<WorkoutProvider>();

                  try {
                    final exercise = await provider.addExercise(
                      name,
                      category: category,
                      machineSettings: settingsCtrl.text.trim().isEmpty ? null : settingsCtrl.text.trim(),
                      notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                    );
                    if (dialogCtx.mounted) {
                      Navigator.pop(dialogCtx, exercise);
                    }
                  } catch (e) {
                    setDialogState(() => errorMessage = 'Failed to add: $e');
                  }
                },
                child: Text(confirmButtonText ?? 'Add Exercise'),
              ),
            ],
          );
        },
      ),
    );
  }
}
