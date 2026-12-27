import 'food.dart';
import 'workout.dart';

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Passe par le calendrier et non par 24 h : juste même au changement d'heure.
DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

class DayTotal {
  DayTotal(this.date);

  final DateTime date;
  int burned = 0;
  double consumed = 0;
  int sessions = 0;
  int minutes = 0;
}

class StatsSummary {
  int sessions = 0;
  int minutes = 0;
  int burned = 0;
  int bestStreak = 0;
}

/// Statistiques calculées une seule fois à chaque changement de données,
/// et non à chaque affichage.
class FitnessStats {
  FitnessStats({List<WorkoutSession> sessions = const [], List<Meal> meals = const [], required DateTime today}) {
    final days = <DateTime, DayTotal>{};
    DayTotal at(DateTime date) => days.putIfAbsent(dayOf(date), () => DayTotal(dayOf(date)));
    for (final s in sessions) {
      at(s.date)
        ..burned += s.caloriesBurned
        ..minutes += s.durationMinutes
        ..sessions += 1;
    }
    for (final m in meals) {
      at(m.date).consumed += m.nutrients.calories;
    }

    final start = dayOf(today);
    List<DayTotal> range(DateTime first, int count) => [
      for (var i = 0; i < count; i++) days[addDays(first, i)] ?? DayTotal(addDays(first, i)),
    ];

    week = range(addDays(start, 1 - start.weekday), 7);
    month = range(addDays(start, -29), 30);
    weekSummary = _summary(week);
    monthSummary = _summary(month);
    allTime = _summary(days.values.toList()..sort((a, b) => a.date.compareTo(b.date)));

    // La série en cours tient encore si la séance du jour n'est pas faite.
    var day = (days[start]?.sessions ?? 0) > 0 ? start : addDays(start, -1);
    while ((days[day]?.sessions ?? 0) > 0) {
      currentStreak++;
      day = addDays(day, -1);
    }
  }

  late final List<DayTotal> week;
  late final List<DayTotal> month;
  late final StatsSummary weekSummary;
  late final StatsSummary monthSummary;
  late final StatsSummary allTime;
  int currentStreak = 0;

  static StatsSummary _summary(List<DayTotal> days) {
    final result = StatsSummary();
    var streak = 0;
    DateTime? previous;
    for (final day in days.where((d) => d.sessions > 0)) {
      result
        ..sessions += day.sessions
        ..minutes += day.minutes
        ..burned += day.burned;
      streak = previous != null && addDays(previous, 1) == day.date ? streak + 1 : 1;
      if (streak > result.bestStreak) result.bestStreak = streak;
      previous = day.date;
    }
    return result;
  }
}
