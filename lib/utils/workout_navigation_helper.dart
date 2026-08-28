import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/workout.dart';
import '../screens/active_workout_screen.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';

class WorkoutNavigationHelper {
  static void repeatWorkout(BuildContext context, Workout workout) {
    final provider = context.read<WorkoutProvider>();

    if (provider.isWorkoutActive) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceBg,
          title: const Text('Workout In Progress'),
          content: const Text(
            'You already have an active workout. Starting a new session will replace your current unfinished workout. Proceed?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await provider.startWorkoutFromPrevious(workout);
                if (context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
              child: const Text('Start New Session'),
            ),
          ],
        ),
      );
    } else {
      provider.startWorkoutFromPrevious(workout);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
      );
    }
  }
}
