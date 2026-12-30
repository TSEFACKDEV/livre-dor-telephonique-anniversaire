import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persistance du livre d'or : un fichier JSON + un dossier d'audios.
abstract class StorageAdapter {
  Future<String?> readBookJson();
  Future<void> writeBookJson(String json);
  Future<String> audioDirectory();
  Future<void> deleteAudio(String fileName);
}

class FileStorage implements StorageAdapter {
  FileStorage();

  Directory? _docs;

  Future<Directory> _docsDir() async {
    return _docs ??= await getApplicationDocumentsDirectory();
  }

  Future<File> _bookFile() async {
    final dir = await _docsDir();
    return File(p.join(dir.path, 'souffle_book.json'));
  }

  @override
  Future<String?> readBookJson() async {
    final file = await _bookFile();
    if (!await file.exists()) return null;
    try {
      return await file.readAsString();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> writeBookJson(String json) async {
    final file = await _bookFile();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await tmp.rename(file.path);
  }

  @override
  Future<String> audioDirectory() async {
    final dir = await _docsDir();
    final audio = Directory(p.join(dir.path, 'audio'));
    if (!await audio.exists()) {
      await audio.create(recursive: true);
    }
    return audio.path;
  }

  @override
  Future<void> deleteAudio(String fileName) async {
    try {
      final dir = await audioDirectory();
      final file = File(p.join(dir, fileName));
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Un fichier audio déjà absent ne doit jamais bloquer l'utilisateur.
    }
  }
}

/// Stockage volatil pour les tests et les aperçus.
class MemoryStorage implements StorageAdapter {
  String? _json;
  final List<String> deletedAudio = [];

  @override
  Future<String?> readBookJson() async => _json;

  @override
  Future<void> writeBookJson(String json) async => _json = json;

  @override
  Future<String> audioDirectory() async => Directory.systemTemp.path;

  @override
  Future<void> deleteAudio(String fileName) async => deletedAudio.add(fileName);
}
