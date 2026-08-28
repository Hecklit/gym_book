import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ActiveWorkoutTimerText extends StatefulWidget {
  final DateTime startTime;
  final TextStyle? style;

  const ActiveWorkoutTimerText({
    super.key,
    required this.startTime,
    this.style,
  });

  @override
  State<ActiveWorkoutTimerText> createState() => _ActiveWorkoutTimerTextState();
}

class _ActiveWorkoutTimerTextState extends State<ActiveWorkoutTimerText> {
  Timer? _timer;
  late Duration _elapsed;

  @override
  void initState() {
    super.initState();
    _elapsed = DateTime.now().difference(widget.startTime);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsed = DateTime.now().difference(widget.startTime);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      _formatDuration(_elapsed),
      style: widget.style ??
          const TextStyle(
            fontSize: 12,
            color: AppTheme.accentGreen,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
    );
  }
}
