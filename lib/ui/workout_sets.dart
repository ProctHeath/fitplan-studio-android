import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'theme.dart';

/// Toutes les séries de la séance en cours, pour changer d'exercice ou corriger une série.
class WorkoutSetsScreen extends StatelessWidget {
  const WorkoutSetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final program = store.program(store.workout?.programId ?? '');
    if (program == null) return const Scaffold();
    final color = program.style.color;
    return Scaffold(
      appBar: AppBar(title: const Text('Toutes les séries'), centerTitle: true, backgroundColor: Colors.black),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          children: [
            for (final exercise in program.exercises)
              if (exercise.id == store.workout?.exerciseId case final current)
                Section(
                  title: current ? '${exercise.name} · en cours' : exercise.name,
                  children: [
                    for (var i = 0; i < exercise.sets; i++)
                      SetRow(
                        exercise: exercise,
                        index: i,
                        color: color,
                        isNext: current && i == exercise.completedSets,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          store.setCompletedSets(program.id, exercise.id, i < exercise.completedSets ? i : i + 1);
                        },
                      ),
                    if (!current && !exercise.isCompleted)
                      ListTile(
                        leading: Icon(Icons.arrow_circle_right, size: 28, color: color),
                        title: Text('Passer à cet exercice', style: TextStyle(color: color)),
                        onTap: () {
                          store.selectExercise(exercise.id);
                          Navigator.pop(context);
                        },
                      ),
                  ],
                ),
          ],
        ),
      ),
    );
  }
}

class SetRow extends StatelessWidget {
  const SetRow({
    super.key,
    required this.exercise,
    required this.index,
    required this.color,
    required this.isNext,
    this.onTap,
  });

  final Exercise exercise;
  final int index;
  final Color color;
  final bool isNext;

  /// `null` : la ligne ne fait qu'informer.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final done = index < exercise.completedSets;
    return MergeSemantics(
      child: Semantics(
        checked: done,
        child: ListTile(
          onTap: onTap,
          leading: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              done ? Icons.check_circle : Icons.circle_outlined,
              key: ValueKey(done),
              size: 28,
              color: done || isNext ? color : AppColors.secondary,
            ),
          ),
          title: Text(
            exercise.sets > 1 ? 'Série ${index + 1}' : 'Série unique',
            style: TextStyle(color: done ? AppColors.secondary : null, fontWeight: isNext ? FontWeight.w600 : null),
          ),
          trailing: Text(exercise.amountLabel, style: const TextStyle(fontSize: 16, color: AppColors.secondary)),
        ),
      ),
    );
  }
}
