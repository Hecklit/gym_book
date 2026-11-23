import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/exercise.dart';
import '../models/exercise_progress.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';
import '../database/db_helper.dart';
import '../domain/progression_calculator.dart';
import 'rest_timer_service.dart';
import 'sound_service.dart';

class WorkoutProvider extends ChangeNotifier {
  static const _uuid = Uuid();
  final DBHelper _dbHelper = DBHelper.instance;
  final RestTimerService _timerService = RestTimerService();

  WorkoutProvider() {
    _timerService.addListener(_onTimerServiceTick);
  }

  void _onTimerServiceTick() {
    notifyListeners();
  }

  // Exercises
  List<Exercise> _exercises = [];
  List<Exercise> get exercises => _exercises;

  // Exercise Progression Stats
  List<ExerciseProgress> _exerciseProgress = [];
  List<ExerciseProgress> get exerciseProgress => _exerciseProgress;

  // Exercise Record Statuses (for Longest Unbroken Records)
  List<ExerciseRecordStatus> _exerciseRecordStatuses = [];
  List<ExerciseRecordStatus> get exerciseRecordStatuses => _exerciseRecordStatuses;

  // Workouts History
  List<Workout> _workouts = [];
  List<Workout> get workouts => _workouts;

  // Personal Bests broken per workout (workoutId -> List<WorkoutPR>)
  Map<String, List<WorkoutPR>> _workoutPRs = {};
  Map<String, List<WorkoutPR>> get workoutPRs => _workoutPRs;
  List<WorkoutPR> getPRsForWorkout(String workoutId) => _workoutPRs[workoutId] ?? const [];

  // Active Workout Session
  Workout? _activeWorkout;
  Workout? get activeWorkout => _activeWorkout;
  bool get isWorkoutActive => _activeWorkout != null;

  // List of exercises in current workout
  List<Exercise> _activeExercises = [];
  List<Exercise> get activeExercises => _activeExercises;

  // Previous sets cache: exerciseId -> List<WorkoutSet>
  final Map<String, List<WorkoutSet>> _previousSetsCache = {};
  Map<String, List<WorkoutSet>> get previousSetsCache => _previousSetsCache;

  // PR Targets cache: exerciseId -> ExercisePRTargets
  final Map<String, ExercisePRTargets> _prTargetsCache = {};
  Map<String, ExercisePRTargets> get prTargetsCache => _prTargetsCache;
  ExercisePRTargets? getPRTargets(String exerciseId) => _prTargetsCache[exerciseId];

  // Exercise Preset Sets cache: exerciseId -> {'last'|'weight'|'set_volume'|'volume' -> List<WorkoutSet>}
  final Map<String, Map<String, List<WorkoutSet>>> _exercisePresetsCache = {};
  final Map<String, String> _selectedPresetCache = {};
  Map<String, List<WorkoutSet>>? getExercisePresets(String exerciseId) => _exercisePresetsCache[exerciseId];
  String getSelectedPreset(String exerciseId) => _selectedPresetCache[exerciseId] ?? 'last';

  // Read-only / Locked exercises in active workout
  final Set<String> _readOnlyExerciseIds = {};
  Set<String> get readOnlyExerciseIds => _readOnlyExerciseIds;
  bool isExerciseReadOnly(String exerciseId) => _readOnlyExerciseIds.contains(exerciseId);

  void toggleExerciseReadOnly(String exerciseId) {
    if (_readOnlyExerciseIds.contains(exerciseId)) {
      _readOnlyExerciseIds.remove(exerciseId);
    } else {
      _readOnlyExerciseIds.add(exerciseId);
    }
    notifyListeners();
  }

  void setExerciseReadOnly(String exerciseId, bool isReadOnly) {
    if (isReadOnly) {
      _readOnlyExerciseIds.add(exerciseId);
    } else {
      _readOnlyExerciseIds.remove(exerciseId);
    }
    notifyListeners();
  }

