import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'screens/active_workout_screen.dart';
import 'screens/exercise_list_screen.dart';
import 'screens/home_screen.dart';
import 'screens/sync_backup_screen.dart';
import 'screens/workout_history_screen.dart';
import 'services/workout_provider.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set system navigation & status bar colors for AMOLED look
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppTheme.surfaceBg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final workoutProvider = WorkoutProvider();
  await workoutProvider.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: workoutProvider),
      ],
      child: const GymBookApp(),
    ),
  );
}

class GymBookApp extends StatelessWidget {
  const GymBookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GymBook',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    ExerciseListScreen(),
    WorkoutHistoryScreen(),
    SyncBackupScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final isWorkoutActive = context.select<WorkoutProvider, bool>((p) => p.isWorkoutActive);
    final activeExercisesCount = context.select<WorkoutProvider, int>((p) => p.activeExercises.length);
    final isBackupOverdue = context.select<WorkoutProvider, bool>((p) => p.isBackupOverdue);

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Active Workout Floating Dock (if training and not on active screen)
          if (isWorkoutActive && _currentIndex != -1)
            Container(
              color: AppTheme.accentGreen,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ActiveWorkoutScreen()),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.fitness_center, color: Colors.black, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Workout in Progress ($activeExercisesCount exercises)',
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Text(
                          'RESUME',
                          style: TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_ios, color: Colors.black, size: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) => setState(() => _currentIndex = index),
            items: [
              const BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
                label: 'Home',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.fitness_center_outlined),
                activeIcon: Icon(Icons.fitness_center),
                label: 'Exercises',
              ),
              const BottomNavigationBarItem(
                icon: Icon(Icons.history_outlined),
                activeIcon: Icon(Icons.history),
                label: 'History',
              ),
              BottomNavigationBarItem(
                icon: isBackupOverdue
                    ? const Badge(
                        smallSize: 8,
                        backgroundColor: AppTheme.accentOrange,
                        child: Icon(Icons.cloud_outlined),
                      )
                    : const Icon(Icons.cloud_outlined),
                activeIcon: isBackupOverdue
                    ? const Badge(
                        smallSize: 8,
                        backgroundColor: AppTheme.accentOrange,
                        child: Icon(Icons.cloud),
                      )
                    : const Icon(Icons.cloud),
                label: 'Cloud & Sync',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
