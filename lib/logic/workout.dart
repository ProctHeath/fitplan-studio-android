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
    this.completedSets = 0,
    this.notes,
  });

  final String id;
  final String name;
  final int sets;

  /// Quantité par série, exprimée dans `unit`.
  final int reps;
  final ExerciseUnit unit;
  final int restSeconds;
  final int completedSets;
  final String? notes;

  bool get isCompleted => completedSets >= sets;

  /// Durée d'effort d'une série, ou `null` pour un exercice compté en répétitions.
  int? get workSeconds => switch (unit) {
    ExerciseUnit.reps => null,
    ExerciseUnit.seconds => reps,
    ExerciseUnit.minutes => reps * 60,
  };

  /// La prochaine série à faire.
  String get setLabel =>
      sets > 1 ? 'Série ${completedSets < sets ? completedSets + 1 : sets} sur $sets' : 'Série unique';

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

  Exercise withCompletedSets(int count) => Exercise(
    id: id,
    name: name,
    sets: sets,
    reps: reps,
    unit: unit,
    restSeconds: restSeconds,
    completedSets: count.clamp(0, sets),
    notes: notes,
  );

  /// Les anciennes versions cochaient l'exercice entier (`isCompleted`).
  factory Exercise.fromJson(Map<String, dynamic> json) => Exercise(
    id: json['id'] as String,
    name: json['name'] as String,
    sets: json['sets'] as int,
    reps: json['reps'] as int,
    unit: ExerciseUnit.values.asNameMap()[json['unit']] ?? ExerciseUnit.reps,
    restSeconds: json['restSeconds'] as int,
    completedSets: (json['completedSets'] as int? ?? (json['isCompleted'] == true ? json['sets'] as int : 0)).clamp(
      0,
      json['sets'] as int,
    ),
    notes: json['notes'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sets': sets,
    'reps': reps,
    'unit': unit.name,
    'restSeconds': restSeconds,
    'completedSets': completedSets,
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

  ProgramStyle get style => switch (this) {
    beginner => const ProgramStyle(icon: ProgramIcon.walk, tint: ProgramTint.green),
    weightLoss => const ProgramStyle(icon: ProgramIcon.flame, tint: ProgramTint.orange),
    muscleGain => const ProgramStyle(icon: ProgramIcon.dumbbell, tint: ProgramTint.indigo),
    cardio => const ProgramStyle(icon: ProgramIcon.run, tint: ProgramTint.pink),
    fullBody => const ProgramStyle(icon: ProgramIcon.strength, tint: ProgramTint.blue),
    custom => const ProgramStyle(),
  };
}

/// Couleurs proposées. Les noms sont enregistrés, et identiques dans la version iOS.
enum ProgramTint { teal, blue, indigo, purple, pink, red, orange, green, brown, gray }

/// Icônes proposées. Les noms sont enregistrés, et identiques dans la version iOS.
enum ProgramIcon {
  sliders,
  dumbbell,
  strength,
  core,
  yoga,
  run,
  walk,
  bike,
  swim,
  stairs,
  boxing,
  flame,
  bolt,
  heart,
  star,
  trophy,
  mountain,
  timer,
  up,
  down,
}

class ProgramStyle {
  const ProgramStyle({this.icon = ProgramIcon.sliders, this.tint = ProgramTint.teal});

  final ProgramIcon icon;
  final ProgramTint tint;

  /// Un choix inconnu reprend l'apparence par défaut au lieu de rendre la sauvegarde illisible.
  factory ProgramStyle.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    return ProgramStyle(
      icon: ProgramIcon.values.asNameMap()[map['icon']] ?? ProgramIcon.sliders,
      tint: ProgramTint.values.asNameMap()[map['tint']] ?? ProgramTint.teal,
    );
  }

  Map<String, dynamic> toJson() => {'icon': icon.name, 'tint': tint.name};

  @override
  bool operator ==(Object other) => other is ProgramStyle && other.icon == icon && other.tint == tint;

  @override
  int get hashCode => Object.hash(icon, tint);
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
    this.customStyle,
  });

  final String id;
  final String name;
  final String description;
  final ProgramCategory category;
  final String difficulty;
  final List<Exercise> exercises;
  final int durationMinutes;
  final bool isCustom;

  /// Icône et couleur choisies pour une séance personnelle.
  final ProgramStyle? customStyle;

  ProgramStyle get style => customStyle ?? category.style;

  int get completedCount => exercises.where((e) => e.isCompleted).length;

  int get completedSets => exercises.fold(0, (sum, e) => sum + e.completedSets);

  int get totalSets => exercises.fold(0, (sum, e) => sum + e.sets);

  /// Avancement compté en séries.
  double get completionRate => totalSets == 0 ? 0 : completedSets / totalSets;

  Exercise? exercise(String? id) => exercises.where((e) => e.id == id).firstOrNull;

  /// L'exercice à faire : celui en cours s'il lui reste des séries, sinon le prochain inachevé.
  Exercise? nextExercise(String? from) {
    final found = exercises.indexWhere((e) => e.id == from);
    final start = found < 0 ? 0 : found;
    return exercises.skip(start).followedBy(exercises.take(start)).where((e) => !e.isCompleted).firstOrNull;
  }

  /// Une séance personnelle dure ce que durent ses exercices.
  int get plannedMinutes {
    if (!isCustom) return durationMinutes;
    if (exercises.isEmpty) return 0;
    final seconds = exercises.fold(0, (sum, e) => sum + e.estimatedSeconds) + (exercises.length - 1) * 60;
    final minutes = (seconds / 60).round();
    return minutes < 5 ? 5 : minutes;
  }

  int calories({required double weight, required int minutes}) =>
      Energy.burned(met: category.met, weight: weight, minutes: minutes.toDouble()).round();

  WorkoutProgram copyWith({String? name, ProgramStyle? style, List<Exercise>? exercises}) => WorkoutProgram(
    id: id,
    name: name ?? this.name,
    description: description,
    category: category,
    difficulty: difficulty,
    exercises: exercises ?? this.exercises,
    durationMinutes: durationMinutes,
    isCustom: isCustom,
    customStyle: style ?? customStyle,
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

/// `ready` : rien ne démarre seul, l'utilisateur lance chaque série.
/// `lift` : série comptée en répétitions. `work` : série à tenir.
enum WorkoutPhase { ready, lift, work, rest }

/// Séance en cours : l'exercice à faire et le décompte éventuel.
/// Les décomptes sont calés sur l'horloge : ils restent justes si l'app passe en arrière-plan.
class ActiveWorkout {
  const ActiveWorkout({
    required this.programId,
    required this.startedAt,
    this.exerciseId,
    this.phase = WorkoutPhase.ready,
    this.endsAt,
    this.seconds = 0,
    this.restEndedAt,
  });

  final String programId;
  final DateTime startedAt;
  final String? exerciseId;
  final WorkoutPhase phase;

  /// Fin et durée totale du décompte ; `null` quand rien ne tourne.
  final DateTime? endsAt;
  final int seconds;

  /// Fin du dernier repos, tant que la série suivante n'est pas lancée.
  final DateTime? restEndedAt;

  DateTime? get countdownStart => endsAt?.subtract(Duration(seconds: seconds));

  ActiveWorkout on(String? exerciseId) => ActiveWorkout(
    programId: programId,
    startedAt: startedAt,
    exerciseId: exerciseId,
    phase: phase,
    endsAt: endsAt,
    seconds: seconds,
    restEndedAt: restEndedAt,
  );

  ActiveWorkout to(WorkoutPhase phase, {DateTime? endsAt, int seconds = 0, DateTime? restEndedAt}) => ActiveWorkout(
    programId: programId,
    startedAt: startedAt,
    exerciseId: exerciseId,
    phase: phase,
    endsAt: endsAt,
    seconds: seconds,
    restEndedAt: restEndedAt,
  );

  factory ActiveWorkout.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) => json[key] == null ? null : DateTime.parse(json[key] as String);
    return ActiveWorkout(
      programId: json['programId'] as String,
      startedAt: date('startedAt')!,
      exerciseId: json['exerciseId'] as String?,
      phase: WorkoutPhase.values.byName(json['phase'] as String),
      endsAt: date('endsAt'),
      seconds: json['seconds'] as int? ?? 0,
      restEndedAt: date('restEndedAt'),
    );
  }

  Map<String, dynamic> toJson() => {
    'programId': programId,
    'startedAt': startedAt.toIso8601String(),
    'exerciseId': exerciseId,
    'phase': phase.name,
    'endsAt': endsAt?.toIso8601String(),
    'seconds': seconds,
    'restEndedAt': restEndedAt?.toIso8601String(),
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
