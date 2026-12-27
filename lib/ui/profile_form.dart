import 'package:flutter/material.dart';

import '../logic/profile.dart';
import 'components.dart';
import 'theme.dart';

/// Saisie du profil, partagée par l'inscription et les réglages.
class ProfileDraft {
  ProfileDraft();

  ProfileDraft.from(UserProfile p)
    : firstName = p.firstName,
      gender = p.gender,
      age = p.age.toDouble(),
      height = p.height,
      weight = p.weight,
      goal = p.goal,
      activity = p.activity,
      daysPerWeek = p.daysPerWeek,
      level = p.level,
      hasEquipment = p.hasEquipment;

  String firstName = '';
  Gender? gender;
  double? age;
  double? height;
  double? weight;
  Goal goal = Goal.general;
  DailyActivity activity = DailyActivity.sedentary;
  int daysPerWeek = 3;
  Level level = Level.beginner;
  bool hasEquipment = false;

  /// `null` tant qu'une information manque ou n'est pas plausible.
  UserProfile? get profile {
    bool inside(double? v, (double, double) range) => v != null && v >= range.$1 && v <= range.$2;
    if (firstName.trim().isEmpty ||
        gender == null ||
        !inside(age, UserProfile.ageRange) ||
        !inside(height, UserProfile.heightRange) ||
        !inside(weight, UserProfile.weightRange)) {
      return null;
    }
    return UserProfile(
      firstName: firstName.trim(),
      age: age!.toInt(),
      weight: weight!,
      height: height!,
      gender: gender!,
      goal: goal,
      activity: activity,
      daysPerWeek: daysPerWeek,
      hasEquipment: hasEquipment,
      level: level,
    );
  }
}

class IdentityFields extends StatelessWidget {
  const IdentityFields({super.key, required this.draft, required this.onChanged});

  final ProfileDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Section(
    footer: 'Ces informations servent à calculer tes besoins. Elles restent sur ton téléphone.',
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
        child: TextFormField(
          initialValue: draft.firstName,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.givenName],
          style: const TextStyle(fontSize: 17),
          decoration: const InputDecoration(border: InputBorder.none, hintText: 'Prénom'),
          onChanged: (v) {
            draft.firstName = v;
            onChanged();
          },
        ),
      ),
      ChoiceTile(
        title: 'Sexe',
        value: draft.gender,
        options: Gender.values,
        label: (g) => g.label,
        onChanged: (g) {
          draft.gender = g;
          onChanged();
        },
      ),
      NumberField(
        title: 'Âge',
        unit: 'ans',
        value: draft.age,
        range: UserProfile.ageRange,
        onChanged: (v) {
          draft.age = v;
          onChanged();
        },
      ),
      NumberField(
        title: 'Taille',
        unit: 'cm',
        value: draft.height,
        range: UserProfile.heightRange,
        onChanged: (v) {
          draft.height = v;
          onChanged();
        },
      ),
      NumberField(
        title: 'Poids',
        unit: 'kg',
        value: draft.weight,
        range: UserProfile.weightRange,
        decimals: true,
        action: TextInputAction.done,
        onChanged: (v) {
          draft.weight = v;
          onChanged();
        },
      ),
    ],
  );
}

class HabitFields extends StatelessWidget {
  const HabitFields({super.key, required this.draft, required this.onChanged});

  final ProfileDraft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Section(
        footer: 'Sans compter le sport : il est ajouté à part.',
        children: [
          ChoiceTile(
            title: 'Journée type',
            value: draft.activity,
            options: DailyActivity.values,
            label: (a) => a.label,
            onChanged: (a) {
              draft.activity = a;
              onChanged();
            },
          ),
        ],
      ),
      Section(
        title: 'Entraînement',
        children: [
          StepperTile(
            title: '${Format.count(draft.daysPerWeek, 'séance')} par semaine',
            value: draft.daysPerWeek,
            min: 1,
            max: 7,
            onChanged: (v) {
              draft.daysPerWeek = v;
              onChanged();
            },
          ),
          ChoiceTile(
            title: 'Niveau',
            value: draft.level,
            options: Level.values,
            label: (l) => l.label,
            onChanged: (l) {
              draft.level = l;
              onChanged();
            },
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 18),
            title: const Text("J'ai des poids ou une barre"),
            value: draft.hasEquipment,
            onChanged: (v) {
              draft.hasEquipment = v;
              onChanged();
            },
          ),
        ],
      ),
    ],
  );
}

class PlanSection extends StatelessWidget {
  const PlanSection({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final plan = NutritionPlan(profile);
    return Section(
      title: 'Tes besoins',
      footer: plan.deficitWithheld
          ? "Avec ton âge ou ton poids, l'app ne propose pas de manger moins que tes besoins. "
                'Parles-en à un médecin si tu veux perdre du poids.'
          : "Estimation par la formule de Mifflin-St Jeor. Elle ne remplace pas l'avis d'un médecin "
                "ou d'un diététicien.",
      children: [
        ValueTile(title: 'Au repos', value: '${Format.whole(plan.basal)} kcal'),
        ValueTile(title: 'Pour garder ton poids', value: '${Format.whole(plan.maintenance)} kcal'),
        ValueTile(
          title: 'Ton objectif par jour',
          value: '${Format.whole(plan.target.calories)} kcal',
          color: AppColors.calories,
        ),
        ValueTile(title: 'Protéines', value: '${Format.whole(plan.target.protein)} g'),
        ValueTile(title: 'Glucides', value: '${Format.whole(plan.target.carbs)} g'),
        ValueTile(title: 'Lipides', value: '${Format.whole(plan.target.fat)} g'),
      ],
    );
  }
}
