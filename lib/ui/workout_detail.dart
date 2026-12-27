import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../logic/food.dart' show newId;
import '../logic/program_library.dart';
import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'program_editor.dart';
import 'theme.dart';
import 'workout_panel.dart';

class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({super.key, required this.programId});

  final String programId;

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  static const _screen = MethodChannel('fitplan/screen');

  /// Exercice déplié à la main ; sinon, celui en cours est déplié.
  String? _expandedId;
  String? _shownId;
  bool _screenOn = false;
  final _keys = <String, GlobalKey>{};

  @override
  void dispose() {
    _keepScreenOn(false);
    super.dispose();
  }

  Future<void> _keepScreenOn(bool value) async {
    if (value == _screenOn) return;
    _screenOn = value;
    try {
      await _screen.invokeMethod<void>('keepOn', value);
    } on MissingPluginException {
      // Absent pendant les tests.
    }
  }

  /// Amène l'exercice en cours à l'écran quand il change.
  void _follow(String? id) {
    if (id == _shownId) return;
    _shownId = id;
    _expandedId = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[id]?.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(target, alignment: 0.2, duration: const Duration(milliseconds: 350));
    });
  }

  Future<void> _finish(Store store, WorkoutProgram program) async {
    // Temps réel si la séance a été suivie dans l'app, sinon durée prévue pour les séries faites.
    final startedAt = store.workout?.programId == program.id ? store.workout!.startedAt : null;
    final elapsed = startedAt == null ? 0 : DateTime.now().difference(startedAt).inMinutes;
    final planned = (program.plannedMinutes * program.completionRate).round();
    final minutes = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _FinishSheet(
        program: program,
        weight: store.weight,
        initialMinutes: (elapsed >= 10 && elapsed <= 240 ? elapsed : planned).clamp(5, 240),
      ),
    );
    if (minutes == null || !mounted) return;
    if (minutes == _FinishSheet.discard) {
      store.discardWorkout(program.id);
    } else {
      store.finishWorkout(program.id, minutes: minutes);
      Navigator.pop(context);
    }
  }

  Future<void> _edit(Store store, WorkoutProgram program) async {
    final result = await editProgram(context, program: program);
    if (result != null) store.editProgram(program.id, result.name, result.style);
  }

  Future<void> _delete(Store store, WorkoutProgram program) async {
    final confirmed = await confirm(
      context,
      title: 'Supprimer « ${program.name} » ?',
      text: "Ses exercices seront perdus. Tes séances déjà enregistrées restent dans l'historique.",
      action: 'Supprimer',
    );
    if (!confirmed || !mounted) return;
    Navigator.pop(context);
    store.deleteProgram(program.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final program = store.program(widget.programId);
    if (program == null) return const Scaffold();
    final active = store.workout?.programId == program.id;
    final names = {for (final e in program.exercises) e.name};
    final suggestions = [
      if (program.isCustom && !active && store.profile != null)
        for (final s in ProgramLibrary.suggestions(store.profile!))
          if (!names.contains(s.name)) s,
    ];
    _keepScreenOn(active);
    _follow(active ? store.workout!.exerciseId : null);

    return Scaffold(
      appBar: AppBar(
        title: Text(program.name),
        centerTitle: true,
        backgroundColor: Colors.black,
        actions: [
          if (active || program.completedSets > 0)
            TextButton(
              onPressed: () => program.completedSets > 0 ? _finish(store, program) : store.discardWorkout(program.id),
              child: const Text('Terminer'),
            )
          else if (program.isCustom)
            PopupMenuButton<Future<void> Function(Store, WorkoutProgram)>(
              tooltip: 'Options',
              onSelected: (action) => action(store, program),
              itemBuilder: (_) => [
                PopupMenuItem(value: _edit, child: const Text('Modifier')),
                PopupMenuItem(value: _delete, child: const Text('Supprimer')),
              ],
            ),
        ],
      ),
      bottomNavigationBar: program.exercises.isEmpty
          ? null
          : WorkoutPanel(program: program, onFinish: () => _finish(store, program)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          children: [
            if (!active) ..._header(store, program),
            for (final exercise in program.exercises)
              KeyedSubtree(
                key: _keys[exercise.id] ??= GlobalKey(),
                child: _exerciseSection(store, program, exercise, active: active),
              ),
            if (program.isCustom && !active)
              Section(
                footer: program.exercises.isEmpty ? null : 'Balaye un exercice vers la gauche pour le retirer.',
                children: [
                  ListTile(
                    leading: const Icon(Icons.add_circle, color: AppColors.blue),
                    title: const Text('Créer un exercice', style: TextStyle(color: AppColors.blue)),
                    onTap: () => open(context, AddExerciseScreen(programId: program.id)),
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
                        onPressed: () => store.addExercise(program.id, s.exercise),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _header(Store store, WorkoutProgram program) => [
    IconTile(icon: program.style.iconData, color: program.style.color, size: 76),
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
          _Fact(
            'Séries',
            program.completedSets > 0 ? '${program.completedSets} / ${program.totalSets}' : '${program.totalSets}',
          ),
        ],
      ),
      const SizedBox(height: 14),
    ],
  ];

  /// L'exercice en cours est déplié : une ligne par série.
  Widget _exerciseSection(Store store, WorkoutProgram program, Exercise exercise, {required bool active}) {
    final color = program.style.color;
    final isOpen = exercise.id == (_expandedId ?? (active ? store.workout!.exerciseId : null));
    final header = _ExerciseHeader(
      exercise: exercise,
      color: color,
      isOpen: isOpen,
      onTap: () {
        if (active && !exercise.isCompleted) {
          setState(() => _expandedId = null);
          store.selectExercise(exercise.id);
        } else {
          setState(() => _expandedId = _expandedId == exercise.id ? null : exercise.id);
        }
      },
    );
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: Section(
        spacing: 10,
        children: [
          program.isCustom
              ? DeletableRow(
                  id: exercise.id,
                  onDelete: () => store.removeExercise(program.id, exercise.id),
                  child: header,
                )
              : header,
          if (isOpen)
            for (var i = 0; i < exercise.sets; i++)
              _SetRow(
                exercise: exercise,
                index: i,
                color: color,
                isNext: active && i == exercise.completedSets,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _expandedId = null);
                  store.setCompletedSets(program.id, exercise.id, i < exercise.completedSets ? i : i + 1);
                },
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

class _ExerciseHeader extends StatelessWidget {
  const _ExerciseHeader({required this.exercise, required this.color, required this.isOpen, required this.onTap});

  final Exercise exercise;
  final Color color;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    title: Text(
      exercise.name,
      style: TextStyle(
        color: exercise.isCompleted ? AppColors.secondary : null,
        fontWeight: isOpen ? FontWeight.w600 : null,
      ),
    ),
    subtitle: Text(isOpen && exercise.notes != null ? '${exercise.summary}\n${exercise.notes}' : exercise.summary),
    trailing: exercise.isCompleted
        ? Icon(Icons.check_circle, size: 28, color: color, semanticLabel: 'Terminé')
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (exercise.completedSets > 0)
                Text(
                  '${exercise.completedSets} / ${exercise.sets}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color),
                ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: isOpen ? 0.5 : 0,
                duration: const Duration(milliseconds: 250),
                child: const Icon(Icons.expand_more),
              ),
            ],
          ),
  );
}

class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.exercise,
    required this.index,
    required this.color,
    required this.isNext,
    required this.onTap,
  });

  final Exercise exercise;
  final int index;
  final Color color;
  final bool isNext;
  final VoidCallback onTap;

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

class AddExerciseScreen extends StatefulWidget {
  const AddExerciseScreen({super.key, required this.programId});

  final String programId;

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
                context.read<Store>().addExercise(
                  widget.programId,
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
