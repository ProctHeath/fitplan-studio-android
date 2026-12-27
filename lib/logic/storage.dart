import 'dart:convert';
import 'dart:io';

/// Sauvegarde locale : un fichier JSON par type de données.
class Storage {
  Storage(this.directory);

  final Directory directory;
  Future<void> _pending = Future.value();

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
  Future<void> write(String name, Object? json) {
    final text = jsonEncode(json);
    return _enqueue(() async {
      final temporary = File('${directory.path}/$name.tmp');
      await temporary.writeAsString(text, flush: true);
      await temporary.rename(_file(name).path);
    });
  }

  Future<void> delete(String name) => _enqueue(() async {
    final file = _file(name);
    if (await file.exists()) await file.delete();
  });

  Future<void> _enqueue(Future<void> Function() action) => _pending = _pending.catchError((_) {}).then((_) => action());

  /// Attend la fin des écritures en cours.
  Future<void> flush() => _pending.catchError((_) {});
}
