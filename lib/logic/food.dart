import 'profile.dart';

int _nextId = 0;

/// Identifiant unique sur l'appareil.
String newId() => '${DateTime.now().microsecondsSinceEpoch}-${_nextId++}';

/// Aliment de référence, valeurs pour 100 g (ou 100 ml).
class Food {
  const Food({required this.id, required this.name, this.brand, required this.per100g, this.servingGrams});

  final String id;
  final String name;
  final String? brand;
  final Nutrients per100g;
  final double? servingGrams;

  FoodItem item(double grams) =>
      FoodItem(id: newId(), name: name, brand: brand, nutrients: per100g.scaled(grams / 100), grams: grams);
}

/// Aliment mangé : valeurs pour la quantité `grams`.
class FoodItem {
  const FoodItem({required this.id, required this.name, this.brand, required this.nutrients, required this.grams});

  final String id;
  final String name;
  final String? brand;
  final Nutrients nutrients;
  final double grams;

  /// Retrouve l'aliment de référence, pour changer la quantité ou le reprendre plus tard.
  Food? get food => grams <= 0
      ? null
      : Food(
          id: 'recent-$name-${brand ?? ''}',
          name: name,
          brand: brand,
          per100g: nutrients.scaled(100 / grams),
          servingGrams: grams,
        );

  factory FoodItem.fromJson(Map<String, dynamic> json) {
    double number(String key) => (json[key] as num).toDouble();
    return FoodItem(
      id: json['id'] as String,
      name: json['name'] as String,
      brand: json['brand'] as String?,
      nutrients: Nutrients(
        calories: number('calories'),
        protein: number('protein'),
        carbs: number('carbs'),
        fat: number('fat'),
      ),
      grams: number('grams'),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (brand != null) 'brand': brand,
    'calories': nutrients.calories,
    'protein': nutrients.protein,
    'carbs': nutrients.carbs,
    'fat': nutrients.fat,
    'grams': grams,
  };
}

enum MealType {
  breakfast('Petit-déjeuner'),
  lunch('Déjeuner'),
  dinner('Dîner'),
  snack('Collation');

  const MealType(this.label);
  final String label;

  static MealType suggested(DateTime now) => switch (now.hour) {
    >= 4 && < 11 => breakfast,
    >= 11 && < 15 => lunch,
    >= 18 => dinner,
    _ => snack,
  };
}

class Meal {
  const Meal({required this.id, required this.type, required this.date, required this.items});

  final String id;
  final MealType type;
  final DateTime date;
  final List<FoodItem> items;

  Nutrients get nutrients => items.fold(const Nutrients(), (sum, item) => sum + item.nutrients);

  Meal withItems(List<FoodItem> items) => Meal(id: id, type: type, date: date, items: items);

  factory Meal.fromJson(Map<String, dynamic> json) => Meal(
    id: json['id'] as String,
    type: MealType.values[json['type'] as int],
    date: DateTime.parse(json['date'] as String),
    items: [for (final i in json['items'] as List) FoodItem.fromJson(i as Map<String, dynamic>)],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.index,
    'date': date.toIso8601String(),
    'items': [for (final i in items) i.toJson()],
  };
}
