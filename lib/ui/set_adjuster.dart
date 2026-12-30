import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/workout.dart';
import 'theme.dart';

/// Règle en direct ce qui est fait : répétitions et poids.
class SetAdjuster extends StatelessWidget {
  const SetAdjuster({
    super.key,
    required this.unit,
    required this.tint,
    required this.log,
    required this.onChanged,
    this.showsAmount = true,
  });

  final ExerciseUnit unit;
  final Color tint;
  final SetLog log;
  final ValueChanged<SetLog> onChanged;

  /// Une durée se mesure avec le chrono : elle n'est réglable qu'après la série.
  final bool showsAmount;

  void _setReps(int reps) => onChanged(SetLog(reps.clamp(0, 999), log.weight));

  void _setWeight(double weight) => onChanged(SetLog(log.reps, weight > 0 ? weight.clamp(0, 999) : null));

  @override
  Widget build(BuildContext context) {
    final step = unit == ExerciseUnit.seconds ? 5 : 1;
    return Row(
      children: [
        if (showsAmount) ...[
          _Card(
            title: unit.label,
            value: '${log.reps}',
            tint: tint,
            onStep: (sign) => _setReps(log.reps + sign * step),
            onType: () async {
              final value = await _ask(context, title: unit.label, initial: '${log.reps}', decimal: false);
              if (int.tryParse(value ?? '') case final reps?) _setReps(reps);
            },
          ),
          const SizedBox(width: 10),
        ],
        _Card(
          title: 'Poids',
          value: log.weightLabel ?? 'Sans',
          tint: tint,
          onStep: (sign) => _setWeight((log.weight ?? 0) + sign * SetLog.weightStep),
          onType: () async {
            final initial = log.weight == null ? '' : SetLog.number(log.weight!);
            final value = await _ask(context, title: 'Poids en kg', initial: initial, decimal: true);
            if (value != null) _setWeight(double.tryParse(value.replaceAll(',', '.')) ?? 0);
          },
        ),
      ],
    );
  }

  static Future<String?> _ask(
    BuildContext context, {
    required String title,
    required String initial,
    required bool decimal,
  }) {
    var text = initial;
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? '[0-9.,]' : '[0-9]'))],
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onChanged: (value) => text = value,
          onFieldSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(context, text), child: const Text('OK')),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.value,
    required this.tint,
    required this.onStep,
    required this.onType,
  });

  final String title;
  final String value;
  final Color tint;
  final ValueChanged<int> onStep;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
        child: Column(
          children: [
            ExcludeSemantics(
              child: Text(title, style: const TextStyle(fontSize: 13, color: AppColors.secondary)),
            ),
            Row(
              children: [
                _StepButton(icon: Icons.remove, label: 'Moins, $title', color: tint, onStep: () => onStep(-1)),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '$title : $value',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: onType,
                      child: SizedBox(
                        height: 48,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            value,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _StepButton(icon: Icons.add, label: 'Plus, $title', color: tint, onStep: () => onStep(1)),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Un appui avance d'un cran, un appui long continue.
class _StepButton extends StatefulWidget {
  const _StepButton({required this.icon, required this.label, required this.color, required this.onStep});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onStep;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _timer;

  void _step() {
    HapticFeedback.selectionClick();
    widget.onStep();
  }

  void _stop() => _timer?.cancel();

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    child: GestureDetector(
      onLongPressStart: (_) => _timer = Timer.periodic(const Duration(milliseconds: 110), (_) => _step()),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: InkResponse(
        onTap: _step,
        radius: 24,
        child: SizedBox.square(dimension: 48, child: Icon(widget.icon, color: widget.color)),
      ),
    ),
  );
}
