import 'package:flutter/material.dart';

import '../logic/workout.dart';
import 'components.dart';
import 'theme.dart';

/// Le détail d'une séance enregistrée : chaque série, comparée à ce qui était prévu.
class SessionDetailScreen extends StatelessWidget {
  const SessionDetailScreen({super.key, required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(session.programName), centerTitle: true, backgroundColor: Colors.black),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Section(
          footer: session.exercises == null
              ? "Le détail des séries n'était pas encore enregistré pour cette séance."
              : null,
          children: [
            ValueTile(title: 'Date', value: Format.date('EEE d MMM, HH:mm', session.date)),
            ValueTile(title: 'Durée', value: Format.duration(session.durationMinutes)),
            ValueTile(title: 'Dépense', value: '${Format.whole(session.caloriesBurned)} kcal'),
          ],
        ),
        for (final exercise in session.exercises ?? const <ExerciseLog>[])
          Section(
            title: exercise.name,
            footer: exercise.sets.isNotEmpty && exercise.sets.length < exercise.plannedSets
                ? '${Format.count(exercise.sets.length, 'série')} sur ${exercise.plannedSets}'
                : null,
            children: exercise.sets.isEmpty
                ? const [
                    ListTile(
                      title: Text('Pas fait', style: TextStyle(color: AppColors.secondary)),
                    ),
                  ]
                : [for (final (i, log) in exercise.sets.indexed) _set(exercise, i, log)],
          ),
      ],
    ),
  );

  Widget _set(ExerciseLog exercise, int index, SetLog log) => MergeSemantics(
    child: ListTile(
      leading: ReachedIcon(isReached: log.reps >= exercise.target),
      title: Text('Série ${index + 1}'),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            log.label(exercise.unit),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
          ),
          if (log.reps != exercise.target)
            Text(
              'prévu : ${exercise.unit.amount(exercise.target)}',
              style: const TextStyle(fontSize: 13, color: AppColors.secondary),
            ),
        ],
      ),
    ),
  );
}

class ReachedIcon extends StatelessWidget {
  const ReachedIcon({super.key, required this.isReached});

  final bool isReached;

  @override
  Widget build(BuildContext context) => Icon(
    isReached ? Icons.check_circle : Icons.arrow_circle_down,
    size: 26,
    color: isReached ? AppColors.workouts : AppColors.burned,
    semanticLabel: isReached ? 'Objectif atteint' : "Sous l'objectif",
  );
}
