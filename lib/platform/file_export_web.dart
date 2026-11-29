import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Löst einen Browser-Download aus.
Future<void> exportTextFile(String fileName, String content) async {
  final blob = web.Blob(
    [Uint8List.fromList(utf8.encode(content)).toJS].toJS,
    web.BlobPropertyBag(type: 'application/json'),
  );
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body!.append(a);
  a.click();
  a.remove();
  // Manche Browser starten den Download erst asynchron; sofortiges
  // Freigeben der URL kann ihn abbrechen.
  unawaited(Future<void>.delayed(const Duration(seconds: 1),
      () => web.URL.revokeObjectURL(url)));
}
