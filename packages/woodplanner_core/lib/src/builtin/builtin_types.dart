import '../def/definition_parser.dart';
import '../def/project_type_def.dart';
import 'nachtschrank_json.dart';
import 'sideboard_json.dart';
import 'werkbank_json.dart';

/// Eingebaute Projekttypen, als Dart-Konstanten eingebettet (auch im Web verfügbar).
abstract final class BuiltinTypes {
  static const List<String> _fileIds = ['sideboard', 'nachtschrank', 'werkbank'];
  static const Map<String, String> _sources = {
    'sideboard': sideboardJson,
    'nachtschrank': nachtschrankJson,
    'werkbank': werkbankJson,
  };

  static final List<ProjectTypeDef> _all =
      List.unmodifiable([for (final id in _fileIds) _load(id)]);
  static final Set<String> _ids = {for (final d in _all) d.id};

  static List<ProjectTypeDef> get all => _all;
  static Set<String> get ids => _ids;

  static ProjectTypeDef? get(String id) {
    for (final d in _all) {
      if (d.id == id) return d;
    }
    return null;
  }

  static ProjectTypeDef _load(String id) {
    switch (DefinitionParser.parse(_sources[id]!)) {
      case ParseOk(def: final d):
        if (d.id != id) {
          throw StateError("Eingebaute Definition $id hat abweichende id '${d.id}'");
        }
        return d;
      case ParseFailed(errors: final e):
        throw StateError('Eingebaute Definition $id ungültig: $e');
    }
  }
}
