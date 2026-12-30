import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

/// Sauvegarde locale : un fichier JSON par type de données.
class Storage {
  Storage(this.directory);

  final Directory directory;
  Future<void> _pending = Future.value();
  final _versions = <String, int>{};

  File _file(String name) => File('${directory.path}/$name.json');

  Future<Object?> read(String name) async {
    final file = _file(name);
    if (!await file.exists()) return null;
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      await setAside(name);
      return null;
    }
  }

  bool has(String name) => _file(name).existsSync();

  /// Met de côté un fichier illisible au lieu de l'écraser.
  Future<void> setAside(String name) async {
    final file = _file(name);
    if (await file.exists()) await file.rename('${directory.path}/$name-illisible.json');
  }

  /// Les écritures se suivent dans l'ordre. Passer par un fichier temporaire
  /// évite de perdre les données si l'app est coupée en pleine écriture.
  Future<void> write(String name, Object? json) => _write(name, () => jsonEncode(json));

  /// Pour une longue liste : la convertir en texte figerait l'écran, c'est donc fait à côté.
  /// La liste ne doit plus changer ensuite.
  Future<void> writeList<T>(String name, List<T> items, Object? Function(T) toJson) =>
      _write(name, () => _encode(items, toJson));

  /// Fonction à part : la tâche ne doit emporter que la liste.
  static Future<String> _encode<T>(List<T> items, Object? Function(T) toJson) =>
      Isolate.run(() => jsonEncode([for (final item in items) toJson(item)]));

  Future<void> _write(String name, FutureOr<String> Function() encode) {
    final version = _versions[name] = (_versions[name] ?? 0) + 1;
    return _enqueue(() async {
      // Une version plus récente attend déjà : inutile d'écrire celle-ci.
      if (_versions[name] != version) return;
      final text = await encode();
      final temporary = File('${directory.path}/$name.tmp');
      await temporary.writeAsString(text, flush: true);
      await temporary.rename(_file(name).path);
    });
  }

  Future<void> delete(String name) {
    _versions[name] = (_versions[name] ?? 0) + 1;
    return _enqueue(() async {
      final file = _file(name);
      if (await file.exists()) await file.delete();
    });
  }

  Future<void> _enqueue(Future<void> Function() action) => _pending = _pending.catchError((_) {}).then((_) => action());

  /// Attend la fin des écritures en cours.
  Future<void> flush() => _pending.catchError((_) {});
}
