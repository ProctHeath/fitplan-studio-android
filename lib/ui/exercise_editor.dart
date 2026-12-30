import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/food.dart' show newId;
import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'theme.dart';

/// Crée un exercice, ou modifie celui qui est donné.
class ExerciseEditorScreen extends StatefulWidget {
  const ExerciseEditorScreen({super.key, required this.programId, this.exercise, this.template});

  final String programId;
  final Exercise? exercise;

  /// Valeurs reprises pour un nouvel exercice.
  final Exercise? template;

  @override
  State<ExerciseEditorScreen> createState() => _ExerciseEditorScreenState();
}

class _ExerciseEditorScreenState extends State<ExerciseEditorScreen> {
  late final _name = TextEditingController(text: widget.exercise?.name);
  final _nameFocus = FocusNode();
  final _added = <String>[];
  late final _values = widget.exercise ?? widget.template;
  late var _sets = _values?.sets ?? 3;
  late var _amount = _values?.reps ?? 12;
  late var _unit = _values?.unit ?? ExerciseUnit.reps;
  late var _rest = _values?.restSeconds ?? 60;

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
      logs: old?.logs ?? const [],
      notes: old?.notes,
    );
    final store = context.read<Store>();
    old == null ? store.addExercise(widget.programId, exercise) : store.updateExercise(widget.programId, exercise);
  }

  void _addAnother() {
    _save();
    setState(() => _added.add(_name.text.trim()));
    _name.clear();
    _nameFocus.requestFocus();
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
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
        onPressed: _name.text.trim().isEmpty
            ? null
            : () {
                _save();
                Navigator.pop(context);
              },
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _name,
          focusNode: _nameFocus,
          autofocus: widget.exercise == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: "Nom de l'exercice", border: OutlineInputBorder()),
        ),
        // Sous le nom, pour rester visible au-dessus du clavier.
        if (widget.exercise == null) ...[
          const SizedBox(height: 6),
          ListenableBuilder(
            listenable: _name,
            builder: (context, _) => Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.add_circle),
                label: const Text('Ajouter et en créer un autre'),
                onPressed: _name.text.trim().isEmpty ? null : _addAnother,
              ),
            ),
          ),
        ],
        if (_added.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('Ajouté : ${_added.join(', ')}', style: const TextStyle(color: AppColors.secondary)),
          ),
        const SizedBox(height: 20),
        Section(
          footer: widget.exercise == null ? "Ces valeurs seront reprises pour l'exercice suivant." : null,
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
