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
  ActiveWorkout? workout;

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
  /// seules les séries faites et les séances personnelles sont reprises.
  /// L'ancien « Mon programme », unique et toujours présent, n'est gardé que s'il a servi.
  static List<WorkoutProgram> _merged(List<_SavedProgram> saved) => [
    for (final program in ProgramLibrary.all)
      if (saved.where((s) => s.id == program.id).firstOrNull case final old?)
        program.copyWith(
          exercises: [
            for (final e in program.exercises)
              e.withCompletedSets(old.exercises.where((o) => o.id == e.id).firstOrNull?.completedSets ?? 0),
          ],
        )
      else
        program,
    for (final s in saved)
      if (s.isCustom && !(s.id == ProgramLibrary.oldCustomId && s.exercises.isEmpty))
        ProgramLibrary.custom(id: s.id, name: s.name, style: s.style, exercises: s.exercises),
  ];

  int get weeklyGoal => profile?.daysPerWeek ?? 3;

  double get weight => profile?.weight ?? 70;

  WorkoutProgram? get recommendedProgram => profile == null ? null : program(ProgramLibrary.recommended(profile!).id);

  Iterable<WorkoutProgram> get customPrograms => programs.where((p) => p.isCustom);

  WorkoutProgram? program(String id) => programs.where((p) => p.id == id).firstOrNull;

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

  /// L'exercice à faire dans la séance en cours.
  Exercise? get currentExercise => workout == null ? null : program(workout!.programId)?.exercise(workout!.exerciseId);

  void startWorkout(String programId, {DateTime? at}) {
    if (workout?.programId == programId) return;
    workout = ActiveWorkout(
      programId: programId,
      startedAt: at ?? DateTime.now(),
      exerciseId: program(programId)?.nextExercise(null)?.id,
    );
    notifyListeners();
  }

  /// Passe à un autre exercice. Un repos en cours continue.
  void selectExercise(String id) {
    final current = workout;
    if (current == null || current.exerciseId == id) return;
    workout = (current.phase == WorkoutPhase.work ? current.ready() : current).on(id);
    notifyListeners();
  }

  /// Une série de plus lance le repos, sauf si c'était la dernière de la séance.
  void setCompletedSets(String programId, String exerciseId, int count, {DateTime? at}) {
    final exercise = program(programId)?.exercise(exerciseId);
    if (exercise == null) return;
    final now = at ?? DateTime.now();
    startWorkout(programId, at: now);
    final updated = program(programId)!.copyWith(
      exercises: [for (final e in program(programId)!.exercises) e.id == exerciseId ? e.withCompletedSets(count) : e],
    );
    final next = updated.nextExercise(exerciseId);
    final ready = workout!.ready().on(next?.id);
    workout = count > exercise.completedSets && next != null && exercise.restSeconds > 0
        ? ready.counting(
            WorkoutPhase.rest,
            endsAt: now.add(Duration(seconds: exercise.restSeconds)),
            seconds: exercise.restSeconds,
          )
        : ready;
    _updateProgram(programId, (_) => updated);
  }

  void finishSet({DateTime? at}) {
    final exercise = currentExercise;
    if (exercise == null) return;
    setCompletedSets(workout!.programId, exercise.id, exercise.completedSets + 1, at: at);
  }

  /// Lance le décompte d'une série à tenir.
  void startTimedSet({DateTime? at}) {
    final seconds = currentExercise?.workSeconds;
    if (seconds == null) return;
    workout = workout!.counting(
      WorkoutPhase.work,
      endsAt: (at ?? DateTime.now()).add(Duration(seconds: seconds)),
      seconds: seconds,
    );
    notifyListeners();
  }

  void extendRest([int seconds = 15]) {
    final current = workout;
    if (current == null || current.phase != WorkoutPhase.rest) return;
    workout = current.counting(
      WorkoutPhase.rest,
      endsAt: current.endsAt!.add(Duration(seconds: seconds)),
      seconds: current.seconds + seconds,
    );
    notifyListeners();
  }

  /// Après le repos, un exercice chronométré déjà commencé repart seul.
  void endRest({DateTime? at}) {
    if (workout?.phase != WorkoutPhase.rest) return;
    workout = workout!.ready();
    if ((currentExercise?.completedSets ?? 0) > 0) startTimedSet(at: at);
    notifyListeners();
  }

  void countdownEnded({DateTime? now}) {
    switch (workout?.phase) {
      case WorkoutPhase.work:
        finishSet(at: workout!.endsAt);
      case WorkoutPhase.rest:
        endRest(at: now);
      case WorkoutPhase.ready || null:
        break;
    }
  }

  void finishWorkout(String programId, {required int minutes, DateTime? date}) {
    final p = program(programId);
    if (p == null || p.completedSets == 0) return;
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
    discardWorkout(programId);
    _sessionsChanged();
  }

  /// Remet les séries à zéro sans rien enregistrer.
  void discardWorkout(String programId) {
    if (workout?.programId == programId) workout = null;
    _updateProgram(programId, (p) => p.copyWith(exercises: [for (final e in p.exercises) e.withCompletedSets(0)]));
  }

  void deleteSession(String id) {
    sessions = [
      for (final s in sessions)
        if (s.id != id) s,
    ];
    _sessionsChanged();
  }

  // Séances personnelles

  String createProgram(String name, [ProgramStyle style = const ProgramStyle()]) {
    final created = ProgramLibrary.custom(id: newId(), name: name, style: style);
    programs = [...programs, created];
    _programsChanged();
    return created.id;
  }

  void editProgram(String id, String name, ProgramStyle style) {
    if (program(id)?.isCustom ?? false) _updateProgram(id, (p) => p.copyWith(name: name, style: style));
  }

  void deleteProgram(String id) {
    if (!(program(id)?.isCustom ?? false)) return;
    if (workout?.programId == id) workout = null;
    programs = [
      for (final p in programs)
        if (p.id != id) p,
    ];
    _programsChanged();
  }

  void addExercise(String programId, Exercise exercise) {
    final current = workout;
    if (current?.programId == programId && current?.exerciseId == null) workout = current!.on(exercise.id);
    _updateProgram(programId, (p) => p.copyWith(exercises: [...p.exercises, exercise]));
  }

  void removeExercise(String programId, String id) {
    final p = program(programId);
    if (p == null) return;
    final updated = p.copyWith(
      exercises: [
        for (final e in p.exercises)
          if (e.id != id) e,
      ],
    );
    if (workout?.programId == programId && workout?.exerciseId == id) {
      workout = workout!.ready().on(updated.nextExercise(null)?.id);
    }
    _updateProgram(programId, (_) => updated);
  }

  void _updateProgram(String id, WorkoutProgram Function(WorkoutProgram) change) {
    programs = [for (final p in programs) p.id == id ? change(p) : p];
    _programsChanged();
  }

  void _programsChanged() {
    _storage.write('programs', [
      for (final p in programs)
        {
          'id': p.id,
          'name': p.name,
          'isCustom': p.isCustom,
          if (p.isCustom) 'style': p.style.toJson(),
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
    workout = null;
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

typedef _SavedProgram = ({String id, String name, bool isCustom, ProgramStyle style, List<Exercise> exercises});

/// Avant la version 2.1, le nom et `isCustom` n'étaient pas toujours enregistrés.
_SavedProgram _savedProgram(Map<String, dynamic> json) => (
  id: json['id'] as String,
  name: json['name'] as String? ?? 'Mon programme',
  isCustom: json['isCustom'] == true || json['id'] == ProgramLibrary.oldCustomId,
  style: ProgramStyle.fromJson(json['style']),
  exercises: [for (final e in json['exercises'] as List) Exercise.fromJson(e as Map<String, dynamic>)],
);
