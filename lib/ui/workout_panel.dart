import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'theme.dart';

/// Dit toujours quoi faire : la série à valider, le temps à tenir ou le repos.
class WorkoutPanel extends StatefulWidget {
  const WorkoutPanel({super.key, required this.program, required this.onFinish});

  final WorkoutProgram program;
  final VoidCallback onFinish;

  @override
  State<WorkoutPanel> createState() => _WorkoutPanelState();
}

class _WorkoutPanelState extends State<WorkoutPanel> {
  Timer? _timer;
  DateTime? _endsAt;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int get _secondsLeft {
    if (_endsAt == null) return 0;
    final left = _endsAt!.difference(DateTime.now()).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  /// L'affichage n'est rafraîchi que pendant un décompte.
  void _follow(DateTime? endsAt) {
    if (endsAt == _endsAt) return;
    _endsAt = endsAt;
    _timer?.cancel();
    if (endsAt == null) return;
    _timer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (_secondsLeft > 0) {
        setState(() {});
      } else {
        timer.cancel();
        HapticFeedback.heavyImpact();
        context.read<Store>().countdownEnded();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final program = widget.program;
    final color = program.style.color;
    final workout = store.workout?.programId == program.id ? store.workout : null;
    final exercise = workout == null ? null : store.currentExercise;
    _follow(workout?.endsAt);

    if (program.completedSets == program.totalSets) {
      return BottomButton(label: 'Terminer la séance', color: AppColors.workouts, onPressed: widget.onFinish);
    }
    if (workout == null || exercise == null) {
      return BottomButton(
        label: program.completedSets > 0 ? 'Reprendre la séance' : 'Commencer la séance',
        color: color,
        onPressed: () => store.startWorkout(program.id),
      );
    }

    final set = exercise.sets > 1 ? 'Série ${exercise.completedSets + 1} sur ${exercise.sets}' : 'Série unique';
    final resting = workout.phase == WorkoutPhase.rest;
    final tint = resting ? AppColors.burned : color;
    final left = _secondsLeft;
    void finishSet() {
      HapticFeedback.selectionClick();
      store.finishSet();
    }

    return SafeArea(
      child: Card(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MergeSemantics(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            resting ? 'Repos' : exercise.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            !resting
                                ? set
                                : 'Ensuite : ${exercise.completedSets > 0 ? set.toLowerCase() : exercise.name}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, color: AppColors.secondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      workout.endsAt == null ? exercise.amountLabel : Format.clock(left),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (workout.endsAt != null) ...[
                const SizedBox(height: 10),
                ExcludeSemantics(
                  child: CountdownBar(endsAt: workout.endsAt!, seconds: workout.seconds, color: tint),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  if (resting) ...[
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        backgroundColor: tint.withValues(alpha: 0.2),
                        foregroundColor: tint,
                      ),
                      onPressed: store.extendRest,
                      child: const Text('+15 s', semanticsLabel: 'Ajouter 15 secondes de repos'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: tint),
                      onPressed: switch (workout.phase) {
                        WorkoutPhase.rest => store.endRest,
                        WorkoutPhase.ready when exercise.workSeconds != null => store.startTimedSet,
                        _ => finishSet,
                      },
                      child: Text(switch (workout.phase) {
                        WorkoutPhase.rest => 'Passer le repos',
                        WorkoutPhase.ready when exercise.workSeconds != null => 'Lancer le chrono',
                        _ => 'Série terminée',
                      }),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Se vide en continu, à chaque image, au lieu d'avancer d'un cran par seconde.
class CountdownBar extends StatefulWidget {
  const CountdownBar({super.key, required this.endsAt, required this.seconds, required this.color});

  final DateTime endsAt;
  final int seconds;
  final Color color;

  @override
  State<CountdownBar> createState() => _CountdownBarState();
}

class _CountdownBarState extends State<CountdownBar> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // C'est une mesure de temps : elle ne doit pas s'accélérer si les animations sont réduites.
  late final _controller = AnimationController(vsync: this, value: 1, animationBehavior: AnimationBehavior.preserve);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _run();
  }

  @override
  void didUpdateWidget(CountdownBar old) {
    super.didUpdateWidget(old);
    if (old.endsAt != widget.endsAt || old.seconds != widget.seconds) _run(glide: true);
  }

  /// L'horloge fait foi au retour dans l'app.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _run();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  /// `glide` : après « +15 s », la barre rejoint sa nouvelle place en douceur, puis reprend son rythme.
  void _run({bool glide = false}) {
    const catchUp = Duration(milliseconds: 350);
    final left = widget.endsAt.difference(DateTime.now());
    double position(Duration left) => left.inMilliseconds / (widget.seconds * 1000);
    if (glide && left > catchUp * 2) {
      _controller.animateTo(position(left - catchUp), duration: catchUp, curve: Curves.easeOut).then((_) {
        if (mounted) _run();
      });
      return;
    }
    if (left <= Duration.zero) {
      _controller.value = 0;
      return;
    }
    _controller
      ..value = position(left)
      ..animateTo(0, duration: left);
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (_, _) => ProgressLine(value: _controller.value, color: widget.color),
    ),
  );
}
