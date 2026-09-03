import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../database/db_helper.dart';
import '../domain/progression_calculator.dart';
import '../models/exercise.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/machine_settings_dialog.dart';

enum ExerciseStatTab {
  highestWeight,
  workoutVolume,
  highestSetVolume,
}

class ExerciseDetailScreen extends StatefulWidget {
  final Exercise exercise;

  const ExerciseDetailScreen({super.key, required this.exercise});

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  late Exercise _currentExercise;
  List<Map<String, dynamic>> _history = [];
  List<ExerciseWorkoutStats> _workoutStats = [];
  bool _isLoading = true;
  ExerciseStatTab _selectedTab = ExerciseStatTab.highestWeight;

  @override
  void initState() {
    super.initState();
    _currentExercise = widget.exercise;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await DBHelper.instance.getExerciseHistory(_currentExercise.id);
    final stats = ProgressionCalculator.computeExerciseWorkoutStats(history);
    setState(() {
      _history = history;
      _workoutStats = stats;
      _isLoading = false;
    });
  }

  String _formatNum(double val) {
    if (val % 1 == 0) return val.toInt().toString();
    return val.toStringAsFixed(1);
  }

  String _formatLargeNum(double val) {
    if (val >= 10000) {
      return NumberFormat('#,###').format(val.round());
    }
    return _formatNum(val);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();
    final unit = provider.weightUnit;

    // Find the latest version of exercise from provider
    final liveEx = provider.exercises.firstWhere(
      (e) => e.id == _currentExercise.id,
      orElse: () => _currentExercise,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(liveEx.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Machine Settings',
            onPressed: () async {
              await showDialog(
                context: context,
                builder: (_) => MachineSettingsDialog(exercise: liveEx),
              );
              setState(() {
                _currentExercise = provider.exercises.firstWhere(
                  (e) => e.id == _currentExercise.id,
                  orElse: () => _currentExercise,
                );
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
            tooltip: 'Delete Exercise',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: AppTheme.surfaceBg,
                  title: Text('Delete "${liveEx.name}"?'),
                  content: const Text(
                    'Are you sure you want to delete this exercise? Any past logged sets and machine settings will be permanently removed.',
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await provider.deleteExercise(liveEx.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Deleted "${liveEx.name}"')),
                          );
                          Navigator.pop(context);
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Machine Settings Card
                Card(
                  color: AppTheme.surfaceBg,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.tune, color: AppTheme.accentCyan, size: 20),
                                SizedBox(width: 8),
                                Text(
                                  'MACHINE SETTINGS',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textMuted,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                            TextButton(
                              onPressed: () => showDialog(
                                context: context,
                                builder: (_) => MachineSettingsDialog(exercise: liveEx),
                              ),
                              child: const Text('Edit', style: TextStyle(color: AppTheme.accentCyan)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          liveEx.machineSettings != null && liveEx.machineSettings!.isNotEmpty
                              ? liveEx.machineSettings!
                              : 'No machine settings configured yet (e.g. Seat 3 Knee 14.5 Feet 4)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: liveEx.machineSettings != null && liveEx.machineSettings!.isNotEmpty
                                ? AppTheme.textPrimary
                                : AppTheme.textMuted,
                          ),
                        ),
                        if (liveEx.notes != null && liveEx.notes!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          const Divider(),
                          const SizedBox(height: 4),
                          Text(
                            'Cues: ${liveEx.notes!}',
                            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 3 Statistics Tabs Selector
                _buildStatTabs(),
                const SizedBox(height: 14),

                // Tab Specific Content (Graph + Stat Cards)
                _buildTabContent(unit),
                const SizedBox(height: 20),

                // Full Set Logs History
                const Text(
                  'Set History',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                if (_history.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Center(
                      child: Text(
                        'No history logged for this exercise yet.',
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    ),
                  )
                else
                  ..._history.reversed.map((row) {
                    final date = DateTime.fromMillisecondsSinceEpoch(row['start_time'] as int);
                    final weight = (row['weight'] as num).toDouble();
                    final reps = row['reps'] as int;
                    final note = row['note'] as String?;
                    final isWarmup = (row['is_warmup'] as int? ?? 0) == 1;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        leading: isWarmup
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentOrange.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text('W', style: TextStyle(color: AppTheme.accentOrange, fontWeight: FontWeight.bold, fontSize: 11)),
                              )
                            : null,
                        title: Text(
                          '${weight % 1 == 0 ? weight.toInt() : weight} $unit  ×  $reps reps',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        subtitle: Row(
                          children: [
                            Text(
                              'Vol: ${_formatLargeNum(weight * reps)} $unit',
                              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                            ),
                            if (note != null && note.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  note,
                                  style: const TextStyle(color: AppTheme.accentOrange, fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                        trailing: Text(
                          DateFormat('dd.MM.yy').format(date),
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                        ),
                      ),
                    );
                  }),
              ],
            ),
    );
  }

  Widget _buildStatTabs() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _buildTabButton(
            tab: ExerciseStatTab.highestWeight,
            label: 'Highest Weight',
            icon: Icons.fitness_center,
            activeColor: AppTheme.accentGreen,
          ),
          _buildTabButton(
            tab: ExerciseStatTab.workoutVolume,
            label: 'Workout Volume',
            icon: Icons.layers,
            activeColor: AppTheme.accentCyan,
          ),
          _buildTabButton(
            tab: ExerciseStatTab.highestSetVolume,
            label: 'Best Set Vol.',
            icon: Icons.star_rounded,
            activeColor: AppTheme.accentOrange,
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    required ExerciseStatTab tab,
    required String label,
    required IconData icon,
    required Color activeColor,
  }) {
    final isSelected = _selectedTab == tab;

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedTab = tab),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected ? activeColor.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: isSelected ? Border.all(color: activeColor.withValues(alpha: 0.4)) : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? activeColor : AppTheme.textMuted,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? activeColor : AppTheme.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(String unit) {
    if (_workoutStats.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.surfaceBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.cardBorder),
        ),
        child: const Center(
          child: Text(
            'Log workout sessions to unlock progression charts.',
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ),
      );
    }

    switch (_selectedTab) {
      case ExerciseStatTab.highestWeight:
        return _buildHighestWeightView(unit);
      case ExerciseStatTab.workoutVolume:
        return _buildWorkoutVolumeView(unit);
      case ExerciseStatTab.highestSetVolume:
        return _buildHighestSetVolumeView(unit);
    }
  }

  Widget _buildHighestWeightView(String unit) {
    double allTimeMax = 0;
    int allTimeReps = 0;
    for (final s in _workoutStats) {
      if (s.highestWeight > allTimeMax) {
        allTimeMax = s.highestWeight;
        allTimeReps = s.highestWeightReps;
      }
    }

    final latest = _workoutStats.last;
    final previous = _workoutStats.length >= 2 ? _workoutStats[_workoutStats.length - 2] : null;
    final delta = previous != null ? latest.highestWeight - previous.highestWeight : 0.0;
    final deltaPercent = (previous != null && previous.highestWeight > 0)
        ? (delta / previous.highestWeight) * 100
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // PR & Summary Cards
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'ALL-TIME MAX WEIGHT',
                value: '${_formatNum(allTimeMax)} $unit',
                subtitle: allTimeReps > 0 ? '$allTimeReps reps PR' : 'Peak weight',
                color: AppTheme.accentGreen,
                icon: Icons.emoji_events,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricCard(
                title: 'LATEST WORKOUT',
                value: '${_formatNum(latest.highestWeight)} $unit',
                subtitle: previous != null
                    ? '${delta >= 0 ? '+' : ''}${_formatNum(delta)} $unit (${deltaPercent >= 0 ? '+' : ''}${deltaPercent.toStringAsFixed(1)}%)'
                    : '${latest.highestWeightReps} reps',
                color: delta > 0
                    ? AppTheme.accentGreen
                    : (delta < 0 ? Colors.redAccent : AppTheme.textSecondary),
                icon: Icons.history,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Line Chart
        _buildLineChart(
          title: 'Highest Weight per Workout',
          color: AppTheme.accentGreen,
          spots: _workoutStats.asMap().entries.map((e) {
            return FlSpot(e.key.toDouble(), e.value.highestWeight);
          }).toList(),
          tooltipBuilder: (index) {
            final stat = _workoutStats[index];
            return '${_formatNum(stat.highestWeight)} $unit (${stat.highestWeightReps} reps)\n${DateFormat('dd.MM.yy').format(stat.date)}';
          },
          unit: unit,
        ),
      ],
    );
  }

  Widget _buildWorkoutVolumeView(String unit) {
    double allTimeMaxVolume = 0;
    double totalLifetimeVolume = 0;
    for (final s in _workoutStats) {
      if (s.totalVolume > allTimeMaxVolume) {
        allTimeMaxVolume = s.totalVolume;
      }
      totalLifetimeVolume += s.totalVolume;
    }

    final latest = _workoutStats.last;
    final previous = _workoutStats.length >= 2 ? _workoutStats[_workoutStats.length - 2] : null;
    final delta = previous != null ? latest.totalVolume - previous.totalVolume : 0.0;
    final deltaPercent = (previous != null && previous.totalVolume > 0)
        ? (delta / previous.totalVolume) * 100
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // PR & Summary Cards
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'PEAK WORKOUT VOLUME',
                value: '${_formatLargeNum(allTimeMaxVolume)} $unit',
                subtitle: 'Total: ${_formatLargeNum(totalLifetimeVolume)} $unit',
                color: AppTheme.accentCyan,
                icon: Icons.layers,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricCard(
                title: 'LATEST SESSION VOL.',
                value: '${_formatLargeNum(latest.totalVolume)} $unit',
                subtitle: previous != null
                    ? '${delta >= 0 ? '+' : ''}${_formatLargeNum(delta)} $unit (${deltaPercent >= 0 ? '+' : ''}${deltaPercent.toStringAsFixed(1)}%)'
                    : '${latest.totalSets} completed sets',
                color: delta > 0
                    ? AppTheme.accentCyan
                    : (delta < 0 ? Colors.redAccent : AppTheme.textSecondary),
                icon: Icons.history,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Line Chart
        _buildLineChart(
          title: 'Volume per Workout',
          color: AppTheme.accentCyan,
          spots: _workoutStats.asMap().entries.map((e) {
            return FlSpot(e.key.toDouble(), e.value.totalVolume);
          }).toList(),
          tooltipBuilder: (index) {
            final stat = _workoutStats[index];
            return '${_formatLargeNum(stat.totalVolume)} $unit (${stat.totalSets} sets)\n${DateFormat('dd.MM.yy').format(stat.date)}';
          },
          unit: unit,
        ),
      ],
    );
  }

  Widget _buildHighestSetVolumeView(String unit) {
    double allTimeMaxSetVolume = 0;
    double allTimeWeight = 0;
    int allTimeReps = 0;
    for (final s in _workoutStats) {
      if (s.highestSetVolume > allTimeMaxSetVolume) {
        allTimeMaxSetVolume = s.highestSetVolume;
        allTimeWeight = s.highestSetVolumeWeight;
        allTimeReps = s.highestSetVolumeReps;
      }
    }

    final latest = _workoutStats.last;
    final previous = _workoutStats.length >= 2 ? _workoutStats[_workoutStats.length - 2] : null;
    final delta = previous != null ? latest.highestSetVolume - previous.highestSetVolume : 0.0;
    final deltaPercent = (previous != null && previous.highestSetVolume > 0)
        ? (delta / previous.highestSetVolume) * 100
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // PR & Summary Cards
        Row(
          children: [
            Expanded(
              child: _buildMetricCard(
                title: 'PEAK SET VOLUME',
                value: '${_formatLargeNum(allTimeMaxSetVolume)} $unit',
                subtitle: allTimeWeight > 0 ? '${_formatNum(allTimeWeight)} $unit × $allTimeReps reps' : 'Single set PR',
                color: AppTheme.accentOrange,
                icon: Icons.star_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildMetricCard(
                title: 'LATEST BEST SET',
                value: '${_formatLargeNum(latest.highestSetVolume)} $unit',
                subtitle: previous != null
                    ? '${delta >= 0 ? '+' : ''}${_formatLargeNum(delta)} $unit (${deltaPercent >= 0 ? '+' : ''}${deltaPercent.toStringAsFixed(1)}%)'
                    : '${_formatNum(latest.highestSetVolumeWeight)} $unit × ${latest.highestSetVolumeReps} reps',
                color: delta > 0
                    ? AppTheme.accentOrange
                    : (delta < 0 ? Colors.redAccent : AppTheme.textSecondary),
                icon: Icons.history,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Line Chart
        _buildLineChart(
          title: 'Highest Volume per Set',
          color: AppTheme.accentOrange,
          spots: _workoutStats.asMap().entries.map((e) {
            return FlSpot(e.key.toDouble(), e.value.highestSetVolume);
          }).toList(),
          tooltipBuilder: (index) {
            final stat = _workoutStats[index];
            return '${_formatLargeNum(stat.highestSetVolume)} $unit (${_formatNum(stat.highestSetVolumeWeight)} $unit × ${stat.highestSetVolumeReps})\n${DateFormat('dd.MM.yy').format(stat.date)}';
          },
          unit: unit,
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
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
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 9, color: AppTheme.textMuted, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 14, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildLineChart({
    required String title,
    required Color color,
    required List<FlSpot> spots,
    required String Function(int index) tooltipBuilder,
    required String unit,
  }) {
    if (spots.length < 2) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.surfaceBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.cardBorder),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.show_chart, color: color.withValues(alpha: 0.5), size: 32),
              const SizedBox(height: 8),
              Text(
                'Log at least 2 workouts to render "$title" progression graph.',
                style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    final yRange = (maxY - minY).abs();
    final chartMinY = (minY - yRange * 0.15).clamp(0.0, double.infinity);
    final chartMaxY = maxY + (yRange == 0 ? 10.0 : yRange * 0.15);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        Container(
          height: 210,
          padding: const EdgeInsets.only(right: 18, left: 10, top: 18, bottom: 10),
          decoration: BoxDecoration(
            color: AppTheme.surfaceBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.cardBorder),
          ),
          child: LineChart(
            LineChartData(
              minY: chartMinY,
              maxY: chartMaxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: yRange > 0 ? yRange / 3 : 10,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: AppTheme.cardBorder.withValues(alpha: 0.5),
                  strokeWidth: 1,
                  dashArray: [4, 4],
                ),
              ),
              titlesData: FlTitlesData(
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 42,
                    getTitlesWidget: (value, meta) {
                      if (value == meta.min || value == meta.max) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        _formatLargeNum(value),
                        style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    interval: spots.length > 5 ? (spots.length / 4).ceilToDouble() : 1,
                    getTitlesWidget: (value, meta) {
                      final idx = value.toInt();
                      if (idx >= 0 && idx < _workoutStats.length) {
                        final date = _workoutStats[idx].date;
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            DateFormat('dd.MM').format(date),
                            style: const TextStyle(color: AppTheme.textMuted, fontSize: 10),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppTheme.cardBg,
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final idx = spot.x.toInt();
                      final text = tooltipBuilder(idx);
                      return LineTooltipItem(
                        text,
                        TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  curveSmoothness: 0.25,
                  color: color,
                  barWidth: 3,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) {
                      return FlDotCirclePainter(
                        radius: 4,
                        color: color,
                        strokeWidth: 2,
                        strokeColor: AppTheme.surfaceBg,
                      );
                    },
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    color: color.withValues(alpha: 0.15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
