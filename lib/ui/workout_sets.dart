import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'reorder_exercises.dart';
import 'set_adjuster.dart';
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
      appBar: AppBar(
        title: const Text('Toutes les séries'),
        centerTitle: true,
        backgroundColor: Colors.black,
        actions: [
          if (program.isCustom && program.exercises.length > 1)
            IconButton(
              tooltip: "Changer l'ordre",
              icon: const Icon(Icons.swap_vert),
              onPressed: () => open(context, ReorderExercisesScreen(programId: program.id)),
            ),
        ],
      ),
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
                        onEdit: () => _edit(context, program, exercise.id, i),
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

/// Corrige une série déjà validée.
void _edit(BuildContext context, WorkoutProgram program, String exerciseId, int index) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (context) {
    final store = context.watch<Store>();
    final exercise = store.program(program.id)?.exercise(exerciseId);
    if (exercise == null || index >= exercise.logs.length) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${exercise.name} · série ${index + 1}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            SetAdjuster(
              unit: exercise.unit,
              tint: program.style.color,
              log: exercise.logs[index],
              onChanged: (log) => store.updateLog(program.id, exercise.id, index, log),
            ),
            const SizedBox(height: 16),
            Text('Prévu : ${exercise.amountLabel}', style: const TextStyle(color: AppColors.secondary)),
          ],
        ),
      ),
    );
  },
);

class SetRow extends StatelessWidget {
  const SetRow({
    super.key,
    required this.exercise,
    required this.index,
    required this.color,
    required this.isNext,
    this.onTap,
    this.onEdit,
  });

  final Exercise exercise;
  final int index;
  final Color color;
  final bool isNext;

  /// `null` : la ligne ne fait qu'informer.
  final VoidCallback? onTap;

  /// Corrige le résultat d'une série faite.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final done = index < exercise.completedSets;
    final amount = Text(
      done ? exercise.logs[index].label(exercise.unit) : exercise.amountLabel,
      style: TextStyle(fontSize: 16, color: done ? null : AppColors.secondary),
    );
    final editable = done && onEdit != null;
    return MergeSemantics(
      child: Semantics(
        checked: done,
        child: ListTile(
          contentPadding: editable ? const EdgeInsets.only(left: 16, right: 8) : null,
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
          trailing: editable
              ? TextButton.icon(
                  iconAlignment: IconAlignment.end,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  icon: Icon(Icons.edit, size: 18, color: color, semanticLabel: 'Modifier le résultat'),
                  label: amount,
                  onPressed: onEdit,
                )
              : amount,
        ),
      ),
    );
  }
}
