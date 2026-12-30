import 'package:flutter/material.dart';

import '../logic/profile.dart';
import '../logic/store.dart';
import '../logic/workout.dart';
import 'components.dart';
import 'settings.dart';
import 'session_detail.dart';
import 'theme.dart';
import 'workout_detail.dart';
import 'workout_player.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.store, required this.onOpenNutrition});

  final Store store;
  final VoidCallback onOpenNutrition;

  @override
  Widget build(BuildContext context) {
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
        _TrainCard(store: store),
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
                      InkWell(
                        onTap: () => open(context, SessionDetailScreen(session: session)),
                        child: SessionRow(session: session),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Une séance se lance d'un seul geste : celle en cours d'abord, puis les séances perso et le programme conseillé.
class _TrainCard extends StatelessWidget {
  const _TrainCard({required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    final programs = {
      ?store.program(store.workout?.programId ?? ''),
      ...store.customPrograms.where((p) => p.exercises.isNotEmpty).take(3),
      ?store.recommendedProgram,
    };
    return AppCard(
      title: "S'entraîner",
      child: Column(
        children: [
          for (final (i, program) in programs.indexed) ...[
            if (i > 0) const Divider(height: 24),
            _row(context, program),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, WorkoutProgram program) {
    final active = store.workout?.programId == program.id;
    final color = program.style.color;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => open(context, WorkoutDetailScreen(programId: program.id)),
            child: Row(
              children: [
                IconTile(icon: program.style.iconData, color: color, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(program.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        active
                            ? 'Séance en cours'
                            : program.id == store.recommendedProgram?.id
                            ? 'Conseillé · ${Format.duration(program.plannedMinutes)}'
                            : program.facts(store.weight),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: active ? color : AppColors.secondary, fontSize: 15),
                      ),
                      if (program.completedSets > 0) ...[
                        const SizedBox(height: 6),
                        ProgressLine(value: program.completionRate, color: color),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filled(
          tooltip: '${active ? 'Reprendre' : 'Commencer'} ${program.name}',
          style: IconButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            fixedSize: const Size.square(48),
          ),
          icon: const Icon(Icons.play_arrow, size: 28),
          onPressed: () => playWorkout(context, program.id),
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
