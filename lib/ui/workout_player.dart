import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'effects.dart';
import 'finish_sheet.dart';
import 'session_detail.dart';
import 'set_adjuster.dart';
import 'theme.dart';
import 'workout_sets.dart';

/// Onglet affiché.
final currentTab = ValueNotifier(0);

/// Lance ou reprend une séance en plein écran.
Future<void> playWorkout(BuildContext context, String programId) async {
  final store = context.read<Store>();
  final current = store.workout;
  if (current != null && current.programId != programId) {
    final name = store.program(current.programId)?.name ?? '';
    final abandon = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Une séance est déjà en cours'),
        content: const Text("Si tu l'abandonnes, ses séries cochées seront remises à zéro."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text("L'abandonner", style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Reprendre « $name »')),
        ],
      ),
    );
    if (abandon == null || !context.mounted) return;
    if (abandon) store.discardWorkout(current.programId);
    if (!abandon) return openPlayer(context);
  }
  store.startWorkout(programId);
  openPlayer(context);
}

void openPlayer(BuildContext context) => Navigator.of(
  context,
).push<void>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const WorkoutPlayerScreen()));

/// Après l'enregistrement, le résumé montre la séance qui vient d'être ajoutée.
void showSummary(BuildContext context) {
  Navigator.of(context).popUntil((route) => route.isFirst);
  currentTab.value = 0;
}

enum _Kind { intro, ready, work, rest, done }

/// La séance en plein écran : un écran par série, un par repos, et le nom de chaque exercice avant de le commencer.
class WorkoutPlayerScreen extends StatefulWidget {
  const WorkoutPlayerScreen({super.key});

  @override
  State<WorkoutPlayerScreen> createState() => _WorkoutPlayerScreenState();
}

class _WorkoutPlayerScreenState extends State<WorkoutPlayerScreen> {
  static const _screen = MethodChannel('fitplan/screen');
  var _lastTap = DateTime(2000);

  @override
  void initState() {
    super.initState();
    _keepScreenOn(true);
  }

  @override
  void dispose() {
    _keepScreenOn(false);
    super.dispose();
  }

  Future<void> _keepScreenOn(bool value) async {
    try {
      await _screen.invokeMethod<void>('keepOn', value);
    } on MissingPluginException {
      // Absent pendant les tests.
    }
  }

  /// Le bouton reste à la même place d'une étape à l'autre : un double appui n'en saute pas une.
  VoidCallback _once(VoidCallback action) => () {
    final now = DateTime.now();
    if (now.difference(_lastTap) < const Duration(milliseconds: 400)) return;
    _lastTap = now;
    HapticFeedback.mediumImpact();
    action();
  };

