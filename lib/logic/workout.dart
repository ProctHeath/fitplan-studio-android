import 'food.dart' show newId;
import 'profile.dart';

enum ExerciseUnit {
  reps('Répétitions'),
  seconds('Secondes'),
  minutes('Minutes');

  const ExerciseUnit(this.label);
  final String label;
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.sets,
    required this.reps,
    this.unit = ExerciseUnit.reps,
    required this.restSeconds,
    this.isCompleted = false,
    this.notes,
  });

  final String id;
  final String name;
  final int sets;

  /// Quantité par série, exprimée dans `unit`.
  final int reps;
  final ExerciseUnit unit;
  final int restSeconds;
  final bool isCompleted;
  final String? notes;

  /// Durée d'effort d'une série, ou `null` pour un exercice compté en répétitions.
  int? get workSeconds => switch (unit) {
    ExerciseUnit.reps => null,
    ExerciseUnit.seconds => reps,
    ExerciseUnit.minutes => reps * 60,
  };

  String get amountLabel => switch (unit) {
    ExerciseUnit.reps => '$reps rép.',
    ExerciseUnit.seconds => '$reps s',
    ExerciseUnit.minutes => '$reps min',
  };

  String get summary {
    final amount = sets > 1 ? '$sets × $amountLabel' : amountLabel;
    return restSeconds > 0 ? '$amount · repos $restSeconds s' : amount;
  }

  /// Estimation effort + repos, à 3 s par répétition.
  int get estimatedSeconds => sets * (workSeconds ?? reps * 3) + (sets > 1 ? sets - 1 : 0) * restSeconds;

  Exercise completed(bool value) => Exercise(
    id: id,
    name: name,
    sets: sets,
    reps: reps,
    unit: unit,
    restSeconds: restSeconds,
    isCompleted: value,
    notes: notes,
  );

  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
    id: json['id'] as String,
    name: json['name'] as String,
    sets: json['sets'] as int,
    reps: json['reps'] as int,
    unit: ExerciseUnit.values.asNameMap()[json['unit']] ?? ExerciseUnit.reps,
    restSeconds: json['restSeconds'] as int,
    isCompleted: json['isCompleted'] as bool? ?? false,
    notes: json['notes'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sets': sets,
    'reps': reps,
    'unit': unit.name,
    'restSeconds': restSeconds,
    'isCompleted': isCompleted,
    if (notes != null) 'notes': notes,
  };
}

/// `met` : intensité moyenne, d'après le Compendium of Physical Activities.
enum ProgramCategory {
  beginner(3.8),
  weightLoss(8),
  muscleGain(5),
  cardio(7),
  fullBody(5.5),
  custom(5);

  const ProgramCategory(this.met);
  final double met;
}

class WorkoutProgram {
  const WorkoutProgram({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.difficulty,
    required this.exercises,
    required this.durationMinutes,
    this.isCustom = false,
  });

  final String id;
  final String name;
  final String description;
  final ProgramCategory category;
  final String difficulty;
  final List<Exercise> exercises;
  final int durationMinutes;
  final bool isCustom;

  int get completedCount => exercises.where((e) => e.isCompleted).length;

  double get completionRate => exercises.isEmpty ? 0 : completedCount / exercises.length;

  /// Un programme personnalisé dure ce que durent ses exercices.
  int get plannedMinutes {
    if (!isCustom) return durationMinutes;
    if (exercises.isEmpty) return 0;
    final seconds = exercises.fold(0, (sum, e) => sum + e.estimatedSeconds) + (exercises.length - 1) * 60;
    final minutes = (seconds / 60).round();
    return minutes < 5 ? 5 : minutes;
  }

  int calories({required double weight, required int minutes}) =>
      Energy.burned(met: category.met, weight: weight, minutes: minutes.toDouble()).round();

  WorkoutProgram withExercises(List<Exercise> exercises) => WorkoutProgram(
    id: id,
    name: name,
    description: description,
    category: category,
    difficulty: difficulty,
    exercises: exercises,
    durationMinutes: durationMinutes,
    isCustom: isCustom,
  );
}

class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.date,
    required this.programId,
    required this.programName,
    required this.completedExercises,
    required this.totalExercises,
    required this.caloriesBurned,
    required this.durationMinutes,
  });

  final String id;
  final DateTime date;
  final String programId;
  final String programName;
  final int completedExercises;
  final int totalExercises;
  final int caloriesBurned;
  final int durationMinutes;

  factory WorkoutSession.fromJson(Map<String, dynamic> json) => WorkoutSession(
    id: json['id'] as String,
    date: DateTime.parse(json['date'] as String),
    programId: json['programId'] as String,
    programName: json['programName'] as String,
    completedExercises: json['completedExercises'] as int,
    totalExercises: json['totalExercises'] as int,
    caloriesBurned: json['caloriesBurned'] as int,
    durationMinutes: json['durationMinutes'] as int,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'programId': programId,
    'programName': programName,
    'completedExercises': completedExercises,
    'totalExercises': totalExercises,
    'caloriesBurned': caloriesBurned,
    'durationMinutes': durationMinutes,
  };
}

class ExerciseSuggestion {
  const ExerciseSuggestion({
    required this.name,
    required this.detail,
    required this.sets,
    required this.reps,
    this.unit = ExerciseUnit.reps,
    required this.rest,
    this.needsEquipment = false,
  });

  final String name;
  final String detail;
  final int sets;
  final int reps;
  final ExerciseUnit unit;
  final int rest;
  final bool needsEquipment;

  Exercise get exercise => Exercise(id: newId(), name: name, sets: sets, reps: reps, unit: unit, restSeconds: rest);
}
