import 'food.dart' show newId;
import 'profile.dart';

enum ExerciseUnit {
  reps('Répétitions'),
  seconds('Secondes'),
  minutes('Minutes');

  const ExerciseUnit(this.label);
  final String label;

  String amount(int value) => switch (this) {
    reps => '$value rép.',
    seconds => '$value s',
    minutes => '$value min',
  };

  /// Durée d'effort, à 3 s par répétition.
  int effort(int value) => switch (this) {
    reps => value * 3,
    seconds => value,
    minutes => value * 60,
  };
}

/// Ce qui a vraiment été fait pendant une série.
class SetLog {
  const SetLog(this.reps, [this.weight]);

  /// Quantité faite, dans l'unité de l'exercice.
  final int reps;

  /// Charge en kilos, ou `null` sans poids.
  final double? weight;

  static const weightStep = 2.5;

  /// Un poids sans zéro inutile : « 60 », « 62,5 ».
  static String number(double value) {
    final rounded = (value * 100).round() / 100;
    return (rounded == rounded.roundToDouble() ? '${rounded.round()}' : '$rounded').replaceAll('.', ',');
  }

  String? get weightLabel => weight == null ? null : '${number(weight!)} kg';

  String label(ExerciseUnit unit) => [unit.amount(reps), ?weightLabel].join(' · ');

  factory SetLog.fromJson(Map<String, dynamic> json) =>
      SetLog(json['reps'] as int, (json['weight'] as num?)?.toDouble());

  Map<String, dynamic> toJson() => {'reps': reps, 'weight': ?weight};

  @override
  bool operator ==(Object other) => other is SetLog && other.reps == reps && other.weight == weight;

  @override
  int get hashCode => Object.hash(reps, weight);

  @override
  String toString() => 'SetLog($reps, $weight)';
}

/// Un exercice dans une séance enregistrée : ce qui était prévu et chaque série faite.
class ExerciseLog {
  const ExerciseLog({
    required this.id,
    required this.name,
    required this.unit,
    required this.target,
    required this.plannedSets,
    required this.sets,
  });

  final String id;
  final String name;
  final ExerciseUnit unit;
  final int target;
  final int plannedSets;
  final List<SetLog> sets;

  /// Retrouve le même exercice d'une séance à l'autre.
  String get key => name.trim().toLowerCase() + unit.name;

  /// Toutes les séries prévues sont faites, avec au moins la quantité prévue.
  bool get isReached => sets.length >= plannedSets && sets.every((s) => s.reps >= target);

  /// « 4 × 10 rép. · 60 kg », « 10, 10, 8 rép. · 60 kg », ou « 8, 8 rép. à 62,5 kg, puis 10 rép. à 60 kg ».
  String get summary {
    if (sets.isEmpty) return 'Pas fait';
    if (sets.length > 1 && sets.every((s) => s == sets.first)) return '${sets.length} × ${sets.first.label(unit)}';
    // Les séries qui se suivent au même poids sont regroupées.
    final groups = <(String?, List<int>)>[];
    for (final set in sets) {
      if (groups.isNotEmpty && groups.last.$1 == set.weightLabel) {
        groups.last.$2.add(set.reps);
      } else {
        groups.add((set.weightLabel, [set.reps]));
      }
    }
    String amounts(List<int> list) =>
        [...list.take(list.length - 1).map((n) => '$n'), unit.amount(list.last)].join(', ');
    if (groups.length == 1) return [amounts(groups.first.$2), ?groups.first.$1].join(' · ');
    return [
      for (final (weight, list) in groups) '${amounts(list)} ${weight == null ? 'sans poids' : 'à $weight'}',
    ].join(', puis ');
  }

  factory ExerciseLog.fromJson(Map<String, dynamic> json) => ExerciseLog(
    id: json['id'] as String,
    name: json['name'] as String,
    unit: ExerciseUnit.values.asNameMap()[json['unit']] ?? ExerciseUnit.reps,
    target: json['target'] as int,
    plannedSets: json['plannedSets'] as int,
    sets: [for (final s in json['sets'] as List) SetLog.fromJson(s as Map<String, dynamic>)],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'unit': unit.name,
    'target': target,
    'plannedSets': plannedSets,
    'sets': [for (final s in sets) s.toJson()],
  };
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
    this.logs = const [],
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

  /// Une entrée par série faite.
  final List<SetLog> logs;
  final String? notes;

  bool get isCompleted => completedSets >= sets;

  /// Durée d'effort d'une série, ou `null` pour un exercice compté en répétitions.
  int? get workSeconds => unit == ExerciseUnit.reps ? null : unit.effort(reps);

  /// Retrouve le même exercice d'une séance à l'autre.
  String get key => log.key;

  ExerciseLog get log => ExerciseLog(id: id, name: name, unit: unit, target: reps, plannedSets: sets, sets: logs);

  /// Part d'effort et de repos prévu d'une série.
  double setSeconds(int amount) => unit.effort(amount) + (sets - 1) * restSeconds / sets;

  /// La prochaine série à faire.
  String get setLabel =>
      sets > 1 ? 'Série ${completedSets < sets ? completedSets + 1 : sets} sur $sets' : 'Série unique';

  String get amountLabel => unit.amount(reps);