  // Rest Timer (Delegated to RestTimerService)
  RestTimerService get timerService => _timerService;
  int get restTimerRemaining => _timerService.remainingSeconds;
  int get restTimerTotal => _timerService.totalSeconds;
  bool get isTimerRunning => _timerService.isRunning;

  // User Settings
  String _weightUnit = 'kg';
  int _defaultRestDuration = 90;
  bool _autoStartRestTimer = true;
  bool _vibrateOnTimerEnd = true;
  bool _soundOnTimerEnd = true;

  String get weightUnit => _weightUnit;
  int get defaultRestDuration => _defaultRestDuration;
  bool get autoStartRestTimer => _autoStartRestTimer;
  bool get vibrateOnTimerEnd => _vibrateOnTimerEnd;
  bool get soundOnTimerEnd => _soundOnTimerEnd;

  // Backup Reminder State
  DateTime? _lastBackupTime;
  DateTime? _lastReminderDismissedDate;

  DateTime? get lastBackupTime => _lastBackupTime;

  bool get hasWorkoutsAfterBackup {
    if (_workouts.isEmpty) return false;
    if (_lastBackupTime == null) return true;
    return _workouts.any((w) => w.startTime.isAfter(_lastBackupTime!));
  }

  bool get isBackupOverdue {
    if (_workouts.isEmpty) return false;
    if (_lastBackupTime == null) return true;
    final hasNewWorkouts = hasWorkoutsAfterBackup;
    final isStale = DateTime.now().difference(_lastBackupTime!).inDays >= 5;
    return hasNewWorkouts || isStale;
  }

  bool get isBackupReminderVisible {
    if (!isBackupOverdue) return false;
    if (_lastReminderDismissedDate == null) return true;
    return DateTime.now().difference(_lastReminderDismissedDate!).inHours >= 24;
  }

  int get daysSinceLastBackup {
    if (_lastBackupTime == null) return -1;
    return DateTime.now().difference(_lastBackupTime!).inDays;
  }

