import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/food.dart' show newId;
import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';

/// Crée un exercice, ou modifie celui qui est donné.
class ExerciseEditorScreen extends StatefulWidget {
  const ExerciseEditorScreen({super.key, required this.programId, this.exercise});

  final String programId;
  final Exercise? exercise;

  @override
  State<ExerciseEditorScreen> createState() => _ExerciseEditorScreenState();
}

class _ExerciseEditorScreenState extends State<ExerciseEditorScreen> {
  late final _name = TextEditingController(text: widget.exercise?.name);
  late var _sets = widget.exercise?.sets ?? 3;
  late var _amount = widget.exercise?.reps ?? 12;
  late var _unit = widget.exercise?.unit ?? ExerciseUnit.reps;
  late var _rest = widget.exercise?.restSeconds ?? 60;

  void _save() {
    final old = widget.exercise;
    final exercise = Exercise(
      id: old?.id ?? newId(),
      name: _name.text.trim(),
      sets: _sets,
      reps: _amount,
      unit: _unit,
      restSeconds: _rest,
      completedSets: old?.completedSets ?? 0,
      notes: old?.notes,
    );
    final store = context.read<Store>();
    old == null ? store.addExercise(widget.programId, exercise) : store.updateExercise(widget.programId, exercise);
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.exercise == null ? 'Nouvel exercice' : "Modifier l'exercice"),
      backgroundColor: Colors.black,
    ),
    bottomNavigationBar: ListenableBuilder(
      listenable: _name,
      builder: (context, _) => BottomButton(
        label: widget.exercise == null ? 'Ajouter' : 'Enregistrer',
        onPressed: _name.text.trim().isEmpty ? null : _save,
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: "Nom de l'exercice", border: OutlineInputBorder()),
        ),
        const SizedBox(height: 20),
        Section(
          children: [
            StepperTile(
              title: 'Séries : $_sets',
              value: _sets,
              min: 1,
              max: 20,
              onChanged: (v) => setState(() => _sets = v),
            ),
            ChoiceTile(
              title: 'Compter en',
              value: _unit,
              options: ExerciseUnit.values,
              label: (u) => u.label,
              onChanged: (u) => setState(() {
                _unit = u;
                _amount = switch (u) {
                  ExerciseUnit.reps => 12,
                  ExerciseUnit.seconds => 30,
                  ExerciseUnit.minutes => 5,
                };
              }),
            ),
            StepperTile(
              title: '${_unit.label} : $_amount',
              value: _amount,
              min: 1,
              max: 300,
              step: _unit == ExerciseUnit.seconds ? 5 : 1,
              onChanged: (v) => setState(() => _amount = v),
            ),
            StepperTile(
              title: 'Repos : $_rest s',
              value: _rest,
              min: 0,
              max: 300,
              step: 15,
              onChanged: (v) => setState(() => _rest = v),
            ),
          ],
        ),
      ],
    ),
  );
}
