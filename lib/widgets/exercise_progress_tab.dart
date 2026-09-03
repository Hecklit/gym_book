import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/exercise_progress.dart';
import '../screens/exercise_detail_screen.dart';
import '../theme/app_theme.dart';

/// Modularized exercise progression & statistics tab widget.
class ExerciseProgressTab extends StatefulWidget {
  final List<ExerciseProgress> progressList;
  final String unit;
  final int totalWorkouts;

  const ExerciseProgressTab({
    super.key,
    required this.progressList,
    required this.unit,
    required this.totalWorkouts,
  });

  @override
  State<ExerciseProgressTab> createState() => _ExerciseProgressTabState();
}

class _ExerciseProgressTabState extends State<ExerciseProgressTab> {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _showRecentOnly = false; // false = Overall (first vs latest), true = Recent (last 2 sessions)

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
