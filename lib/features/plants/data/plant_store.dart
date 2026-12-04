import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/plant.dart';

/// The account-scoped file layout used by laboratory 5.
class FilePlantStore {
  FilePlantStore({this.root});
  final Directory? root;

  Future<Directory> _directory(String uid) async {
    final base = root ?? await getApplicationDocumentsDirectory();
    final key = base64Url.encode(utf8.encode(uid)).replaceAll('=', '');
    return Directory('${base.path}/sprout/$key');
  }

  Future<PlantData> load(String uid) async {
    final file = File('${(await _directory(uid)).path}/plants.json');
    if (!await file.exists()) return const PlantData();
    return PlantData.fromJson(
      jsonDecode(await file.readAsString()) as Map<String, dynamic>,
    );
  }

  Future<void> save(String uid, PlantData data) async {
    await _replace(uid, 'plants.json', jsonEncode(data.toJson()));
  }

  Future<void> _replace(String uid, String name, String value) async {
    final dir = await (await _directory(uid)).create(recursive: true);
    final file = File('${dir.path}/$name.tmp');
    await file.writeAsString(value, flush: true);
    await file.rename('${dir.path}/$name');
  }

  Future<String?> migrationReceipt(String uid) async {
    final file = File('${(await _directory(uid)).path}/cloud-migration.txt');
    return await file.exists() ? file.readAsString() : null;
  }

  Future<void> recordMigration(String uid, String marker) =>
      _replace(uid, 'cloud-migration.txt', marker);

  Future<String> photoPath(String uid, String name) async {
    if (name.isEmpty || name == '.' || name == '..' || name.contains('/')) {
      throw const FormatException('Invalid legacy photo name.');
    }
    return '${(await _directory(uid)).path}/photos/$name';
  }

  Future<void> removeMigratedFiles(String uid) async {
    final dir = await _directory(uid);
    for (final name in ['plants.json', 'plants.json.tmp']) {
      final file = File('${dir.path}/$name');
      if (await file.exists()) await file.delete();
    }
    final photos = Directory('${dir.path}/photos');
    if (await photos.exists()) await photos.delete(recursive: true);
    for (final name in ['cloud-migration.txt.tmp', 'cloud-migration.txt']) {
      final file = File('${dir.path}/$name');
      if (await file.exists()) await file.delete();
    }
  }
}
