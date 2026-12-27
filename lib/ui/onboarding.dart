import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/profile.dart';
import '../logic/program_library.dart';
import '../logic/store.dart';
import 'components.dart';
import 'profile_form.dart';
import 'theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _titles = ['', 'Toi', 'Ton objectif', 'Tes habitudes', 'Ton plan'];
  static const _last = 4;

  final _draft = ProfileDraft();
  var _step = 0;

  void _changed() => setState(() {});

  void _move(int offset) {
    FocusScope.of(context).unfocus();
    setState(() => _step += offset);
  }

  void _next() {
    if (_step < _last) return _move(1);
    final profile = _draft.profile;
    if (profile != null) context.read<Store>().saveProfile(profile);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _move(-1);
    },
    child: Scaffold(
      appBar: _step == 0
          ? null
          : AppBar(
              backgroundColor: Colors.black,
              leading: BackButton(onPressed: () => _move(-1)),
              centerTitle: true,
              title: SizedBox(
                width: 150,
                child: Semantics(
                  label: 'Étape $_step sur $_last',
                  child: ProgressLine(value: _step / _last, color: AppColors.blue),
                ),
              ),
            ),
      bottomNavigationBar: BottomButton(
        label: _step == 0
            ? 'Commencer'
            : _step == _last
            ? "C'est parti"
            : 'Continuer',
        onPressed: _step == 1 && _draft.profile == null ? null : _next,
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: KeyedSubtree(key: ValueKey(_step), child: _step == 0 ? const _Welcome() : _form()),
      ),
    ),
  );

  Widget _form() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 16),
        child: Text(_titles[_step], style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
      ),
      ...switch (_step) {
        1 => [IdentityFields(draft: _draft, onChanged: _changed)],
        2 => [_goals()],
        3 => [HabitFields(draft: _draft, onChanged: _changed)],
        _ => _plan(_draft.profile!),
      },
    ],
  );

  Widget _goals() => RadioGroup<Goal>(
    groupValue: _draft.goal,
    onChanged: (g) => setState(() => _draft.goal = g!),
    child: Section(
      children: [
        for (final goal in Goal.values)
          RadioListTile<Goal>(
            value: goal,
            controlAffinity: ListTileControlAffinity.trailing,
            contentPadding: const EdgeInsets.fromLTRB(18, 6, 10, 6),
            title: Text(goal.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            subtitle: Text(goal.detail),
          ),
      ],
    ),
  );

  List<Widget> _plan(UserProfile profile) {
    final program = ProgramLibrary.recommended(profile);
    return [
      PlanSection(profile: profile),
      Section(
        title: 'Programme conseillé',
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            leading: IconTile(icon: program.category.icon, color: program.category.color),
            title: Text(program.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            subtitle: Text(program.facts(profile.weight)),
          ),
        ],
      ),
    ];
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  static const _features = [
    (
      Icons.fitness_center,
      AppColors.workouts,
      'Des programmes adaptés',
      'Selon ton niveau, ton objectif et ton matériel.',
    ),
    (
      Icons.restaurant,
      AppColors.calories,
      'Une alimentation suivie',
      'Des milliers de produits, avec leurs vraies valeurs.',
    ),
    (Icons.bar_chart, AppColors.burned, 'Des progrès visibles', 'Tes calories et tes séances, jour après jour.'),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 24),
      children: [
        Center(child: Image.asset('assets/logo.png', width: 112, height: 112, excludeFromSemantics: true)),
        const SizedBox(height: 20),
        const Text(
          'Bienvenue dans\nFitPlan Studio',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 34, height: 1.2, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 36),
        for (final (icon, color, title, detail) in _features)
          Padding(
            padding: const EdgeInsets.only(bottom: 28),
            child: MergeSemantics(
              child: Row(
                children: [
                  Icon(icon, color: color, size: 34),
                  const SizedBox(width: 22),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(detail, style: const TextStyle(fontSize: 15, color: AppColors.secondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
