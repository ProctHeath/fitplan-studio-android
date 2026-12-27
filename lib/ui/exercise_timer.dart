import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/workout.dart';
import 'components.dart';
import 'theme.dart';

enum _Phase { ready, work, rest, done }

/// Guide une série après l'autre. Les temps sont calés sur l'horloge :
/// le décompte reste juste même si l'app passe en arrière-plan.
class ExerciseTimerScreen extends StatefulWidget {
  const ExerciseTimerScreen({super.key, required this.exercise, required this.color, required this.onComplete});

  final Exercise exercise;
  final Color color;
  final VoidCallback onComplete;

  @override
  State<ExerciseTimerScreen> createState() => _ExerciseTimerScreenState();
}

class _ExerciseTimerScreenState extends State<ExerciseTimerScreen> {
  static const _screen = MethodChannel('fitplan/screen');

  var _set = 1;
  var _phase = _Phase.ready;
  DateTime? _startedAt;
  DateTime? _endsAt;
  int _duration = 0;
  int _totalSeconds = 0;
  Timer? _timer;

  Exercise get _exercise => widget.exercise;

  @override
  void initState() {
    super.initState();
    _keepScreenOn(true);
  }

  @override
  void dispose() {
    _timer?.cancel();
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

  int get _secondsLeft {
    if (_endsAt == null) return 0;
    final left = _endsAt!.difference(DateTime.now()).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  void _enter(_Phase phase, {int? seconds}) {
    if (_phase != _Phase.ready || phase != _Phase.ready) HapticFeedback.mediumImpact();
    _timer?.cancel();
    setState(() {
      _phase = phase;
      _duration = seconds ?? 0;
      _endsAt = seconds == null ? null : DateTime.now().add(Duration(seconds: seconds));
    });
    if (seconds != null) {
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (_secondsLeft == 0) {
          _advance();
        } else {
          setState(() {});
        }
      });
    }
  }

  void _startWork() => _enter(_Phase.work, seconds: _exercise.workSeconds);

  void _advance() {
    switch (_phase) {
      case _Phase.ready:
        _startedAt = DateTime.now();
        _startWork();
      case _Phase.work when _set >= _exercise.sets:
        _totalSeconds = DateTime.now().difference(_startedAt!).inSeconds;
        _enter(_Phase.done);
        widget.onComplete();
      case _Phase.work when _exercise.restSeconds > 0:
        _enter(_Phase.rest, seconds: _exercise.restSeconds);
      case _Phase.work || _Phase.rest:
        _set++;
        _startWork();
      case _Phase.done:
        Navigator.pop(context);
    }
  }

  void _restart() {
    _set = 1;
    _startedAt = null;
    _enter(_Phase.ready);
  }

  @override
  Widget build(BuildContext context) {
    final color = switch (_phase) {
      _Phase.rest => AppColors.burned,
      _Phase.done => AppColors.workouts,
      _ => widget.color,
    };
    final left = _secondsLeft;
    final timed = _endsAt != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_exercise.name),
        centerTitle: true,
        backgroundColor: Colors.black,
        leading: const CloseButton(),
        actions: [
          if (_phase != _Phase.ready)
            IconButton(tooltip: 'Recommencer', icon: const Icon(Icons.replay), onPressed: _restart),
        ],
      ),
      bottomNavigationBar: BottomButton(
        color: color,
        onPressed: _advance,
        label: switch (_phase) {
          _Phase.ready => 'Commencer',
          _Phase.work => 'Série terminée',
          _Phase.rest => 'Passer le repos',
          _Phase.done => 'OK',
        },
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                _phase == _Phase.done ? 'Exercice terminé' : 'Série $_set sur ${_exercise.sets}',
                style: const TextStyle(fontSize: 20, color: AppColors.secondary, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 28),
              SizedBox.square(
                dimension: 254,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Ring(
                      progress: switch (_phase) {
                        _Phase.ready => 0,
                        _ when timed => left / _duration,
                        _ => 1,
                      },
                      color: color,
                      width: 16,
                      duration: timed ? const Duration(seconds: 1) : null,
                    ),
                    if (_phase == _Phase.done)
                      const Icon(Icons.check, size: 110, color: AppColors.workouts)
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 34),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            timed ? Format.clock(left) : _exercise.amountLabel,
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 60,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= _exercise.sets; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _set ? 28 : 16,
                        height: 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: i < _set || _phase == _Phase.done || (i == _set && _phase == _Phase.rest)
                              ? widget.color
                              : i == _set
                              ? widget.color.withValues(alpha: 0.5)
                              : AppColors.divider,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Text(
                switch (_phase) {
                  _Phase.ready => _exercise.notes ?? 'Mets-toi en place, puis lance la première série.',
                  _Phase.work when timed => _exercise.notes ?? "Tiens jusqu'au bout !",
                  _Phase.work => 'Prends ton temps, puis valide ta série.',
                  _Phase.rest => 'Repos. Prochaine : série ${_set + 1} sur ${_exercise.sets}.',
                  _Phase.done => '${_exercise.summary}\nTemps total : ${Format.clock(_totalSeconds)}',
                },
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: AppColors.secondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
