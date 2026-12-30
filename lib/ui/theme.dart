import 'package:flutter/material.dart';

import '../logic/food.dart';
import '../logic/workout.dart';

/// Mêmes couleurs que la version iOS.
abstract final class AppColors {
  static const blue = Color(0xFF0A84FF);
  static const card = Color(0xFF1C1C1E);
  static const raised = Color(0xFF2C2C2E);
  static const secondary = Color(0xFF9A9AA1);
  static const divider = Color(0xFF38383A);

  static const calories = Color(0xFFFF375F);
  static const protein = Color(0xFF64D2FF);
  static const carbs = Color(0xFFFFD60A);
  static const fat = Color(0xFFBF5AF2);
  static const workouts = Color(0xFF30D158);
  static const burned = Color(0xFFFF9F0A);
  static const indigo = Color(0xFF6E6BF2);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.blue, brightness: Brightness.dark).copyWith(
    primary: AppColors.blue,
    onPrimary: Colors.white,
    surface: Colors.black,
    surfaceContainerLowest: Colors.black,
    surfaceContainerLow: AppColors.card,
    surfaceContainer: AppColors.card,
    surfaceContainerHigh: AppColors.raised,
    surfaceContainerHighest: AppColors.raised,
    onSurface: Colors.white,
    onSurfaceVariant: AppColors.secondary,
    outlineVariant: AppColors.divider,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.black,
    appBarTheme: const AppBarThemeData(scrolledUnderElevation: 0),
    dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 0.6, space: 0.6),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: AppColors.blue.withValues(alpha: 0.22),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(color: states.contains(WidgetState.selected) ? AppColors.blue : Colors.white),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: states.contains(WidgetState.selected) ? AppColors.blue : Colors.white,
        ),
      ),
    ),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 18)),
  );
}

extension TintStyle on ProgramTint {
  Color get color => switch (this) {
    ProgramTint.teal => const Color(0xFF0094A8),
    ProgramTint.blue => AppColors.blue,
    ProgramTint.indigo => AppColors.indigo,
    ProgramTint.purple => AppColors.fat,
    ProgramTint.pink => AppColors.calories,
    ProgramTint.red => const Color(0xFFC72929),
    ProgramTint.orange => AppColors.burned,
    ProgramTint.green => AppColors.workouts,
    ProgramTint.brown => const Color(0xFFAC8E68),
    ProgramTint.gray => const Color(0xFF8E8E93),
  };

  String get label => switch (this) {
    ProgramTint.teal => 'Turquoise',
    ProgramTint.blue => 'Bleu',
    ProgramTint.indigo => 'Indigo',
    ProgramTint.purple => 'Violet',
    ProgramTint.pink => 'Rose',
    ProgramTint.red => 'Rouge',
    ProgramTint.orange => 'Orange',
    ProgramTint.green => 'Vert',
    ProgramTint.brown => 'Marron',
    ProgramTint.gray => 'Gris',
  };
}

extension IconStyle on ProgramIcon {
  IconData get data => switch (this) {
    ProgramIcon.sliders => Icons.tune,
    ProgramIcon.dumbbell => Icons.fitness_center,
    ProgramIcon.strength => Icons.sports_gymnastics,
    ProgramIcon.core => Icons.accessibility_new,
    ProgramIcon.yoga => Icons.self_improvement,
    ProgramIcon.run => Icons.directions_run,
    ProgramIcon.walk => Icons.directions_walk,
    ProgramIcon.bike => Icons.directions_bike,
    ProgramIcon.swim => Icons.pool,
    ProgramIcon.stairs => Icons.stairs,
    ProgramIcon.boxing => Icons.sports_mma,
    ProgramIcon.flame => Icons.local_fire_department,
    ProgramIcon.bolt => Icons.bolt,
    ProgramIcon.heart => Icons.favorite,
    ProgramIcon.star => Icons.star,
    ProgramIcon.trophy => Icons.emoji_events,
    ProgramIcon.mountain => Icons.terrain,
    ProgramIcon.timer => Icons.timer,
    ProgramIcon.up => Icons.arrow_upward,
    ProgramIcon.down => Icons.arrow_downward,
  };

  String get label => switch (this) {
    ProgramIcon.sliders => 'Réglages',
    ProgramIcon.dumbbell => 'Haltère',
    ProgramIcon.strength => 'Renforcement',
    ProgramIcon.core => 'Abdos',
    ProgramIcon.yoga => 'Yoga',
    ProgramIcon.run => 'Course',
    ProgramIcon.walk => 'Marche',
    ProgramIcon.bike => 'Vélo',
    ProgramIcon.swim => 'Natation',
    ProgramIcon.stairs => 'Escaliers',
    ProgramIcon.boxing => 'Boxe',
    ProgramIcon.flame => 'Flamme',
    ProgramIcon.bolt => 'Éclair',
    ProgramIcon.heart => 'Cœur',
    ProgramIcon.star => 'Étoile',
    ProgramIcon.trophy => 'Trophée',
    ProgramIcon.mountain => 'Montagne',
    ProgramIcon.timer => 'Chrono',
    ProgramIcon.up => 'Flèche vers le haut',
    ProgramIcon.down => 'Flèche vers le bas',
  };
}

extension ProgramStyleColors on ProgramStyle {
  IconData get iconData => icon.data;
  Color get color => tint.color;

  /// Le repos doit toujours se distinguer de l'effort.
  Color get restColor => tint == ProgramTint.orange ? AppColors.blue : AppColors.burned;
}

extension MealStyle on MealType {
  IconData get icon => switch (this) {
    MealType.breakfast => Icons.wb_twilight,
    MealType.lunch => Icons.wb_sunny,
    MealType.dinner => Icons.nightlight_round,
    MealType.snack => Icons.eco,
  };

  Color get color => switch (this) {
    MealType.breakfast => AppColors.burned,
    MealType.lunch => AppColors.carbs,
    MealType.dinner => AppColors.indigo,
    MealType.snack => AppColors.workouts,
  };
}
