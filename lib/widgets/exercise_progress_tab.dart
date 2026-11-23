import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../domain/progression_calculator.dart';
import '../models/exercise_progress.dart';
import '../screens/exercise_detail_screen.dart';
import '../theme/app_theme.dart';

/// Modularized exercise progression & statistics tab widget.
class ExerciseProgressTab extends StatefulWidget {
  final List<ExerciseProgress> progressList;
  final List<ExerciseRecordStatus> recordStatuses;
  final String unit;
  final int totalWorkouts;
  final ValueChanged<String>? onTogglePause;

  const ExerciseProgressTab({
    super.key,
    required this.progressList,
    this.recordStatuses = const [],
    required this.unit,
    required this.totalWorkouts,
    this.onTogglePause,
  });

  @override
  State<ExerciseProgressTab> createState() => _ExerciseProgressTabState();
}

class _ExerciseProgressTabState extends State<ExerciseProgressTab> {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _showRecentOnly = false; // false = Overall (first vs latest), true = Recent (last 2 sessions)
  bool _showNextTargets = false; // false = Progression list, true = Longest Unbroken Records list
  bool _showPausedExercises = false;

  String _formatVal(double val) => val % 1 == 0 ? val.toInt().toString() : val.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    if (widget.progressList.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.trending_up, size: 64, color: AppTheme.textMuted),
            SizedBox(height: 16),
            Text('No exercise progress data yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 16)),
            SizedBox(height: 8),
            Text('Log completed workouts to track your strength gains over time', style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
          ],
        ),
      );
    }

    final categories = ['All', ...{for (var p in widget.progressList) if (p.exercise.category != null && p.exercise.category!.isNotEmpty) p.exercise.category!}];

    final filtered = widget.progressList.where((p) {
      final matchesCategory = _selectedCategory == 'All' || p.exercise.category == _selectedCategory;
      final matchesSearch = _searchQuery.isEmpty || p.exercise.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCategory && matchesSearch;
    }).toList();

    final improvedCount = widget.progressList.where((p) => p.isImproved).length;
    final neutralCount = widget.progressList.where((p) => p.isNeutral).length;
    final lostCount = widget.progressList.where((p) => p.isLost).length;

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
                    value: '${widget.totalWorkouts}',
                    color: AppTheme.accentCyan,
                    icon: Icons.fitness_center,
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Primary View Mode Toggle: Next Targets (Longest Unbroken) vs All Progression
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('progress_mode_next_targets'),
                  onTap: () => setState(() => _showNextTargets = true),
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: _showNextTargets ? AppTheme.accentOrange.withValues(alpha: 0.16) : Colors.transparent,
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.hourglass_bottom,
                          size: 14,
                          color: _showNextTargets ? AppTheme.accentOrange : AppTheme.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Next Targets',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: _showNextTargets ? AppTheme.accentOrange : AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  key: const ValueKey('progress_mode_all_progression'),
                  onTap: () => setState(() => _showNextTargets = false),
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: BoxDecoration(
                      color: !_showNextTargets ? AppTheme.accentGreen.withValues(alpha: 0.15) : Colors.transparent,
                      borderRadius: const BorderRadius.horizontal(right: Radius.circular(9)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.trending_up,
                          size: 14,
                          color: !_showNextTargets ? AppTheme.accentGreen : AppTheme.textMuted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Progression',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: !_showNextTargets ? AppTheme.accentGreen : AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (!_showNextTargets) ...[
          const SizedBox(height: 10),

          // Comparison mode toggle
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
        ],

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

        if (_showNextTargets)
          ..._buildNextTargetsList(context)
        else
          // Exercises Progress List
          ...filtered.map((p) {
          final SessionBest startSession = _showRecentOnly && p.previousSession != null
              ? p.previousSession!
              : p.firstSession;
          final SessionBest endSession = p.latestSession;

          final bool isPositive = p.isImprovedComparing(startSession);
          final bool isNegative = p.isLostComparing(startSession);

          final Color badgeColor = isPositive
              ? AppTheme.accentGreen
              : isNegative
                  ? Colors.redAccent
                  : AppTheme.textMuted;

          final String deltaText = p.formattedDeltaText(startSession, widget.unit);
          final double oneRmDelta = p.oneRmDeltaComparing(startSession);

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
                                '${startSession.weight % 1 == 0 ? startSession.weight.toInt() : startSession.weight} ${widget.unit}  ×  ${startSession.reps} reps',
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
                                '${endSession.weight % 1 == 0 ? endSession.weight.toInt() : endSession.weight} ${widget.unit}  ×  ${endSession.reps} reps',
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
                          'Est. 1RM: ${startSession.estimated1RM.toStringAsFixed(1)} ➔ ${endSession.estimated1RM.toStringAsFixed(1)} ${widget.unit} (${oneRmDelta >= 0 ? "+" : ""}${oneRmDelta.toStringAsFixed(1)})',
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

  List<Widget> _buildNextTargetsList(BuildContext context) {
    final matchingStatuses = widget.recordStatuses.where((s) {
      final matchesCategory = _selectedCategory == 'All' || s.exercise.category == _selectedCategory;
      final matchesSearch = _searchQuery.isEmpty || s.exercise.name.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCategory && matchesSearch;
    }).toList();

    final activeStatuses = matchingStatuses.where((s) => !s.exercise.isPaused).toList();
    final pausedStatuses = matchingStatuses.where((s) => s.exercise.isPaused).toList();

    final List<Widget> widgets = [];

    if (activeStatuses.isEmpty && pausedStatuses.isEmpty) {
      widgets.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(
            child: Text(
              'No matching exercises with records found',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
            ),
          ),
        ),
      );
      return widgets;
    }

    if (activeStatuses.isEmpty) {
      widgets.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(
            child: Text(
              'All matching exercises are currently paused',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
            ),
          ),
        ),
      );
    } else {
      for (final status in activeStatuses) {
        widgets.add(_buildNextTargetCard(context, status, isPaused: false));
      }
    }

    if (pausedStatuses.isNotEmpty) {
      widgets.add(const SizedBox(height: 8));
      widgets.add(
        InkWell(
          key: const ValueKey('toggle_paused_exercises_button'),
          onTap: () => setState(() => _showPausedExercises = !_showPausedExercises),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.surfaceBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.pause_circle_outline, size: 16, color: AppTheme.textMuted),
                    const SizedBox(width: 8),
                    Text(
                      'Paused Exercises (${pausedStatuses.length})',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
                Icon(
                  _showPausedExercises ? Icons.expand_less : Icons.expand_more,
                  color: AppTheme.textMuted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      );

      if (_showPausedExercises) {
        widgets.add(const SizedBox(height: 10));
        for (final status in pausedStatuses) {
          widgets.add(_buildNextTargetCard(context, status, isPaused: true));
        }
      }
    }

    return widgets;
  }

  Widget _buildNextTargetCard(BuildContext context, ExerciseRecordStatus status, {required bool isPaused}) {
    final ex = status.exercise;
    final oldestAge = status.oldestRecord.formattedAge();

    return Card(
      key: ValueKey('next_target_card_${ex.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ExerciseDetailScreen(exercise: ex),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ex.name,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: isPaused ? AppTheme.textSecondary : AppTheme.textPrimary,
                          ),
                        ),
                        if (ex.category != null || (ex.machineSettings != null && ex.machineSettings!.isNotEmpty)) ...[
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (ex.category != null) ex.category,
                              if (ex.machineSettings != null && ex.machineSettings!.isNotEmpty) '⚙️ ${ex.machineSettings}'
                            ].join(' • '),
                            style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Longest Unbroken Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isPaused ? AppTheme.textMuted : AppTheme.accentOrange).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: (isPaused ? AppTheme.textMuted : AppTheme.accentOrange).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.hourglass_bottom,
                          size: 13,
                          color: isPaused ? AppTheme.textMuted : AppTheme.accentOrange,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${status.oldestMetricLabel} • $oldestAge',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isPaused ? AppTheme.textMuted : AppTheme.accentOrange,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onTogglePause != null) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      key: ValueKey('pause_toggle_${ex.id}'),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: Icon(
                        isPaused ? Icons.play_circle_outline : Icons.pause_circle_outline,
                        size: 22,
                        color: isPaused ? AppTheme.accentGreen : AppTheme.textMuted,
                      ),
                      tooltip: isPaused ? 'Unpause exercise' : 'Pause exercise',
                      onPressed: () => widget.onTogglePause!(ex.id),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),

              // 3-Metric Record Breakdown
              Row(
                children: [
                  Expanded(
                    child: _MetricMiniCell(
                      label: 'MAX WEIGHT',
                      value: '${_formatVal(status.maxWeight.value)} ${widget.unit}',
                      age: status.maxWeight.formattedAge(),
                      isOldest: status.oldestMetric == 'weight' && !isPaused,
                    ),
                  ),
                  Expanded(
                    child: _MetricMiniCell(
                      label: 'MAX VOL/SET',
                      value: '${_formatVal(status.maxSetVolume.value)} ${widget.unit}',
                      age: status.maxSetVolume.formattedAge(),
                      isOldest: status.oldestMetric == 'set_volume' && !isPaused,
                    ),
                  ),
                  Expanded(
                    child: _MetricMiniCell(
                      label: 'VOLUME',
                      value: '${_formatVal(status.maxWorkoutVolume.value)} ${widget.unit}',
                      age: status.maxWorkoutVolume.formattedAge(),
                      isOldest: status.oldestMetric == 'volume' && !isPaused,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricMiniCell extends StatelessWidget {
  final String label;
  final String value;
  final String age;
  final bool isOldest;

  const _MetricMiniCell({
    required this.label,
    required this.value,
    required this.age,
    required this.isOldest,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.bold,
            color: isOldest ? AppTheme.accentOrange : AppTheme.textMuted,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: isOldest ? AppTheme.accentOrange : AppTheme.textPrimary,
          ),
        ),
        Text(
          age,
          style: TextStyle(
            fontSize: 11,
            color: isOldest ? AppTheme.accentOrange.withValues(alpha: 0.85) : AppTheme.textMuted,
          ),
        ),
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
