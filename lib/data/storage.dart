import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Where [Store] keeps its JSON. Swapped for memory in tests.
abstract class Storage {
  /// Decodes the newest readable save, or returns null when there is none.
  Future<T?> read<T>(T Function(Map<String, dynamic> json) decode);
  Future<void> write(Map<String, Object?> json);
  Future<void> clear();
}

/// One JSON file in the app's private folder. The previous version is kept
/// alongside it, so a write cut short never costs more than the last change.
class FileStorage implements Storage {
  FileStorage([this._dir]);
  Directory? _dir;

  static const _main = 'hobbyist.json';
  static const _previous = 'hobbyist.previous.json';
  static const _next = 'hobbyist.next.json';

  Future<File> _file(String name) async {
    final dir = _dir ??= await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return File('${dir.path}/$name');
  }

  @override
  Future<T?> read<T>(T Function(Map<String, dynamic> json) decode) async {
    for (final name in const [_main, _previous]) {
      final file = await _file(name);
      if (!await file.exists()) continue;
      try {
        final json = jsonDecode(await file.readAsString());
        return decode(json as Map<String, dynamic>);
      } on Object {
        // Set the unreadable file aside rather than overwrite it.
        await file.rename('${file.path}.damaged');
      }
    }
    return null;
  }

  @override
  Future<void> clear() async {
    for (final name in const [_main, _previous, _next]) {
      for (final path in [name, '$name.damaged']) {
        final file = await _file(path);
        if (await file.exists()) await file.delete();
      }
    }
  }

  @override
  Future<void> write(Map<String, Object?> json) async {
    final next = await _file(_next);
    final main = await _file(_main);
    final previous = await _file(_previous);
    await next.writeAsString(jsonEncode(json), flush: true);
    if (await main.exists()) await main.rename(previous.path);
    await next.rename(main.path);
  }
}
