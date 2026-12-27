import 'profile.dart';
import 'workout.dart';

/// Programmes intégrés et conseils selon le profil.
abstract final class ProgramLibrary {
  /// Identifiant du programme personnel unique des anciennes versions.
  static const oldCustomId = 'prog_custom';

  static const all = [beginner, weightLoss, muscleGain, cardio, fullBody];

  /// Programmes qui demandent des poids ou une barre.
  static bool requiresEquipment(WorkoutProgram p) => p.id == muscleGain.id || p.id == fullBody.id;

  /// Programme conseillé selon le niveau, l'objectif et le matériel.
  static WorkoutProgram recommended(UserProfile profile) {
    if (profile.level == Level.beginner) return beginner;
    final choice = switch (profile.goal) {
      Goal.weightLoss => weightLoss,
      Goal.muscleGain => muscleGain,
      Goal.cardio => cardio,
      Goal.general => fullBody,
    };
    return profile.hasEquipment || !requiresEquipment(choice) ? choice : beginner;
  }

  static List<ExerciseSuggestion> suggestions(UserProfile profile) => [
    for (final s in _suggestions[profile.goal]!)
      if (profile.hasEquipment || !s.needsEquipment) s,
  ];

  static const _suggestions = {
    Goal.weightLoss: [
      ExerciseSuggestion(name: 'Burpees', detail: 'Cardio explosif, tout le corps', sets: 4, reps: 12, rest: 30),
      ExerciseSuggestion(name: 'Squats sautés', detail: 'Jambes et cardio', sets: 4, reps: 10, rest: 30),
      ExerciseSuggestion(name: 'Mountain climbers', detail: 'Abdos et cardio', sets: 3, reps: 30, rest: 20),
    ],
    Goal.muscleGain: [
      ExerciseSuggestion(
        name: 'Développé couché',
        detail: 'Pectoraux et triceps',
        sets: 5,
        reps: 8,
        rest: 90,
        needsEquipment: true,
      ),
      ExerciseSuggestion(
        name: 'Soulevé de terre',
        detail: 'Dos et jambes',
        sets: 4,
        reps: 6,
        rest: 120,
        needsEquipment: true,
      ),
      ExerciseSuggestion(name: 'Tractions', detail: 'Dos et biceps', sets: 4, reps: 8, rest: 90, needsEquipment: true),
      ExerciseSuggestion(name: 'Pompes déclinées', detail: 'Haut des pectoraux', sets: 4, reps: 12, rest: 75),
      ExerciseSuggestion(name: 'Squats bulgares', detail: 'Cuisses et fessiers', sets: 4, reps: 10, rest: 75),
    ],
    Goal.cardio: [
      ExerciseSuggestion(
        name: 'Corde à sauter',
        detail: 'Endurance et coordination',
        sets: 5,
        reps: 60,
        unit: ExerciseUnit.seconds,
        rest: 30,
      ),
      ExerciseSuggestion(
        name: 'Sprints',
        detail: 'Intervalles à fond',
        sets: 8,
        reps: 30,
        unit: ExerciseUnit.seconds,
        rest: 60,
      ),
      ExerciseSuggestion(
        name: 'Montées de genoux',
        detail: 'Cardio sur place',
        sets: 4,
        reps: 45,
        unit: ExerciseUnit.seconds,
        rest: 30,
      ),
    ],
    Goal.general: [
      ExerciseSuggestion(name: 'Pompes', detail: 'Pectoraux et triceps', sets: 3, reps: 12, rest: 60),
      ExerciseSuggestion(name: 'Squats', detail: 'Cuisses et fessiers', sets: 3, reps: 15, rest: 60),
      ExerciseSuggestion(
        name: 'Gainage',
        detail: 'Sangle abdominale',
        sets: 3,
        reps: 30,
        unit: ExerciseUnit.seconds,
        rest: 45,
      ),
    ],
  };

  static const beginner = WorkoutProgram(
    id: 'prog_beginner',
    name: 'Programme Débutant',
    description: 'Les mouvements de base, sans matériel, pour bien démarrer.',
    category: ProgramCategory.beginner,
    difficulty: 'Facile',
    exercises: [
      Exercise(id: 'e1', name: 'Pompes', sets: 3, reps: 10, restSeconds: 60, notes: 'Garde le dos droit'),
      Exercise(id: 'e2', name: 'Squats', sets: 3, reps: 15, restSeconds: 60),
      Exercise(id: 'e3', name: 'Planche', sets: 3, reps: 30, unit: ExerciseUnit.seconds, restSeconds: 45),
      Exercise(id: 'e4', name: 'Fentes alternées', sets: 3, reps: 12, restSeconds: 60),
      Exercise(id: 'e5', name: 'Mountain climbers', sets: 3, reps: 20, restSeconds: 45),
      Exercise(id: 'e6', name: 'Jumping jacks', sets: 3, reps: 30, restSeconds: 30),
    ],
    durationMinutes: 30,
  );

