import 'package:flutter/material.dart';
import '../models/workout.dart';
import '../theme/app_theme.dart';

class WorkoutFocusSelector extends StatelessWidget {
  final String selectedFocus;
  final ValueChanged<String> onFocusChanged;
  final bool compact;

  const WorkoutFocusSelector({
    super.key,
    required this.selectedFocus,
    required this.onFocusChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final currentFocus = WorkoutFocus.fromKey(selectedFocus);

    return Row(
      children: WorkoutFocus.values.map((f) {
        final isSelected = currentFocus == f;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              onTap: () => onFocusChanged(f.key),
              borderRadius: BorderRadius.circular(8),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.symmetric(vertical: compact ? 6 : 8),
                decoration: BoxDecoration(
                  color: isSelected ? f.color.withValues(alpha: 0.2) : AppTheme.surfaceBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? f.color : AppTheme.cardBorder,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Center(
                  child: Text(
                    f.label,
                    style: TextStyle(
                      fontSize: compact ? 10.5 : 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? f.color : AppTheme.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
