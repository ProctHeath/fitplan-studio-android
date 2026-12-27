import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/workout.dart';
import 'components.dart';
import 'theme.dart';

typedef ProgramChoices = ({String name, ProgramStyle style});

/// Crée une séance personnelle, ou modifie son nom, son icône et sa couleur.
/// Renvoie `null` si l'utilisateur annule.
Future<ProgramChoices?> editProgram(BuildContext context, {WorkoutProgram? program}) =>
    Navigator.of(context).push<ProgramChoices>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => ProgramEditorScreen(program: program)),
    );

class ProgramEditorScreen extends StatefulWidget {
  const ProgramEditorScreen({super.key, this.program});

  final WorkoutProgram? program;

  @override
  State<ProgramEditorScreen> createState() => _ProgramEditorScreenState();
}

class _ProgramEditorScreenState extends State<ProgramEditorScreen> {
  late final _name = TextEditingController(text: widget.program?.name);
  late var _icon = widget.program?.style.icon ?? const ProgramStyle().icon;
  late var _tint = widget.program?.style.tint ?? const ProgramStyle().tint;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _choose(VoidCallback change) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(change);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.program == null ? 'Nouvelle séance' : 'Modifier la séance'),
      centerTitle: true,
      backgroundColor: Colors.black,
    ),
    bottomNavigationBar: ListenableBuilder(
      listenable: _name,
      builder: (context, _) {
        final name = _name.text.trim();
        return BottomButton(
          label: widget.program == null ? 'Créer' : 'Enregistrer',
          onPressed: name.isEmpty
              ? null
              : () => Navigator.pop(context, (name: name, style: ProgramStyle(icon: _icon, tint: _tint))),
        );
      },
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Center(
          child: IconTile(icon: _icon.data, color: _tint.color, size: 84),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Nom de la séance',
            hintText: 'Push, Pull, Jambes…',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        Section(
          title: 'Couleur',
          children: [
            _ChoiceGrid(
              children: [
                for (final tint in ProgramTint.values)
                  _Choice(
                    label: tint.label,
                    selected: tint == _tint,
                    background: tint.color,
                    icon: tint == _tint ? Icons.check : null,
                    onTap: () => _choose(() => _tint = tint),
                  ),
              ],
            ),
          ],
        ),
        Section(
          title: 'Icône',
          children: [
            _ChoiceGrid(
              children: [
                for (final icon in ProgramIcon.values)
                  _Choice(
                    label: icon.label,
                    selected: icon == _icon,
                    background: icon == _icon ? _tint.color : AppColors.raised,
                    icon: icon.data,
                    onTap: () => _choose(() => _icon = icon),
                  ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

class _ChoiceGrid extends StatelessWidget {
  const _ChoiceGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 5,
    shrinkWrap: true,
    primary: false,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.all(14),
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    children: children,
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.background,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color background;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        animationDuration: const Duration(milliseconds: 200),
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(dimension: 48, child: icon == null ? null : Icon(icon, color: Colors.white)),
        ),
      ),
    ),
  );
}