  static const weightLoss = WorkoutProgram(
    id: 'prog_weight_loss',
    name: 'Perte de Poids',
    description: 'Un circuit intense, sans matériel, pour dépenser un maximum.',
    category: ProgramCategory.weightLoss,
    difficulty: 'Moyen',
    exercises: [
      Exercise(id: 'wl1', name: 'Burpees', sets: 4, reps: 15, restSeconds: 30),
      Exercise(
        id: 'wl2',
        name: 'Sprint sur place',
        sets: 4,
        reps: 30,
        unit: ExerciseUnit.seconds,
        restSeconds: 20,
        notes: 'Effort maximum',
      ),
      Exercise(id: 'wl3', name: 'Squats sautés', sets: 4, reps: 12, restSeconds: 30),
      Exercise(id: 'wl5', name: 'Crunchs vélo', sets: 3, reps: 20, restSeconds: 30),
      Exercise(id: 'wl6', name: 'Pompes explosives', sets: 3, reps: 12, restSeconds: 45),
      Exercise(id: 'wl7', name: 'Planche dynamique', sets: 3, reps: 15, restSeconds: 30),
      Exercise(id: 'wl8', name: 'Corde à sauter', sets: 4, reps: 60, unit: ExerciseUnit.seconds, restSeconds: 20),
    ],
    durationMinutes: 45,
  );

  static const muscleGain = WorkoutProgram(
    id: 'prog_muscle',
    name: 'Prise de Masse',
    description: 'Des charges lourdes pour développer la masse musculaire.',
    category: ProgramCategory.muscleGain,
    difficulty: 'Difficile',
    exercises: [
      Exercise(id: 'mg1', name: 'Développé couché', sets: 5, reps: 8, restSeconds: 90),
      Exercise(id: 'mg2', name: 'Squats avec barre', sets: 5, reps: 6, restSeconds: 120),
      Exercise(
        id: 'mg3',
        name: 'Soulevé de terre',
        sets: 4,
        reps: 6,
        restSeconds: 120,
        notes: 'La technique avant tout',
      ),
      Exercise(id: 'mg4', name: 'Tractions', sets: 4, reps: 8, restSeconds: 90),
      Exercise(id: 'mg5', name: 'Développé militaire', sets: 4, reps: 10, restSeconds: 90),
      Exercise(id: 'mg6', name: 'Curl biceps', sets: 3, reps: 12, restSeconds: 60),
      Exercise(id: 'mg7', name: 'Extension triceps', sets: 3, reps: 12, restSeconds: 60),
      Exercise(id: 'mg8', name: 'Rowing barre', sets: 4, reps: 8, restSeconds: 90),
    ],
    durationMinutes: 60,
  );

  static const cardio = WorkoutProgram(
    id: 'prog_cardio',
    name: 'Cardio Intensif',
    description: 'Pour améliorer ton souffle et ton endurance.',
    category: ProgramCategory.cardio,
    difficulty: 'Moyen',
    exercises: [
      Exercise(
        id: 'c1',
        name: 'Jogging d\'échauffement',
        sets: 1,
        reps: 5,
        unit: ExerciseUnit.minutes,
        restSeconds: 0,
        notes: 'Allure modérée',
      ),
      Exercise(id: 'c2', name: 'Sprints', sets: 8, reps: 30, unit: ExerciseUnit.seconds, restSeconds: 60),
      Exercise(id: 'c3', name: 'Corde à sauter', sets: 5, reps: 60, unit: ExerciseUnit.seconds, restSeconds: 30),
      Exercise(id: 'c6', name: 'Montée d\'escaliers', sets: 4, reps: 3, unit: ExerciseUnit.minutes, restSeconds: 45),
      Exercise(
        id: 'c7',
        name: 'Retour au calme',
        sets: 1,
        reps: 5,
        unit: ExerciseUnit.minutes,
        restSeconds: 0,
        notes: 'Étirements doux',
      ),
    ],
    durationMinutes: 50,
  );

  static const fullBody = WorkoutProgram(
    id: 'prog_fullbody',
    name: 'Full Body',
    description: 'Tout le corps en une seule séance, avec des poids.',
    category: ProgramCategory.fullBody,
    difficulty: 'Moyen',
    exercises: [
      Exercise(
        id: 'fb1',
        name: 'Échauffement dynamique',
        sets: 1,
        reps: 10,
        unit: ExerciseUnit.minutes,
        restSeconds: 0,
      ),
      Exercise(id: 'fb2', name: 'Soulevé de terre roumain', sets: 4, reps: 10, restSeconds: 75),
      Exercise(id: 'fb3', name: 'Pompes diamant', sets: 3, reps: 12, restSeconds: 60),
      Exercise(id: 'fb4', name: 'Goblet squat', sets: 4, reps: 12, restSeconds: 60),
      Exercise(id: 'fb6', name: 'Hip thrust', sets: 4, reps: 15, restSeconds: 60),
      Exercise(
        id: 'fb8',
        name: 'Gainage latéral',
        sets: 3,
        reps: 30,
        unit: ExerciseUnit.seconds,
        restSeconds: 45,
        notes: 'De chaque côté',
      ),
      Exercise(id: 'fb9', name: 'Étirements', sets: 1, reps: 10, unit: ExerciseUnit.minutes, restSeconds: 0),
    ],
    durationMinutes: 55,
  );

  static WorkoutProgram custom({
    required String id,
    required String name,
    ProgramStyle style = const ProgramStyle(),
    List<Exercise> exercises = const [],
  }) => WorkoutProgram(
    id: id,
    name: name,
    description: 'Ta séance, avec tes exercices.',
    category: ProgramCategory.custom,
    difficulty: 'Libre',
    exercises: exercises,
    durationMinutes: 0,
    isCustom: true,
    customStyle: style,
  );
}
