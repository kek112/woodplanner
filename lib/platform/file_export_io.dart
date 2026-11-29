import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Schreibt die Datei ins Temp-Verzeichnis und teilt sie über das System.
Future<void> exportTextFile(String fileName, String content) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, fileName));
  await file.writeAsBytes(utf8.encode(content));
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
}
