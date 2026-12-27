import 'dart:convert';
import 'dart:io';

import 'package:fitplan_studio/logic/open_food_facts.dart';
import 'package:fitplan_studio/logic/storage.dart';
import 'package:fitplan_studio/logic/store.dart';
import 'package:fitplan_studio/logic/workout.dart';
import 'package:fitplan_studio/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUpAll(() {
    OpenFoodFacts.instance = OpenFoodFacts(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'hits': [
              {
                'code': '1',
                'product_name': 'Skyr nature',
                'brands': ['xx:Yoplait'],
                'serving_quantity': 100,
                'nutriments': {
                  'energy-kcal_100g': 57,
                  'proteins_100g': 9.5,
                  'carbohydrates_100g': 3.6,
                  'fat_100g': 0.5,
                },
              },
            ],
          }),
          200,
        ),
      ),
    );
  });

  testWidgets('inscription, repas, séance chronométrée puis réinitialisation', (tester) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    late Store store;
    await tester.runAsync(() async {
      store = await Store.open(Storage(Directory.systemTemp.createTempSync('fitplan')));
    });
    await tester.pumpWidget(FitPlanApp(store: store));
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    FilledButton button(String label) =>
        tester.widget(find.ancestor(of: find.text(label), matching: find.byType(FilledButton)));

    // Inscription
    await tap(find.text('Commencer'));
    expect(button('Continuer').onPressed, isNull);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Test');
    await tester.enterText(fields.at(1), '25');
    await tester.enterText(fields.at(2), '165');
    await tester.enterText(fields.at(3), '62,5');
    await tester.pumpAndSettle();
    expect(button('Continuer').onPressed, isNull, reason: 'le sexe manque');
    await tap(find.text('Sexe'));
    await tap(find.text('Femme'));
    await tap(find.text('Continuer'));
    await tap(find.text('Perte de poids'));
    await tap(find.text('Continuer'));
    await tap(find.text('Continuer'));
    expect(find.textContaining(RegExp(r'^1\s570 kcal$')), findsOneWidget);
    await tap(find.text("C'est parti"));
    expect(find.text('Bonjour Test'), findsOneWidget);

    // Repas trouvé en ligne, quantité modifiée
    await tap(find.text('Nutrition'));
    await tap(find.byTooltip('Ajouter un aliment'));
    await tester.enterText(find.byType(TextField), 'skyr');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tap(find.text('Yoplait · pour 100 g'));
    await tester.enterText(find.byType(TextField), '250');
    await tester.pumpAndSettle();
    await tap(find.text('Ajouter'));
    expect(store.todayNutrients.calories, 142.5);
    expect(find.text('Yoplait · 250 g'), findsOneWidget);

    // Séance : chaque série validée lance le repos
    await tap(find.text('Programmes'));
    await tap(find.text('Programme Débutant').hitTestable());
    await tap(find.text('Commencer la séance'));
    Future<void> press(String label) async {
      await tester.tap(find.text(label));
      await tester.pump(const Duration(seconds: 1));
    }

    for (var set = 1; set <= 3; set++) {
      expect(find.text('Série $set sur 3'), findsOneWidget);
      await press('Série terminée');
      expect(find.text('Repos'), findsOneWidget);
      await press('Passer le repos');
    }
    await tap(find.text('Planche'));
    await press('Lancer le chrono');
    await press('Série terminée');
    expect(find.text('Ensuite : série 2 sur 3'), findsOneWidget);
    await press('Passer le repos');
    expect(find.text('Série 2 sur 3'), findsOneWidget);
    await press('Série terminée');
    expect(store.program('prog_beginner')!.completedSets, 5);
    await press('Terminer');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Enregistrer'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(store.sessions.single.durationMinutes, 8);

    // Deux séances personnelles
    for (final name in ['Push', 'Pull']) {
      await tap(find.text('Créer une séance'));
      await tester.enterText(find.byType(TextField), name);
      await tester.pumpAndSettle();
      if (name == 'Pull') {
        await tap(find.bySemanticsLabel('Violet'));
        await tap(find.bySemanticsLabel('Éclair'));
      }
      await tap(find.text('Créer'));
      await tap(find.byTooltip('Ajouter Burpees'));
      expect(find.text('Commencer la séance'), findsOneWidget);
      await tap(find.byTooltip('Retour'));
    }
    expect(store.customPrograms.map((p) => p.name), ['Push', 'Pull']);
    expect(store.customPrograms.last.style, const ProgramStyle(icon: ProgramIcon.bolt, tint: ProgramTint.purple));
    await tap(find.text('Pull'));
    await tap(find.byTooltip('Options'));
    await tap(find.text('Modifier'));
    await tester.enterText(find.byType(TextField), 'Dos');
    await tap(find.bySemanticsLabel('Vert'));
    await tap(find.text('Enregistrer'));
    expect(find.text('Dos'), findsOneWidget);
    expect(store.customPrograms.last.style, const ProgramStyle(icon: ProgramIcon.bolt, tint: ProgramTint.green));
    await tap(find.byTooltip('Options'));
    await tap(find.text('Supprimer'));
    await tap(find.text('Supprimer'));
    expect(store.customPrograms.single.name, 'Push');

    // Suppression par balayage
    await tap(find.text('Nutrition'));
    await tester.drag(find.text('Skyr nature'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(store.todayMeals, isEmpty);

    // Réinitialisation
    await tap(find.text('Résumé'));
    await tap(find.byTooltip('Profil'));
    await tester.scrollUntilVisible(find.text('Tout réinitialiser'), 400, scrollable: find.byType(Scrollable).first);
    await tap(find.text('Tout réinitialiser'));
    await tap(find.text('Réinitialiser'));
    expect(find.text('Commencer'), findsOneWidget);
    expect(store.profile, isNull);
  });
}
