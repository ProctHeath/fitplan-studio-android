import 'program_library.dart';

enum Gender {
  homme('Homme'),
  femme('Femme');

  const Gender(this.label);
  final String label;
}

enum Goal {
  weightLoss('weight_loss', 'Perte de poids', 'Perdre du gras en douceur'),
  muscleGain('muscle_gain', 'Prise de masse', 'Construire du muscle'),
  cardio('cardio', 'Cardio et endurance', 'Gagner en souffle'),
  general('general', 'Forme générale', 'Rester actif et en forme');

  const Goal(this.key, this.label, this.detail);
  final String key;
  final String label;
  final String detail;
}

enum Level {
  beginner('Débutant'),
  intermediate('Intermédiaire'),
  advanced('Avancé');

  const Level(this.label);
  final String label;
}

/// Activité de la journée, hors sport : le sport est compté à part.
/// `factor` est le niveau d'activité physique (PAL) de l'EFSA.
enum DailyActivity {
  sedentary('Plutôt assis', 1.4),
  moderate('Souvent debout', 1.6),
  active('Très physique', 1.8);

  const DailyActivity(this.label, this.factor);
  final String label;
  final double factor;
}

class UserProfile {
  const UserProfile({
    required this.firstName,
    required this.age,
    required this.weight,
    required this.height,
    required this.gender,
    required this.goal,
    required this.activity,
    required this.daysPerWeek,
    required this.hasEquipment,
    required this.level,
  });

  static const ageRange = (12.0, 100.0);
  static const heightRange = (100.0, 230.0);
  static const weightRange = (30.0, 300.0);

  final String firstName;
  final int age;
  final double weight;
  final double height;
  final Gender gender;
  final Goal goal;
  final DailyActivity activity;
  final int daysPerWeek;
  final bool hasEquipment;
  final Level level;

  double get bmi {
    final meters = height / 100;
    return meters <= 0 ? 0 : weight / (meters * meters);
  }

  /// Les champs ajoutés au fil des versions ont une valeur par défaut :
  /// un ancien profil doit toujours pouvoir être relu.
  factory UserProfile.fromJson(Map<String, dynamic> json, {int? daysPerWeek}) {
    // L'ancienne app notait une liste de matériel : seuls les poids comptent ici.
    const weights = {'dumbbells', 'barbell', 'machines'};
    final oldEquipment = (json['equipment'] as List?)?.any(weights.contains) ?? false;
    return UserProfile(
      firstName: json['firstName'] as String,
      age: (json['age'] as num).toInt(),
      weight: (json['weight'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
      gender: Gender.values.asNameMap()[json['gender']] ?? Gender.homme,
      goal: Goal.values.where((g) => g.key == json['goal']).firstOrNull ?? Goal.general,
      activity: DailyActivity.values.asNameMap()[json['activity']] ?? DailyActivity.sedentary,
      daysPerWeek: daysPerWeek ?? (json['daysPerWeek'] as num).toInt().clamp(1, 7),
      hasEquipment: json['hasEquipment'] as bool? ?? oldEquipment,
      level: Level.values.asNameMap()[json['level']] ?? Level.beginner,
    );
  }

  Map<String, dynamic> toJson() => {
    'firstName': firstName,
    'age': age,
    'weight': weight,
    'height': height,
    'gender': gender.name,
    'goal': goal.key,
    'activity': activity.name,
    'daysPerWeek': daysPerWeek,
    'hasEquipment': hasEquipment,
    'level': level.name,
  };
}

/// Formules de dépense énergétique.
abstract final class Energy {
  /// Métabolisme de base, Mifflin-St Jeor (kcal/jour).
  static double basalRate({required Gender gender, required double weight, required double height, required int age}) =>
      10 * weight + 6.25 * height - 5 * age + (gender == Gender.homme ? 5 : -161);

  /// Dépense d'un effort : MET × 3,5 × poids / 200 par minute.
  static double burned({required double met, required double weight, required double minutes}) =>
      met * 3.5 * weight / 200 * minutes;
}

class Nutrients {
  const Nutrients({this.calories = 0, this.protein = 0, this.carbs = 0, this.fat = 0});

  final double calories;
  final double protein;
  final double carbs;
  final double fat;

  Nutrients operator +(Nutrients o) => Nutrients(
    calories: calories + o.calories,
    protein: protein + o.protein,
    carbs: carbs + o.carbs,
    fat: fat + o.fat,
  );

  Nutrients scaled(double factor) =>
      Nutrients(calories: calories * factor, protein: protein * factor, carbs: carbs * factor, fat: fat * factor);
}

/// Besoins quotidiens calculés à partir du profil.
class NutritionPlan {
  const NutritionPlan._(this.basal, this.maintenance, this.target, this.deficitWithheld);

  /// Au repos complet.
  final int basal;

  /// Pour garder le même poids, sport moyen compris.
  final int maintenance;

  /// Objectif du jour.
  final Nutrients target;

  /// Vrai quand l'objectif « perte de poids » n'est pas appliqué (mineur ou déjà mince).
  final bool deficitWithheld;

  factory NutritionPlan(UserProfile p) {
    double min(double a, double b) => a < b ? a : b;
    double max(double a, double b) => a > b ? a : b;

    final basal = Energy.basalRate(gender: p.gender, weight: p.weight, height: p.height, age: p.age);

    // Sport : dépense au-dessus du repos (MET - 1), lissée sur la semaine.
    final program = ProgramLibrary.recommended(p);
    final sportPerSession = Energy.burned(
      met: program.category.met - 1,
      weight: p.weight,
      minutes: program.plannedMinutes.toDouble(),
    );
    final maintenance = basal * p.activity.factor + sportPerSession * p.daysPerWeek / 7;

    final deficitAllowed = p.age >= 18 && p.bmi >= 18.5;
    var calories = maintenance;
    if (p.goal == Goal.weightLoss && deficitAllowed) {
      final floor = p.gender == Gender.homme ? 1500.0 : 1200.0;
      calories = max(maintenance - min(maintenance * 0.2, 500), min(floor, maintenance));
    } else if (p.goal == Goal.muscleGain) {
      calories = maintenance + min(maintenance * 0.1, 300);
    }
    calories = (calories / 10).roundToDouble() * 10;

    // Protéines rapportées au poids, plafonné à un IMC de 25 pour ne pas les surestimer.
    final meters = p.height / 100;
    final referenceWeight = min(p.weight, 25 * meters * meters);
    final proteinPerKilo = p.goal == Goal.weightLoss || p.goal == Goal.muscleGain ? 1.8 : 1.4;
    final protein = min(referenceWeight * proteinPerKilo, calories * 0.35 / 4).roundToDouble();
    final fat = (calories * 0.3 / 9).roundToDouble();
    final carbs = max(0, (calories - protein * 4 - fat * 9) / 4).roundToDouble();

    return NutritionPlan._(
      basal.round(),
      maintenance.round(),
      Nutrients(calories: calories, protein: protein, carbs: carbs, fat: fat),
      p.goal == Goal.weightLoss && !deficitAllowed,
    );
  }
}
