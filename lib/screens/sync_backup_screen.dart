import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../constants/app_version.dart';
import '../database/db_helper.dart';
import '../services/drive_sync_service.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';

class SyncBackupScreen extends StatefulWidget {
  const SyncBackupScreen({super.key});

  @override
  State<SyncBackupScreen> createState() => _SyncBackupScreenState();
}

class _SyncBackupScreenState extends State<SyncBackupScreen> {
  final DriveSyncService _driveService = DriveSyncService();
  String? _lastSyncTime;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _initDrive();
  }

  Future<void> _initDrive() async {
    final timeStr = await _driveService.getLastSyncTime();
    if (mounted) {
      setState(() {
        _lastSyncTime = timeStr;
      });
    }
  }

  Future<void> _backupToDrive() async {
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<WorkoutProvider>();
    setState(() => _isSyncing = true);
    final success = await _driveService.backupToGoogleDrive();
    final timeStr = await _driveService.getLastSyncTime();
    await provider.refreshBackupStatus();
    if (mounted) {
      setState(() {
        _isSyncing = false;
        _lastSyncTime = timeStr;
      });
      if (success) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Backup ready! Select Google Drive to save to your cloud storage.'),
            backgroundColor: AppTheme.accentGreen,
          ),
        );
      }
    }
  }

  Future<void> _restoreFromDrive() async {
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<WorkoutProvider>();

    setState(() => _isSyncing = true);
    final result = await _driveService.restoreFromGoogleDrive();
    if (result.isSuccess) {
      await provider.loadWorkouts();
      await provider.loadExercises();
      await provider.loadExerciseProgress();
    }
    final timeStr = await _driveService.getLastSyncTime();
    await provider.refreshBackupStatus();
    if (mounted) {
      setState(() {
        _isSyncing = false;
        _lastSyncTime = timeStr;
      });
      if (result.isSuccess) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Database restored successfully!'),
            backgroundColor: AppTheme.accentGreen,
          ),
        );
      } else if (result.errorMessage != null) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Restore failed: ${result.errorMessage}'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkoutProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Google Drive & Settings'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.cardBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: Text(
                  AppVersion.displayVersion,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Google Drive Card
          Card(
            color: AppTheme.surfaceBg,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.cardBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.cloud_sync, color: AppTheme.accentGreen, size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Google Drive Backup',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'Sync your workouts and settings to Google Drive',
                              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Builder(
                    builder: (context) {
                      final provider = context.watch<WorkoutProvider>();
                      final bool isOverdue = provider.isBackupOverdue;

                      if (_lastSyncTime == null && !isOverdue) {
                        return const SizedBox.shrink();
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isOverdue ? AppTheme.accentOrange.withValues(alpha: 0.15) : AppTheme.cardBg,
                            borderRadius: BorderRadius.circular(8),
                            border: isOverdue ? Border.all(color: AppTheme.accentOrange.withValues(alpha: 0.4)) : null,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                isOverdue ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                                size: 14,
                                color: isOverdue ? AppTheme.accentOrange : AppTheme.accentGreen,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _lastSyncTime != null
                                      ? 'Last Backup: ${DateFormat('dd MMM yyyy, HH:mm').format(DateTime.parse(_lastSyncTime!))}${provider.hasWorkoutsAfterBackup ? ' • New workouts since backup' : (isOverdue ? ' • Overdue (> 5 days)' : '')}'
                                      : 'No backups recorded yet • Backup recommended',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isOverdue ? AppTheme.accentOrange : AppTheme.textSecondary,
                                    fontWeight: isOverdue ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _isSyncing ? null : _backupToDrive,
                          icon: _isSyncing
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.cloud_upload_outlined, size: 18),
                          label: const Text('Backup to Drive'),
                          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.accentGreen),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSyncing ? null : _restoreFromDrive,
                          icon: const Icon(Icons.cloud_download_outlined, size: 18),
                          label: const Text('Restore Backup'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // App Preferences Card
          Card(
            color: AppTheme.surfaceBg,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'GYM PREFERENCES',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.textMuted, letterSpacing: 0.8),
                  ),
                  const SizedBox(height: 10),

                  // Weight Unit
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Weight Unit', style: TextStyle(fontWeight: FontWeight.w600)),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'kg', label: Text('KG')),
                          ButtonSegment(value: 'lbs', label: Text('LBS')),
                        ],
                        selected: {provider.weightUnit},
                        onSelectionChanged: (set) {
                          provider.updateSettings(weightUnit: set.first);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Default Rest Timer
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Default Rest Timer', style: TextStyle(fontWeight: FontWeight.w600)),
                      DropdownButton<int>(
                        key: const ValueKey('default_rest_timer_dropdown'),
                        value: [15, 30, 45, 60, 90, 120, 180, 300].contains(provider.defaultRestDuration)
                            ? provider.defaultRestDuration
                            : 90,
                        dropdownColor: AppTheme.cardBg,
                        items: const [
                          DropdownMenuItem(value: 15, child: Text('15 sec')),
                          DropdownMenuItem(value: 30, child: Text('30 sec')),
                          DropdownMenuItem(value: 45, child: Text('45 sec')),
                          DropdownMenuItem(value: 60, child: Text('60 sec')),
                          DropdownMenuItem(value: 90, child: Text('90 sec')),
                          DropdownMenuItem(value: 120, child: Text('2 min')),
                          DropdownMenuItem(value: 180, child: Text('3 min')),
                          DropdownMenuItem(value: 300, child: Text('5 min')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            provider.updateSettings(defaultRestDuration: val);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Auto Start Rest Timer
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-start rest timer on set complete', style: TextStyle(fontSize: 14)),
                    value: provider.autoStartRestTimer,
                    activeTrackColor: AppTheme.accentGreen,
                    onChanged: (val) => provider.updateSettings(autoStartRestTimer: val),
                  ),

                  // Sound on finish
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Play beep sound when rest timer finishes', style: TextStyle(fontSize: 14)),
                    value: provider.soundOnTimerEnd,
                    activeTrackColor: AppTheme.accentGreen,
                    onChanged: (val) => provider.updateSettings(soundOnTimerEnd: val),
                  ),

                  // Vibration on finish
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Vibrate when rest timer finishes', style: TextStyle(fontSize: 14)),
                    value: provider.vibrateOnTimerEnd,
                    activeTrackColor: AppTheme.accentGreen,
                    onChanged: (val) => provider.updateSettings(vibrateOnTimerEnd: val),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Danger Zone / Clear Data
          OutlinedButton.icon(
            onPressed: () {
              final nav = Navigator.of(context);
              final prov = context.read<WorkoutProvider>();

              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  backgroundColor: AppTheme.surfaceBg,
                  title: const Text('Reset All Data?'),
                  content: const Text('This will wipe all custom workouts and restore default exercise templates.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () async {
                        await DBHelper.instance.clearAllData();
                        await prov.loadWorkouts();
                        await prov.loadExercises();
                        nav.pop();
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                      child: const Text('Reset Database'),
                    ),
                  ],
                ),
              );
            },
            icon: const Icon(Icons.delete_forever, color: Colors.redAccent, size: 18),
            label: const Text('Reset Database to Defaults', style: TextStyle(color: Colors.redAccent)),
            style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.redAccent)),
          ),
          const SizedBox(height: 28),

          // App Version Footer
          Center(
            child: Text(
              'GymBook ${AppVersion.displayVersion}',
              key: const ValueKey('app_version_text'),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
