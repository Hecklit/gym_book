import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../domain/progression_calculator.dart';
import '../models/exercise.dart';
import '../models/exercise_progress.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';
import '../services/backup_serializer.dart';

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;
  static const _uuid = Uuid();

  DBHelper._init();

  static void setDatabaseForTesting(Database? db) {
    _database = db;
  }

  Future<void> createDBForTesting(Database db, int version) => _createDB(db, version);
  Future<void> onConfigureForTesting(Database db) => _onConfigure(db);

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('gym_book.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    final db = await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onConfigure: _onConfigure,
      onOpen: (db) async {
        try {
          await db.execute("ALTER TABLE workouts ADD COLUMN focus TEXT DEFAULT 'full_body'");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE exercises ADD COLUMN is_paused INTEGER DEFAULT 0");
        } catch (_) {}
      },
    );

    return db;
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE exercises (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        category TEXT,
        machine_settings TEXT,
        notes TEXT,
        created_at INTEGER NOT NULL,
        is_archived INTEGER DEFAULT 0,
        is_paused INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE workouts (
        id TEXT PRIMARY KEY,
        title TEXT,
        start_time INTEGER NOT NULL,
        end_time INTEGER,
        notes TEXT,
        is_completed INTEGER DEFAULT 1,
        focus TEXT DEFAULT 'full_body'
      )
    ''');

    await db.execute('''
      CREATE TABLE workout_sets (
        id TEXT PRIMARY KEY,
        workout_id TEXT NOT NULL,
        exercise_id TEXT NOT NULL,
        set_order INTEGER NOT NULL,
        weight REAL NOT NULL,
        reps INTEGER NOT NULL,
        is_warmup INTEGER DEFAULT 0,
        is_completed INTEGER DEFAULT 1,
        note TEXT,
        rpe REAL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (workout_id) REFERENCES workouts (id) ON DELETE CASCADE,
        FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_metadata (
        key TEXT PRIMARY KEY,
        value TEXT,
        updated_at INTEGER
      )
    ''');

    // Create indexes for fast lookups
    await db.execute('CREATE INDEX idx_sets_workout ON workout_sets(workout_id)');
    await db.execute('CREATE INDEX idx_sets_exercise ON workout_sets(exercise_id)');
    await db.execute('CREATE INDEX idx_workouts_start ON workouts(start_time DESC)');

    // Seed ONLY the 5 exercises mentioned in the user's notes
    await _seedInitialExercises(db);
  }

  Future<void> _seedInitialExercises(Database db) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final initialExercises = [
      {
        'id': _uuid.v4(),
        'name': 'Seated Leg Curl',
        'category': 'Legs',
        'machine_settings': 'Seat 3 Knee 14.5 Feet 4',
        'notes': 'Keep back against pad and hips down',
        'created_at': now,
        'is_archived': 0,
      },
      {
        'id': _uuid.v4(),
        'name': 'Hip Abduction',
        'category': 'Legs',
        'machine_settings': '',
        'notes': '',
        'created_at': now,
        'is_archived': 0,
      },
      {
        'id': _uuid.v4(),
        'name': 'Hip Adduction',
        'category': 'Legs',
        'machine_settings': '5',
        'notes': '',
        'created_at': now,
        'is_archived': 0,
      },
      {
        'id': _uuid.v4(),
        'name': 'Leg Extension',
        'category': 'Legs',
        'machine_settings': 'Seat 3 Roll 14.5 Roll 12',
        'notes': 'Control the eccentric',
        'created_at': now,
        'is_archived': 0,
      },
      {
        'id': _uuid.v4(),
        'name': 'Hammer Strength Leg Press',
        'category': 'Legs',
        'machine_settings': '',
        'notes': '',
        'created_at': now,
        'is_archived': 0,
      },
    ];

    for (final ex in initialExercises) {
      await db.insert('exercises', ex, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  // ================= EXERCISES CRUD =================

  Future<Exercise> insertExercise(Exercise exercise) async {
    final db = await database;
    await db.insert(
      'exercises',
      exercise.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return exercise;
  }

  Future<int> updateExercise(Exercise exercise) async {
    final db = await database;
    return await db.update(
      'exercises',
      exercise.toMap(),
      where: 'id = ?',
      whereArgs: [exercise.id],
    );
  }

  Future<int> updateMachineSettings(String exerciseId, String settings) async {
    final db = await database;
    return await db.update(
      'exercises',
      {'machine_settings': settings},
      where: 'id = ?',
      whereArgs: [exerciseId],
    );
  }

  Future<void> deleteExercise(String id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('workout_sets', where: 'exercise_id = ?', whereArgs: [id]);
      await txn.delete('exercises', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<Exercise>> getExercises({bool includeArchived = false}) async {
    final db = await database;
    final where = includeArchived ? null : 'is_archived = 0';
    final result = await db.query(
      'exercises',
      where: where,
      orderBy: 'name ASC',
    );
    return result.map((map) => Exercise.fromMap(map)).toList();
  }

  Future<Exercise?> getExerciseById(String id) async {
    final db = await database;
    final result = await db.query(
      'exercises',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (result.isNotEmpty) {
      return Exercise.fromMap(result.first);
    }
    return null;
  }

  Future<Exercise?> findExerciseByName(String name) async {
    final db = await database;
    final result = await db.query(
      'exercises',
      where: 'LOWER(name) = LOWER(?)',
      whereArgs: [name.trim()],
      limit: 1,
    );
    if (result.isNotEmpty) {
      return Exercise.fromMap(result.first);
    }
    return null;
  }

  Future<Exercise> getOrCreateExercise(String name, {String? machineSettings, String? category}) async {
    final existing = await findExerciseByName(name);
    if (existing != null) {
      if (machineSettings != null && machineSettings.isNotEmpty && existing.machineSettings != machineSettings) {
        final updated = existing.copyWith(machineSettings: machineSettings);
        await updateExercise(updated);
        return updated;
      }
      return existing;
    }
    final newEx = Exercise(
      id: _uuid.v4(),
      name: name.trim(),
      category: category ?? 'Legs',
      machineSettings: machineSettings,
      createdAt: DateTime.now(),
    );
    await insertExercise(newEx);
    return newEx;
  }

  // ================= WORKOUTS & SETS CRUD =================

  Future<Workout> insertWorkout(Workout workout) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'workouts',
        workout.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      for (final set in workout.sets) {
        await txn.insert(
          'workout_sets',
          set.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    return workout;
  }

  Future<int> updateWorkout(Workout workout) async {
    final db = await database;
    return await db.transaction((txn) async {
      final res = await txn.insert(
        'workouts',
        workout.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete('workout_sets', where: 'workout_id = ?', whereArgs: [workout.id]);
      for (final set in workout.sets) {
        await txn.insert('workout_sets', set.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      return res;
    });
  }

  Future<int> deleteWorkout(String workoutId) async {
    final db = await database;
    return await db.delete('workouts', where: 'id = ?', whereArgs: [workoutId]);
  }

  Future<List<Workout>> getWorkouts({int limit = 50, int offset = 0}) async {
    final db = await database;
    final workoutRows = await db.query(
      'workouts',
      orderBy: 'start_time DESC',
      limit: limit,
      offset: offset,
    );

    if (workoutRows.isEmpty) return [];

    final workoutIds = workoutRows.map((r) => r['id'] as String).toList();
    final placeholders = List.filled(workoutIds.length, '?').join(',');

    final setRows = await db.query(
      'workout_sets',
      where: 'workout_id IN ($placeholders)',
      whereArgs: workoutIds,
      orderBy: 'set_order ASC, created_at ASC',
    );

    final Map<String, List<WorkoutSet>> setsByWorkoutId = {};
    for (final row in setRows) {
      final wId = row['workout_id'] as String;
      setsByWorkoutId.putIfAbsent(wId, () => []).add(WorkoutSet.fromMap(row));
    }

    return workoutRows.map((row) {
      final workoutId = row['id'] as String;
      final sets = setsByWorkoutId[workoutId] ?? [];
      return Workout.fromMap(row, sets: sets);
    }).toList();
  }

  Future<Workout?> getWorkoutById(String id) async {
    final db = await database;
    final workoutRows = await db.query('workouts', where: 'id = ?', whereArgs: [id], limit: 1);
    if (workoutRows.isEmpty) return null;

    final setRows = await db.query(
      'workout_sets',
      where: 'workout_id = ?',
      whereArgs: [id],
      orderBy: 'set_order ASC, created_at ASC',
    );
    final sets = setRows.map((s) => WorkoutSet.fromMap(s)).toList();
    return Workout.fromMap(workoutRows.first, sets: sets);
  }

  // ================= PREVIOUS SETS / HISTORY =================

  /// Gets the sets logged for a specific exercise from the most recent completed workout
  Future<List<WorkoutSet>> getLastSetsForExercise(String exerciseId, {String? excludeWorkoutId}) async {
    final db = await database;
    String query = '''
      SELECT ws.* FROM workout_sets ws
      INNER JOIN workouts w ON ws.workout_id = w.id
      WHERE ws.exercise_id = ? AND w.is_completed = 1
    ''';
    List<dynamic> args = [exerciseId];

    if (excludeWorkoutId != null) {
      query += ' AND w.id != ?';
      args.add(excludeWorkoutId);
    }

    query += ' ORDER BY w.start_time DESC, ws.set_order ASC';

    final rows = await db.rawQuery(query, args);
    if (rows.isEmpty) return [];

    final latestWorkoutId = rows.first['workout_id'] as String;
    return rows
        .where((r) => r['workout_id'] == latestWorkoutId)
        .map((r) => WorkoutSet.fromMap(r))
        .toList();
  }

  /// Gets preset set lists for an exercise:
  /// - 'last': most recent completed workout
  /// - 'weight': workout that set/broke the all-time Max Weight record
  /// - 'set_volume': workout that set/broke the all-time Max Vol/Set record
  /// - 'volume': workout that set/broke the all-time Volume record
  Future<Map<String, List<WorkoutSet>>> getPresetSetsForExercise(
    String exerciseId, {
    String? excludeWorkoutId,
  }) async {
    final db = await database;
    String query = '''
      SELECT ws.*, w.start_time FROM workout_sets ws
      INNER JOIN workouts w ON ws.workout_id = w.id
      WHERE ws.exercise_id = ? AND w.is_completed = 1 AND ws.is_completed = 1
    ''';
    final List<dynamic> args = [exerciseId];
    if (excludeWorkoutId != null) {
      query += ' AND w.id != ?';
      args.add(excludeWorkoutId);
    }
    query += ' ORDER BY w.start_time ASC, ws.set_order ASC';

    final rows = await db.rawQuery(query, args);
    if (rows.isEmpty) return {};

    // Group rows by workout_id in chronological ascending order
    final Map<String, List<Map<String, dynamic>>> byWorkout = {};
    final List<String> workoutOrder = [];
    for (final r in rows) {
      final wId = r['workout_id'] as String;
      if (!byWorkout.containsKey(wId)) {
        workoutOrder.add(wId);
        byWorkout[wId] = [];
      }
      byWorkout[wId]!.add(r);
    }

    String? bestWeightWorkoutId;
    double bestWeight = -1;

    String? bestSetVolWorkoutId;
    double bestSetVol = -1;

    String? bestVolWorkoutId;
    double bestVol = -1;

    for (final wId in workoutOrder) {
      final wRows = byWorkout[wId]!;
      double sessionMaxWeight = 0;
      double sessionMaxSetVol = 0;
      final double sessionTotalVol = ProgressionCalculator.computeEffectiveRawSetsVolume(wRows);
      bool hasNonWarmup = false;

      for (final r in wRows) {
        final isWarmup = (r['is_warmup'] as int? ?? 0) == 1;
        if (isWarmup) continue;
        hasNonWarmup = true;
        final w = (r['weight'] as num).toDouble();
        final reps = r['reps'] as int;
        final setVol = w * reps;
        if (w > sessionMaxWeight) sessionMaxWeight = w;
        if (setVol > sessionMaxSetVol) sessionMaxSetVol = setVol;
      }

      if (!hasNonWarmup) continue;

      if (sessionMaxWeight > bestWeight) {
        bestWeight = sessionMaxWeight;
        bestWeightWorkoutId = wId;
      }
      if (sessionMaxSetVol > bestSetVol) {
        bestSetVol = sessionMaxSetVol;
        bestSetVolWorkoutId = wId;
      }
      if (sessionTotalVol > bestVol) {
        bestVol = sessionTotalVol;
        bestVolWorkoutId = wId;
      }
    }

    final lastWorkoutId = workoutOrder.last;
    List<WorkoutSet> mapSets(String wId) =>
        byWorkout[wId]!.map((r) => WorkoutSet.fromMap(r)).toList();

    final Map<String, List<WorkoutSet>> presets = {
      'last': mapSets(lastWorkoutId),
    };
    if (bestWeightWorkoutId != null) {
      presets['weight'] = mapSets(bestWeightWorkoutId);
    }
    if (bestSetVolWorkoutId != null) {
      presets['set_volume'] = mapSets(bestSetVolWorkoutId);
    }
    if (bestVolWorkoutId != null) {
      presets['volume'] = mapSets(bestVolWorkoutId);
    }
    return presets;
  }

  /// History of an exercise over time (for progression charts)
  Future<List<Map<String, dynamic>>> getExerciseHistory(String exerciseId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT 
        w.id as workout_id,
        w.start_time,
        ws.weight,
        ws.reps,
        ws.is_warmup,
        ws.note,
        (ws.weight * (1 + ws.reps / 30.0)) as estimated_1rm
      FROM workout_sets ws
      INNER JOIN workouts w ON ws.workout_id = w.id
      WHERE ws.exercise_id = ? AND ws.is_completed = 1 AND ws.is_warmup = 0
      ORDER BY w.start_time ASC, ws.set_order ASC
    ''', [exerciseId]);
    return rows;
  }

  /// Gets completed sets for an exercise to compute in-workout PR targets (Last Time vs 6-Month PR).
  Future<ExercisePRTargets> getExercisePRTargets(String exerciseId, {String? excludeWorkoutId}) async {
    final db = await database;
    String query = '''
      SELECT 
        w.id as workout_id,
        w.start_time,
        ws.weight,
        ws.reps,
        ws.is_warmup
      FROM workout_sets ws
      INNER JOIN workouts w ON ws.workout_id = w.id
      WHERE ws.exercise_id = ? AND w.is_completed = 1 AND ws.is_completed = 1 AND ws.is_warmup = 0
    ''';
    final List<dynamic> args = [exerciseId];
    if (excludeWorkoutId != null) {
      query += ' AND w.id != ?';
      args.add(excludeWorkoutId);
    }
    query += ' ORDER BY w.start_time DESC, ws.set_order ASC';

    final rows = await db.rawQuery(query, args);
    return ProgressionCalculator.computePRTargets(exerciseId, rows);
  }

  /// Calculates progress (gains, losses, neutral) across all sessions for each exercise
  Future<List<ExerciseProgress>> getExercisesProgression() async {
    final db = await database;
    final exercises = await getExercises();

    final rows = await db.rawQuery('''
      SELECT 
        ws.exercise_id,
        w.id as workout_id,
        w.start_time,
        ws.weight,
        ws.reps,
        (ws.weight * (1 + ws.reps / 30.0)) as estimated_1rm
      FROM workout_sets ws
      INNER JOIN workouts w ON ws.workout_id = w.id
      WHERE ws.is_completed = 1 AND ws.is_warmup = 0
      ORDER BY ws.exercise_id, w.start_time ASC, ws.weight DESC, ws.reps DESC
    ''');

    return ProgressionCalculator.computeProgression(exercises: exercises, rawSets: rows);
  }

  /// Computes all-time record statuses for all exercises, sorted by oldest unbroken record first
  Future<List<ExerciseRecordStatus>> getExerciseRecordStatuses() async {
    final db = await database;
    final exercises = await getExercises();

    final rows = await db.rawQuery('''
      SELECT 
        ws.exercise_id,
        w.id as workout_id,
        w.start_time,
        ws.weight,
        ws.reps,
        ws.is_warmup
      FROM workout_sets ws
      INNER JOIN workouts w ON ws.workout_id = w.id
      WHERE w.is_completed = 1 AND ws.is_completed = 1 AND ws.is_warmup = 0
      ORDER BY ws.exercise_id, w.start_time ASC
    ''');

    return ProgressionCalculator.computeExerciseRecordStatuses(exercises: exercises, rawSets: rows);
  }

  // ================= IMPORT / EXPORT / BACKUP =================

  Future<Map<String, dynamic>> exportAllToJson() async {
    final db = await database;
    final exercises = await db.query('exercises');
    final workouts = await db.query('workouts');
    final sets = await db.query('workout_sets');

    return BackupSerializer.serialize(
      exercises: exercises,
      workouts: workouts,
      sets: sets,
    );
  }

  /// Validates that a backup map has valid GymBook structure before modifying the database
  static void validateBackupData(Map<String, dynamic> data) {
    BackupSerializer.validate(data);
  }

  Future<void> importFromJson(Map<String, dynamic> data, {bool overwrite = false}) async {
    final normalized = BackupSerializer.normalize(data);

    final db = await database;
    await db.transaction((txn) async {
      if (overwrite) {
        await txn.delete('workout_sets');
        await txn.delete('workouts');
        await txn.delete('exercises');
      }

      for (final ex in normalized.exercises) {
        await txn.insert('exercises', ex, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      for (final w in normalized.workouts) {
        await txn.insert('workouts', w, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      for (final s in normalized.sets) {
        await txn.insert('workout_sets', s, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('workout_sets');
      await txn.delete('workouts');
      await txn.delete('exercises');
      await _seedInitialExercises(db);
    });
  }
}
