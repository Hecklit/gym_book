class Exercise {
  final String id;
  final String name;
  final String? category;
  final String? machineSettings; // e.g. "Seat 3 Knee 14.5 Feet 4"
  final String? notes;
  final DateTime createdAt;
  final bool isArchived;
  final bool isPaused;

  Exercise({
    required this.id,
    required this.name,
    this.category,
    this.machineSettings,
    this.notes,
    required this.createdAt,
    this.isArchived = false,
    this.isPaused = false,
  });

  Exercise copyWith({
    String? id,
    String? name,
    String? category,
    String? machineSettings,
    String? notes,
    DateTime? createdAt,
    bool? isArchived,
    bool? isPaused,
  }) {
    return Exercise(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      machineSettings: machineSettings ?? this.machineSettings,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      isArchived: isArchived ?? this.isArchived,
      isPaused: isPaused ?? this.isPaused,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'machine_settings': machineSettings,
      'notes': notes,
      'created_at': createdAt.millisecondsSinceEpoch,
      'is_archived': isArchived ? 1 : 0,
      'is_paused': isPaused ? 1 : 0,
    };
  }

  factory Exercise.fromMap(Map<String, dynamic> map) {
    return Exercise(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String?,
      machineSettings: map['machine_settings'] as String?,
      notes: map['notes'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      isArchived: (map['is_archived'] as int? ?? 0) == 1,
      isPaused: (map['is_paused'] as int? ?? 0) == 1,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise.fromMap(json);

  @override
  String toString() => 'Exercise(id: $id, name: $name, settings: $machineSettings)';
}
