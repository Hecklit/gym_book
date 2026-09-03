import 'dart:async';
import 'package:flutter/foundation.dart';

/// Clean, decoupled service managing rest countdown timers and timer state notifications.
class RestTimerService extends ChangeNotifier {
  static final RestTimerService _instance = RestTimerService._internal();
  factory RestTimerService() => _instance;
  RestTimerService._internal();

  Timer? _timer;
  int _remainingSeconds = 0;
  int _totalSeconds = 90;
  bool _isRunning = false;
  VoidCallback? _onTimerFinished;

  int get remainingSeconds => _remainingSeconds;
  int get totalSeconds => _totalSeconds;
  bool get isRunning => _isRunning;

  double get progress => _totalSeconds > 0 ? (_totalSeconds - _remainingSeconds) / _totalSeconds : 0.0;

  String get formattedTime {
    final mins = _remainingSeconds ~/ 60;
    final secs = _remainingSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  void setOnTimerFinished(VoidCallback? callback) {
    _onTimerFinished = callback;
  }

  void start([int durationSeconds = 90]) {
    _timer?.cancel();
    _totalSeconds = durationSeconds;
    _remainingSeconds = durationSeconds;
    _isRunning = true;
    notifyListeners();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 1) {
        _remainingSeconds--;
        notifyListeners();
      } else {
        stop();
        _onTimerFinished?.call();
      }
    });
  }

  void addSeconds(int seconds) {
    _remainingSeconds += seconds;
    _totalSeconds += seconds;
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _isRunning = false;
    _remainingSeconds = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
