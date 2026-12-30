import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/food.dart';
import '../logic/profile.dart';
import '../logic/store.dart';
import 'add_food.dart';
import 'components.dart';
import 'theme.dart';

class NutritionScreen extends StatelessWidget {
  const NutritionScreen({super.key, required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    final target = store.plan?.target;
    return LargeTitlePage(
      title: 'Nutrition',
      actions: [
        IconButton(
          tooltip: 'Ajouter un aliment',
          iconSize: 28,
          icon: const Icon(Icons.add),
          onPressed: () => open(context, AddFoodScreen(meal: MealType.suggested(DateTime.now()))),
        ),
        const SizedBox(width: 8),
      ],
      children: [
        if (target != null)
          AppCard(
            child: _DaySummary(eaten: store.todayNutrients, target: target),
          ),
        for (final type in MealType.values) _MealSection(type: type, meal: store.todayMeals[type]),
      ],
    );
  }
}

class _MealSection extends StatelessWidget {
  const _MealSection({required this.type, required this.meal});

  final MealType type;
  final Meal? meal;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final items = meal?.items ?? const <FoodItem>[];
    return Section(
      header: Row(
        children: [
          Icon(type.icon, color: type.color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(type.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ),
          if (meal != null)
            Text(
              '${Format.whole(meal!.nutrients.calories)} kcal',
              style: const TextStyle(color: AppColors.secondary, fontSize: 16, fontWeight: FontWeight.w600),
            ),
        ],
      ),
      children: [
        for (final item in items)
          DeletableRow(
            id: item.id,
            onDelete: () => store.removeFood(type, item.id),
            child: FoodRow(
              name: item.name,
              detail: [?item.brand, '${Format.whole(item.grams)} g'].join(' · '),
              calories: item.nutrients.calories,
              onTap: () {
                final food = item.food;
                if (food == null) return;
                open(
                  context,
                  FoodQuantityScreen(
                    food: food,
                    grams: item.grams,
                    action: 'Enregistrer',
                    onConfirm: (updated) {
                      store.replaceFood(type, item.id, updated);
                      Navigator.pop(context);
                    },
                  ),
                );
              },
            ),
          ),
        ListTile(
          leading: const Icon(Icons.add, color: AppColors.blue),
          title: const Text('Ajouter un aliment', style: TextStyle(color: AppColors.blue)),
          onTap: () => open(context, AddFoodScreen(meal: type)),
        ),
      ],
    );
  }
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.eaten, required this.target});

  final Nutrients eaten;
  final Nutrients target;

  @override
  Widget build(BuildContext context) {
    final left = target.calories - eaten.calories;
    return Column(
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 128,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Ring(progress: eaten.calories / target.calories, color: AppColors.calories, width: 15),
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: FittedBox(
                      child: Column(
                        children: [
                          Text(
                            Format.whole(left.abs()),
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            left >= 0 ? 'restantes' : 'en trop',
                            style: const TextStyle(color: AppColors.secondary, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 22),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Metric(label: 'Mangé', value: Format.whole(eaten.calories), unit: 'kcal', color: AppColors.calories),
                  const SizedBox(height: 12),
                  Metric(label: 'Objectif', value: Format.whole(target.calories), unit: 'kcal'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            for (final (i, (label, value, goal, color)) in [
              ('Protéines', eaten.protein, target.protein, AppColors.protein),
              ('Glucides', eaten.carbs, target.carbs, AppColors.carbs),
              ('Lipides', eaten.fat, target.fat, AppColors.fat),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 16),
              Expanded(
                child: MacroBar(label: label, value: value, target: goal, color: color),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class FoodRow extends StatelessWidget {
  const FoodRow({super.key, required this.name, required this.detail, required this.calories, required this.onTap});

  final String name;
  final String detail;
  final double calories;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: Text('${Format.whole(calories)} kcal', style: const TextStyle(fontSize: 15, color: AppColors.secondary)),
  );
}
