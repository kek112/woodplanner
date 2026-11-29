import '../calc/assembly.dart';
import '../calc/calc_result.dart';
import '../calc/calculator.dart';
import '../calc/param_values.dart';
import '../def/definition_parser.dart';
import '../def/json_extract.dart';
import '../def/project_type_def.dart';
import '../def/static_checks.dart';

/// Abweichung zwischen Beispiel und Rechnung; ein Feld null = fehlt bzw. zusätzlich.
final class PartDiff {
  final String name;
  final ExpectedPart? expected;
  final PartLine? actual;
  const PartDiff(this.name, this.expected, this.actual);
}

final class ValidationReport {
  final ProjectTypeDef? def;
  final List<DefError> errors;
  final List<String> warnings;
  final List<PartDiff> exampleDiffs;
  final bool exampleMissing;
  const ValidationReport(
      this.def, this.errors, this.warnings, this.exampleDiffs, this.exampleMissing);

  bool get canSave => errors.isEmpty;
  bool get needsConfirmation => exampleMissing || exampleDiffs.isNotEmpty;

  String toAiFeedback() {
    final b = StringBuffer(
        'Die App hat beim Prüfen deiner Definition folgende Probleme gefunden. Bitte korrigiere sie und gib die komplette Definition erneut als einen JSON-Codeblock aus:');
    for (final e in errors) {
      b.write('\n- ${e.path}: ${e.message}');
    }
    for (final w in warnings) {
      b.write('\n- Warnung: $w');
    }
    for (final d in exampleDiffs) {
      final ex = d.expected;
      final ac = d.actual;
      final e = ex != null
          ? '${ex.count}× ${ex.length}×${ex.width}×${ex.thickness}'
          : 'nicht im Beispiel';
      final a = ac != null
          ? '${ac.count}× ${ac.lengthMm}×${ac.widthMm}×${ac.thicknessMm}'
          : 'fehlt';
      final line = ex == null
          ? 'erwartet: $e'
          : (ac == null ? 'berechnet: $a' : 'erwartet $e, berechnet $a');
      b.write('\n- Beispiel, Teil "${d.name}": $line');
    }
    if (exampleMissing) {
      b.write('\n- Das Feld example fehlt. Bitte ein von Hand nachgerechnetes Beispiel ergänzen.');
    }
    return b.toString();
  }
}

abstract final class Validator {
  static const int _maxFullCombinations = 8;

  static ValidationReport validate(String text, {Set<String> reservedIds = const {}}) {
    final json = JsonExtract.extract(text);
    if (json == null) {
      return const ValidationReport(
          null, [DefError(r'$', 'Kein JSON gefunden')], [], [], false);
    }
    final ProjectTypeDef def;
    switch (DefinitionParser.parse(json)) {
      case ParseOk(def: final d):
        def = d;
      case ParseFailed(errors: final e):
        return ValidationReport(null, e, const [], const [], false);
    }
    final staticErrors = StaticChecks.check(def, reservedIds: reservedIds);
    if (staticErrors.isNotEmpty) {
      return ValidationReport(def, staticErrors, const [], const [], false);
    }

    final warnings = <String>[];
    final errors = _probe(def, warnings);
    _assemblyWarnings(def, warnings);
    final ex = def.example;
    final diffs = ex != null ? _compareExample(def, ex) : <PartDiff>[];
    return ValidationReport(def, errors, warnings, diffs, ex == null);
  }

