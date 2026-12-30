import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/store.dart';
import 'theme.dart';

/// Change l'ordre des exercices d'une séance personnelle, même en cours.
class ReorderExercisesScreen extends StatelessWidget {
  const ReorderExercisesScreen({super.key, required this.programId});

  final String programId;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final exercises = store.program(programId)?.exercises ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Ordre des exercices'), centerTitle: true, backgroundColor: Colors.black),
      body: ReorderableListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        buildDefaultDragHandles: false,
        header: const Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: Text('Fais glisser les poignées à droite.', style: TextStyle(color: AppColors.secondary)),
        ),
        itemCount: exercises.length,
        onReorderItem: (from, to) => store.moveExercise(programId, from, to),
        itemBuilder: (_, i) => Card(
          key: ValueKey(exercises[i].id),
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ListTile(
            title: Text(exercises[i].name),
            subtitle: Text(exercises[i].summary),
            trailing: ReorderableDragStartListener(
              index: i,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(Icons.drag_handle, semanticLabel: 'Déplacer ${exercises[i].name}'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