  Future<void> _finish(Store store, WorkoutProgram program) async {
    if (program.completedSets == 0) {
      store.discardWorkout(program.id);
      return Navigator.pop(context);
    }
    if (await finishWorkout(context, store, program) && mounted) showSummary(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final workout = store.workout;
    final program = store.program(workout?.programId ?? '');
    if (workout == null || program == null) return const Scaffold();
    final exercise = store.currentExercise;
    final kind = switch (workout.phase) {
      _ when exercise == null => _Kind.done,
      WorkoutPhase.rest => _Kind.rest,
      WorkoutPhase.lift || WorkoutPhase.work => _Kind.work,
      WorkoutPhase.ready => exercise.completedSets > 0 ? _Kind.ready : _Kind.intro,
    };
    final tint = switch (kind) {
      _Kind.rest => program.style.restColor,
      _Kind.done => AppColors.workouts,
      _ => program.style.color,
    };
    // Une clé par étape : chaque série arrive comme une nouvelle page.
    // Lancer une série anime le cadran sur place, sans changer de page.
    final set = exercise?.completedSets ?? 0;
    final page = ValueKey((exercise?.id, set, kind == _Kind.work && set > 0 ? _Kind.ready : kind));

    return Scaffold(
      backgroundColor: Color.alphaBlend(tint.withValues(alpha: 0.16), Colors.black),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Réduire',
          icon: const Icon(Icons.keyboard_arrow_down, size: 32),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          children: [
            Text(program.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Ticking(
              builder: (now) => Text(
                Format.clock(now.difference(workout.startedAt).inSeconds),
                semanticsLabel: 'Durée de la séance',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.secondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        actions: [TextButton(onPressed: () => _finish(store, program), child: const Text('Terminer'))],
      ),
      bottomNavigationBar: _controls(store, program, exercise, kind, tint),
      body: Column(
        children: [
          if (exercise != null) _ExerciseStrip(program: program, currentId: exercise.id),
          Expanded(child: _pages(store, program, exercise, kind, tint, page)),
        ],
      ),
    );
  }

  Widget _pages(Store store, WorkoutProgram program, Exercise? exercise, _Kind kind, Color tint, Key page) =>
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        // Sans fondu : rendre toute une page transparente coûte cher, et elle sort de l'écran de toute façon.
        transitionBuilder: (child, animation) => SlideTransition(
          position: Tween(begin: Offset(child.key == page ? 1 : -1, 0), end: Offset.zero).animate(animation),
          child: child,
        ),
        child: SizedBox.expand(
          key: page,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: exercise == null
                  ? _Done(program: program, minutes: store.suggestedMinutes(program), weight: store.weight)
                  : _Stage(store: store, program: program, exercise: exercise, kind: kind, tint: tint),
            ),
          ),
        ),
      );

  Widget _controls(Store store, WorkoutProgram program, Exercise? exercise, _Kind kind, Color tint) {
    Widget button(String label, VoidCallback action, {Color? color}) => Expanded(
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: color ?? tint),
        onPressed: _once(action),
        child: Text(label),
      ),
    );
    final next = 'Commencer la série ${(exercise?.completedSets ?? 0) + 1}';
    final start = store.workout!.countdownStart;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: switch (kind) {
                _Kind.intro => [button('Commencer', store.startSet)],
                _Kind.ready => [button(next, store.startSet)],
                // Pendant le « 3, 2, 1 », il est encore temps d'annuler.
                _Kind.work when start != null => [
                  Expanded(
                    child: Ticking(
                      builder: (now) => Row(
                        children: [
                          now.isBefore(start)
                              ? button('Annuler', store.cancelSet, color: AppColors.divider)
                              : button('Série terminée', store.finishSet),
                        ],
                      ),
                    ),
                  ),
                ],
                _Kind.work => [button('Série terminée', store.finishSet)],
                _Kind.rest => [
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(backgroundColor: tint.withValues(alpha: 0.25), foregroundColor: tint),
                    onPressed: store.extendRest,
                    child: const Text('+15 s', semanticsLabel: 'Ajouter 15 secondes de repos'),
                  ),
                  const SizedBox(width: 10),
                  button(exercise!.completedSets > 0 ? next : 'Exercice suivant', store.skipRest),
                ],
                _Kind.done => [
                  button('Enregistrer la séance', () {
                    store.finishWorkout(program.id, minutes: store.suggestedMinutes(program));
                    showSummary(context);
                  }),
                ],
              },
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: Icon(kind == _Kind.done ? Icons.tune : Icons.format_list_bulleted, size: 20),
              label: Text(kind == _Kind.done ? 'Modifier la durée ou abandonner' : 'Voir toutes les séries'),
              onPressed: () => kind == _Kind.done ? _finish(store, program) : open(context, const WorkoutSetsScreen()),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tous les exercices de la séance et leur avancement. Toucher un exercice y va directement.
class _ExerciseStrip extends StatefulWidget {
  const _ExerciseStrip({required this.program, required this.currentId});

  final WorkoutProgram program;
  final String currentId;

  @override
  State<_ExerciseStrip> createState() => _ExerciseStripState();
}

