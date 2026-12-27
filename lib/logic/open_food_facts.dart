import 'dart:convert';

import 'package:http/http.dart' as http;

import 'common_foods.dart';
import 'food.dart';
import 'profile.dart';

/// Recherche dans Open Food Facts, base collaborative et gratuite (licence ODbL).
/// Seul le texte recherché est envoyé, jamais le profil.
class OpenFoodFacts {
  OpenFoodFacts({http.Client? client}) : _client = client ?? http.Client();

  static OpenFoodFacts instance = OpenFoodFacts();

  static const _fields = 'code,product_name,product_name_fr,brands,serving_quantity,nutriments';
  static const _headers = {'User-Agent': 'FitPlanStudio/2.0.0 (Android)'};

  final http.Client _client;
  final _cache = <String, List<Food>>{};

  /// Texte libre, ou code-barres de 8 à 14 chiffres.
  Future<List<Food>> search(String text) async {
    final words = text.toLowerCase().split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)).where((w) => w.isNotEmpty);
    final query = words.join(' ');
    if (query.length < 2) return const [];
    final cached = _cache[query];
    if (cached != null) return cached;

    final List<Food> foods;
    if (RegExp(r'^\d{8,14}$').hasMatch(query)) {
      foods = await _product(query);
    } else {
      final french = await _products('$query countries:"en:france"');
      foods = ranked(french.isEmpty ? await _products(query) : french, searchWords(query));
    }
    if (_cache.length > 100) _cache.clear();
    return _cache[query] = foods;
  }

  Future<List<Food>> _products(String query) async {
    final json = await _get(
      Uri.https('search.openfoodfacts.org', '/search', {
        'q': query,
        'langs': 'fr',
        'sort_by': '-unique_scans_n',
        'page_size': '50',
        'fields': _fields,
      }),
    );
    return [for (final hit in json?['hits'] as List? ?? const []) ?parseProduct(hit)];
  }

  Future<List<Food>> _product(String barcode) async {
    final json = await _get(Uri.https('world.openfoodfacts.org', '/api/v2/product/$barcode.json', {'fields': _fields}));
    return [?parseProduct(json?['product'])];
  }

  Future<Map<String, dynamic>?> _get(Uri uri) async {
    final response = await _client.get(uri, headers: _headers).timeout(const Duration(seconds: 12));
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) throw http.ClientException('Réponse ${response.statusCode}', uri);
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  /// `null` si la fiche est incomplète ou peu plausible : elle fausserait les totaux.
  static Food? parseProduct(Object? json) {
    if (json is! Map) return null;
    final code = json['code'];
    final nutriments = json['nutriments'];
    final name = [
      json['product_name_fr'],
      json['product_name'],
    ].whereType<String>().map((n) => n.trim()).where((n) => n.isNotEmpty).firstOrNull;
    if (code is! String || nutriments is! Map || name == null) return null;

    // Nombre fourni tantôt en nombre, tantôt en texte.
    double? number(Object? value) => switch (value) {
      num n => n.toDouble(),
      String s => double.tryParse(s),
      _ => null,
    };
    final kilojoules = number(nutriments['energy-kj_100g']);
    final calories = number(nutriments['energy-kcal_100g']) ?? (kilojoules == null ? null : kilojoules / 4.184);
    final protein = number(nutriments['proteins_100g']);
    final carbs = number(nutriments['carbohydrates_100g']);
    final fat = number(nutriments['fat_100g']);
    if (calories == null || protein == null || carbs == null || fat == null) return null;
    final total = protein + carbs + fat;
    if (calories < 0 || calories > 900 || [protein, carbs, fat].any((v) => v < 0 || v > 100) || total > 105) {
      return null;
    }
    if (calories == 0 && total >= 1) return null;

    // La recherche renvoie un tableau, la fiche produit un texte séparé par des virgules.
    final brands = json['brands'];
    var brand =
        (brands is List
                ? brands.whereType<String>().firstOrNull
                : brands is String
                ? brands.split(',').first
                : null)
            ?.replaceAll('xx:', '')
            .trim();
    if (brand != null && brand.isNotEmpty && brand == brand.toLowerCase()) {
      brand = brand.split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
    }
    final serving = number(json['serving_quantity']);
    return Food(
      id: 'off-$code',
      name: name,
      brand: brand == null || brand.isEmpty ? null : brand,
      per100g: Nutrients(calories: calories, protein: protein, carbs: carbs, fat: fat),
      servingGrams: serving != null && serving >= 1 && serving <= 1000 ? serving : null,
    );
  }

  /// Les produits dont le nom contient tous les mots passent devant ;
  /// l'ordre de popularité est gardé dans chaque groupe.
  static List<Food> ranked(List<Food> foods, List<String> words) {
    final seen = <String>{};
    final exact = <Food>[];
    final partial = <Food>[];
    for (final food in foods) {
      final label = searchKey('${food.name} ${food.brand ?? ''}');
      if (!seen.add('$label|${food.per100g.calories.toInt()}')) continue;
      (words.every(label.contains) ? exact : partial).add(food);
    }
    return [...exact, ...partial];
  }
}
