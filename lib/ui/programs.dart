import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/program_library.dart';
import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'program_editor.dart';
import 'theme.dart';
import 'workout_detail.dart';

class ProgramsScreen extends StatelessWidget {
  const ProgramsScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final store = context.read<Store>();
    final result = await editProgram(context);
    if (result == null || !context.mounted) return;
    open(context, WorkoutDetailScreen(programId: store.createProgram(result.name, result.style)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final recommended = store.recommendedProgram;
    Widget row(WorkoutProgram p) => _ProgramRow(program: p, weight: store.weight);
    return LargeTitlePage(
      title: 'Programmes',
      children: [
        if (recommended != null) Section(title: 'Conseillé pour toi', children: [row(recommended)]),
        Section(
          title: 'Mes séances',
          footer: store.customPrograms.isEmpty
              ? 'Crée autant de séances que tu veux, par exemple Push, Pull et Jambes.'
              : null,
          children: [
            for (final p in store.customPrograms) row(p),
            ListTile(
              leading: const Icon(Icons.add_circle, color: AppColors.blue),
              title: const Text('Créer une séance', style: TextStyle(color: AppColors.blue)),
              onTap: () => _create(context),
            ),
          ],
        ),
        Section(
          title: 'Tous les programmes',
          children: [
            for (final p in store.programs)
              if (p.id != recommended?.id && !p.isCustom) row(p),
          ],
        ),
      ],
    );
  }
}

class _ProgramRow extends StatelessWidget {
  const _ProgramRow({required this.program, required this.weight});

  final WorkoutProgram program;
  final double weight;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
    onTap: () => open(context, WorkoutDetailScreen(programId: program.id)),
    leading: IconTile(icon: program.style.iconData, color: program.style.color),
    title: Text(program.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(program.facts(weight), style: const TextStyle(fontSize: 14.5)),
        if (ProgramLibrary.requiresEquipment(program))
          const Text('Matériel nécessaire', style: TextStyle(fontSize: 12.5)),
        if (program.completedSets > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ProgressLine(value: program.completionRate, color: program.style.color),
          ),
      ],
    ),
    trailing: const Icon(Icons.chevron_right),
  );
}
