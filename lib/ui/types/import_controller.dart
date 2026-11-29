import 'package:flutter/foundation.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import '../../data/type_store.dart';

class ImportController extends ChangeNotifier {
  final TypeStore store;
  String text = '';
  ValidationReport? report;
  CalcResult? preview;
  bool saved = false;
  String? replaceInfo;

  ImportController(this.store);

  void setText(String value) {
    text = value;
    report = null;
    preview = null;
    replaceInfo = null;
    saved = false;
    notifyListeners();
  }

  /// Prüft den aktuellen Text. Ändert sich der Text, während die Prüfung
  /// läuft, wird das Ergebnis verworfen.
  Future<void> validate() async {
    final input = text;
    final r = Validator.validate(input, reservedIds: BuiltinTypes.ids);
    final def = r.def;
    CalcResult? pv;
    String? info;
    if (r.canSave && def != null) {
      pv = Calculator.calculate(def, defaults(def));
      final existing = await store.get(def.id);
      if (existing != null && !existing.builtin) {
        final notNewer = def.version <= existing.def.version;
        info = 'Ersetzt Version ${existing.def.version} durch Version ${def.version}'
            '${notNewer ? ' (nicht neuer!)' : ''}';
      }
    }
    if (text != input) return;
    report = r;
    preview = pv;
    replaceInfo = info;
    saved = false;
    notifyListeners();
  }

  Future<bool> confirmAndSave() async {
    final r = report;
    if (r == null || !r.canSave) return false;
    await store.save(r);
    saved = true;
    notifyListeners();
    return true;
  }

  String aiFeedback() => report?.toAiFeedback() ?? '';
}
