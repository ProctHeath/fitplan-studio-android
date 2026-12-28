import 'package:flutter/material.dart';

import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'theme.dart';

/// Résume la séance avant de l'enregistrer. Renvoie `true` si elle est enregistrée ou abandonnée.
Future<bool> finishWorkout(BuildContext context, Store store, WorkoutProgram program) async {
  final minutes = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) =>
        _FinishSheet(program: program, weight: store.weight, initialMinutes: store.suggestedMinutes(program)),
  );
  if (minutes == null) return false;
  if (minutes == _FinishSheet.discard) {
    store.discardWorkout(program.id);
  } else {
    store.finishWorkout(program.id, minutes: minutes);
  }
  return true;
}

class _FinishSheet extends StatefulWidget {
  const _FinishSheet({required this.program, required this.weight, required this.initialMinutes});

  /// Valeur renvoyée quand la séance est abandonnée.
  static const discard = -1;

  final WorkoutProgram program;
  final double weight;
  final int initialMinutes;

  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  late var _minutes = widget.initialMinutes;

  @override
  Widget build(BuildContext context) {
    final p = widget.program;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Terminer la séance', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ValueTile(title: 'Séries faites', value: '${p.completedSets} sur ${p.totalSets}'),
        StepperTile(
          title: 'Durée : ${Format.duration(_minutes)}',
          value: _minutes,
          min: 5,
          max: 240,
          step: 5,
          onChanged: (v) => setState(() => _minutes = v),
        ),
        ValueTile(
          title: 'Dépense estimée',
          value: '${p.calories(weight: widget.weight, minutes: _minutes)} kcal',
          color: AppColors.burned,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Text(
            "Calculé avec ton poids, la durée et l'intensité du programme.",
            style: TextStyle(color: AppColors.secondary, fontSize: 13),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () async {
            final confirmed = await confirm(
              context,
              title: 'Abandonner la séance ?',
              text: 'Les séries cochées seront remises à zéro.',
              action: 'Abandonner',
            );
            if (confirmed && context.mounted) Navigator.pop(context, _FinishSheet.discard);
          },
          child: Text('Abandonner sans enregistrer', style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
        BottomButton(label: 'Enregistrer', onPressed: () => Navigator.pop(context, _minutes)),
      ],
    );
  }
}
