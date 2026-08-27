import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/exercise_progress.dart';
import '../models/workout.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import 'active_workout_screen.dart';
import 'exercise_detail_screen.dart';
import 'workout_detail_screen.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key});

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _showRecentOnly = false; // false = Overall (first vs latest), true = Recent (last 2 sessions)

  void _repeatWorkout(BuildContext context, Workout workout) {
    final provider = context.read<WorkoutProvider>();

    if (provider.isWorkoutActive) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surfaceBg,
          title: const Text('Workout In Progress'),
          content: const Text(
            'You already have an active workout. Starting this workout will replace your current unfinished session. Proceed?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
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
            // TAB 1: WORKOUTS LIST (Preserves 100% existing functionality)
            _buildWorkoutsTab(workouts, unit, exercisesMap),

            // TAB 2: EXERCISE PROGRESS & STATISTICS
            _buildProgressTab(progressList, unit, workouts.length),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkoutsTab(
    List<Workout> workouts,
    String unit,
    Map<String, dynamic> exercisesMap,
  ) {
    if (workouts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history_outlined, size: 64, color: AppTheme.textMuted),
            const SizedBox(height: 16),
            const Text('No workout history yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
            const SizedBox(height: 8),
            const Text('Completed workouts will appear here', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: workouts.length,
      itemBuilder: (context, index) {
        final workout = workouts[index];
        final dateStr = DateFormat('EEE, d MMM yyyy').format(workout.startTime);
        final completedSets = workout.sets.where((s) => s.isCompleted).length;

        // Collect unique exercise names for this workout
        final uniqueExercises = workout.sets
            .map((s) => exercisesMap[s.exerciseId]?.name ?? 'Exercise')
            .toSet()
            .take(4)
            .toList();

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WorkoutDetailScreen(workout: workout),
                ),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          workout.title ?? 'Workout',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        children: [
                          Text(
                            dateStr,
                            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            icon: const Icon(Icons.replay_rounded, color: AppTheme.accentGreen, size: 20),
                            tooltip: 'Repeat this workout',
                            onPressed: () => _repeatWorkout(context, workout),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.timer_outlined, size: 14, color: AppTheme.textMuted),
                      const SizedBox(width: 4),
                      Text('${workout.durationInMinutes} min', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                      const SizedBox(width: 12),
                      const Icon(Icons.fitness_center_outlined, size: 14, color: AppTheme.textMuted),
                      const SizedBox(width: 4),
                      Text('$completedSets sets', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                      const SizedBox(width: 12),
                      Text(
                        '${workout.totalVolume.toStringAsFixed(1)} $unit',
                        style: const TextStyle(fontSize: 12, color: AppTheme.accentGreen, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (uniqueExercises.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: uniqueExercises.map((name) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            name,
                            style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildProgressTab(
    List<ExerciseProgress> progressList,
    String unit,
    int totalWorkouts,
  ) {
    if (progressList.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.trending_up, size: 64, color: AppTheme.textMuted),
            const SizedBox(height: 16),
            const Text('No exercise progress data yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
            const SizedBox(height: 8),
            const Text('Log completed workouts to track your strength gains over time', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
          ],
        ),
      );
    }

    // Filter categories
    final categories = ['All', ...{for (var p in progressList) if (p.exercise.category != null && p.exercise.category!.isNotEmpty) p.exercise.category!}];

    final filtered = progressList.where((p) {
      final matchesCategory = _selectedCategory == 'All' || p.exercise.category == _selectedCategory;
      final matchesSearch = _searchQuery.isEmpty || p.exercise.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCategory && matchesSearch;
    }).toList();

    // Summary counts
    final improvedCount = progressList.where((p) => p.isImproved).length;
    final neutralCount = progressList.where((p) => p.isNeutral).length;
    final lostCount = progressList.where((p) => p.isLost).length;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Overall Summary Statistics Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.insights, color: AppTheme.accentCyan, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'PROGRESSION OVERVIEW',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.8),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatPill(
                    label: 'IMPROVED',
                    value: '$improvedCount',
                    color: AppTheme.accentGreen,
                    icon: Icons.arrow_upward,
                  ),
                  _StatPill(
                    label: 'MAINTAINED',
                    value: '$neutralCount',
                    color: AppTheme.textSecondary,
                    icon: Icons.remove,
                  ),
                  _StatPill(
                    label: 'LOST',
                    value: '$lostCount',
                    color: Colors.redAccent,
                    icon: Icons.arrow_downward,
                  ),
                  _StatPill(
                    label: 'WORKOUTS',
                    value: '$totalWorkouts',
                    color: AppTheme.accentCyan,
                    icon: Icons.fitness_center,
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Comparison mode toggle & search
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.surfaceBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _showRecentOnly = false),
                        borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: !_showRecentOnly ? AppTheme.accentGreen.withValues(alpha: 0.15) : Colors.transparent,
                            borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                          ),
                          child: Center(
                            child: Text(
                              'Overall (Started vs Now)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: !_showRecentOnly ? AppTheme.accentGreen : AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _showRecentOnly = true),
                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: _showRecentOnly ? AppTheme.accentCyan.withValues(alpha: 0.15) : Colors.transparent,
                            borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                          ),
                          child: Center(
                            child: Text(
                              'Recent (Last 2 Sessions)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _showRecentOnly ? AppTheme.accentCyan : AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Search bar
        TextField(
          decoration: const InputDecoration(
            hintText: 'Search exercises...',
            prefixIcon: Icon(Icons.search, size: 18, color: AppTheme.textMuted),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          ),
          onChanged: (val) => setState(() => _searchQuery = val.trim()),
        ),

        const SizedBox(height: 10),

        // Category Filter Chips
        if (categories.length > 1) ...[
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, idx) {
                final cat = categories[idx];
                final isSelected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
                  selected: isSelected,
                  selectedColor: AppTheme.accentGreen.withValues(alpha: 0.2),
                  backgroundColor: AppTheme.surfaceBg,
                  labelStyle: TextStyle(color: isSelected ? AppTheme.accentGreen : AppTheme.textSecondary),
                  side: BorderSide(color: isSelected ? AppTheme.accentGreen : AppTheme.cardBorder),
                  onSelected: (selected) {
                    if (selected) setState(() => _selectedCategory = cat);
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Exercises Progress List
        ...filtered.map((p) {
          final SessionBest startSession = _showRecentOnly && p.previousSession != null
              ? p.previousSession!
              : p.firstSession;
          final SessionBest endSession = p.latestSession;

          final double weightDelta = endSession.weight - startSession.weight;
          final double percentDelta = startSession.weight > 0 ? (weightDelta / startSession.weight) * 100 : 0.0;
          final double oneRmDelta = endSession.estimated1RM - startSession.estimated1RM;

          final bool isPositive = weightDelta > 0 || (weightDelta == 0 && endSession.reps > startSession.reps);
          final bool isNegative = weightDelta < 0 || (weightDelta == 0 && endSession.reps < startSession.reps);

          final Color badgeColor = isPositive
              ? AppTheme.accentGreen
              : isNegative
                  ? Colors.redAccent
                  : AppTheme.textMuted;

          final String deltaSign = weightDelta > 0 ? '+' : '';
          final String deltaText = weightDelta != 0
              ? '$deltaSign${weightDelta % 1 == 0 ? weightDelta.toInt() : weightDelta.toStringAsFixed(1)} $unit ($deltaSign${percentDelta.toStringAsFixed(1)}%)'
              : endSession.reps != startSession.reps
                  ? '${endSession.reps > startSession.reps ? "+" : ""}${endSession.reps - startSession.reps} reps'
                  : 'Maintained';

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExerciseDetailScreen(exercise: p.exercise),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Exercise Title & Progression Badge
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.exercise.name,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  if (p.exercise.category != null) p.exercise.category,
                                  if (p.exercise.machineSettings != null && p.exercise.machineSettings!.isNotEmpty)
                                    '⚙️ ${p.exercise.machineSettings}'
                                ].join(' • '),
                                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                        // Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isPositive
                                    ? Icons.trending_up
                                    : isNegative
                                        ? Icons.trending_down
                                        : Icons.trending_flat,
                                color: badgeColor,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                deltaText,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: badgeColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),

                    // Progression breakdown: Starting vs Latest
                    Row(
                      children: [
                        // Baseline
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _showRecentOnly && p.previousSession != null ? 'PREVIOUS' : 'STARTED',
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${startSession.weight % 1 == 0 ? startSession.weight.toInt() : startSession.weight} $unit  ×  ${startSession.reps} reps',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              Text(
                                DateFormat('d MMM yyyy').format(startSession.date),
                                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),

                        // Arrow
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.arrow_forward, size: 16, color: AppTheme.textMuted),
                        ),

                        // Latest
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'CURRENT',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.textMuted),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${endSession.weight % 1 == 0 ? endSession.weight.toInt() : endSession.weight} $unit  ×  ${endSession.reps} reps',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: badgeColor),
                              ),
                              Text(
                                DateFormat('d MMM yyyy').format(endSession.date),
                                style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Footer with 1RM & Session count
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Est. 1RM: ${startSession.estimated1RM.toStringAsFixed(1)} ➔ ${endSession.estimated1RM.toStringAsFixed(1)} $unit (${oneRmDelta >= 0 ? "+" : ""}${oneRmDelta.toStringAsFixed(1)})',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                        ),
                        Text(
                          '${p.totalSessions} sessions',
                          style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 3),
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.5),
        ),
      ],
    );
  }
}
