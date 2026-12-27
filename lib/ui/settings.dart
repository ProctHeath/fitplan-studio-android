import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/profile.dart';
import '../logic/store.dart';
import 'components.dart';
import 'profile_form.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _draft = switch (context.read<Store>().profile) {
    final profile? => ProfileDraft.from(profile),
    null => ProfileDraft(),
  };

  void _changed() => setState(() {});

  Future<void> _clear() async {
    final store = context.read<Store>();
    if (await confirm(
      context,
      title: "Effacer l'historique ?",
      text: 'Les séances et les repas seront supprimés.',
      action: 'Effacer',
    )) {
      store.clearHistory();
    }
  }

  Future<void> _reset() async {
    final store = context.read<Store>();
    final navigator = Navigator.of(context);
    if (await confirm(
      context,
      title: 'Tout réinitialiser ?',
      text: 'Le profil et toutes les données seront effacés.',
      action: 'Réinitialiser',
    )) {
      navigator.pop();
      store.resetAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _draft.profile;
    final error = Theme.of(context).colorScheme.error;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        backgroundColor: Colors.black,
        leading: const CloseButton(),
        actions: [
          TextButton(
            onPressed: profile == null
                ? null
                : () {
                    context.read<Store>().saveProfile(profile);
                    Navigator.pop(context);
                  },
            child: const Text('Enregistrer'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          IdentityFields(draft: _draft, onChanged: _changed),
          Section(
            children: [
              ChoiceTile(
                title: 'Objectif',
                value: _draft.goal,
                options: Goal.values,
                label: (g) => g.label,
                onChanged: (g) => setState(() => _draft.goal = g),
              ),
            ],
          ),
          HabitFields(draft: _draft, onChanged: _changed),
          if (profile != null) ...[
            PlanSection(profile: profile),
            if (profile.age >= 18)
              Section(
                children: [ValueTile(title: 'IMC', value: Format.decimal(profile.bmi))],
              ),
          ],
          Section(
            footer: 'Aliments en ligne : Open Food Facts, licence ODbL. Seul le texte recherché est envoyé.',
            children: [
              ListTile(
                title: Text("Effacer l'historique", style: TextStyle(color: error)),
                onTap: _clear,
              ),
              ListTile(
                title: Text('Tout réinitialiser', style: TextStyle(color: error)),
                onTap: _reset,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