  static List<DefError> _probe(ProjectTypeDef def, List<String> warnings) {
    final base = defaults(def);
    final lengths = def.parameters.whereType<LengthParam>().toList();
    final combos = <Map<String, ParamValue>>[Map.of(base.values)];
    if (lengths.length <= _maxFullCombinations) {
      for (var mask = 0; mask < (1 << lengths.length); mask++) {
        final m = Map.of(base.values);
        for (var i = 0; i < lengths.length; i++) {
          m[lengths[i].key] =
              NumValue((mask & (1 << i)) != 0 ? lengths[i].max : lengths[i].min);
        }
        combos.add(m);
      }
    } else {
      warnings.add(
          'Probe-Rechnung nur einzeln je Parameter (mehr als $_maxFullCombinations Längenparameter)');
      for (final p in lengths) {
        combos.add({...base.values, p.key: NumValue(p.min)});
        combos.add({...base.values, p.key: NumValue(p.max)});
      }
    }
    final defWarnTexts = def.warnings.map((w) => w.text).toSet();
    final joinTypes = def.joinTypes.isEmpty ? [''] : def.joinTypes;
    final messages = <String, String>{};
    for (final values in combos) {
      for (final jt in joinTypes) {
        final result = Calculator.calculate(def, ProjectInput(values, jt));
        final defWarnFired = result.warnings.any(defWarnTexts.contains);
        final suffix = ' bei ${[
          for (final p in lengths) '${p.key}=${(values[p.key] as NumValue).value}',
          if (def.joinTypes.length > 1) 'Verbindung=$jt',
        ].join(', ')}';
        for (final w in result.warnings) {
          if (w.startsWith('Formel in ')) {
            messages.putIfAbsent(w, () => w + suffix);
          } else if (w.endsWith(': Maß ≤ 0 mm') && !defWarnFired) {
            messages.putIfAbsent(
                w, () => w.substring(0, w.length - ' mm'.length) + suffix);
          }
        }
      }
    }
    return [for (final m in messages.values) DefError('probe', m)];
  }

  static void _assemblyWarnings(ProjectTypeDef def, List<String> warnings) {
    final r = Assembly.layout(def, defaults(def));
    warnings.addAll(r.warnings);
    if (r.unplaced.isNotEmpty) {
      warnings.add(
          'Ohne Position (nicht in der Zeichnung): ${r.unplaced.join(', ')}');
    }
    if (r.boxes.isEmpty) return;
    final seen = <String>{};
    final pairs = <(PartBox, PartBox)>[];
    final b = r.boxes;
    for (var i = 0; i < b.length; i++) {
      for (var j = i + 1; j < b.length; j++) {
        final p = b[i], q = b[j];
        final overlap = p.x < q.x + q.dx &&
            q.x < p.x + p.dx &&
            p.y < q.y + q.dy &&
            q.y < p.y + p.dy &&
            p.z < q.z + q.dz &&
            q.z < p.z + p.dz;
        if (!overlap) continue;
        final lo = p.partNumber <= q.partNumber ? p : q;
        final hi = identical(lo, p) ? q : p;
        if (seen.add('${lo.partNumber}-${hi.partNumber}')) {
          pairs.add((lo, hi));
        }
      }
    }
    pairs.sort((a, c) => a.$1.partNumber != c.$1.partNumber
        ? a.$1.partNumber.compareTo(c.$1.partNumber)
        : a.$2.partNumber.compareTo(c.$2.partNumber));
    for (final (a, c) in pairs) {
      warnings.add(
          'Teile überlappen: ${a.name} (${a.partNumber}) und ${c.name} (${c.partNumber})');
    }
  }

  static List<PartDiff> _compareExample(ProjectTypeDef def, ExampleDef ex) {
    final base = defaults(def);
    final values = Map<String, ParamValue>.of(base.values);
    for (final p in def.parameters) {
      final v = ex.inputs[p.key];
      if (v == null) continue;
      final c = _convert(p, v);
      if (c != null) values[p.key] = c;
    }
    final jt = ex.joinType ?? base.joinType;
    final result = Calculator.calculate(def, ProjectInput(values, jt));
    final actualByName = <String, List<PartLine>>{};
    for (final p in result.parts) {
      actualByName.putIfAbsent(p.name, () => []).add(p);
    }
    final diffs = <PartDiff>[];
    for (final e in ex.expectedParts) {
      final list = actualByName[e.name];
      final a = (list != null && list.isNotEmpty) ? list.removeAt(0) : null;
      if (a == null ||
          a.count != e.count ||
          a.lengthMm != e.length ||
          a.widthMm != e.width ||
          a.thicknessMm != e.thickness) {
        diffs.add(PartDiff(e.name, e, a));
      }
    }
    for (final entry in actualByName.entries) {
      for (final a in entry.value) {
        diffs.add(PartDiff(entry.key, null, a));
      }
    }
    return diffs;
  }

  static ParamValue? _convert(ParamDef p, Object v) {
    if (p is MaterialParam) return v is String ? MatValue(v, null, p.kind) : null;
    if (v is String) return null;
    if (v is bool) return NumValue(v ? 1 : 0);
    if (v is num) {
      if (!v.isFinite) return null;
      return NumValue((v + 0.5).floor()); // Math.round: aufrunden bei .5
    }
    return null;
  }
}
