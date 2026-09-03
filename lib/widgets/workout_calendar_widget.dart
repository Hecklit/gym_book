import 'package:flutter/material.dart';
import '../models/workout.dart';
import '../theme/app_theme.dart';

class WorkoutCalendarWidget extends StatelessWidget {
  final List<Workout> workouts;

  const WorkoutCalendarWidget({
    super.key,
    required this.workouts,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // 17 full past weeks (Mon-Sun) + 1 current week ending on today (~4 months)
    const numPastWeeks = 17;
    const totalWeeks = numPastWeeks + 1; // 18 columns

    // Current week Monday (weekday: 1 = Mon ... 7 = Sun)
    final currentWeekMonday = today.subtract(Duration(days: today.weekday - 1));
    final startMonday = currentWeekMonday.subtract(const Duration(days: numPastWeeks * 7));

    // Map dayKey ("YYYY-MM-DD") -> WorkoutFocus
    final dayFocusMap = <String, WorkoutFocus>{};
    for (final w in workouts) {
      final d = w.startTime;
      final key = '${d.year}-${d.month}-${d.day}';
      final focus = w.workoutFocus;
      // Prioritize specialized focus over default if multiple on same day
      if (!dayFocusMap.containsKey(key) || (dayFocusMap[key] == WorkoutFocus.fullBody && focus != WorkoutFocus.fullBody)) {
        dayFocusMap[key] = focus;
      }
    }

    final dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const letterColWidth = 14.0;
            const letterGridGap = 6.0;
            const cellGap = 2.5;

            final availableForGrid = constraints.maxWidth - letterColWidth - letterGridGap;
            final squareSize = ((availableForGrid - (totalWeeks - 1) * cellGap) / totalWeeks).clamp(8.0, 15.0);

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Day of week letters on the left side
                SizedBox(
                  width: letterColWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(7, (idx) {
                      return Container(
                        width: letterColWidth,
                        height: squareSize,
                        margin: EdgeInsets.only(bottom: idx == 6 ? 0 : cellGap),
                        alignment: Alignment.center,
                        child: Text(
                          dayLetters[idx],
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textMuted,
                            height: 1.0,
                          ),
                        ),
                      );
                    }),
                  ),
                ),

                const SizedBox(width: letterGridGap),

                // Grid of squares: 17 full weeks (Mon-Sun) + current week ending on today
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(totalWeeks, (weekIdx) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(7, (dayIdx) {
                          final dayDate = startMonday.add(Duration(days: (weekIdx * 7) + dayIdx));
                          final isFuture = dayDate.isAfter(today);

                          // Invisible placeholder for future days (exact same size & margin to preserve top-alignment)
                          if (isFuture) {
                            return Container(
                              width: squareSize,
                              height: squareSize,
                              margin: EdgeInsets.only(bottom: dayIdx == 6 ? 0 : cellGap),
                            );
                          }

                          final key = '${dayDate.year}-${dayDate.month}-${dayDate.day}';
                          final focus = dayFocusMap[key];
                          final hasWorkout = focus != null;
                          final squareColor = hasWorkout ? focus.color : AppTheme.surfaceBg;
                          final borderColor = hasWorkout ? focus.color : AppTheme.cardBorder.withValues(alpha: 0.6);

                          return Container(
                            width: squareSize,
                            height: squareSize,
                            margin: EdgeInsets.only(bottom: dayIdx == 6 ? 0 : cellGap),
                            decoration: BoxDecoration(
                              color: squareColor,
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: borderColor,
                                width: 0.8,
                              ),
                            ),
                          );
                        }),
                      );
                    }),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
