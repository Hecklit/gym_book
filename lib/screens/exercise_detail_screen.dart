import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../database/db_helper.dart';
import '../models/exercise.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/machine_settings_dialog.dart';

class ExerciseDetailScreen extends StatefulWidget {
  final Exercise exercise;

  const ExerciseDetailScreen({super.key, required this.exercise});

  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  late Exercise _currentExercise;
  List<Map<String, dynamic>> _history = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _currentExercise = widget.exercise;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await DBHelper.instance.getExerciseHistory(_currentExercise.id);
    setState(() {
      _history = history;
      _isLoading = false;
    });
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

    // Calculate max weight and estimated 1RM
    double maxWeight = 0;
    double max1RM = 0;
    for (final row in _history) {
      final w = (row['weight'] as num).toDouble();
      final r1 = (row['estimated_1rm'] as num).toDouble();
      if (w > maxWeight) maxWeight = w;
      if (r1 > max1RM) max1RM = r1;
    }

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
                const SizedBox(height: 14),

                // PR / Stat Cards
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('HEAVIEST WEIGHT', style: TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            Text(
                              '${maxWeight % 1 == 0 ? maxWeight.toInt() : maxWeight} $unit',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.accentOrange),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('EST. 1-REP MAX', style: TextStyle(fontSize: 10, color: AppTheme.textMuted, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 4),
                            Text(
                              '${max1RM.toStringAsFixed(1)} $unit',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: AppTheme.accentGreen),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Chart Progression (if history exists)
                if (_history.length >= 2) ...[
                  const Text(
                    'Strength Progression',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 200,
                    padding: const EdgeInsets.only(right: 18, left: 6, top: 16, bottom: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: LineChart(
                      LineChartData(
                        gridData: const FlGridData(show: false),
                        titlesData: const FlTitlesData(
                          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: _history.asMap().entries.map((e) {
                              final w = (e.value['weight'] as num).toDouble();
                              return FlSpot(e.key.toDouble(), w);
                            }).toList(),
                            isCurved: true,
                            color: AppTheme.accentGreen,
                            barWidth: 3,
                            dotData: const FlDotData(show: true),
                            belowBarData: BarAreaData(
                              show: true,
                              color: AppTheme.accentGreen.withValues(alpha: 0.15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                // Workout Logs History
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

                    return Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        title: Text(
                          '${weight % 1 == 0 ? weight.toInt() : weight} $unit  ×  $reps reps',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                        subtitle: note != null && note.isNotEmpty
                            ? Text(note, style: const TextStyle(color: AppTheme.accentOrange, fontSize: 12))
                            : null,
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
}
