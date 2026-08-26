import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';

class MachineSettingsDialog extends StatefulWidget {
  final Exercise exercise;

  const MachineSettingsDialog({super.key, required this.exercise});

  @override
  State<MachineSettingsDialog> createState() => _MachineSettingsDialogState();
}

class _MachineSettingsDialogState extends State<MachineSettingsDialog> {
  late TextEditingController _settingsController;
  late TextEditingController _notesController;

  final List<String> _quickTokens = [
    'Seat ',
    'Knee ',
    'Feet ',
    'Roll ',
    'Pin ',
    'Backrest ',
    'Pad ',
    'Angle ',
  ];

  @override
  void initState() {
    super.initState();
    _settingsController = TextEditingController(text: widget.exercise.machineSettings ?? '');
    _notesController = TextEditingController(text: widget.exercise.notes ?? '');
  }

  @override
  void dispose() {
    _settingsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _appendToken(String token) {
    final current = _settingsController.text;
    final space = current.isNotEmpty && !current.endsWith(' ') ? ' ' : '';
    _settingsController.text = '$current$space$token';
    _settingsController.selection = TextSelection.fromPosition(
      TextPosition(offset: _settingsController.text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.surfaceBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.settings_suggest_rounded, color: AppTheme.accentCyan),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.exercise.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'MACHINE SETUP / PIN SETTINGS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppTheme.textMuted,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _settingsController,
              decoration: const InputDecoration(
                hintText: 'e.g. Seat 3 Knee 14.5 Feet 4',
                prefixIcon: Icon(Icons.tune, size: 20, color: AppTheme.textSecondary),
              ),
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
            ),
            const SizedBox(height: 10),

            // Quick add chips
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _quickTokens.map((token) {
                return ActionChip(
                  label: Text(token.trim()),
                  onPressed: () => _appendToken(token),
                  backgroundColor: AppTheme.cardBg,
                  labelStyle: const TextStyle(fontSize: 11, color: AppTheme.accentCyan),
                );
              }).toList(),
            ),

            const SizedBox(height: 16),
            const Text(
              'EXERCISE NOTES / CUES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppTheme.textMuted,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'e.g. Focus on deep stretch, full ROM',
                prefixIcon: Icon(Icons.notes, size: 20, color: AppTheme.textSecondary),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
        ),
        ElevatedButton(
          onPressed: () async {
            final updated = widget.exercise.copyWith(
              machineSettings: _settingsController.text.trim(),
              notes: _notesController.text.trim(),
            );
            await context.read<WorkoutProvider>().updateExercise(updated);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: const Text('Save Settings'),
        ),
      ],
    );
  }
}
