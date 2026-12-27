import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'food.dart';
import 'profile.dart';
import 'program_library.dart';
import 'stats.dart';
import 'storage.dart';
import 'workout.dart';

/// Seule source de données de l'app. Les valeurs dérivées sont recalculées
/// quand leurs données changent, jamais pendant l'affichage.
class Store extends ChangeNotifier {
  Store._(this._storage, this._legacy, this._today);

  final Storage _storage;
  final SharedPreferences? _legacy;
  DateTime _today;
  List<Meal> _meals = [];

  List<WorkoutProgram> programs = ProgramLibrary.all;
  List<WorkoutSession> sessions = [];
  UserProfile? profile;

  NutritionPlan? plan;
  late FitnessStats stats;
  Map<MealType, Meal> todayMeals = {};
  Nutrients todayNutrients = const Nutrients();
  List<Food> recentFoods = [];

  static Future<Store> open(Storage storage, {SharedPreferences? legacy, DateTime? now}) async {
    final store = Store._(storage, legacy, dayOf(now ?? DateTime.now()));
    await store._load();
    return store;
  }

  Future<void> _load() async {
    if (_legacy != null) await _importLegacy(_legacy);

    Future<List<T>> list<T>(String name, T Function(Map<String, dynamic>) parse) async {
      final json = await _storage.read(name);
      if (json == null) return [];
      try {
        return [for (final e in json as List) parse(e as Map<String, dynamic>)];
      } catch (_) {
        await _storage.setAside(name);
        return [];
      }
    }

    programs = _merged(await list('programs', _savedProgram));
    sessions = await list('sessions', WorkoutSession.fromJson)
      ..sort((a, b) => b.date.compareTo(a.date));
    _meals = await list('meals', Meal.fromJson);
    final json = await _storage.read('profile');
    if (json != null) {
      try {
        profile = UserProfile.fromJson(json as Map<String, dynamic>);
      } catch (_) {
        await _storage.setAside('profile');
      }
    }
    plan = profile == null ? null : NutritionPlan(profile!);
    _refreshMeals();
    _refreshStats();
  }

  /// Reprend une seule fois les données de l'app 1.x.
  ///
  /// Elle enregistrait des séances et des repas de démonstration comme s'ils
  /// étaient réels : ils sont écartés ici.
  Future<void> _importLegacy(SharedPreferences prefs) async {
    const key = 'fitplan_v2_imported';
    if (prefs.getBool(key) ?? false) return;

    List<Map<String, dynamic>> list(String name) {
      try {
        return (jsonDecode(prefs.getString(name) ?? '[]') as List).cast<Map<String, dynamic>>().toList();
      } catch (_) {
        return [];
      }
    }

    if (!_storage.has('profile')) {
      const demoSessions = {'s1', 's2', 's3', 's4', 's5'};
      const demoFoods = {'f1', 'f2', 'f3', 'f4', 'f5', 'f6', 'f7', 'f8'};

      final profileJson = prefs.getString('fitplan_profile');
      if (profileJson != null) {
        try {
          final goal = prefs.getInt('fitplan_weekly_goal');
          final old = UserProfile.fromJson(
            jsonDecode(profileJson) as Map<String, dynamic>,
            daysPerWeek: goal != null && goal >= 1 && goal <= 7 ? goal : null,
          );
          await _storage.write('profile', old.toJson());
        } catch (_) {
          // Profil illisible : l'inscription le redemandera.
        }
      }
      await _storage.write('sessions', [
        for (final s in list('fitplan_sessions'))
          if (!demoSessions.contains(s['id'])) s,
      ]);
      await _storage.write('meals', [
        for (final m in list('fitplan_meals'))
          if ([
                for (final i in m['items'] as List? ?? const [])
                  if (!demoFoods.contains((i as Map)['id'])) i,
              ]
              case final items when items.isNotEmpty)
            {...m, 'items': items},
      ]);
      final oldPrograms = list('fitplan_programs');
      if (oldPrograms.isNotEmpty) await _storage.write('programs', oldPrograms);
    }
    await prefs.setBool(key, true);
  }

  /// Le contenu des programmes intégrés vient toujours de l'app ;
  /// seuls les exercices cochés et le programme personnel sont repris.
  static List<WorkoutProgram> _merged(List<({String id, List<Exercise> exercises})> saved) => [
    for (final program in ProgramLibrary.all)
      if (saved.where((s) => s.id == program.id).firstOrNull case final old?)
        program.withExercises(
          program.isCustom
              ? old.exercises
              : [
                  for (final e in program.exercises)
                    e.completed(old.exercises.any((o) => o.id == e.id && o.isCompleted)),
                ],
        )
      else
        program,
  ];

  int get weeklyGoal => profile?.daysPerWeek ?? 3;

  double get weight => profile?.weight ?? 70;

  WorkoutProgram? get recommendedProgram => profile == null ? null : program(ProgramLibrary.recommended(profile!).id);

  WorkoutProgram program(String id) => programs.firstWhere((p) => p.id == id);

