import 'workout_set.dart';

class Workout {
  final String id;
  final String? title;
  final DateTime startTime;
  final DateTime? endTime;
  final String? notes;
  final bool isCompleted;
  final List<WorkoutSet> sets;

  Workout({
    required this.id,
    this.title,
    required this.startTime,
    this.endTime,
    this.notes,
    this.isCompleted = true,
    this.sets = const [],
  });

  int get durationInMinutes {
    if (endTime == null) {
      return DateTime.now().difference(startTime).inMinutes;
    }
    return endTime!.difference(startTime).inMinutes;
  }

  String get durationFormatted {
    final mins = durationInMinutes;
    final h = mins ~/ 60;
    final m = mins % 60;
    if (h > 0) {
      return m > 0 ? '${h}h ${m}min' : '${h}h';
    }
    return '${m}min';
  }

  double get totalVolume {
    return sets.fold<double>(0, (sum, set) {
      if (set.isWarmup) return sum;
      return sum + (set.weight * set.reps);
    });
  }

  int get totalCompletedSets {
    return sets.where((s) => s.isCompleted && !s.isWarmup).length;
  }

  Workout copyWith({
    String? id,
    String? title,
    DateTime? startTime,
    DateTime? endTime,
    String? notes,
    bool? isCompleted,
    List<WorkoutSet>? sets,
  }) {
    return Workout(
      id: id ?? this.id,
      title: title ?? this.title,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      notes: notes ?? this.notes,
      isCompleted: isCompleted ?? this.isCompleted,
      sets: sets ?? this.sets,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'start_time': startTime.millisecondsSinceEpoch,
      'end_time': endTime?.millisecondsSinceEpoch,
      'notes': notes,
      'is_completed': isCompleted ? 1 : 0,
    };
  }

  factory Workout.fromMap(Map<String, dynamic> map, {List<WorkoutSet> sets = const []}) {
    return Workout(
      id: map['id'] as String,
      title: map['title'] as String?,
      startTime: DateTime.fromMillisecondsSinceEpoch(map['start_time'] as int),
      endTime: map['end_time'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['end_time'] as int)
          : null,
      notes: map['notes'] as String?,
      isCompleted: (map['is_completed'] as int? ?? 1) == 1,
      sets: sets,
    );
  }

  Map<String, dynamic> toJson() {
    final map = toMap();
    map['sets'] = sets.map((s) => s.toJson()).toList();
    return map;
  }

  factory Workout.fromJson(Map<String, dynamic> json) {
    final setsList = (json['sets'] as List<dynamic>?)
            ?.map((s) => WorkoutSet.fromJson(s as Map<String, dynamic>))
            .toList() ??
        [];
    return Workout.fromMap(json, sets: setsList);
  }

  @override
  String toString() => 'Workout(id: $id, title: $title, sets: ${sets.length})';
}
