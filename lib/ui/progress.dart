import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/store.dart';
import 'components.dart';
import 'session_detail.dart';
import 'theme.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.store});

  final Store store;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  var _isWeek = true;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final stats = store.stats;
    final days = _isWeek ? stats.week : stats.month;
    final summary = _isWeek ? stats.weekSummary : stats.monthSummary;
    final logged = [
      for (final d in days)
        if (d.consumed > 0) d.consumed,
    ];
    final average = logged.isEmpty ? 0.0 : logged.reduce((a, b) => a + b) / logged.length;
    final target = store.plan?.target.calories;
    return LargeTitlePage(
      title: 'Progrès',
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Semaine')),
            ButtonSegment(value: false, label: Text('30 jours')),
          ],
          selected: {_isWeek},
          onSelectionChanged: (s) => setState(() => _isWeek = s.first),
        ),
        const SizedBox(height: 16),
        AppCard(
          title: 'Calories dépensées',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Metric(
                      label: 'Total',
                      value: Format.whole(summary.burned),
                      unit: 'kcal',
                      color: AppColors.burned,
                    ),
                  ),
                  Expanded(
                    child: Metric(label: 'Séances', value: '${summary.sessions}', color: AppColors.workouts),
                  ),
                  Expanded(
                    child: Metric(label: 'Durée', value: Format.duration(summary.minutes)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 170,
                child: DayChart(days: days, value: (d) => d.burned.toDouble(), color: AppColors.burned),
              ),
            ],
          ),
        ),
        AppCard(
          title: 'Calories mangées',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Metric(
                      label: 'Moyenne par jour noté',
                      value: Format.whole(average),
                      unit: 'kcal',
                      color: AppColors.calories,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Metric(label: 'Objectif', value: Format.whole(target ?? 0), unit: 'kcal'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 170,
                child: DayChart(days: days, value: (d) => d.consumed, color: AppColors.calories, target: target),
              ),
            ],
          ),
        ),
        AppCard(
          title: 'Depuis le début',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Metric(
                      label: 'Séances',
                      value: Format.whole(stats.allTime.sessions),
                      color: AppColors.workouts,
                    ),
                  ),
                  Expanded(
                    child: Metric(
                      label: 'Dépensé',
                      value: Format.whole(stats.allTime.burned),
                      unit: 'kcal',
                      color: AppColors.burned,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Metric(label: 'Temps total', value: Format.duration(stats.allTime.minutes)),
                  ),
                  Expanded(
                    child: Metric(label: 'Plus longue série', value: Format.count(stats.allTime.bestStreak, 'jour')),
                  ),
                ],
              ),
            ],
          ),
        ),
        Section(
          children: [
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Toutes les séances'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${store.sessions.length}', style: const TextStyle(fontSize: 16, color: AppColors.secondary)),
                  const Icon(Icons.chevron_right),
                ],
              ),
              onTap: () => open(context, const SessionHistoryScreen()),
            ),
          ],
        ),
      ],
    );
  }
}

class SessionHistoryScreen extends StatelessWidget {
  const SessionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return Scaffold(
      appBar: AppBar(title: const Text('Séances'), backgroundColor: Colors.black),
      body: store.sessions.isEmpty
          ? const Center(
              child: Text(
                'Aucune séance.\nTermine un programme pour la voir ici.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.secondary, fontSize: 16),
              ),
            )
          : ListView.separated(
              itemCount: store.sessions.length,
              separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
              itemBuilder: (_, i) {
                final session = store.sessions[i];
                return DeletableRow(
                  id: session.id,
                  onDelete: () => store.deleteSession(session.id),
                  child: InkWell(
                    onTap: () => open(context, SessionDetailScreen(session: session)),
                    child: SessionRow(
                      session: session,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