class _ExerciseStripState extends State<_ExerciseStrip> {
  final _current = GlobalKey();

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(_ExerciseStrip old) {
    super.didUpdateWidget(old);
    if (old.currentId != widget.currentId) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = _current.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    child: Row(spacing: 8, children: [for (final exercise in widget.program.exercises) _chip(context, exercise)]),
  );

  Widget _chip(BuildContext context, Exercise exercise) {
    final current = exercise.id == widget.currentId;
    final color = widget.program.style.color;
    final foreground = current || !exercise.isCompleted ? Colors.white : color;
    return Semantics(
      key: current ? _current : null,
      button: true,
      selected: current,
      child: Material(
        color: current ? color : Colors.white.withValues(alpha: 0.1),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => exercise.isCompleted
              ? open(context, const WorkoutSetsScreen())
              : context.read<Store>().selectExercise(exercise.id),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Text(
                  exercise.name,
                  style: TextStyle(color: foreground, fontWeight: current ? FontWeight.w600 : null),
                ),
                const SizedBox(width: 6),
                if (exercise.isCompleted)
                  Icon(Icons.check, size: 16, color: foreground, semanticLabel: 'terminé')
                else
                  Text(
                    '${exercise.completedSets}/${exercise.sets}',
                    style: TextStyle(color: foreground.withValues(alpha: 0.75)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({
    required this.store,
    required this.program,
    required this.exercise,
    required this.kind,
    required this.tint,
  });

  final Store store;
  final WorkoutProgram program;
  final Exercise exercise;
  final _Kind kind;
  final Color tint;

  ActiveWorkout get workout => store.workout!;

  static const _soft = TextStyle(fontSize: 15, color: AppColors.secondary);

  @override
  Widget build(BuildContext context) => Column(
    children: switch (kind) {
      _Kind.intro => _intro,
      _Kind.rest => _rest,
      _ => _working,
    },
  );

  List<Widget> get _intro => [
    Text(
      'Exercice ${program.exercises.indexOf(exercise) + 1} sur ${program.exercises.length}',
      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tint),
    ),
    const SizedBox(height: 26),
    PopIn(
      delay: const Duration(milliseconds: 100),
      child: IconTile(icon: program.style.iconData, color: tint, size: 92),
    ),
    const SizedBox(height: 26),
    PopIn(
      delay: const Duration(milliseconds: 200),
      child: Text(
        exercise.name,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 42, height: 1.1, fontWeight: FontWeight.w700),
      ),
    ),
    const SizedBox(height: 20),
    Text(
      exercise.sets > 1 ? '${exercise.sets} séries de ${exercise.amountLabel}' : exercise.amountLabel,
      style: const TextStyle(fontSize: 20, color: AppColors.secondary, fontWeight: FontWeight.w500),
    ),
    const SizedBox(height: 26),
    _SetBadges(exercise: exercise, color: tint, staggered: true),
    const SizedBox(height: 22),
    ..._lastPerformance,
    if (exercise.notes != null) ...[const SizedBox(height: 12), Text(exercise.notes!, style: _soft)],
    ..._overtime,
  ];

  List<Widget> get _working => [
    Text(
      exercise.name,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
    ),
    const SizedBox(height: 4),
    Text(
      [exercise.setLabel, ?store.entry(exercise).weightLabel].join(' · '),
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: tint),
    ),
    ..._lastPerformance,
    const SizedBox(height: 18),
    _Dial(exercise: exercise, workout: workout, working: kind == _Kind.work, tint: tint),
    const SizedBox(height: 18),
    SetAdjuster(
      unit: exercise.unit,
      tint: tint,
      showsAmount: exercise.unit == ExerciseUnit.reps,
      log: store.entry(exercise),
      onChanged: store.setEntry,
    ),
    const SizedBox(height: 18),
    _SetBadges(exercise: exercise, color: tint),
    const SizedBox(height: 14),
    // Hauteur fixe : rien ne bouge quand la série démarre.
    ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Column(
        children: [
          if (kind == _Kind.ready) ...[
            const Text('À toi !', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ..._overtime,
          ] else
            Text(
              exercise.notes ??
                  (workout.endsAt == null
                      ? 'Ajuste si tu en fais plus ou moins.'
                      : "Mets-toi en place et tiens jusqu'au bout !"),
              textAlign: TextAlign.center,
              style: _soft,
            ),
        ],
      ),
    ),
  ];

  List<Widget> get _rest => [
    _Dial(exercise: exercise, workout: workout, working: false, tint: tint),
    const SizedBox(height: 16),
    if (store.lastSetExercise case final last?) ...[
      Text(
        'Ta série ${last.logs.length}${last.id == exercise.id ? '' : ' · ${last.name}'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _soft,
      ),
      const SizedBox(height: 8),
      SetAdjuster(
        unit: last.unit,
        tint: tint,
        log: last.logs.last,
        onChanged: (log) => store.updateLog(program.id, last.id, last.logs.length - 1, log),
      ),
      const SizedBox(height: 18),
    ],
    Text(exercise.completedSets > 0 ? 'Ensuite' : 'Exercice suivant', style: _soft),
    const SizedBox(height: 6),
    Text(
      exercise.name,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 6),
    Text('${exercise.setLabel} · ${exercise.amountLabel}', style: _soft),
    const SizedBox(height: 20),
    _SetBadges(exercise: exercise, color: program.style.color),
  ];

  List<Widget> get _lastPerformance => [
    if (store.lastPerformances[exercise.key] case final last?) ...[
      const SizedBox(height: 4),
      Text('Dernière fois : ${last.summary}', textAlign: TextAlign.center, style: _soft),
    ],
  ];

  /// Temps écoulé depuis la fin du repos.
  List<Widget> get _overtime => [
    if (workout.restEndedAt case final ended?) ...[
      const SizedBox(height: 6),
      Ticking(
        builder: (now) => Text(
          'Repos fini depuis ${Format.clock(now.difference(ended).inSeconds)}',
          style: const TextStyle(fontSize: 15, color: AppColors.burned, fontFeatures: [FontFeature.tabularFigures()]),
        ),
      ),
    ],
  ];
}

class _Dial extends StatelessWidget {
  const _Dial({required this.exercise, required this.workout, required this.working, required this.tint});

  final Exercise exercise;
  final ActiveWorkout workout;
  final bool working;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final endsAt = workout.endsAt;
    final wait = workout.countdownStart?.difference(DateTime.now()) ?? Duration.zero;
    return SizedBox.square(
      dimension: 216,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (endsAt != null)
            CountdownRing(endsAt: endsAt, seconds: workout.seconds, color: tint)
          else
            Ring(progress: working ? 1 : 0, color: tint, width: 16),
          if (working)
            Positioned.fill(
              child: LaunchBurst(key: ValueKey(endsAt), color: tint, delay: wait.isNegative ? Duration.zero : wait),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: endsAt == null
                ? PopIn(key: ValueKey(working), child: _bigText(exercise.amountLabel))
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (workout.phase == WorkoutPhase.rest)
                        Text(
                          'Repos',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tint),
                        ),
                      Ticking(builder: (now) => _clock(endsAt, now)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// Avant le départ : « 3, 2, 1 ». Ensuite, le temps restant.
  Widget _clock(DateTime endsAt, DateTime now) {
    final left = (endsAt.difference(now).inMilliseconds / 1000).ceil();
    final wait = left - workout.seconds;
    if (wait <= 0) return _bigText(Format.clock(left < 0 ? 0 : left));
    return PopIn(
      key: ValueKey(wait),
      child: Text(
        '$wait',
        style: TextStyle(fontSize: 104, height: 1, fontWeight: FontWeight.w800, color: tint),
      ),
    );
  }

  Widget _bigText(String text) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
    ),
  );
}

/// Une pastille numérotée par série : faite, en cours ou à venir.
class _SetBadges extends StatelessWidget {
  const _SetBadges({required this.exercise, required this.color, this.staggered = false});

  final Exercise exercise;
  final Color color;
  final bool staggered;

  @override
  Widget build(BuildContext context) {
    if (exercise.sets == 1) return const SizedBox.shrink();
    final done = exercise.completedSets;
    return Semantics(
      label: '$done ${done > 1 ? 'séries' : 'série'} sur ${exercise.sets}',
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          for (var i = 0; i < exercise.sets; i++)
            staggered
                ? PopIn(
                    delay: Duration(milliseconds: 300 + 70 * i),
                    child: _badge(i),
                  )
                : _badge(i),
        ],
      ),
    );
  }

