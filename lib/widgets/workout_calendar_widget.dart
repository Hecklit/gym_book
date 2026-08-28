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
    // Exactly 4 months: 3 months ago (month - 3) to end of current month
    final startDate = DateTime(now.year, now.month - 3, 1);
    final endDate = DateTime(now.year, now.month, DateUtils.getDaysInMonth(now.year, now.month));

    // Align start to the Monday of that week (weekday: 1 = Mon, 7 = Sun)
    final startMonday = startDate.subtract(Duration(days: startDate.weekday - 1));
    final totalDays = endDate.difference(startMonday).inDays + 1;
    final weeksCount = (totalDays / 7).ceil();

    // Set of workout date keys: "YYYY-MM-DD"
    final workoutDays = <String>{};
    for (final w in workouts) {
      final d = w.startTime;
      workoutDays.add('${d.year}-${d.month}-${d.day}');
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
            final squareSize = ((availableForGrid - (weeksCount - 1) * cellGap) / weeksCount).clamp(8.0, 15.0);

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // First letter of the days on the left side
                SizedBox(
                  width: letterColWidth,
                  child: Column(
                    children: List.generate(7, (idx) {
                      return Container(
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

                // Only filled or not filled squares for the 4 months
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(weeksCount, (weekIdx) {
                      return Column(
                        children: List.generate(7, (dayIdx) {
                          final dayDate = startMonday.add(Duration(days: (weekIdx * 7) + dayIdx));
                          final isOutOfRange = dayDate.isBefore(startDate) || dayDate.isAfter(endDate);

                          if (isOutOfRange) {
                            return SizedBox(
                              width: squareSize,
                              height: squareSize,
                              child: Container(
                                margin: EdgeInsets.only(bottom: dayIdx == 6 ? 0 : cellGap),
                              ),
                            );
                          }

                          final key = '${dayDate.year}-${dayDate.month}-${dayDate.day}';
                          final hasWorkout = workoutDays.contains(key);

                          return Container(
                            width: squareSize,
                            height: squareSize,
                            margin: EdgeInsets.only(bottom: dayIdx == 6 ? 0 : cellGap),
                            decoration: BoxDecoration(
                              color: hasWorkout ? AppTheme.accentGreen : AppTheme.surfaceBg,
                              borderRadius: BorderRadius.circular(2),
                              border: Border.all(
                                color: hasWorkout ? AppTheme.accentGreen : AppTheme.cardBorder.withValues(alpha: 0.6),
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
