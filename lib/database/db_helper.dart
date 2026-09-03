import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../models/exercise.dart';
import '../models/exercise_progress.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';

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
        is_archived INTEGER DEFAULT 0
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

    if (rows.isEmpty) return [];

    final Map<String, List<Map<String, dynamic>>> byExercise = {};
    for (final r in rows) {
      final exId = r['exercise_id'] as String;
      byExercise.putIfAbsent(exId, () => []).add(r);
    }

    final exercisesMap = {for (var e in exercises) e.id: e};
    final List<ExerciseProgress> result = [];

    for (final entry in byExercise.entries) {
      final ex = exercisesMap[entry.key];
      if (ex == null) continue;

      final setRows = entry.value;

      // Group into workout sessions
      final Map<String, List<Map<String, dynamic>>> byWorkout = {};
      for (final r in setRows) {
        final wId = r['workout_id'] as String;
        byWorkout.putIfAbsent(wId, () => []).add(r);
      }

      final List<SessionBest> sessionBests = [];
      double allTimeMaxWeight = 0;
      double allTimeMax1RM = 0;

      for (final wSets in byWorkout.values) {
        wSets.sort((a, b) {
          final wComp = (b['weight'] as num).compareTo(a['weight'] as num);
          if (wComp != 0) return wComp;
          return (b['reps'] as num).compareTo(a['reps'] as num);
        });

        final best = wSets.first;
        final date = DateTime.fromMillisecondsSinceEpoch(best['start_time'] as int);
        final weight = (best['weight'] as num).toDouble();
        final reps = best['reps'] as int;
        final e1rm = (best['estimated_1rm'] as num).toDouble();

        if (weight > allTimeMaxWeight) allTimeMaxWeight = weight;
        if (e1rm > allTimeMax1RM) allTimeMax1RM = e1rm;

        sessionBests.add(SessionBest(
          date: date,
          weight: weight,
          reps: reps,
          estimated1RM: e1rm,
        ));
      }

      if (sessionBests.isEmpty) continue;

      // Sort chronologically
      sessionBests.sort((a, b) => a.date.compareTo(b.date));

      final firstSession = sessionBests.first;
      final latestSession = sessionBests.last;
      final previousSession = sessionBests.length >= 2 ? sessionBests[sessionBests.length - 2] : null;

      result.add(ExerciseProgress(
        exercise: ex,
        totalSessions: sessionBests.length,
        allTimeMaxWeight: allTimeMaxWeight,
        allTimeMax1RM: allTimeMax1RM,
        firstSession: firstSession,
        latestSession: latestSession,
        previousSession: previousSession,
      ));
    }

    // Sort by most recently trained
    result.sort((a, b) => b.latestSession.date.compareTo(a.latestSession.date));
    return result;
  }

  // ================= IMPORT / EXPORT / BACKUP =================

  Future<Map<String, dynamic>> exportAllToJson() async {
    final db = await database;
    final exercises = await db.query('exercises');
    final workouts = await db.query('workouts');
    final sets = await db.query('workout_sets');

    return {
      'version': 1,
      'app': 'GymBook',
      'exported_at': DateTime.now().toIso8601String(),
      'exercises': exercises,
      'workouts': workouts,
      'workout_sets': sets,
    };
  }

  /// Validates that a backup map has valid GymBook structure before modifying the database
  static void validateBackupData(Map<String, dynamic> data) {
    if (data.isEmpty) {
      throw const FormatException('Backup file is empty.');
    }

    final hasExercises = data.containsKey('exercises') && data['exercises'] is List;
    final hasWorkouts = data.containsKey('workouts') && data['workouts'] is List;
    final hasSets = (data.containsKey('workout_sets') && data['workout_sets'] is List) ||
        (data.containsKey('sets') && data['sets'] is List);

    if (!hasExercises && !hasWorkouts && !hasSets) {
      throw const FormatException('Invalid GymBook backup format: Missing required data tables.');
    }

    if (hasExercises) {
      for (final item in (data['exercises'] as List)) {
        if (item is! Map || item['id'] == null || item['name'] == null) {
          throw const FormatException('Invalid exercise record found in backup.');
        }
      }
    }

    if (hasWorkouts) {
      for (final item in (data['workouts'] as List)) {
        if (item is! Map || item['id'] == null || item['start_time'] == null) {
          throw const FormatException('Invalid workout record found in backup.');
        }
      }
    }

    final setsList = (data['workout_sets'] ?? data['sets']) as List?;
    if (setsList != null) {
      for (final item in setsList) {
        if (item is! Map || item['id'] == null || item['workout_id'] == null || item['exercise_id'] == null) {
          throw const FormatException('Invalid workout set record found in backup.');
        }
      }
    }
  }

  Future<void> importFromJson(Map<String, dynamic> data, {bool overwrite = false}) async {
    // 1. Pre-validate before touching the database or deleting any data
    validateBackupData(data);

    final db = await database;
    await db.transaction((txn) async {
      if (overwrite) {
        await txn.delete('workout_sets');
        await txn.delete('workouts');
        await txn.delete('exercises');
      }

      if (data['exercises'] != null) {
        for (final item in (data['exercises'] as List)) {
          await txn.insert(
            'exercises',
            Map<String, dynamic>.from(item as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      if (data['workouts'] != null) {
        for (final item in (data['workouts'] as List)) {
          await txn.insert(
            'workouts',
            Map<String, dynamic>.from(item as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      final setsList = (data['workout_sets'] ?? data['sets']) as List?;
      if (setsList != null) {
        for (final item in setsList) {
          await txn.insert(
            'workout_sets',
            Map<String, dynamic>.from(item as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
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
