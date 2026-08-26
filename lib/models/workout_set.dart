class WorkoutSet {
  final String id;
  final String workoutId;
  final String exerciseId;
  final int setOrder;
  final double weight;
  final int reps;
  final bool isWarmup;
  final bool isCompleted;
  final String? note;
  final double? rpe;
  final DateTime createdAt;

  WorkoutSet({
    required this.id,
    required this.workoutId,
    required this.exerciseId,
    required this.setOrder,
    required this.weight,
    required this.reps,
    this.isWarmup = false,
    this.isCompleted = true,
    this.note,
    this.rpe,
    required this.createdAt,
  });

  WorkoutSet copyWith({
    String? id,
    String? workoutId,
    String? exerciseId,
    int? setOrder,
    double? weight,
    int? reps,
    bool? isWarmup,
    bool? isCompleted,
    String? note,
    double? rpe,
    DateTime? createdAt,
  }) {
    return WorkoutSet(
      id: id ?? this.id,
      workoutId: workoutId ?? this.workoutId,
      exerciseId: exerciseId ?? this.exerciseId,
      setOrder: setOrder ?? this.setOrder,
      weight: weight ?? this.weight,
      reps: reps ?? this.reps,
      isWarmup: isWarmup ?? this.isWarmup,
      isCompleted: isCompleted ?? this.isCompleted,
      note: note ?? this.note,
      rpe: rpe ?? this.rpe,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workout_id': workoutId,
      'exercise_id': exerciseId,
      'set_order': setOrder,
      'weight': weight,
      'reps': reps,
      'is_warmup': isWarmup ? 1 : 0,
      'is_completed': isCompleted ? 1 : 0,
      'note': note,
      'rpe': rpe,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory WorkoutSet.fromMap(Map<String, dynamic> map) {
    return WorkoutSet(
      id: map['id'] as String,
      workoutId: map['workout_id'] as String,
      exerciseId: map['exercise_id'] as String,
      setOrder: map['set_order'] as int,
      weight: (map['weight'] as num).toDouble(),
      reps: map['reps'] as int,
      isWarmup: (map['is_warmup'] as int? ?? 0) == 1,
      isCompleted: (map['is_completed'] as int? ?? 1) == 1,
      note: map['note'] as String?,
      rpe: (map['rpe'] as num?)?.toDouble(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory WorkoutSet.fromJson(Map<String, dynamic> json) => WorkoutSet.fromMap(json);

  @override
  String toString() => 'WorkoutSet(order: $setOrder, weight: $weight, reps: $reps, note: $note)';
}
