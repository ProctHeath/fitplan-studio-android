import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'logic/storage.dart';
import 'logic/store.dart';
import 'ui/home.dart';
import 'ui/nutrition.dart';
import 'ui/onboarding.dart';
import 'ui/programs.dart';
import 'ui/progress.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = Directory('${(await getApplicationSupportDirectory()).path}/fitplan');
  await directory.create(recursive: true);
  final store = await Store.open(Storage(directory), legacy: await SharedPreferences.getInstance());
  runApp(FitPlanApp(store: store));
}

class FitPlanApp extends StatefulWidget {
  const FitPlanApp({super.key, required this.store});

  final Store store;

  @override
  State<FitPlanApp> createState() => _FitPlanAppState();
}

class _FitPlanAppState extends State<FitPlanApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: widget.store.refreshDay);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: widget.store,
    child: MaterialApp(
      title: 'FitPlan Studio',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Selector<Store, bool>(
        selector: (_, store) => store.profile != null,
        builder: (_, ready, _) => ready ? const MainScreen() : const OnboardingScreen(),
      ),
    ),
  );
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  var _index = 0;

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) => PopScope(
    // Le geste retour ramène d'abord au résumé, puis quitte l'app.
    canPop: _index == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _select(0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onOpenNutrition: () => _select(2)),
          const ProgramsScreen(),
          const NutritionScreen(),
          const ProgressScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.favorite_outline),
            selectedIcon: Icon(Icons.favorite),
            label: 'Résumé',
          ),
          NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Programmes'),
          NavigationDestination(icon: Icon(Icons.restaurant), label: 'Nutrition'),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Progrès',
          ),
        ],
      ),
    ),
  );
}
