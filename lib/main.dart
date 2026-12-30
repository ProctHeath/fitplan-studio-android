import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'logic/storage.dart';
import 'logic/store.dart';
import 'ui/components.dart';
import 'ui/effects.dart';
import 'ui/home.dart';
import 'ui/nutrition.dart';
import 'ui/onboarding.dart';
import 'ui/programs.dart';
import 'ui/progress.dart';
import 'ui/theme.dart';
import 'ui/workout_player.dart';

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
  Timer? _countdown;
  DateTime? _endsAt;

  /// Pas d'animation d'ouverture si une séance attend.
  late var _launching = widget.store.workout == null;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        widget.store
          ..refreshDay()
          ..catchUp();
      },
    );
    widget.store
      ..addListener(_followCountdown)
      ..catchUp();
    _followCountdown();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _countdown?.cancel();
    widget.store.removeListener(_followCountdown);
    super.dispose();
  }

  /// Passe à l'étape suivante à la fin du décompte, quel que soit l'écran affiché.
  void _followCountdown() {
    final endsAt = widget.store.workout?.endsAt;
    if (endsAt == _endsAt) return;
    _endsAt = endsAt;
    _countdown?.cancel();
    if (endsAt == null) return;
    final left = endsAt.difference(DateTime.now());
    _countdown = Timer(left.isNegative ? Duration.zero : left, () {
      _endsAt = null;
      HapticFeedback.heavyImpact();
      widget.store.catchUp();
      _followCountdown();
    });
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
      builder: (_, child) => Stack(
        children: [
          child!,
          if (_launching) Positioned.fill(child: LaunchOverlay(onEnd: () => setState(() => _launching = false))),
        ],
      ),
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
  void _select(int index) => currentTab.value = index;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder(valueListenable: currentTab, builder: (_, index, _) => _screen(index));

  Widget _screen(int index) => PopScope(
    // Le geste retour ramène d'abord au résumé, puis quitte l'app.
    canPop: index == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _select(0);
    },
    child: Scaffold(
      body: IndexedStack(
        index: index,
        children: [
          for (final (i, tab) in <Widget Function(Store)>[
            (store) => HomeScreen(store: store, onOpenNutrition: () => _select(2)),
            (store) => ProgramsScreen(store: store),
            (store) => NutritionScreen(store: store),
            (store) => ProgressScreen(store: store),
          ].indexed)
            StoreTab(isActive: i == index, builder: tab),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          NavigationBar(
            selectedIndex: index,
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
        ],
      ),
    ),
  );
}