  Widget _badge(int index) {
    final done = index < exercise.completedSets;
    final current = index == exercise.completedSets;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: current ? 44 : 38,
      height: current ? 44 : 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? color : Colors.white.withValues(alpha: 0.1),
        border: current ? Border.all(color: color, width: 3) : null,
      ),
      child: done
          ? const Icon(Icons.check, color: Colors.white, size: 24)
          : Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: current ? Colors.white : AppColors.secondary,
              ),
            ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.program, required this.minutes, required this.weight});

  final WorkoutProgram program;
  final int minutes;
  final double weight;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox.square(
        dimension: 130,
        child: Stack(
          alignment: Alignment.center,
          children: [
            TweenAnimationBuilder(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeInOut,
              builder: (_, value, _) =>
                  Ring(progress: value, color: AppColors.workouts, width: 12, duration: Duration.zero),
            ),
            const PopIn(
              delay: Duration(milliseconds: 450),
              child: Icon(Icons.check, size: 72, color: AppColors.workouts),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const Text('Bravo !', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w700)),
      const Text('Séance terminée', style: TextStyle(fontSize: 20, color: AppColors.secondary)),
      const SizedBox(height: 20),
      Row(
        children: [
          _fact('Durée', Format.duration(minutes)),
          _fact('Séries', '${program.completedSets}'),
          _fact('Dépense', '${program.burnedCalories(weight)} kcal'),
        ],
      ),
      const SizedBox(height: 20),
      Material(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            for (final (i, exercise) in program.exercises.indexed) ...[
              if (i > 0) const Divider(indent: 18, endIndent: 18),
              MergeSemantics(
                child: ListTile(
                  leading: ReachedIcon(isReached: exercise.log.isReached),
                  title: Text(exercise.name),
                  subtitle: Text(exercise.log.summary),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _fact(String label, String value) => Expanded(
    child: MergeSemantics(
      child: Column(
        children: [
          FittedBox(
            child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          ),
          Text(label, style: const TextStyle(color: AppColors.secondary, fontSize: 13)),
        ],
      ),
    ),
  );
}

/// Rappelle la séance en cours au-dessus des onglets.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final workout = store.workout;
    final program = store.program(workout?.programId ?? '');
    if (workout == null || program == null) return const SizedBox.shrink();
    final exercise = store.currentExercise;
    final resting = workout.phase == WorkoutPhase.rest;
    final color = resting ? program.style.restColor : program.style.color;
    final next = exercise == null
        ? 'Toutes les séries sont faites'
        : exercise.completedSets > 0 || !resting
        ? exercise.setLabel
        : exercise.name;
    return Material(
      color: AppColors.raised,
      child: ListTile(
        onTap: () => openPlayer(context),
        leading: Icon(resting ? Icons.timer : program.style.iconData, color: color, size: 28),
        title: Text(
          resting ? 'Repos' : exercise?.name ?? 'Bravo !',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          resting ? 'Ensuite : ${exercise != null && exercise.completedSets > 0 ? next.toLowerCase() : next}' : next,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: workout.endsAt == null
            ? const Icon(Icons.keyboard_arrow_up)
            : Ticking(
                builder: (now) {
                  final left = (workout.endsAt!.difference(now).inMilliseconds / 1000).ceil();
                  return Text(
                    Format.clock(left.clamp(0, workout.seconds)),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
