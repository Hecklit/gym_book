import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../utils/workout_navigation_helper.dart';
import 'active_workout_screen.dart';
import 'sync_backup_screen.dart';
import 'workout_detail_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final workouts = provider.workouts;
    final unit = provider.weightUnit;
    final isWorkoutActive = provider.isWorkoutActive;

    // Calculate stats
    final totalWorkouts = workouts.length;
    final totalVolume = workouts.fold<double>(0, (sum, w) => sum + w.totalVolume);
    final thisMonthWorkouts = workouts.where((w) {
      final now = DateTime.now();
      return w.startTime.month == now.month && w.startTime.year == now.year;
    }).length;

    final lastWorkout = workouts.isNotEmpty ? workouts.first : null;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.accentGreen.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.fitness_center, color: AppTheme.accentGreen, size: 20),
            ),
            const SizedBox(width: 10),
            const Text('GymBook'),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await provider.loadWorkouts();
          await provider.loadExercises();
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            // 5-Day Backup Reminder Banner
            if (provider.isBackupReminderVisible) ...[
              Card(
                key: const ValueKey('backup_reminder_card'),
                color: AppTheme.accentOrange.withValues(alpha: 0.12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: AppTheme.accentOrange.withValues(alpha: 0.5), width: 1),
                ),
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.accentOrange.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.cloud_upload_outlined, color: AppTheme.accentOrange, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Backup Recommended',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              provider.daysSinceLastBackup >= 0
                                  ? 'Last backup was ${provider.daysSinceLastBackup} days ago'
                                  : 'No backups recorded yet',
                              style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('backup_now_button'),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const SyncBackupScreen()),
                          );
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: AppTheme.accentOrange.withValues(alpha: 0.2),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          minimumSize: const Size(0, 32),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text(
                          'Backup',
                          style: TextStyle(color: AppTheme.accentOrange, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        key: const ValueKey('dismiss_backup_reminder_button'),
                        icon: const Icon(Icons.close, size: 18, color: AppTheme.textMuted),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Dismiss for 24h',
                        onPressed: () => provider.dismissBackupReminder(),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            // Active Workout Banner if session in progress
            if (isWorkoutActive) ...[
              Card(
                color: AppTheme.accentGreen.withValues(alpha: 0.15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppTheme.accentGreen, width: 1.5),
                ),
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: const BoxDecoration(
                            color: AppTheme.accentGreen,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.play_arrow, color: Colors.black, size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Workout in Progress',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.accentGreen,
                                ),
                              ),
                              Text(
                                '${provider.activeExercises.length} exercises • Tap to resume',
                                style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios, size: 16, color: AppTheme.accentGreen),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Start New Workout Hero Card
            if (!isWorkoutActive) ...[
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E3A2F), Color(0xFF13221C)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Ready to train?',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Icon(Icons.bolt, color: AppTheme.accentGreen, size: 28),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Log sets, track machine pin settings, and crush previous records.',
                      style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      key: const ValueKey('start_empty_workout_button'),
                      onPressed: () async {
                        await provider.startWorkout();
                        if (context.mounted) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
                          );
                        }
                      },
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text('Start Empty Workout'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentGreen,
                        foregroundColor: Colors.black,
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                    if (lastWorkout != null) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => WorkoutNavigationHelper.repeatWorkout(context, lastWorkout),
                        icon: const Icon(Icons.replay_rounded, size: 18, color: AppTheme.accentGreen),
                        label: Text(
                          'Repeat Last: ${lastWorkout.title ?? "Workout"} (${lastWorkout.sets.length} sets)',
                          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.cardBorder),
                          minimumSize: const Size.fromHeight(44),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Monthly & Lifetime Stats Overview
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'THIS MONTH',
                    value: '$thisMonthWorkouts',
                    subtitle: 'Sessions',
                    icon: Icons.calendar_month,
                    color: AppTheme.accentCyan,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'TOTAL VOLUME',
                    value: totalVolume >= 1000
                        ? '${(totalVolume / 1000).toStringAsFixed(1)}k'
                        : totalVolume.toStringAsFixed(0),
                    subtitle: unit.toUpperCase(),
                    icon: Icons.fitness_center,
                    color: AppTheme.accentOrange,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatCard(
                    title: 'ALL TIME',
                    value: '$totalWorkouts',
                    subtitle: 'Workouts',
                    icon: Icons.history,
                    color: AppTheme.accentGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Recent Workouts Section Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Workouts',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                if (workouts.isNotEmpty)
                  Text(
                    '${workouts.length} total',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Workouts List or Empty State
            if (workouts.isEmpty)
              Container(
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: const Center(
                  child: Column(
                    children: [
                      Icon(Icons.fitness_center_outlined, size: 48, color: AppTheme.textMuted),
                      SizedBox(height: 12),
                      Text(
                        'No workouts recorded yet',
                        style: TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Tap "Start Empty Workout" above to begin your first session!',
                        style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              ...workouts.take(10).map((workout) {
                final dateStr = DateFormat('EEE, d MMM yyyy').format(workout.startTime);
                final completedSets = workout.sets.where((s) => s.isCompleted).length;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    title: Text(
                      workout.title ?? 'Workout',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(
                          '$dateStr • ${workout.durationFormatted}',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$completedSets sets • ${workout.totalVolume.toStringAsFixed(1)} $unit volume',
                          style: const TextStyle(fontSize: 11, color: AppTheme.accentGreen, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.replay_rounded, color: AppTheme.accentGreen, size: 22),
                          tooltip: 'Repeat this workout',
                          onPressed: () => WorkoutNavigationHelper.repeatWorkout(context, workout),
                        ),
                        const Icon(Icons.chevron_right, color: AppTheme.textMuted),
                      ],
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkoutDetailScreen(workout: workout),
                        ),
                      );
                    },
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.5),
              ),
              Icon(icon, size: 14, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppTheme.textPrimary),
          ),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}