  // Initialization
  Future<void> init() async {
    _timerService.stop();
    _timerService.setOnTimerFinished(_onTimerFinished);
    await loadSettings();
    await loadExercises();
    await loadWorkouts();
    await loadBackupStatus();
  }

  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _weightUnit = prefs.getString('weight_unit') ?? 'kg';
    _defaultRestDuration = prefs.getInt('default_rest_duration') ?? 90;
    _autoStartRestTimer = prefs.getBool('auto_start_rest_timer') ?? true;
    _vibrateOnTimerEnd = prefs.getBool('vibrate_on_timer_end') ?? true;
    _soundOnTimerEnd = prefs.getBool('sound_on_timer_end') ?? true;
    notifyListeners();
  }

  Future<void> loadBackupStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final lastSyncStr = prefs.getString('last_google_drive_sync');
    if (lastSyncStr != null) {
      _lastBackupTime = DateTime.tryParse(lastSyncStr);
    } else {
      _lastBackupTime = null;
    }

    final dismissedStr = prefs.getString('last_backup_reminder_dismissed');
    if (dismissedStr != null) {
      _lastReminderDismissedDate = DateTime.tryParse(dismissedStr);
    } else {
      _lastReminderDismissedDate = null;
    }
    notifyListeners();
  }

  Future<void> dismissBackupReminder() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    _lastReminderDismissedDate = now;
    await prefs.setString('last_backup_reminder_dismissed', now.toIso8601String());
    notifyListeners();
  }

  Future<void> refreshBackupStatus() async {
    await loadBackupStatus();
  }

  Future<void> updateSettings({
    String? weightUnit,
    int? defaultRestDuration,
    bool? autoStartRestTimer,
    bool? vibrateOnTimerEnd,
    bool? soundOnTimerEnd,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (weightUnit != null) {
      _weightUnit = weightUnit;
      await prefs.setString('weight_unit', weightUnit);
    }
    if (defaultRestDuration != null) {
      _defaultRestDuration = defaultRestDuration;
      await prefs.setInt('default_rest_duration', defaultRestDuration);
    }
    if (autoStartRestTimer != null) {
      _autoStartRestTimer = autoStartRestTimer;
      await prefs.setBool('auto_start_rest_timer', autoStartRestTimer);
    }
    if (vibrateOnTimerEnd != null) {
      _vibrateOnTimerEnd = vibrateOnTimerEnd;
      await prefs.setBool('vibrate_on_timer_end', vibrateOnTimerEnd);
    }
    if (soundOnTimerEnd != null) {
      _soundOnTimerEnd = soundOnTimerEnd;
      await prefs.setBool('sound_on_timer_end', soundOnTimerEnd);
    }
    notifyListeners();
  }

  // ================= EXERCISES =================

  Future<void> loadExercises() async {
    _exercises = await _dbHelper.getExercises();
    notifyListeners();
  }

  Future<Exercise> addExercise(String name, {String? category, String? machineSettings, String? notes}) async {
    final trimmedName = name.trim();
    // Check if an exercise with this name already exists
    final existing = _exercises.where((e) => e.name.toLowerCase() == trimmedName.toLowerCase()).firstOrNull;
    if (existing != null) {
      if ((machineSettings != null && machineSettings.isNotEmpty) || (notes != null && notes.isNotEmpty)) {
        final updated = existing.copyWith(
          machineSettings: machineSettings?.isNotEmpty == true ? machineSettings : existing.machineSettings,
          notes: notes?.isNotEmpty == true ? notes : existing.notes,
          category: category ?? existing.category,
        );
        await updateExercise(updated);
        return updated;
      }
      return existing;
    }

    final exercise = Exercise(
      id: _uuid.v4(),
      name: trimmedName,
      category: category ?? 'General',
      machineSettings: machineSettings,
      notes: notes,
      createdAt: DateTime.now(),
    );
    await _dbHelper.insertExercise(exercise);
    await loadExercises();
    return exercise;
  }

  Future<void> deleteExercise(String exerciseId) async {
    await _dbHelper.deleteExercise(exerciseId);
    if (_activeWorkout != null) {
      removeExerciseFromActiveWorkout(exerciseId);
    }
    await loadExercises();
    await loadWorkouts();
  }

  Future<void> updateExercise(Exercise exercise) async {
    await _dbHelper.updateExercise(exercise);
    await loadExercises();
    // Also update in active exercises if present
    final index = _activeExercises.indexWhere((e) => e.id == exercise.id);
    if (index != -1) {
      _activeExercises[index] = exercise;
      notifyListeners();
    }
  }

  Future<void> updateMachineSettings(String exerciseId, String settings) async {
    await _dbHelper.updateMachineSettings(exerciseId, settings);
    await loadExercises();
    final index = _activeExercises.indexWhere((e) => e.id == exerciseId);
    if (index != -1) {
      _activeExercises[index] = _activeExercises[index].copyWith(machineSettings: settings);
      notifyListeners();
    }
  }

  Future<void> setExercisePaused(String exerciseId, bool isPaused) async {
    final ex = _exercises.where((e) => e.id == exerciseId).firstOrNull ??
        await _dbHelper.getExerciseById(exerciseId);
    if (ex == null) return;
    final updated = ex.copyWith(isPaused: isPaused);
    await _dbHelper.updateExercise(updated);
    await loadExercises();
    await loadExerciseProgress();
    final index = _activeExercises.indexWhere((e) => e.id == exerciseId);
    if (index != -1) {
      _activeExercises[index] = updated;
      notifyListeners();
    }
  }

  Future<void> toggleExercisePaused(String exerciseId) async {
    final ex = _exercises.where((e) => e.id == exerciseId).firstOrNull ??
        await _dbHelper.getExerciseById(exerciseId);
    if (ex == null) return;
    await setExercisePaused(exerciseId, !ex.isPaused);
  }

  // ================= WORKOUT HISTORY & STATS =================

  Future<void> loadWorkouts() async {
    _workouts = await _dbHelper.getWorkouts(limit: 50);
    final exercisesMap = {for (var e in _exercises) e.id: e};
    _workoutPRs = ProgressionCalculator.computeWorkoutPRs(
      workouts: _workouts,
      exercisesMap: exercisesMap,
    );
    await loadExerciseProgress();
    notifyListeners();
  }

  Future<void> loadExerciseProgress() async {
    _exerciseProgress = await _dbHelper.getExercisesProgression();
    _exerciseRecordStatuses = await _dbHelper.getExerciseRecordStatuses();
    notifyListeners();
  }

  Future<void> deleteWorkout(String workoutId) async {
    await _dbHelper.deleteWorkout(workoutId);
    await loadWorkouts();
  }

  Future<void> updateExistingWorkout(Workout workout) async {
    await _dbHelper.updateWorkout(workout);
    await loadWorkouts();
  }

  // ================= ACTIVE WORKOUT =================

  Future<void> startWorkout({String? title, String focus = 'full_body'}) async {
    final now = DateTime.now();
    _activeWorkout = Workout(
      id: _uuid.v4(),
      title: title ?? 'Workout',
      startTime: now,
      isCompleted: false,
      focus: focus,
      sets: [],
    );
    _activeExercises = [];
    _previousSetsCache.clear();
    _prTargetsCache.clear();
    _exercisePresetsCache.clear();
    _selectedPresetCache.clear();
    _readOnlyExerciseIds.clear();
    notifyListeners();
  }

  void setActiveWorkoutFocus(String focus) {
    if (_activeWorkout == null) return;
    _activeWorkout = _activeWorkout!.copyWith(focus: focus);
    notifyListeners();
  }

  /// Start a new live workout session cloned from a past workout.
  /// All exercises, sets, weights, and reps are copied over with uncompleted checkmarks.
  Future<void> startWorkoutFromPrevious(Workout previousWorkout, {String? title}) async {
    final now = DateTime.now();
    final newWorkoutId = _uuid.v4();

    // 1. Identify all distinct exercises in the previous workout
    final exerciseIds = <String>{};
    for (final s in previousWorkout.sets) {
      exerciseIds.add(s.exerciseId);
    }

    final List<Exercise> copiedExercises = [];
    for (final exId in exerciseIds) {
      Exercise? ex = _exercises.firstWhere(
        (e) => e.id == exId,
        orElse: () => Exercise(id: exId, name: 'Exercise', createdAt: now),
      );
      if (ex.name == 'Exercise') {
        final fetched = await _dbHelper.getExerciseById(exId);
        if (fetched != null) ex = fetched;
      }
      copiedExercises.add(ex);
    }

    // 2. Clone all sets with fresh IDs, uncompleted state, preserving targets
    final List<WorkoutSet> newSets = [];
    for (final oldSet in previousWorkout.sets) {
      newSets.add(WorkoutSet(
        id: _uuid.v4(),
        workoutId: newWorkoutId,
        exerciseId: oldSet.exerciseId,
        setOrder: oldSet.setOrder,
        weight: oldSet.weight,
        reps: oldSet.reps,
        isWarmup: oldSet.isWarmup,
        isCompleted: false, // Ready to be performed and logged!
        note: oldSet.note,
        rpe: oldSet.rpe,
        createdAt: now,
      ));
    }

    // 3. Cache previous sets and PR targets for direct reference and glance
    _previousSetsCache.clear();
    _prTargetsCache.clear();
    _exercisePresetsCache.clear();
    _selectedPresetCache.clear();
    for (final ex in copiedExercises) {
      final prevSets = previousWorkout.sets.where((s) => s.exerciseId == ex.id).toList();
      _previousSetsCache[ex.id] = prevSets;
      final prTargets = await _dbHelper.getExercisePRTargets(
        ex.id,
        excludeWorkoutId: newWorkoutId,
      );
      _prTargetsCache[ex.id] = prTargets;
      final presets = await _dbHelper.getPresetSetsForExercise(
        ex.id,
        excludeWorkoutId: newWorkoutId,
      );
      _exercisePresetsCache[ex.id] = presets;
      _selectedPresetCache[ex.id] = 'last';
    }

    _activeExercises = copiedExercises;
    _readOnlyExerciseIds.clear();
    _activeWorkout = Workout(
      id: newWorkoutId,
      title: title ?? previousWorkout.title ?? 'Workout',
      startTime: now,
      isCompleted: false,
      focus: previousWorkout.focus,
      sets: newSets,
    );

    notifyListeners();
  }

  Future<void> addExerciseToActiveWorkout(Exercise exercise) async {
    if (_activeWorkout == null) return;
    if (!_activeExercises.any((e) => e.id == exercise.id)) {
      _activeExercises.add(exercise);
      // Fetch previous sets and PR targets for this exercise to pre-populate / display
      final prevSets = await _dbHelper.getLastSetsForExercise(
        exercise.id,
        excludeWorkoutId: _activeWorkout!.id,
      );
      _previousSetsCache[exercise.id] = prevSets;

      final prTargets = await _dbHelper.getExercisePRTargets(
        exercise.id,
        excludeWorkoutId: _activeWorkout!.id,
      );
      _prTargetsCache[exercise.id] = prTargets;

      final presets = await _dbHelper.getPresetSetsForExercise(
        exercise.id,
        excludeWorkoutId: _activeWorkout!.id,
      );
      _exercisePresetsCache[exercise.id] = presets;
      _selectedPresetCache[exercise.id] = 'last';

      if (prevSets.isNotEmpty) {
        // Pre-populate with all sets and reps from the last session (uncompleted)
        final List<WorkoutSet> setsToAdd = [];
        final now = DateTime.now();
        int order = 1;
        for (final prevSet in prevSets) {
          setsToAdd.add(WorkoutSet(
            id: _uuid.v4(),
            workoutId: _activeWorkout!.id,
            exerciseId: exercise.id,
            setOrder: order++,
            weight: prevSet.weight,
            reps: prevSet.reps,
            isWarmup: prevSet.isWarmup,
            isCompleted: false,
            note: prevSet.note,
            rpe: prevSet.rpe,
            createdAt: now,
          ));
        }
        final updatedSets = List<WorkoutSet>.from(_activeWorkout!.sets)..addAll(setsToAdd);
        _activeWorkout = _activeWorkout!.copyWith(sets: updatedSets);
      } else {
        // Fallback for brand-new exercise never performed before
        addSetToActiveWorkout(
          exercise.id,
          weight: 20.0,
          reps: 10,
          isCompleted: false,
        );
      }
      notifyListeners();
    }
  }

  /// Replaces the active workout sets for [exerciseId] with the sets from [presetKey]
  /// ('last', 'weight', 'set_volume', or 'volume'), resetting completion to false.
  void applyExercisePreset(String exerciseId, String presetKey) {
    if (_activeWorkout == null) return;
    final presetSets = _exercisePresetsCache[exerciseId]?[presetKey];
    if (presetSets == null || presetSets.isEmpty) return;

    _selectedPresetCache[exerciseId] = presetKey;

    final now = DateTime.now();
    int order = 1;
    final clonedSets = presetSets.map((s) {
      return WorkoutSet(
        id: _uuid.v4(),
        workoutId: _activeWorkout!.id,
        exerciseId: exerciseId,
        setOrder: order++,
        weight: s.weight,
        reps: s.reps,
        isWarmup: s.isWarmup,
        isCompleted: false,
        note: s.note,
        rpe: s.rpe,
        createdAt: now,
      );
    }).toList();

    final updatedSets = <WorkoutSet>[];
    bool inserted = false;
    for (final s in _activeWorkout!.sets) {
      if (s.exerciseId == exerciseId) {
        if (!inserted) {
          updatedSets.addAll(clonedSets);
          inserted = true;
        }
      } else {
        updatedSets.add(s);
      }
    }
    if (!inserted) {
      updatedSets.addAll(clonedSets);
    }

    _activeWorkout = _activeWorkout!.copyWith(sets: updatedSets);
    notifyListeners();
  }

  void removeExerciseFromActiveWorkout(String exerciseId) {
    if (_activeWorkout == null) return;
    _activeExercises.removeWhere((e) => e.id == exerciseId);
    _readOnlyExerciseIds.remove(exerciseId);
    _previousSetsCache.remove(exerciseId);
    _prTargetsCache.remove(exerciseId);
    final updatedSets = _activeWorkout!.sets.where((s) => s.exerciseId != exerciseId).toList();
    _activeWorkout = _activeWorkout!.copyWith(sets: updatedSets);
    notifyListeners();
  }

  void addSetToActiveWorkout(
    String exerciseId, {
    double? weight,
    int? reps,
    String? note,
    bool isWarmup = false,
    bool isCompleted = false,
  }) {
    if (_activeWorkout == null) return;

    final existingSetsForEx = _activeWorkout!.sets.where((s) => s.exerciseId == exerciseId).toList();
    final nextOrder = existingSetsForEx.length + 1;

    // Inherit weight & reps from previous set if not provided
    double w = weight ?? (existingSetsForEx.isNotEmpty ? existingSetsForEx.last.weight : 20.0);
    int r = reps ?? (existingSetsForEx.isNotEmpty ? existingSetsForEx.last.reps : 10);

    final newSet = WorkoutSet(
      id: _uuid.v4(),
      workoutId: _activeWorkout!.id,
      exerciseId: exerciseId,
      setOrder: nextOrder,
      weight: w,
      reps: r,
      isWarmup: isWarmup,
      isCompleted: isCompleted,
      note: note,
      createdAt: DateTime.now(),
    );

    final updatedSets = List<WorkoutSet>.from(_activeWorkout!.sets)..add(newSet);
    _activeWorkout = _activeWorkout!.copyWith(sets: updatedSets);
    notifyListeners();
  }

  void updateSet(
    String setId, {
    double? weight,
    int? reps,
    String? note,
    bool? isWarmup,
    bool? isCompleted,
    double? rpe,
  }) {
    if (_activeWorkout == null) return;

    final updatedSets = _activeWorkout!.sets.map((set) {
      if (set.id == setId) {
        final wasCompleted = set.isCompleted;
        final updated = set.copyWith(
          weight: weight ?? set.weight,
          reps: reps ?? set.reps,
          note: note,
          isWarmup: isWarmup ?? set.isWarmup,
          isCompleted: isCompleted ?? set.isCompleted,
          rpe: rpe ?? set.rpe,
        );

        // Auto-start rest timer if set was marked completed
        if (_autoStartRestTimer && isCompleted == true && !wasCompleted) {
          startRestTimer(_defaultRestDuration);
        }

        return updated;
      }
      return set;
    }).toList();

    _activeWorkout = _activeWorkout!.copyWith(sets: updatedSets);
    notifyListeners();
  }

  void deleteSet(String setId) {
    if (_activeWorkout == null) return;
    final updatedSets = _activeWorkout!.sets.where((s) => s.id != setId).toList();

    // Re-index setOrder sequentially per exercise (1, 2, 3...)
    final exerciseOrders = <String, int>{};
    final reorderedSets = updatedSets.map((s) {
      final nextOrder = (exerciseOrders[s.exerciseId] ?? 0) + 1;
      exerciseOrders[s.exerciseId] = nextOrder;
      return s.copyWith(setOrder: nextOrder);
    }).toList();

    _activeWorkout = _activeWorkout!.copyWith(sets: reorderedSets);
    notifyListeners();
  }

  void restoreSet(WorkoutSet set, {int? atIndex}) {
    if (_activeWorkout == null) return;
    final updatedSets = List<WorkoutSet>.from(_activeWorkout!.sets);
    if (updatedSets.any((s) => s.id == set.id)) return;

    if (atIndex != null && atIndex >= 0 && atIndex <= updatedSets.length) {
      updatedSets.insert(atIndex, set);
    } else {
      updatedSets.add(set);
    }

    // Re-index setOrder sequentially per exercise (1, 2, 3...)
    final exerciseOrders = <String, int>{};
    final reorderedSets = updatedSets.map((s) {
      final nextOrder = (exerciseOrders[s.exerciseId] ?? 0) + 1;
      exerciseOrders[s.exerciseId] = nextOrder;
      return s.copyWith(setOrder: nextOrder);
    }).toList();

    _activeWorkout = _activeWorkout!.copyWith(sets: reorderedSets);
    notifyListeners();
  }

  void reorderActiveWorkoutSets(String exerciseId, int oldIndex, int newIndex) {
    if (_activeWorkout == null) return;
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }

    final exerciseSets = _activeWorkout!.sets.where((s) => s.exerciseId == exerciseId).toList();
    final otherSets = _activeWorkout!.sets.where((s) => s.exerciseId != exerciseId).toList();

    if (oldIndex < 0 || oldIndex >= exerciseSets.length || newIndex < 0 || newIndex >= exerciseSets.length) {
      return;
    }

    final movedSet = exerciseSets.removeAt(oldIndex);
    exerciseSets.insert(newIndex, movedSet);

    // Re-index setOrder for this exercise (1, 2, 3...)
    final reorderedSets = <WorkoutSet>[];
    for (int i = 0; i < exerciseSets.length; i++) {
      reorderedSets.add(exerciseSets[i].copyWith(setOrder: i + 1));
    }

    _activeWorkout = _activeWorkout!.copyWith(sets: [...otherSets, ...reorderedSets]);
    notifyListeners();
  }

  Future<void> finishWorkout({String? workoutTitle, String? notes, String? focus}) async {
    if (_activeWorkout == null) return;

    // Filter to only completed sets or save all
    final completedSets = _activeWorkout!.sets.where((s) => s.isCompleted).toList();
    final setsToSave = completedSets.isNotEmpty ? completedSets : _activeWorkout!.sets;

    if (setsToSave.isNotEmpty) {
      final finishedWorkout = _activeWorkout!.copyWith(
        title: workoutTitle ?? _activeWorkout!.title,
        endTime: DateTime.now(),
        notes: notes,
        focus: focus ?? _activeWorkout!.focus,
        isCompleted: true,
        sets: setsToSave,
      );

      await _dbHelper.insertWorkout(finishedWorkout);
      await loadWorkouts();
    }

    _activeWorkout = null;
    _activeExercises = [];
    _previousSetsCache.clear();
    _prTargetsCache.clear();
    _exercisePresetsCache.clear();
    _selectedPresetCache.clear();
    _readOnlyExerciseIds.clear();
    stopRestTimer();
    notifyListeners();
  }

  void cancelWorkout() {
    _activeWorkout = null;
    _activeExercises = [];
    _previousSetsCache.clear();
    _prTargetsCache.clear();
    _exercisePresetsCache.clear();
    _selectedPresetCache.clear();
    _readOnlyExerciseIds.clear();
    stopRestTimer();
    notifyListeners();
  }

  // ================= REST TIMER =================

  void startRestTimer([int durationSeconds = 90]) {
    _timerService.start(durationSeconds);
    notifyListeners();
  }

  void addTimerSeconds(int seconds) {
    _timerService.addSeconds(seconds);
    notifyListeners();
  }

  void stopRestTimer() {
    _timerService.stop();
    notifyListeners();
  }

  void _onTimerFinished() {
    if (_soundOnTimerEnd) {
      SoundService().playTimerEndBeep();
    }
    if (_vibrateOnTimerEnd) {
      HapticFeedback.heavyImpact();
    }
  }
}