  String get summary {
    final amount = sets > 1 ? '$sets × $amountLabel' : amountLabel;
    return restSeconds > 0 ? '$amount · repos $restSeconds s' : amount;
  }

  /// Estimation effort + repos, à 3 s par répétition.
  int get estimatedSeconds => sets * unit.effort(reps) + (sets > 1 ? sets - 1 : 0) * restSeconds;

  /// Les séries ajoutées reçoivent `log`, celles retirées perdent leur résultat.
  Exercise withCompletedSets(int count, [SetLog? log]) {
    final done = count.clamp(0, sets);
    return _withLogs([...logs.take(done), for (var i = logs.length; i < done; i++) log ?? SetLog(reps)]);
  }

  Exercise withLog(int index, SetLog log) => _withLogs([for (final (i, old) in logs.indexed) i == index ? log : old]);

  Exercise _withLogs(List<SetLog> logs) => Exercise(
    id: id,
    name: name,
    sets: sets,
    reps: reps,
    unit: unit,
    restSeconds: restSeconds,
    completedSets: logs.length,
    logs: logs,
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
    logs: [for (final s in json['logs'] as List? ?? const []) SetLog.fromJson(s as Map<String, dynamic>)],
    notes: json['notes'] as String?,
  ).withCompletedSets(json['completedSets'] as int? ?? (json['isCompleted'] == true ? json['sets'] as int : 0));

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'sets': sets,
    'reps': reps,
    'unit': unit.name,
    'restSeconds': restSeconds,
    'completedSets': completedSets,
    'logs': [for (final s in logs) s.toJson()],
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

  /// Dépense d'une séance faite comme prévu.
  int plannedCalories(double weight) =>
      Energy.burned(met: category.met, weight: weight, minutes: plannedMinutes.toDouble()).round();

  /// Travail fait par rapport au travail prévu : répétitions réelles et repos prévu.
  double get effortRate {
    final planned = exercises.fold(0.0, (sum, e) => sum + e.sets * e.setSeconds(e.reps));
    final done = exercises.fold(0.0, (sum, e) => e.logs.fold(sum, (sum, s) => sum + e.setSeconds(s.reps)));
    return planned > 0 ? done / planned : 0;
  }

  /// Dépense des séries faites. Traîner entre deux séries ne la change pas.
  int burnedCalories(double weight) =>
      Energy.burned(met: category.met, weight: weight, minutes: plannedMinutes * effortRate).round();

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
    this.exercises,
  });

  final String id;
  final DateTime date;
  final String programId;
  final String programName;
  final int completedExercises;
  final int totalExercises;
  final int caloriesBurned;
  final int durationMinutes;

  /// Détail des séries, absent des séances enregistrées avant la version 2.3.
  final List<ExerciseLog>? exercises;

  factory WorkoutSession.fromJson(Map<String, dynamic> json) => WorkoutSession(
    id: json['id'] as String,
    date: DateTime.parse(json['date'] as String),
    programId: json['programId'] as String,
    programName: json['programName'] as String,
    completedExercises: json['completedExercises'] as int,
    totalExercises: json['totalExercises'] as int,
    caloriesBurned: json['caloriesBurned'] as int,
    durationMinutes: json['durationMinutes'] as int,
    exercises: json['exercises'] == null
        ? null
        : [for (final e in json['exercises'] as List) ExerciseLog.fromJson(e as Map<String, dynamic>)],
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
    if (exercises != null) 'exercises': [for (final e in exercises!) e.toJson()],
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
    this.draft,
    this.lastExerciseId,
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

  /// Résultat réglé pour la série à faire.
  final SetLog? draft;

  /// Exercice de la dernière série validée, pour la corriger pendant le repos.
  final String? lastExerciseId;

  DateTime? get countdownStart => endsAt?.subtract(Duration(seconds: seconds));

  /// Changer d'exercice oublie le réglage en cours.
  ActiveWorkout on(String? id) => ActiveWorkout(
    programId: programId,
    startedAt: startedAt,
    exerciseId: id,
    phase: phase,
    endsAt: endsAt,
    seconds: seconds,
    restEndedAt: restEndedAt,
    draft: id == exerciseId ? draft : null,
    lastExerciseId: lastExerciseId,
  );

  ActiveWorkout to(WorkoutPhase phase, {DateTime? endsAt, int seconds = 0, DateTime? restEndedAt}) => ActiveWorkout(
    programId: programId,
    startedAt: startedAt,
    exerciseId: exerciseId,
    phase: phase,
    endsAt: endsAt,
    seconds: seconds,
    restEndedAt: restEndedAt,
    draft: draft,
    lastExerciseId: lastExerciseId,
  );

  ActiveWorkout noting(SetLog? draft, {required String? lastExerciseId}) => ActiveWorkout(
    programId: programId,
    startedAt: startedAt,
    exerciseId: exerciseId,
    phase: phase,
    endsAt: endsAt,
    seconds: seconds,
    restEndedAt: restEndedAt,
    draft: draft,
    lastExerciseId: lastExerciseId,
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
      draft: json['draft'] == null ? null : SetLog.fromJson(json['draft'] as Map<String, dynamic>),
      lastExerciseId: json['lastExerciseId'] as String?,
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
    'draft': draft?.toJson(),
    'lastExerciseId': lastExerciseId,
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
