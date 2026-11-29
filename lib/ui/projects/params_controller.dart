import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import '../../data/project_store.dart';
import 'mm_input.dart';

/// Projekt konnte nicht geladen werden; [result] sagt, warum.
class ProjectLoadError implements Exception {
  final ProjectLoad result;
  const ProjectLoadError(this.result);
  bool get typeMissing => result is ProjectTypeMissing;
  @override
  String toString() => typeMissing ? 'Projekttyp fehlt' : 'Projekt nicht gefunden';
}

class ParamsController extends ChangeNotifier {
  static const _debounce = Duration(milliseconds: 300);

  final ProjectStore store;
  final int projectId;

  bool isLoaded = false;
  late ProjectTypeDef def;
  late ProjectInput input;
  late CalcResult result;
  late AssemblyResult assembly;
  final Map<String, String> texts = {};
  final Map<String, String> fieldErrors = {};

  Timer? _timer;
  bool _disposed = false;
  bool _dirty = false;

  ParamsController(this.store, this.projectId);

  /// Wirft [ProjectLoadError], wenn Projekt oder Typ fehlen.
  Future<void> load() async {
    final r = await store.load(projectId);
    final ProjectLoaded ok;
    switch (r) {
      case ProjectLoaded():
        ok = r;
      case ProjectMissing() || ProjectTypeMissing():
        throw ProjectLoadError(r);
    }
    def = ok.def;
    input = ok.input;
    texts.clear();
    for (final p in def.parameters) {
      final v = input.values[p.key];
      if (v is NumValue && (p is LengthParam || p is IntParam)) {
        texts[p.key] = '${v.value}';
      } else if (v is MatValue && v.materialId == null) {
        texts[p.key] = '${v.customMm ?? ''}';
      }
    }
    _recalc();
    isLoaded = true;
    if (!_disposed) notifyListeners();
  }

  ParamDef _param(String key) => def.parameters.firstWhere((p) => p.key == key);

  void onText(String key, String text) {
    texts[key] = text;
    final p = _param(key);
    final n = parseMm(text);
    String? error;
    var ok = false;
    switch (p) {
      case LengthParam():
        if (n == null) {
          error = 'Bitte ganze Millimeter eingeben';
        } else {
          ok = true;
        }
      case IntParam():
        if (n == null) {
          error = 'Bitte eine ganze Zahl eingeben';
        } else {
          ok = true;
        }
      case MaterialParam():
        if (n == null || n < 1) {
          error = 'Bitte ganze Millimeter eingeben';
        } else {
          ok = true;
        }
      case BoolParam() || ChoiceParam():
        return;
    }
    if (!ok) {
      fieldErrors[key] = error!;
      notifyListeners();
      return;
    }
    fieldErrors.remove(key);
    if (p is MaterialParam) {
      _set(key, MatValue(null, n, p.kind));
    } else {
      _set(key, NumValue(n!));
    }
  }

  /// Schalter und Auswahl.
  void onNumber(String key, int value) => _set(key, NumValue(value));

  void onMaterial(String key, MatValue v) {
    fieldErrors.remove(key);
    if (v.materialId == null) texts[key] = '${v.customMm ?? ''}';
    _set(key, v);
  }

  void onJoinType(String id) {
    input = input.copyWith(joinType: id);
    _changed();
  }

  void _set(String key, ParamValue v) {
    input = input.copyWith(values: {...input.values, key: v});
    _changed();
  }

  void _changed() {
    _recalc();
    _dirty = true;
    _timer?.cancel();
    _timer = Timer(_debounce, _flush);
    notifyListeners();
  }

  void _recalc() {
    final run = Calculator.calculateRun(def, input);
    result = run.result;
    assembly = Assembly.layoutFromRun(def, run);
  }

  void _flush() {
    _timer?.cancel();
    _timer = null;
    if (!_dirty) return;
    _dirty = false;
    unawaited(store.update(projectId, input).catchError((Object _) {}));
  }

  @override
  void dispose() {
    _disposed = true;
    _flush();
    super.dispose();
  }
}
