import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/program_library.dart';
import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'exercise_editor.dart';
import 'finish_sheet.dart';
import 'program_editor.dart';
import 'reorder_exercises.dart';
import 'theme.dart';
import 'workout_player.dart';
import 'workout_sets.dart';

class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({super.key, required this.programId});

  final String programId;

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  String? _expandedId;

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
      if (program.isCustom && store.profile != null)
        for (final s in ProgramLibrary.suggestions(store.profile!))
          if (!names.contains(s.name)) s,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(program.name),
        centerTitle: true,
        backgroundColor: Colors.black,
        actions: [
          if (active || program.completedSets > 0)
            TextButton(
              onPressed: () async {
                if (program.completedSets == 0) return store.discardWorkout(program.id);
                if (await finishWorkout(context, store, program) && context.mounted) showSummary(context);
              },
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
          : BottomButton(
              label: active || program.completedSets > 0 ? 'Reprendre la séance' : 'Commencer la séance',
              color: program.style.color,
              onPressed: () => playWorkout(context, program.id),
            ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          children: [
            ..._header(store, program),
            for (final exercise in program.exercises) _exerciseSection(store, program, exercise),
            if (program.isCustom)
              Section(
                footer: program.exercises.isEmpty
                    ? null
                    : 'Touche un exercice pour le modifier, balaye-le vers la gauche pour le retirer.',
                children: [
                  ListTile(
                    leading: const Icon(Icons.add_circle, color: AppColors.blue),
                    title: const Text('Créer un exercice', style: TextStyle(color: AppColors.blue)),
                    onTap: () => open(
                      context,
                      ExerciseEditorScreen(programId: program.id, template: store.exerciseTemplate(program.id)),
                    ),
                  ),
                  if (program.exercises.length > 1)
                    ListTile(
                      leading: const Icon(Icons.swap_vert_circle, color: AppColors.blue),
                      title: const Text("Changer l'ordre", style: TextStyle(color: AppColors.blue)),
                      onTap: () => open(context, ReorderExercisesScreen(programId: program.id)),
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
          _Fact('Dépense', '${program.plannedCalories(store.weight)} kcal'),
          _Fact(
            'Séries',
            program.completedSets > 0 ? '${program.completedSets} / ${program.totalSets}' : '${program.totalSets}',
          ),
        ],
      ),
      const SizedBox(height: 14),
    ],
  ];

  Widget _exerciseSection(Store store, WorkoutProgram program, Exercise exercise) {
    final color = program.style.color;
    final isOpen = exercise.id == _expandedId;
    final header = _ExerciseHeader(
      exercise: exercise,
      color: color,
      isOpen: isOpen,
      onTap: () => setState(() => _expandedId = isOpen ? null : exercise.id),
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
          if (isOpen) ...[
            for (var i = 0; i < exercise.sets; i++) SetRow(exercise: exercise, index: i, color: color, isNext: false),
            if (program.isCustom)
              ListTile(
                leading: Icon(Icons.edit, color: color),
                title: Text("Modifier l'exercice", style: TextStyle(color: color)),
                onTap: () => open(context, ExerciseEditorScreen(programId: program.id, exercise: exercise)),
              ),
          ],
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
