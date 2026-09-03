import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

/// Interactive dialog for editing workout duration with numeric inputs and quick preset chips.
class WorkoutDurationDialog {
  const WorkoutDurationDialog._();

  static Future<Duration?> show({
    required BuildContext context,
    required DateTime startTime,
    required Duration initialDuration,
  }) async {
    final initialHours = initialDuration.inHours.clamp(0, 23);
    final initialMinutes = (initialDuration.inMinutes % 60).clamp(0, 59);

    final hoursCtrl = TextEditingController(text: initialHours.toString());
    final minsCtrl = TextEditingController(text: initialMinutes.toString());

    return showDialog<Duration>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final h = int.tryParse(hoursCtrl.text) ?? 0;
          final m = int.tryParse(minsCtrl.text) ?? 0;
          final totalMins = (h * 60 + m).clamp(1, 1440);
          final previewEnd = startTime.add(Duration(minutes: totalMins));
          final timeFmt = DateFormat('HH:mm');

          return AlertDialog(
            backgroundColor: AppTheme.surfaceBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.timer_outlined, color: AppTheme.accentGreen, size: 22),
                SizedBox(width: 8),
                Expanded(child: Text('Edit Workout Duration')),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Specify the workout duration:',
                    style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      // Hours Input
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Hours', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                            const SizedBox(height: 4),
                            TextField(
                              key: const ValueKey('edit_duration_hours_input'),
                              controller: hoursCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              decoration: const InputDecoration(
                                suffixText: 'h',
                                contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                              ),
                              onChanged: (_) => setDialogState(() {}),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Minutes Input
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Minutes', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                            const SizedBox(height: 4),
                            TextField(
                              key: const ValueKey('edit_duration_minutes_input'),
                              controller: minsCtrl,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              decoration: const InputDecoration(
                                suffixText: 'min',
                                contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                              ),
                              onChanged: (_) => setDialogState(() {}),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Quick Presets', style: TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      (h: 0, m: 30, label: '30m'),
                      (h: 0, m: 45, label: '45m'),
                      (h: 1, m: 0, label: '1h'),
                      (h: 1, m: 15, label: '1h 15m'),
                      (h: 1, m: 30, label: '1h 30m'),
                      (h: 1, m: 45, label: '1h 45m'),
                      (h: 2, m: 0, label: '2h'),
                    ].map((preset) {
                      final isSelected = h == preset.h && m == preset.m;
                      return ActionChip(
                        label: Text(preset.label),
                        backgroundColor: isSelected ? AppTheme.accentGreen.withValues(alpha: 0.2) : AppTheme.cardBg,
                        side: BorderSide(color: isSelected ? AppTheme.accentGreen : AppTheme.cardBorder),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: isSelected ? AppTheme.accentGreen : AppTheme.textSecondary,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        onPressed: () {
                          hoursCtrl.text = preset.h.toString();
                          minsCtrl.text = preset.m.toString();
                          setDialogState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Session: ${timeFmt.format(startTime)} ➔ ${timeFmt.format(previewEnd)} ($totalMins min)',
                      style: const TextStyle(fontSize: 12, color: AppTheme.accentCyan, fontWeight: FontWeight.w600),
                      textAlign: TextAlign.center,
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
                key: const ValueKey('apply_duration_button'),
                onPressed: () {
                  final finalH = int.tryParse(hoursCtrl.text) ?? 0;
                  final finalM = int.tryParse(minsCtrl.text) ?? 0;
                  Navigator.pop(dialogCtx, Duration(hours: finalH, minutes: finalM));
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
    );
  }
}