  /// À appeler au retour dans l'app : le jour a pu changer.
  void refreshDay({DateTime? now}) {
    final day = dayOf(now ?? DateTime.now());
    if (day == _today) return;
    _today = day;
    _refreshMeals();
    _refreshStats();
    notifyListeners();
  }

  // Entraînement

  void setCompleted(String programId, String exerciseId, bool completed) =>
      _updateProgram(programId, (list) => [for (final e in list) e.id == exerciseId ? e.completed(completed) : e]);

  void finishWorkout(String programId, {required int minutes, DateTime? date}) {
    final p = program(programId);
    if (p.completedCount == 0) return;
    sessions = [
      WorkoutSession(
        id: newId(),
        date: date ?? DateTime.now(),
        programId: p.id,
        programName: p.name,
        completedExercises: p.completedCount,
        totalExercises: p.exercises.length,
        caloriesBurned: p.calories(weight: weight, minutes: minutes),
        durationMinutes: minutes,
      ),
      ...sessions,
    ];
    _updateProgram(programId, (list) => [for (final e in list) e.completed(false)]);
    _sessionsChanged();
  }

  void deleteSession(String id) {
    sessions = [
      for (final s in sessions)
        if (s.id != id) s,
    ];
    _sessionsChanged();
  }

  void addToCustomProgram(Exercise exercise) => _updateProgram(ProgramLibrary.customId, (list) => [...list, exercise]);

  void removeFromCustomProgram(String id) => _updateProgram(
    ProgramLibrary.customId,
    (list) => [
      for (final e in list)
        if (e.id != id) e,
    ],
  );

  void _updateProgram(String id, List<Exercise> Function(List<Exercise>) change) {
    programs = [for (final p in programs) p.id == id ? p.withExercises(change(p.exercises)) : p];
    _storage.write('programs', [
      for (final p in programs)
        {
          'id': p.id,
          'exercises': [for (final e in p.exercises) e.toJson()],
        },
    ]);
    notifyListeners();
  }

  // Alimentation

  void addFood(MealType type, FoodItem item) {
    final i = _todayIndex(type);
    if (i >= 0) {
      _meals[i] = _meals[i].withItems([..._meals[i].items, item]);
    } else {
      _meals.add(Meal(id: newId(), type: type, date: _today, items: [item]));
    }
    _mealsChanged();
  }

  void replaceFood(MealType type, String itemId, FoodItem item) =>
      _updateMeal(type, (items) => [for (final i in items) i.id == itemId ? item : i]);

  void removeFood(MealType type, String itemId) => _updateMeal(
    type,
    (items) => [
      for (final i in items)
        if (i.id != itemId) i,
    ],
  );

  void _updateMeal(MealType type, List<FoodItem> Function(List<FoodItem>) change) {
    final i = _todayIndex(type);
    if (i < 0) return;
    final items = change(_meals[i].items);
    if (items.isEmpty) {
      _meals.removeAt(i);
    } else {
      _meals[i] = _meals[i].withItems(items);
    }
    _mealsChanged();
  }

  int _todayIndex(MealType type) => _meals.lastIndexWhere((m) => m.type == type && dayOf(m.date) == _today);

  // Profil et données

  void saveProfile(UserProfile value) {
    profile = value;
    plan = NutritionPlan(value);
    _storage.write('profile', value.toJson());
    notifyListeners();
  }

  void clearHistory() {
    sessions = [];
    _meals = [];
    _sessionsChanged();
    _mealsChanged();
  }

  void resetAll() {
    clearHistory();
    for (final name in ['programs', 'sessions', 'meals', 'profile']) {
      _storage.delete(name);
      _legacy?.remove('fitplan_$name');
    }
    programs = ProgramLibrary.all;
    profile = null;
    plan = null;
    notifyListeners();
  }

  // Mises à jour

  void _sessionsChanged() {
    _storage.write('sessions', [for (final s in sessions) s.toJson()]);
    _refreshStats();
    notifyListeners();
  }

  void _mealsChanged() {
    _storage.write('meals', [for (final m in _meals) m.toJson()]);
    _refreshMeals();
    _refreshStats();
    notifyListeners();
  }

  void _refreshStats() => stats = FitnessStats(sessions: sessions, meals: _meals, today: _today);

  void _refreshMeals() {
    todayMeals = {
      for (final m in _meals)
        if (dayOf(m.date) == _today) m.type: m,
    };
    todayNutrients = todayMeals.values.fold(const Nutrients(), (sum, m) => sum + m.nutrients);

    final seen = <String>{};
    recentFoods = [];
    for (final meal in _meals.reversed.take(60)) {
      for (final item in meal.items.reversed) {
        final food = item.food;
        if (recentFoods.length < 12 && food != null && seen.add(food.id)) recentFoods.add(food);
      }
    }
  }
}

/// Seuls l'identifiant et les exercices d'un programme sont relus.
({String id, List<Exercise> exercises}) _savedProgram(Map<String, dynamic> json) => (
  id: json['id'] as String,
  exercises: [for (final e in json['exercises'] as List) Exercise.fromJson(e as Map<String, dynamic>)],
);
