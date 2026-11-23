/// Dedicated serialization, normalization, and validation engine for GymBook backup data.
class BackupSerializer {
  const BackupSerializer._();

  static const String appIdentifier = 'GymBook';
  static const int currentSchemaVersion = 1;

  /// Creates a standard GymBook backup JSON map.
  static Map<String, dynamic> serialize({
    required List<Map<String, dynamic>> exercises,
    required List<Map<String, dynamic>> workouts,
    required List<Map<String, dynamic>> sets,
  }) {
    return {
      'version': currentSchemaVersion,
      'app': appIdentifier,
      'exported_at': DateTime.now().toIso8601String(),
      'exercises': exercises,
      'workouts': workouts,
      'workout_sets': sets,
    };
  }

  /// Validates that a backup map has valid GymBook structure before modifying the database.
  /// Throws [FormatException] if validation fails.
  static void validate(Map<String, dynamic> data) {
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

  /// Normalizes backup items to guarantee strict SQLite types (int millis, int booleans, defaults).
  static NormalizedBackup normalize(Map<String, dynamic> data) {
    validate(data);

    final List<Map<String, dynamic>> normalizedExercises = [];
    if (data['exercises'] != null) {
      for (final item in (data['exercises'] as List)) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          normalizedExercises.add({
            'id': m['id'].toString(),
            'name': m['name'].toString().trim(),
            'category': m['category']?.toString(),
            'machine_settings': m['machine_settings']?.toString(),
            'notes': m['notes']?.toString(),
            'created_at': _parseIntMillis(m['created_at']),
            'is_archived': _parseBoolInt(m['is_archived'], defaultValue: 0),
            'is_paused': _parseBoolInt(m['is_paused'], defaultValue: 0),
          });
        }
      }
    }

    final List<Map<String, dynamic>> normalizedWorkouts = [];
    if (data['workouts'] != null) {
      for (final item in (data['workouts'] as List)) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          normalizedWorkouts.add({
            'id': m['id'].toString(),
            'title': m['title']?.toString(),
            'start_time': _parseIntMillis(m['start_time']),
            'end_time': m['end_time'] != null ? _parseIntMillis(m['end_time']) : null,
            'notes': m['notes']?.toString(),
            'is_completed': _parseBoolInt(m['is_completed'], defaultValue: 1),
            'focus': m['focus']?.toString() ?? 'full_body',
          });
        }
      }
    }

    final List<Map<String, dynamic>> normalizedSets = [];
    final setsList = (data['workout_sets'] ?? data['sets']) as List?;
    if (setsList != null) {
      for (final item in setsList) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          normalizedSets.add({
            'id': m['id'].toString(),
            'workout_id': m['workout_id'].toString(),
            'exercise_id': m['exercise_id'].toString(),
            'set_order': (m['set_order'] as num?)?.toInt() ?? 1,
            'weight': (m['weight'] as num?)?.toDouble() ?? 0.0,
            'reps': (m['reps'] as num?)?.toInt() ?? 0,
            'is_warmup': _parseBoolInt(m['is_warmup'], defaultValue: 0),
            'is_completed': _parseBoolInt(m['is_completed'], defaultValue: 1),
            'note': m['note']?.toString(),
            'rpe': (m['rpe'] as num?)?.toDouble(),
            'created_at': _parseIntMillis(m['created_at']),
          });
        }
      }
    }

    return NormalizedBackup(
      exercises: normalizedExercises,
      workouts: normalizedWorkouts,
      sets: normalizedSets,
    );
  }

  static int _parseIntMillis(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    if (val is String) {
      final parsedInt = int.tryParse(val);
      if (parsedInt != null) return parsedInt;
      final parsedDate = DateTime.tryParse(val);
      if (parsedDate != null) return parsedDate.millisecondsSinceEpoch;
    }
    return DateTime.now().millisecondsSinceEpoch;
  }

  static int _parseBoolInt(dynamic val, {int defaultValue = 0}) {
    if (val == null) return defaultValue;
    if (val is bool) return val ? 1 : 0;
    if (val is num) return val.toInt() != 0 ? 1 : 0;
    if (val is String) {
      final s = val.toLowerCase().trim();
      if (s == 'true' || s == '1') return 1;
      if (s == 'false' || s == '0') return 0;
    }
    return defaultValue;
  }
}

class NormalizedBackup {
  final List<Map<String, dynamic>> exercises;
  final List<Map<String, dynamic>> workouts;
  final List<Map<String, dynamic>> sets;

  const NormalizedBackup({
    required this.exercises,
    required this.workouts,
    required this.sets,
  });
}
