import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../logic/common_foods.dart';
import '../logic/food.dart';
import '../logic/open_food_facts.dart';
import '../logic/store.dart';
import 'components.dart';
import 'nutrition.dart' show FoodRow;
import 'theme.dart';

class AddFoodScreen extends StatefulWidget {
  const AddFoodScreen({super.key, required this.meal, this.source});

  final MealType meal;
  final OpenFoodFacts? source;

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _query = TextEditingController();
  late var _meal = widget.meal;
  Timer? _debounce;
  List<Food>? _results;
  String? _error;
  var _loading = false;

  String get _text => _query.text.trim();

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  /// L'attente évite d'envoyer une requête par lettre.
  void _onChanged() {
    _debounce?.cancel();
    setState(() {
      _error = null;
      _loading = _text.length >= 2;
      if (!_loading) _results = null;
    });
    if (_loading) _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final text = _text;
    List<Food>? results;
    String? error;
    try {
      results = await (widget.source ?? OpenFoodFacts.instance).search(text);
    } on SocketException {
      error = 'Pas de connexion. Les aliments courants restent disponibles.';
    } catch (e) {
      error = '$e'.contains('SocketException')
          ? 'Pas de connexion. Les aliments courants restent disponibles.'
          : 'Open Food Facts ne répond pas pour le moment.';
    }
    // Une réponse en retard ne doit pas remplacer celle d'une recherche plus récente.
    if (!mounted || text != _text) return;
    setState(() {
      _results = results;
      _error = error;
      _loading = false;
    });
  }

  void _choose(Food food) {
    final store = context.read<Store>();
    final navigator = Navigator.of(context);
    final search = ModalRoute.of(context)!;
    open(
      context,
      FoodQuantityScreen(
        food: food,
        grams: food.servingGrams ?? 100,
        action: 'Ajouter',
        onConfirm: (item) {
          store.addFood(_meal, item);
          // La recherche est retirée d'abord : un seul écran à animer.
          navigator
            ..removeRoute(search)
            ..pop();
        },
      ),
    );
  }

  Widget _foodSection(String title, List<Food> foods, {String? footer}) => Section(
    title: title,
    footer: footer,
    children: [
      for (final food in foods)
        FoodRow(
          name: food.name,
          detail: [?food.brand, 'pour 100 g'].join(' · '),
          calories: food.per100g.calories,
          onTap: () => _choose(food),
        ),
    ],
  );

  Widget _online() {
    const footer =
        "Données Open Food Facts, base collaborative sous licence ODbL. Vérifie l'étiquette en cas de doute.";
    final results = _results;
    if (_error == null && results != null && results.isNotEmpty) {
      return _foodSection('Produits en ligne', results, footer: footer);
    }
    return Section(
      title: 'Produits en ligne',
      footer: footer,
      children: [
        if (_error != null)
          ListTile(
            title: Text(_error!, style: const TextStyle(color: AppColors.secondary)),
            trailing: TextButton(onPressed: _onChanged, child: const Text('Réessayer')),
          )
        else if (_loading)
          const ListTile(
            leading: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
            title: Text('Recherche en cours…', style: TextStyle(color: AppColors.secondary)),
          )
        else
          ListTile(
            title: Text(
              results == null ? 'Continue à écrire pour chercher en ligne.' : 'Aucun produit trouvé pour « $_text ».',
              style: const TextStyle(color: AppColors.secondary),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final common = CommonFoods.matching(_text);
    final recent = context.read<Store>().recentFoods;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajouter un aliment'), backgroundColor: Colors.black),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SearchBar(
              controller: _query,
              hintText: 'Aliment, marque ou code-barres',
              elevation: const WidgetStatePropertyAll(0),
              leading: const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.search)),
              trailing: [
                if (_query.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _query.clear();
                      _onChanged();
                    },
                  ),
              ],
              onChanged: (_) => _onChanged(),
            ),
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                if (_text.isEmpty) ...[
                  Section(
                    children: [
                      ChoiceTile(
                        title: 'Repas',
                        value: _meal,
                        options: MealType.values,
                        label: (m) => m.label,
                        onChanged: (m) => setState(() => _meal = m),
                      ),
                    ],
                  ),
                  if (recent.isNotEmpty) _foodSection('Récents', recent),
                ],
                if (common.isNotEmpty) _foodSection('Aliments courants', common),
                if (_text.isNotEmpty) _online(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FoodQuantityScreen extends StatefulWidget {
  const FoodQuantityScreen({
    super.key,
    required this.food,
    required this.grams,
    required this.action,
    required this.onConfirm,
  });

  final Food food;
  final double grams;
  final String action;
  final ValueChanged<FoodItem> onConfirm;

  @override
  State<FoodQuantityScreen> createState() => _FoodQuantityScreenState();
}

class _FoodQuantityScreenState extends State<FoodQuantityScreen> {
  static const _range = (1.0, 3000.0);
  late double? _grams = widget.grams;

  @override
  Widget build(BuildContext context) {
    final grams = _grams;
    final valid = grams != null && grams >= _range.$1 && grams <= _range.$2;
    final values = widget.food.per100g.scaled(valid ? grams / 100 : 0);
    return Scaffold(
      appBar: AppBar(title: const Text('Quantité'), backgroundColor: Colors.black),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BottomButton(
          label: widget.action,
          onPressed: valid ? () => widget.onConfirm(widget.food.item(grams)) : null,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Section(
            children: [
              ListTile(
                title: Text(widget.food.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                subtitle: widget.food.brand == null ? null : Text(widget.food.brand!),
              ),
            ],
          ),
          Section(
            title: 'Quantité',
            children: [
              NumberField(
                title: 'Poids',
                unit: 'g',
                value: widget.grams,
                range: _range,
                action: TextInputAction.done,
                onChanged: (v) => setState(() => _grams = v),
              ),
            ],
          ),
          Section(
            title: 'Apports',
            children: [
              ValueTile(title: 'Calories', value: '${Format.whole(values.calories)} kcal', dot: AppColors.calories),
              ValueTile(title: 'Protéines', value: '${Format.decimal(values.protein)} g', dot: AppColors.protein),
              ValueTile(title: 'Glucides', value: '${Format.decimal(values.carbs)} g', dot: AppColors.carbs),
              ValueTile(title: 'Lipides', value: '${Format.decimal(values.fat)} g', dot: AppColors.fat),
            ],
          ),
        ],
      ),
    );
  }
}
