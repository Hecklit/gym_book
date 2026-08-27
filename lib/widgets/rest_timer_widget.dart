import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/workout_provider.dart';
import '../theme/app_theme.dart';

class RestTimerBanner extends StatelessWidget {
  const RestTimerBanner({super.key});

  String _formatSeconds(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<WorkoutProvider>(
      builder: (context, provider, child) {
        if (!provider.isTimerRunning && provider.restTimerRemaining <= 0) {
          return const SizedBox.shrink();
        }

        final remaining = provider.restTimerRemaining;
        final total = provider.restTimerTotal > 0 ? provider.restTimerTotal : 90;
        final progress = (remaining / total).clamp(0.0, 1.0);

        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceBg,
            border: const Border(top: BorderSide(color: AppTheme.cardBorder)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                // Circular Progress Indicator
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: CircularProgressIndicator(
                        value: progress,
                        backgroundColor: AppTheme.cardBorder,
                        color: AppTheme.accentGreen,
                        strokeWidth: 4,
                      ),
                    ),
                    const Icon(Icons.timer_outlined, size: 20, color: AppTheme.accentGreen),
                  ],
                ),
                const SizedBox(width: 14),

                // Timer text and label
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'REST TIMER',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      Text(
                        _formatSeconds(remaining),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),

                // +15s Quick Add
                TextButton(
                  onPressed: () => provider.addTimerSeconds(15),
                  style: TextButton.styleFrom(
                    backgroundColor: AppTheme.cardBg,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    minimumSize: const Size(40, 36),
                  ),
                  child: const Text(
                    '+15s',
                    style: TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),

                // +30s Quick Add
                TextButton(
                  onPressed: () => provider.addTimerSeconds(30),
                  style: TextButton.styleFrom(
                    backgroundColor: AppTheme.cardBg,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    minimumSize: const Size(40, 36),
                  ),
                  child: const Text(
                    '+30s',
                    style: TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 6),

                // Stop / Done Button
                IconButton.filledTonal(
                  onPressed: () => provider.stopRestTimer(),
                  icon: const Icon(Icons.close, size: 18),
                  style: IconButton.styleFrom(
                    backgroundColor: AppTheme.cardBg,
                    foregroundColor: AppTheme.textSecondary,
                  ),
                  tooltip: 'Skip Timer',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
