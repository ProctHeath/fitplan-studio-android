import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/profile.dart';
import '../logic/store.dart';
import 'components.dart';
import 'settings.dart';
import 'theme.dart';
import 'workout_detail.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenNutrition});

  final VoidCallback onOpenNutrition;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final program = store.recommendedProgram;
    final summary = store.stats.weekSummary;
    final recent = store.sessions.take(3).toList();
    return LargeTitlePage(
      title: 'Bonjour ${store.profile?.firstName ?? ''}',
      actions: [
        IconButton(
          tooltip: 'Profil',
          iconSize: 30,
          icon: const Icon(Icons.account_circle_outlined),
          onPressed: () => open(context, const SettingsScreen()),
        ),
        const SizedBox(width: 8),
      ],
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 16),
          child: Text(
            Format.date('EEEE d MMMM', DateTime.now()),
            style: const TextStyle(color: AppColors.secondary, fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ),
        _TodayCard(store: store, onOpenNutrition: onOpenNutrition),
        if (program != null)
          AppCard(
            title: 'Conseillé pour toi',
            onTap: () => open(context, WorkoutDetailScreen(programId: program.id)),
            child: Column(
              children: [
                Row(
                  children: [
                    IconTile(icon: program.category.icon, color: program.category.color, size: 52),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(program.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            program.facts(store.weight),
                            style: const TextStyle(color: AppColors.secondary, fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.secondary),
                  ],
                ),
                if (program.completedCount > 0) ...[
                  const SizedBox(height: 14),
                  ProgressLine(value: program.completionRate, color: program.category.color),
                ],
              ],
            ),
          ),
        AppCard(
          title: 'Cette semaine',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Metric(
                      label: 'Dépensé',
                      value: Format.whole(summary.burned),
                      unit: 'kcal',
                      color: AppColors.burned,
                    ),
                  ),
                  Expanded(
                    child: Metric(
                      label: 'Entraînement',
                      value: Format.duration(summary.minutes),
                      color: AppColors.workouts,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 140,
                child: DayChart(days: store.stats.week, value: (d) => d.burned.toDouble(), color: AppColors.burned),
              ),
            ],
          ),
        ),
        AppCard(
          title: 'Dernières séances',
          child: recent.isEmpty
              ? const Text('Tes séances terminées apparaîtront ici.', style: TextStyle(color: AppColors.secondary))
              : Column(
                  children: [
                    for (final (i, session) in recent.indexed) ...[
                      if (i > 0) const Divider(height: 24),
                      SessionRow(session: session),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.store, required this.onOpenNutrition});

  final Store store;
  final VoidCallback onOpenNutrition;

  @override
  Widget build(BuildContext context) {
    final eaten = store.todayNutrients;
    final target = store.plan?.target ?? const Nutrients(calories: 2000, protein: 100, carbs: 225, fat: 65);
    final sessions = store.stats.weekSummary.sessions;
    final streak = store.stats.currentStreak;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 132,
                  child: Stack(
                    children: [
                      Ring(progress: eaten.calories / target.calories, color: AppColors.calories),
                      Padding(
                        padding: const EdgeInsets.all(17),
                        child: Ring(progress: sessions / store.weeklyGoal, color: AppColors.workouts),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(34),
                        child: Ring(progress: eaten.protein / target.protein, color: AppColors.protein),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Metric(
                      label: 'Mangé',
                      value: Format.whole(eaten.calories),
                      unit: '/ ${Format.whole(target.calories)} kcal',
                      color: AppColors.calories,
                    ),
                    const SizedBox(height: 10),
                    Metric(
                      label: 'Séances cette semaine',
                      value: '$sessions',
                      unit: '/ ${store.weeklyGoal}',
                      color: AppColors.workouts,
                    ),
                    const SizedBox(height: 10),
                    Metric(
                      label: 'Protéines',
                      value: Format.whole(eaten.protein),
                      unit: '/ ${Format.whole(target.protein)} g',
                      color: AppColors.protein,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (streak > 1) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.local_fire_department, color: AppColors.burned, size: 20),
                const SizedBox(width: 6),
                Text(
                  "$streak jours d'affilée",
                  style: const TextStyle(color: AppColors.burned, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.raised, foregroundColor: AppColors.blue),
              onPressed: onOpenNutrition,
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un repas'),
            ),
          ),
        ],
      ),
    );
  }
}
