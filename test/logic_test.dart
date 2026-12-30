import 'dart:convert';
import 'dart:io';

import 'package:fitplan_studio/logic/common_foods.dart';
import 'package:fitplan_studio/logic/food.dart';
import 'package:fitplan_studio/logic/open_food_facts.dart';
import 'package:fitplan_studio/logic/profile.dart';
import 'package:fitplan_studio/logic/program_library.dart';
import 'package:fitplan_studio/logic/stats.dart';
import 'package:fitplan_studio/logic/storage.dart';
import 'package:fitplan_studio/logic/store.dart';
import 'package:fitplan_studio/logic/workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

UserProfile person({
  Gender gender = Gender.homme,
  Goal goal = Goal.general,
  int age = 30,
  double weight = 70,
  double height = 175,
  int days = 3,
  bool equipment = true,
  Level level = Level.intermediate,
}) => UserProfile(
  firstName: 'Test',
  age: age,
  weight: weight,
  height: height,
  gender: gender,
  goal: goal,
  activity: DailyActivity.sedentary,
  daysPerWeek: days,
  hasEquipment: equipment,
  level: level,
);

WorkoutSession session(DateTime date) => WorkoutSession(
  id: newId(),
  date: date,
  programId: 'prog_beginner',
  programName: 'Programme Débutant',
  completedExercises: 1,
  totalExercises: 6,
  caloriesBurned: 100,
  durationMinutes: 30,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 24, 15); // jeudi

  group('Besoins', () {
    test('métabolisme de base et dépense', () {
      expect(Energy.basalRate(gender: Gender.homme, weight: 70, height: 175, age: 30), 1648.75);
      expect(Energy.basalRate(gender: Gender.femme, weight: 60, height: 165, age: 25), 1345.25);
      expect(Energy.burned(met: 8, weight: 70, minutes: 45), closeTo(441, 0.01));
    });

    test('maintien et objectif', () {
      expect(NutritionPlan(person()).maintenance, 2438);
      expect(NutritionPlan(person()).target.calories, 2440);
      final woman = NutritionPlan(
        person(gender: Gender.femme, goal: Goal.weightLoss, age: 25, weight: 62.5, height: 165, level: Level.beginner),
      );
      expect((woman.basal, woman.maintenance, woman.target.calories), (1370, 1958, 1570));
      expect((woman.target.protein, woman.target.carbs, woman.target.fat), (113, 163, 52));
    });

    test('pas de déficit pour un mineur ou une personne mince', () {
      expect(NutritionPlan(person(goal: Goal.weightLoss, age: 16)).deficitWithheld, isTrue);
      expect(NutritionPlan(person(goal: Goal.weightLoss, weight: 48)).deficitWithheld, isTrue);
      expect(NutritionPlan(person(goal: Goal.weightLoss)).deficitWithheld, isFalse);
    });

    test('les macros redonnent les calories', () {
      for (final gender in Gender.values) {
        for (final goal in Goal.values) {
          for (var weight = 30.0; weight <= 300; weight += 15) {
            for (var height = 100.0; height <= 230; height += 13) {
              for (final age in [12, 18, 40, 100]) {
                final t = NutritionPlan(
                  person(gender: gender, goal: goal, weight: weight, height: height, age: age),
                ).target;
                if (t.calories <= 0) continue;
                expect(t.protein * 4 + t.carbs * 4 + t.fat * 9, closeTo(t.calories, 8));
                expect(t.carbs, greaterThanOrEqualTo(0));
              }
            }
          }
        }
      }
    });

    test('programme conseillé', () {
      expect(ProgramLibrary.recommended(person(level: Level.beginner)).id, 'prog_beginner');
      expect(ProgramLibrary.recommended(person(goal: Goal.muscleGain, equipment: false)).id, 'prog_beginner');
      expect(ProgramLibrary.recommended(person(goal: Goal.muscleGain)).id, 'prog_muscle');
      expect(
        ProgramLibrary.suggestions(person(goal: Goal.muscleGain, equipment: false)).any((s) => s.needsEquipment),
        isFalse,
      );
    });
  });

  group('Aliments', () {
    test('valeurs cohérentes (4/4/9)', () {
      for (final f in CommonFoods.all) {
        final n = f.per100g;
        final tolerance = n.calories * 0.13 < 12 ? 12.0 : n.calories * 0.13;
        expect(n.protein * 4 + n.carbs * 4 + n.fat * 9, closeTo(n.calories, tolerance), reason: f.name);
      }
      expect(CommonFoods.all.map((f) => f.id).toSet().length, CommonFoods.all.length);
    });

    test('recherche sans accents', () {
      expect(CommonFoods.matching('epinards').single.name, 'Épinards cuits');
      expect(CommonFoods.matching('oeuf').length, 2);
      expect(CommonFoods.matching('blanc de poulet').single.item(150).nutrients.calories.round(), 248);
    });
  });

  group('Open Food Facts', () {
    Map<String, dynamic> product(Map<String, dynamic> nutriments, {Object? brands}) => {
      'code': '1',
      'product_name': 'Produit',
      'brands': brands,
      'nutriments': nutriments,
    };
    final complete = {'energy-kcal_100g': 57, 'proteins_100g': '9.5', 'carbohydrates_100g': 3.6, 'fat_100g': 0.5};

    test('lit les fiches complètes, écarte les autres', () {
      final food = OpenFoodFacts.parseProduct(product(complete, brands: ['xx:danone']))!;
      expect((food.brand, food.per100g.protein), ('Danone', 9.5));
      expect(OpenFoodFacts.parseProduct(product(complete, brands: 'Ferrero, Nutella'))!.brand, 'Ferrero');
      expect(OpenFoodFacts.parseProduct(product({...complete}..remove('fat_100g'))), isNull);
      expect(OpenFoodFacts.parseProduct(product({...complete, 'energy-kcal_100g': 5000})), isNull);
      expect(OpenFoodFacts.parseProduct(product({...complete, 'fat_100g': -1})), isNull);
      expect(OpenFoodFacts.parseProduct(null), isNull);
    });

    test('nettoie la recherche, reconnaît un code-barres, signale une panne', () async {
      final urls = <Uri>[];
      final source = OpenFoodFacts(
        client: MockClient((request) async {
          urls.add(request.url);
          if (request.url.host.startsWith('world')) return http.Response('{}', 404);
          return http.Response(
            jsonEncode({
              'hits': [product(complete), product(complete), <String, dynamic>{}],
            }),
            200,
          );
        }),
      );
      expect((await source.search('Pâtes: "bio" (x)')).length, 1);
      expect(urls.single.queryParameters['q'], 'pâtes bio x countries:"en:france"');
      await source.search('pâtes bio x');
      expect(urls.length, 1, reason: 'réponse gardée en mémoire');
      expect(await source.search('3017620422003'), isEmpty);
      expect(urls.last.path, '/api/v2/product/3017620422003.json');
      final broken = OpenFoodFacts(client: MockClient((_) async => http.Response('', 503)));
      await expectLater(broken.search('skyr'), throwsA(isA<http.ClientException>()));
    });
  });

  test('statistiques', () {
    final stats = FitnessStats(
      sessions: [
        for (final d in [1, 2, 3, 10, 11, 12, 13, 14, 40, 41]) session(addDays(now, -d)),
      ],
      today: now,
    );
    expect(stats.week.first.date, DateTime(2026, 12, 21));
    expect((stats.week.length, stats.month.length), (7, 30));
    expect((stats.weekSummary.sessions, stats.monthSummary.sessions, stats.allTime.sessions), (3, 8, 10));
    expect((stats.currentStreak, stats.allTime.bestStreak), (3, 5));
    // Changement d'heure le 25 octobre 2026.
    final dst = DateTime(2026, 10, 27);
    expect(
      FitnessStats(sessions: [for (var i = 0; i < 5; i++) session(addDays(dst, -i))], today: dst).allTime.bestStreak,
      5,
    );
  });

  group('Données', () {
    late Directory directory;
    setUp(() => directory = Directory.systemTemp.createTempSync('fitplan'));
    tearDown(() => directory.deleteSync(recursive: true));

    Future<SharedPreferences> oldApp() async {
      Map<String, dynamic> food(String id, double kcal) => {
        'id': id,
        'name': 'A',
        'calories': kcal,
        'protein': 1.0,
        'carbs': 1.0,
        'fat': 1.0,
        'grams': 100.0,
      };
      SharedPreferences.setMockInitialValues({
        'fitplan_profile': jsonEncode({
          'firstName': 'Ancien',
          'age': 30,
          'weight': 70.0,
          'height': 175.0,
          'goal': 'weight_loss',
          'daysPerWeek': 3,
          'equipment': ['bodyweight'],
          'level': 'beginner',
          'preferences': <String>[],
        }),
        'fitplan_weekly_goal': 6,
        'fitplan_sessions': jsonEncode([session(now).toJson()..['id'] = 's1', session(now).toJson()..['id'] = 'vraie']),
        'fitplan_meals': jsonEncode([
          {
            'id': 'meal_lunch_demo',
            'type': 1,
            'date': now.toIso8601String(),
            'items': [food('f4', 165), food('x', 200)],
          },
          {
            'id': 'meal_snack_demo',
            'type': 3,
            'date': now.toIso8601String(),
            'items': [food('f8', 160)],
          },
        ]),
        'fitplan_programs': jsonEncode([
          {
            'id': 'prog_beginner',
            'name': 'A',
            'description': '',
            'category': 0,
            'difficulty': '',
            'exercises': [
              {'id': 'e3', 'name': 'Planche', 'sets': 3, 'reps': 30, 'restSeconds': 45, 'isCompleted': true},
            ],
          },
          {
            'id': 'prog_custom',
            'name': 'B',
            'description': '',
            'category': 5,
            'difficulty': '',
            'exercises': [
              {'id': 'z', 'name': 'Perso', 'sets': 2, 'reps': 8, 'restSeconds': 30},
            ],
          },
        ]),
      });
      return SharedPreferences.getInstance();
    }

    test("reprise de l'ancienne app sans les fausses données", () async {
      final prefs = await oldApp();
      final storage = Storage(directory);
      var store = await Store.open(storage, legacy: prefs, now: now);
      expect((store.profile!.firstName, store.weeklyGoal, store.profile!.hasEquipment), ('Ancien', 6, false));
      expect(store.sessions.map((s) => s.id), ['vraie']);
      expect(store.todayNutrients.calories, 200);
      expect(store.program('prog_beginner')!.exercises[2].completedSets, 3);
      expect(store.program('prog_beginner')!.exercises[2].unit, ExerciseUnit.seconds);
      expect(store.program('prog_custom')!.exercises.single.name, 'Perso');

      store.resetAll();
      await storage.flush();
      store = await Store.open(storage, legacy: prefs, now: now);
      expect(store.profile, isNull);
      expect(store.sessions, isEmpty);
      expect(prefs.getString('fitplan_profile'), isNull);
    });

    test('repas, séance, relecture et changement de jour', () async {
      final storage = Storage(directory);
      var store = await Store.open(storage, now: now);
      store.saveProfile(person());
      final chicken = CommonFoods.matching('blanc de poulet').single;
      store.addFood(MealType.lunch, chicken.item(200));
      expect(store.todayNutrients.calories, 330);
      final item = store.todayMeals[MealType.lunch]!.items.single;
      store.replaceFood(MealType.lunch, item.id, item.food!.item(100));
      expect(store.todayNutrients.calories, closeTo(165, 0.001));
      store.setCompletedSets('prog_beginner', 'e1', 3);
      store.finishWorkout('prog_beginner', minutes: 30, date: now);
      // 210 s faites sur 1 473 prévues en 30 min, à 3,8 MET.
      expect(store.sessions.single.caloriesBurned, 20);
      expect(store.program('prog_beginner')!.completedSets, 0);
      await storage.flush();

      store = await Store.open(storage, now: now);
      expect((store.sessions.length, store.recentFoods.single.name), (1, 'Blanc de poulet cuit'));
      expect(store.todayNutrients.calories, closeTo(165, 0.001));
      store.refreshDay(now: addDays(now, 1));
      expect(store.todayMeals, isEmpty);
    });

    test('repos automatique après chaque série', () async {
      final storage = Storage(directory);
      final store = await Store.open(storage, now: now);
      final id = store.createProgram('Push');
      store.addExercise(id, const Exercise(id: 'a', name: 'A', sets: 2, reps: 10, restSeconds: 60));
      store.addExercise(
        id,
        const Exercise(id: 'b', name: 'B', sets: 2, reps: 30, unit: ExerciseUnit.seconds, restSeconds: 20),
      );
      DateTime at(int seconds) => now.add(Duration(seconds: seconds));
      (WorkoutPhase, DateTime?, String?) state() =>
          (store.workout!.phase, store.workout!.endsAt, store.workout!.exerciseId);

      store.startWorkout(id, at: now);
      expect(state(), (WorkoutPhase.ready, null, 'a'));
      store.finishSet(at: now);
      expect(store.program(id)!.completedSets, 0, reason: 'rien à valider avant le départ');
      store
        ..startSet(at: now)
        ..finishSet(at: now);
      expect(state(), (WorkoutPhase.rest, at(60), 'a'));
      store.extendRest();
      expect((state(), store.workout!.seconds), ((WorkoutPhase.rest, at(75), 'a'), 75));
      store.selectExercise('b');
      expect(state(), (WorkoutPhase.rest, at(75), 'b'), reason: 'le repos continue');
      store
        ..selectExercise('a')
        ..catchUp(now: at(500));
      expect(state(), (WorkoutPhase.ready, null, 'a'), reason: 'rien ne repart seul');
      expect(store.workout!.restEndedAt, at(75));
      store.startSet(at: at(90));
      expect((store.workout!.phase, store.workout!.restEndedAt), (WorkoutPhase.lift, null));
      store.finishSet(at: at(100));
      expect(state(), (WorkoutPhase.rest, at(160), 'b'), reason: 'repos entre deux exercices');
      store.skipRest(at: at(110));
      expect(state(), (WorkoutPhase.ready, null, 'b'), reason: "le nouvel exercice est d'abord présenté");
      store.startSet(at: at(120));
      expect((state(), store.workout!.countdownStart), ((WorkoutPhase.work, at(153), 'b'), at(123)));
      store.cancelSet();
      expect(state(), (WorkoutPhase.ready, null, 'b'));
      store
        ..startSet(at: at(120))
        ..catchUp(now: at(155));
      expect(state(), (WorkoutPhase.rest, at(173), 'b'));
      store.skipRest(at: at(160));
      expect(state(), (WorkoutPhase.work, at(193), 'b'), reason: 'repos écourté : la série suivante part');
      store.finishSet(at: at(180));
      expect(state(), (WorkoutPhase.ready, null, null), reason: 'pas de repos après la dernière');
      expect(store.program(id)!.completionRate, 1);
      store.setCompletedSets(id, 'a', 1, at: now);
      expect(state(), (WorkoutPhase.ready, null, 'a'), reason: 'décocher ne lance pas de repos');
      store.finishWorkout(id, minutes: 30, date: now);
      expect((store.workout, store.program(id)!.completedSets, store.sessions.single.programName), (null, 0, 'Push'));
      await storage.flush();
    });

    test('séries réelles, poids et dernière séance', () async {
      final storage = Storage(directory);
      var store = await Store.open(storage, now: now);
      store.saveProfile(person());
      final id = store.createProgram('Push');
      const bench = Exercise(id: 'a', name: 'Développé couché', sets: 3, reps: 10, restSeconds: 90);
      const plank = Exercise(id: 'b', name: 'Gainage', sets: 1, reps: 30, unit: ExerciseUnit.seconds, restSeconds: 0);
      store
        ..addExercise(id, bench)
        ..addExercise(id, plank)
        ..startWorkout(id, at: now)
        ..startSet(at: now);
      Exercise current() => store.program(id)!.exercise('a')!;
      expect(store.entry(current()), const SetLog(10));
      store
        ..setEntry(const SetLog(8, 62.5))
        ..finishSet(at: now);
      expect(current().logs, const [SetLog(8, 62.5)]);
      expect(store.entry(current()), const SetLog(8, 62.5), reason: 'reprend la série précédente');
      store.updateLog(id, 'a', 0, const SetLog(9, 60));
      expect((store.lastSetExercise!.logs.last, store.workout!.phase), (const SetLog(9, 60), WorkoutPhase.rest));

      // Une coupure de l'app garde le réglage et les séries.
      store.setEntry(const SetLog(12, 60));
      await storage.flush();
      store = await Store.open(storage, now: now);
      expect((store.entry(current()), current().logs.single), (const SetLog(12, 60), const SetLog(9, 60)));

      store
        ..skipRest(at: now)
        ..finishSet(at: now)
        ..setCompletedSets(id, 'a', 3, at: now);
      expect(current().logs, const [SetLog(9, 60), SetLog(12, 60), SetLog(12, 60)]);
      store
        ..selectExercise('b')
        ..skipRest(at: now)
        ..startSet(at: now)
        ..finishSet(at: now.add(const Duration(seconds: 13)));
      expect(store.program(id)!.exercise('b')!.logs, const [SetLog(10)], reason: 'temps vraiment tenu');

      // 33 répétitions et 180 s de repos, puis 10 s : 289 s faites sur 300 prévues.
      final program = store.program(id)!;
      expect(program.effortRate, closeTo(289 / 300, 1e-9));
      expect(program.burnedCalories(70), (5 * 3.5 * 70 / 200 * program.plannedMinutes * 289 / 300).round());
      store.finishWorkout(id, minutes: 200, date: now);
      expect(store.sessions.single.caloriesBurned, program.burnedCalories(70), reason: 'la durée ne compte pas');
      await storage.flush();

      store = await Store.open(storage, now: now);
      final log = store.sessions.single.exercises!.first;
      expect((log.summary, log.isReached), ('9, 12, 12 rép. · 60 kg', false));
      expect(store.lastPerformances[bench.key]!.summary, log.summary);
      expect(store.entry(current()), const SetLog(9, 60), reason: 'reprend la dernière séance');
      expect(store.entry(bench.withCompletedSets(0)), const SetLog(9, 60));
      const harder = Exercise(id: 'c', name: 'développé couché ', sets: 3, reps: 12, restSeconds: 90);
      expect(store.entry(harder), const SetLog(12, 60), reason: 'nouvel objectif, même poids');
      expect(store.entry(plank), const SetLog(30), reason: 'une durée se mesure');
      store.deleteSession(store.sessions.single.id);
      expect(store.lastPerformances, isEmpty);
      await storage.flush();
    });

    test('une séance complète dépense ce qui était annoncé', () {
      for (final p in ProgramLibrary.all) {
        final done = p.copyWith(exercises: [for (final e in p.exercises) e.withCompletedSets(e.sets)]);
        expect(done.burnedCalories(70), p.plannedCalories(70), reason: p.name);
        expect(p.burnedCalories(70), 0);
      }
    });

    test('résumé des séries', () {
      String summary(List<SetLog> sets) =>
          ExerciseLog(id: 'a', name: 'A', unit: ExerciseUnit.reps, target: 10, plannedSets: 4, sets: sets).summary;
      expect(summary([]), 'Pas fait');
      expect(summary(const [SetLog(10, 60), SetLog(10, 60)]), '2 × 10 rép. · 60 kg');
      expect(summary(const [SetLog(10), SetLog(8)]), '10, 8 rép.');
      expect(
        summary(const [SetLog(10, 50), SetLog(9, 50), SetLog(8, 61.25), SetLog(5)]),
        '10, 9 rép. à 50 kg, puis 8 rép. à 61,25 kg, puis 5 rép. sans poids',
      );
    });

    test('ordre et ajout rapide des exercices', () async {
      final storage = Storage(directory);
      final store = await Store.open(storage, now: now);
      final id = store.createProgram('Push');
      expect(store.exerciseTemplate(id), isNull);
      for (final name in ['a', 'b', 'c']) {
        store.addExercise(id, Exercise(id: name, name: name, sets: 4, reps: 8, restSeconds: 75));
      }
      expect((store.exerciseTemplate(id)!.sets, store.exerciseTemplate(store.createProgram('Pull'))!.reps), (4, 8));
      String order(String id) => store.program(id)!.exercises.map((e) => e.id).join();
      store
        ..setCompletedSets(id, 'b', 1)
        ..moveExercise(id, 0, 2);
      expect((order(id), store.currentExercise!.id), ('bca', 'b'));
      expect(store.program(id)!.exercise('b')!.logs.length, 1);
      store.moveExercise(id, 2, 0);
      expect(order(id), 'abc');
      final before = order('prog_beginner');
      store.moveExercise('prog_beginner', 0, 2);
      expect(order('prog_beginner'), before, reason: 'un programme intégré garde son ordre');
      await storage.flush();
    });

    test('sauvegardes de la version 2.2', () async {
      final exercise = {'id': 'z', 'name': 'Perso', 'sets': 3, 'reps': 8, 'restSeconds': 30, 'completedSets': 2};
      void write(String name, Object json) => File('${directory.path}/$name.json').writeAsStringSync(jsonEncode(json));
      write('programs', [
        {
          'id': 'p',
          'name': 'Push',
          'isCustom': true,
          'exercises': [exercise],
        },
        {
          'id': 'prog_beginner',
          'exercises': [
            {...exercise, 'id': 'e1'},
          ],
        },
      ]);
      write('sessions', [session(now).toJson()]);
      write('workout', {
        'programId': 'p',
        'startedAt': now.toIso8601String(),
        'exerciseId': 'z',
        'phase': 'ready',
        'endsAt': null,
        'seconds': 0,
        'restEndedAt': null,
      });
      final store = await Store.open(Storage(directory), now: now);
      expect(store.program('p')!.exercises.single.logs, const [SetLog(8), SetLog(8)]);
      final e1 = store.program('prog_beginner')!.exercise('e1')!;
      expect(e1.logs, const [SetLog(8), SetLog(8)]);
      expect((store.currentExercise!.id, store.sessions.single.exercises), ('z', null));
    });

    test('plusieurs séances personnelles', () async {
      final storage = Storage(directory);
      var store = await Store.open(storage, now: now);
      expect(store.customPrograms, isEmpty);
      final ids = [
        for (final name in ['Push', 'Pull', 'Jambes']) store.createProgram(name),
      ];
      for (final id in ids) {
        store.addExercise(id, Exercise(id: 'x$id', name: 'A', sets: 3, reps: 10, restSeconds: 60));
      }
      store.editProgram(ids[1], 'Dos', const ProgramStyle(icon: ProgramIcon.heart, tint: ProgramTint.red));
      store.setCompletedSets(ids[2], 'x${ids[2]}', 1);
      await storage.flush();

      store = await Store.open(storage, now: now);
      expect(store.customPrograms.map((p) => p.name), ['Push', 'Dos', 'Jambes']);
      expect(store.program(ids[1])!.style, const ProgramStyle(icon: ProgramIcon.heart, tint: ProgramTint.red));
      expect(store.program(ids[0])!.style, const ProgramStyle());
      expect(store.program(ids[2])!.completedSets, 1);
      store.startWorkout(ids[2]);
      store.removeExercise(ids[2], 'x${ids[2]}');
      expect(store.currentExercise, isNull);
      store.deleteProgram(ids[2]);
      expect((store.workout, store.program(ids[2])), (null, null));
      store.deleteProgram('prog_beginner');
      expect(store.program('prog_beginner'), isNotNull);
      await storage.flush();
    });

    test('sauvegarde de la version 2.0', () async {
      Map<String, dynamic> custom(List<Object> exercises) => {'id': 'prog_custom', 'exercises': exercises};
      final exercise = {'id': 'z', 'name': 'Perso', 'sets': 2, 'reps': 8, 'restSeconds': 30, 'isCompleted': true};
      final file = File('${directory.path}/programs.json');
      file.writeAsStringSync(
        jsonEncode([
          custom([exercise]),
        ]),
      );
      var store = await Store.open(Storage(directory), now: now);
      expect((store.customPrograms.single.name, store.customPrograms.single.completedSets), ('Mon programme', 2));
      expect(store.customPrograms.single.style, const ProgramStyle());
      expect(ProgramStyle.fromJson({'icon': 'inconnue', 'tint': 'pink'}), const ProgramStyle(tint: ProgramTint.pink));
      file.writeAsStringSync(jsonEncode([custom([])]));
      store = await Store.open(Storage(directory), now: now);
      expect(store.customPrograms, isEmpty);
    });

    test('séance reprise après une coupure, exercice modifié', () async {
      final storage = Storage(directory);
      var store = await Store.open(storage, now: now);
      final id = store.createProgram('Push');
      const exercise = Exercise(id: 'a', name: 'A', sets: 2, reps: 10, restSeconds: 60);
      store
        ..addExercise(id, exercise)
        ..startWorkout(id, at: now)
        ..startSet(at: now)
        ..finishSet(at: now);
      await storage.flush();
      store = await Store.open(storage, now: now.add(const Duration(minutes: 20)));
      expect(store.workout!.endsAt, now.add(const Duration(seconds: 60)));
      store.catchUp(now: now.add(const Duration(minutes: 20)));
      expect((store.workout!.phase, store.currentExercise!.setLabel), (WorkoutPhase.ready, 'Série 2 sur 2'));
      expect(store.suggestedMinutes(store.program(id)!, now: now.add(const Duration(minutes: 20))), 20);
      store.updateExercise(
        id,
        const Exercise(id: 'a', name: 'B', sets: 1, reps: 10, restSeconds: 60, completedSets: 1),
      );
      expect((store.program(id)!.exercises.single.name, store.currentExercise), ('B', null));
      await storage.flush();
      store = await Store.open(storage, now: now.add(const Duration(hours: 5)));
      expect(store.workout, isNull, reason: 'séance oubliée');
    });

    test('fichier illisible mis de côté', () async {
      File('${directory.path}/sessions.json').writeAsStringSync('pas du json');
      File('${directory.path}/meals.json').writeAsStringSync('{"a":1}');
      final store = await Store.open(Storage(directory), now: now);
      expect(store.sessions, isEmpty);
      expect(File('${directory.path}/sessions-illisible.json').existsSync(), isTrue);
      expect(File('${directory.path}/meals-illisible.json').existsSync(), isTrue);
    });
  });
}
