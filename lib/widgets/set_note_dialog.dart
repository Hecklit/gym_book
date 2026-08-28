import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SetNoteDialog {
  static const List<String> quickNotes = [
    'but not full ROM',
    'drop set',
    'to failure',
    'assisted',
    'PR!',
    'slow tempo',
  ];

  static Future<void> show(
    BuildContext context, {
    required int setOrder,
    required String? initialNote,
    required ValueChanged<String?> onSave,
  }) async {
    final controller = TextEditingController(text: initialNote ?? '');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Set $setOrder Note'),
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
              final note = controller.text.trim().isEmpty ? null : controller.text.trim();
              onSave(note);
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
