import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/food.dart' show newId;
import '../logic/program_library.dart';
import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'exercise_timer.dart';
import 'theme.dart';

class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({super.key, required this.programId});

  final String programId;

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  DateTime? _startedAt;

  void _toggle(Store store, Exercise exercise) {
    HapticFeedback.selectionClick();
    _startedAt ??= DateTime.now();
    store.setCompleted(widget.programId, exercise.id, !exercise.isCompleted);
  }

  void _openTimer(Store store, Exercise exercise, Color color) {
    _startedAt ??= DateTime.now();
    open(
      context,
      ExerciseTimerScreen(
        exercise: exercise,
        color: color,
        onComplete: () => store.setCompleted(widget.programId, exercise.id, true),
      ),
    );
  }

  Future<void> _finish(Store store, WorkoutProgram program) async {
    // Temps réel si la séance a été suivie dans l'app, sinon durée prévue pour les exercices faits.
    final elapsed = _startedAt == null ? 0 : DateTime.now().difference(_startedAt!).inMinutes;
    final planned = (program.plannedMinutes * program.completionRate).round();
    final minutes = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _FinishSheet(
        program: program,
        weight: store.weight,
        initialMinutes: (elapsed >= 10 ? elapsed : planned).clamp(5, 240),
      ),
    );
    if (minutes == null || !mounted) return;
    store.finishWorkout(program.id, minutes: minutes);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final program = store.program(widget.programId);
    final color = program.category.color;
    final names = {for (final e in program.exercises) e.name};
    final suggestions = [
      if (program.isCustom && store.profile != null)
        for (final s in ProgramLibrary.suggestions(store.profile!))
          if (!names.contains(s.name)) s,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(program.name), centerTitle: true, backgroundColor: Colors.black),
      bottomNavigationBar: program.completedCount == 0
          ? null
          : BottomButton(label: 'Terminer la séance', onPressed: () => _finish(store, program)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Center(
            child: IconTile(icon: program.category.icon, color: color, size: 76),
          ),
          const SizedBox(height: 14),
          Text(
            program.description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.secondary, fontSize: 15),
          ),
          const SizedBox(height: 14),
          if (program.exercises.isNotEmpty) ...[
            Row(
              children: [
                _Fact('Durée', Format.duration(program.plannedMinutes)),
                _Fact('Dépense', '${program.calories(weight: store.weight, minutes: program.plannedMinutes)} kcal'),
                _Fact('Fait', '${program.completedCount} / ${program.exercises.length}'),
              ],
            ),
            const SizedBox(height: 14),
            Section(
              title: 'Exercices',
              footer: program.isCustom
                  ? 'Touche le chrono pour être guidé série par série. Balaye un exercice pour le retirer.'
                  : 'Touche le chrono pour être guidé série par série.',
              children: [
                for (final exercise in program.exercises)
                  if (_ExerciseRow(
                        exercise: exercise,
                        color: color,
                        onToggle: () => _toggle(store, exercise),
                        onTimer: () => _openTimer(store, exercise, color),
                      )
                      case final row)
                    program.isCustom
                        ? DeletableRow(
                            id: exercise.id,
                            onDelete: () => store.removeFromCustomProgram(exercise.id),
                            child: row,
                          )
                        : row,
              ],
            ),
          ],
          if (program.isCustom)
            Section(
              children: [
                ListTile(
                  leading: const Icon(Icons.add_circle, color: AppColors.blue),
                  title: const Text('Créer un exercice', style: TextStyle(color: AppColors.blue)),
                  onTap: () => open(context, const AddExerciseScreen()),
                ),
              ],
            ),
          if (suggestions.isNotEmpty)
            Section(
              title: 'Idées selon ton objectif',
              children: [
                for (final s in suggestions)
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 18, right: 8),
                    title: Text(s.name),
                    subtitle: Text('${s.detail} · ${s.exercise.summary}'),
                    trailing: IconButton(
                      tooltip: 'Ajouter ${s.name}',
                      icon: const Icon(Icons.add_circle, color: AppColors.blue),
                      onPressed: () => store.addToCustomProgram(s.exercise),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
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

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.exercise, required this.color, required this.onToggle, required this.onTimer});

  final Exercise exercise;
  final Color color;
  final VoidCallback onToggle;
  final VoidCallback onTimer;

  @override
  Widget build(BuildContext context) {
    final done = exercise.isCompleted;
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 18, right: 8),
      onTap: onToggle,
      leading: Semantics(
        checked: done,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            done ? Icons.check_circle : Icons.circle_outlined,
            key: ValueKey(done),
            size: 28,
            color: done ? color : AppColors.secondary,
          ),
        ),
      ),
      title: Text(exercise.name, style: TextStyle(color: done ? AppColors.secondary : null)),
      subtitle: Text(exercise.notes == null ? exercise.summary : '${exercise.summary}\n${exercise.notes}'),
      trailing: IconButton(
        tooltip: 'Chrono ${exercise.name}',
        icon: Icon(Icons.timer_outlined, color: color),
        onPressed: onTimer,
      ),
    );
  }
}

class _FinishSheet extends StatefulWidget {
  const _FinishSheet({required this.program, required this.weight, required this.initialMinutes});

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
        const Text('Séance terminée', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ValueTile(title: 'Exercices faits', value: '${p.completedCount} sur ${p.exercises.length}'),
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
        BottomButton(label: 'Enregistrer', onPressed: () => Navigator.pop(context, _minutes)),
      ],
    );
  }
}

class AddExerciseScreen extends StatefulWidget {
  const AddExerciseScreen({super.key});

  @override
  State<AddExerciseScreen> createState() => _AddExerciseScreenState();
}

class _AddExerciseScreenState extends State<AddExerciseScreen> {
  final _name = TextEditingController();
  var _sets = 3;
  var _amount = 12;
  var _unit = ExerciseUnit.reps;
  var _rest = 60;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nouvel exercice'), backgroundColor: Colors.black),
    bottomNavigationBar: ListenableBuilder(
      listenable: _name,
      builder: (context, _) => BottomButton(
        label: 'Ajouter',
        onPressed: _name.text.trim().isEmpty
            ? null
            : () {
                context.read<Store>().addToCustomProgram(
                  Exercise(
                    id: newId(),
                    name: _name.text.trim(),
                    sets: _sets,
                    reps: _amount,
                    unit: _unit,
                    restSeconds: _rest,
                  ),
                );
                Navigator.pop(context);
              },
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
