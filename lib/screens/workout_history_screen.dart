import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../utils/workout_navigation_helper.dart';
import '../widgets/exercise_progress_tab.dart';
import '../widgets/workout_calendar_widget.dart';
import '../widgets/workout_history_card.dart';
import 'workout_detail_screen.dart';

/// Clean declarative screen presenting Workout History and Exercise Progression tabs.
class WorkoutHistoryScreen extends StatelessWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final workouts = provider.workouts;
    final progressList = provider.exerciseProgress;
    final unit = provider.weightUnit;
    final exercisesMap = {for (var e in provider.exercises) e.id: e};

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('History & Progress'),
          bottom: const TabBar(
            indicatorColor: AppTheme.accentGreen,
            labelColor: AppTheme.accentGreen,
            unselectedLabelColor: AppTheme.textMuted,
            labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            tabs: [
              Tab(icon: Icon(Icons.history), text: 'Workouts'),
              Tab(icon: Icon(Icons.trending_up), text: 'Exercise Progress'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // TAB 1: WORKOUTS TIMELINE
            _buildWorkoutsTab(context, provider, workouts, unit, exercisesMap),

            // TAB 2: EXERCISE PROGRESS & STATISTICS
            ExerciseProgressTab(
              progressList: progressList,
              recordStatuses: provider.exerciseRecordStatuses,
              unit: unit,
              totalWorkouts: workouts.length,
              onTogglePause: (exerciseId) => provider.toggleExercisePaused(exerciseId),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkoutsTab(
    BuildContext context,
    WorkoutProvider provider,
    List<Workout> workouts,
    String unit,
    Map<String, Exercise> exercisesMap,
  ) {
    if (workouts.isEmpty) {
      return ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          WorkoutCalendarWidget(workouts: workouts),
          const SizedBox(height: 32),
          const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.history_outlined, size: 64, color: AppTheme.textMuted),
                SizedBox(height: 16),
                Text('No workout history yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
                SizedBox(height: 8),
                Text('Completed workouts will appear here', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
              ],
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: workouts.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return WorkoutCalendarWidget(workouts: workouts);
        }

        final workout = workouts[index - 1];
        return WorkoutHistoryCard(
          workout: workout,
          unit: unit,
          exercisesMap: exercisesMap,
          personalBests: provider.getPRsForWorkout(workout.id),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => WorkoutDetailScreen(workout: workout)),
            );
          },
          onRepeat: () => WorkoutNavigationHelper.repeatWorkout(context, workout),
        );
      },
    );
  }
}
