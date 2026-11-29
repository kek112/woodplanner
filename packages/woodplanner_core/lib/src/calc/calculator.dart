import '../catalog/catalog.dart';
import '../def/project_type_def.dart';
import '../def/static_checks.dart';
import '../expr/expr.dart';
import 'assembly.dart';
import 'calc_result.dart';
import 'contacts.dart';
import 'drilling.dart';
import 'param_values.dart';

/// Ergebnis eines Durchlaufs samt Zuordnung Teilzeile -> Quell-PartDef.
final class CalcRun {
  final CalcResult result;

  /// Parallel zu `result.parts`: Index in `def.parts`.
  final List<int> partSources;

  /// Auswertungsumgebung (Parameter und abgeleitete Werte).
  final Map<String, double> env;

  /// Quader, Verbindungsmittel und Bohrungen desselben Durchlaufs
  /// (null bei fehlgeschlagener Berechnung).
  final RunLayout? layout;

  const CalcRun(this.result, this.partSources, this.env, {this.layout});
}

abstract final class Calculator {
  /// Wie [calculate], liefert aber zusätzlich die Quell-Teile (für Layout).
  static CalcRun calculateRun(ProjectTypeDef def, ProjectInput input) {
    try {
      final inp = reconcile(def, input);
      return _Run(def, inp).run();
    } catch (e) {
      final msg = e is EvalException ? e.message : e.toString();
      return CalcRun(
          CalcResult(const [], const [], const [],
              ['Berechnung fehlgeschlagen: $msg'], const []),
          const [],
          const {});
    }
  }

  /// Berechnet Stückliste, Werkzeuge, Verbrauchsmaterial und Hinweise. Wirft nie.
  static CalcResult calculate(ProjectTypeDef def, ProjectInput input) =>
      calculateRun(def, input).result;
}

/// Wertet [c] aus; Fehler werden als Warnung `Formel in PFAD: MELDUNG` gemeldet.
double? evalFormula(
    Cond c, String path, Map<String, double> env, List<String> warnings) {
  try {
    final v = c.expr.eval(env);
    if (v.isNaN || v.isInfinite) {
      throw EvalException('Ergebnis ist keine Zahl');
    }
    return v;
  } on Exception catch (e) {
    final msg = e is EvalException ? e.message : e.runtimeType.toString();
    warnings.add('Formel in $path: $msg');
    return null;
  }
}

/// Wie [evalFormula], gerundet nach floor(x + 1e-9) auf Int32.
int? evalFormulaInt(
    Cond c, String path, Map<String, double> env, List<String> warnings) {
  final v = evalFormula(c, path, env, warnings);
  if (v == null) return null;
  final f = (v + 1e-9).floorToDouble();
  if (f > _intMax || f < _intMin) {
    warnings.add('Formel in $path: Wert außerhalb des Zahlenbereichs');
    return null;
  }
  return f.toInt();
}

/// Mehr Quader werden im Durchlauf nicht berechnet (Schutz vor Riesenzahlen).
const int _maxComputedBoxes = 2000;

const int _intMin = -2147483648;
const int _intMax = 2147483647;

class _Run {
  final ProjectTypeDef def;
  final ProjectInput input;
  _Run(this.def, this.input);

  final warnings = <String>[];
  final env = <String, double>{};
  final parts = <PartLine>[];
  final partSources = <int>[];
  final consumables = <String, ConsumableLine>{};
  final defTools = <MapEntry<String, ToolLine>>[];
  final joinTools = <MapEntry<String, ToolLine>>[];
  final notes = <String>[];
  final extrasAdded = <String>{};
  final unlocated = <String>[];
  late final BoxLayout boxLayout;
  late final DrillingBuilder drill;
  final _unplacedNames = <String>{};

  CalcRun run() {
    _buildEnv();
    for (final k in StaticChecks.derivedOrder(def)) {
      final v = _evalOrNull(def.derived[k]!, 'derived.$k');
      if (v != null) env[k] = v;
    }
    for (var i = 0; i < def.parts.length; i++) {
      _part(i, def.parts[i]);
    }
    _layout();
    for (var i = 0; i < def.joints.length; i++) {
      _joint(i, def.joints[i]);
    }
    _hinges();
    drill.checkEdges();
    for (var i = 0; i < def.consumables.length; i++) {
      final c = def.consumables[i];
      if (!_active(c.whenCond, 'consumables[$i].when')) continue;
      final n = _evalInt(c.count, 'consumables[$i].count');
      if (n == null) continue;
      _addConsumable(c.name, n, c.unit);
    }
    for (var i = 0; i < def.tools.length; i++) {
      final t = def.tools[i];
      if (!_active(t.whenCond, 'tools[$i].when')) continue;
      if (t.id != null) {
        defTools.add(_toolEntry(t.id!));
      } else if (t.name != null) {
        defTools.add(MapEntry('name:${t.name}', ToolLine(t.name!, null, false)));
      }
    }
    for (var i = 0; i < def.warnings.length; i++) {
      final w = def.warnings[i];
      if (_active(w.whenCond, 'warnings[$i].when')) warnings.add(w.text);
    }
    for (var i = 0; i < def.notes.length; i++) {
      final n = def.notes[i];
      if (_active(n.whenCond, 'notes[$i].when')) notes.add(n.text);
    }

    final tools = <String, ToolLine>{};
    for (final id in Catalog.baseToolIds) {
      tools.putIfAbsent('id:$id', () => _toolLine(id));
    }
    for (final e in [...defTools, ...joinTools]) {
      tools.putIfAbsent(e.key, () => e.value);
    }
    return CalcRun(
        CalcResult(parts, tools.values.toList(), consumables.values.toList(),
            warnings, notes),
        partSources,
        env,
        layout: RunLayout(boxLayout, drill.fasteners, drill.planHoles,
            drill.warnings, unlocated,
            internalHoles: drill.internalHoles));
  }

  // ---- Lage -----------------------------------------------------------

  void _layout() {
    var total = 0;
    for (var n = 0; n < parts.length; n++) {
      if (def.parts[partSources[n]].pos != null) total += parts[n].count;
    }
    if (total > _maxComputedBoxes) {
      boxLayout = BoxLayout(
          const [], [for (final p in parts) p.name], const []);
    } else {
      boxLayout = computeBoxes(def, parts, partSources, env);
    }
    _unplacedNames.addAll(boxLayout.unplaced);
    drill = DrillingBuilder(boxLayout.boxes, {
      for (var n = 0; n < parts.length; n++)
        n + 1: def.parts[partSources[n]].orient,
    });
  }

  List<PartBox> _boxesNamed(String name) =>
      [for (final b in boxLayout.boxes) if (b.name == name) b];

  void _hinges() {
    for (var n = 0; n < parts.length; n++) {
      final idx = partSources[n];
      final h = def.parts[idx].hinges;
      if (h == null) continue;
      final mounts = _boxesNamed(h.mount);
      for (final door in boxLayout.boxes) {
        if (door.partNumber != n + 1) continue;
        final e = {...env, 'i': door.instance.toDouble()};
        final b = 'parts[$idx].hinges';
        final count = evalFormulaInt(h.count, '$b.count', e, warnings);
        final side = evalFormulaInt(h.side, '$b.side', e, warnings);
        if (count == null || side == null) continue;
        drill.hinges(door, count, side, h.mount, mounts);
      }
    }
  }

  MapEntry<String, ToolLine> _toolEntry(String id) =>
      MapEntry('id:$id', _toolLine(id));

  ToolLine _toolLine(String id) {
    final t = Catalog.tool(id);
    if (t == null) return ToolLine(id, null, false);
    return ToolLine(t.name, t.note, true);
  }

  // ---- Umgebung -------------------------------------------------------

  void _buildEnv() {
    for (final p in def.parameters) {
      final v = input.values[p.key]!;
      switch (p) {
        case LengthParam():
          final n = (v as NumValue).value;
          env[p.key] = n.toDouble();
          if (n < p.min || n > p.max) {
            warnings.add('${p.label} liegt außerhalb ${p.min}–${p.max} mm');
          }
        case IntParam():
          final n = (v as NumValue).value;
          env[p.key] = n.toDouble();
          if (n < p.min || n > p.max) {
            warnings.add('${p.label} liegt außerhalb ${p.min}–${p.max}');
          }
        case BoolParam():
        case ChoiceParam():
          env[p.key] = (v as NumValue).value.toDouble();
        case MaterialParam():
          env[p.key] = _materialThickness(v as MatValue).toDouble();
      }
    }
    for (final t in Catalog.joinTypes.keys) {
      env['join_$t'] = t == input.joinType ? 1.0 : 0.0;
    }
  }

  int _materialThickness(MatValue m) {
    final id = m.materialId;
    if (id != null) {
      final mat = Catalog.material(id);
      if (mat != null) return mat.thicknessMm;
    }
    return m.customMm ?? 0;
  }

  String _materialLabel(MatValue m) {
    final id = m.materialId;
    if (id != null) {
      final mat = Catalog.material(id);
      if (mat != null) return mat.name;
    }
    final mm = m.customMm ?? 0;
    return switch (m.kind) {
      MaterialKind.platte => 'Platte $mm mm (eigene Stärke)',
      MaterialKind.rueckwand => 'Rückwand $mm mm (eigene Stärke)',
      MaterialKind.kantholz => 'Kantholz $mm×$mm (eigene Stärke)',
    };
  }

  // ---- Auswertung -----------------------------------------------------

  double? _evalOrNull(Cond c, String path) => evalFormula(c, path, env, warnings);

  int? _evalInt(Cond c, String path) => evalFormulaInt(c, path, env, warnings);

  /// Fehlendes `when` heißt aktiv; Fehler in `when` lassen den Eintrag entfallen.
  bool _active(Cond? c, String path) {
    if (c == null) return true;
    final v = _evalOrNull(c, path);
    if (v == null) return false;
    return v != 0.0;
  }

  // ---- Teile ----------------------------------------------------------

  void _part(int i, PartDef p) {
    final b = 'parts[$i]';
    if (!_active(p.whenCond, '$b.when')) return;
    final count = _evalInt(p.count, '$b.count');
    if (count == null) return;
    final length = _evalInt(p.length, '$b.length');
    final width = p.width == null ? null : _evalInt(p.width!, '$b.width');
    final thicknessCalc =
        p.thickness == null ? null : _evalInt(p.thickness!, '$b.thickness');
    if (length == null ||
        (p.width != null && width == null) ||
        (p.thickness != null && thicknessCalc == null)) {
      return;
    }
    if (count <= 0) return;

    var label = '';
    int? matThickness;
    MaterialKind? kind;
    final key = p.material;
    if (key != null) {
      MaterialParam? param;
      for (final q in def.parameters) {
        if (q.key == key) {
          param = q is MaterialParam ? q : null;
          break;
        }
      }
      if (param != null) {
        final m = input.values[key]! as MatValue;
        label = _materialLabel(m);
        matThickness = _materialThickness(m);
        kind = param.kind;
      } else {
        final m = Catalog.material(key);
        if (m != null) {
          label = m.name;
          matThickness = m.thicknessMm;
          kind = m.kind;
        }
      }
    }
    final edge = kind == MaterialKind.kantholz ? matThickness : null;
    final w = width ?? edge ?? 0;
    final t = thicknessCalc ?? edge ?? matThickness ?? 0;
    parts.add(PartLine(p.name, count, length, w, t, label, p.note));
    partSources.add(i);
    if (length <= 0 || w <= 0 || t <= 0) warnings.add('${p.name}: Maß ≤ 0 mm');
  }

  // ---- Verbindungen ---------------------------------------------------

  int _perPlace(int length, int? spacing, int min, int? perJoint) {
    if (perJoint != null) return perJoint;
    if (spacing != null && spacing > 0) {
      final n = length ~/ spacing + 1;
      return n > min ? n : min;
    }
    return min;
  }

  void _joint(int i, JointDef j) {
    final b = 'joints[$i]';
    if (!_active(j.whenCond, '$b.when')) return;
    final names = j.parts;
    if (names != null) {
      if (_locatedJoint(b, j, names)) return;
    } else {
      _addUnlocated(j.name);
    }
    final jc = j.count;
    final jl = j.length;
    if (jc == null || jl == null) return;
    final places = _evalInt(jc, '$b.count');
    if (places == null) return;
    final length = _evalInt(jl, '$b.length');
    if (length == null) return;
    if (places <= 0) return;
    final mode = j.mode;
    switch (mode) {
      case Fixed():
        final n = places * _perPlace(length, mode.spacing, mode.min, mode.perJoint);
        _addConsumable(mode.consumable, n, 'Stk');
      case Chosen():
        _chosen(b, j, (spacing, min, perJoint) =>
            places * _perPlace(length, spacing, min, perJoint));
    }
  }

  void _addUnlocated(String name) {
    if (!unlocated.contains(name)) unlocated.add(name);
  }

  /// Verbindung mit `parts`. Liefert false, wenn auf count/length
  /// zurückgefallen werden soll.
  bool _locatedJoint(String b, JointDef j, List<String> names) {
    final active = {for (final p in parts) p.name};
    if (!active.contains(names[0]) || !active.contains(names[1])) return true;
    if (_unplacedNames.contains(names[0]) || _unplacedNames.contains(names[1])) {
      _addUnlocated(j.name);
      if (j.count != null && j.length != null) return false;
      final w = 'Verbindung ${j.name}: Lage unbekannt (Teil ohne Position)';
      warnings.add(w);
      drill.warn(w);
      return true;
    }
    final contacts =
        findContacts(_boxesNamed(names[0]), _boxesNamed(names[1]));
    if (contacts.isEmpty) {
      drill.warn(
          'Verbindung ${j.name}: ${names[0]} und ${names[1]} berühren sich nicht');
      return true;
    }
    int total(int Function(int length) nFor) {
      var n = 0;
      for (final c in contacts) {
        n += nFor(c.length.round());
      }
      return n;
    }

    final mode = j.mode;
    switch (mode) {
      case Fixed():
        int nFor(int len) =>
            _perPlace(len, mode.spacing, mode.min, mode.perJoint);
        _addConsumable(mode.consumable, total(nFor), 'Stk');
        final d = _sizeD(mode.consumable);
        drill.joint(
            j.name,
            contacts,
            nFor,
            DrillSpec(FastenerKind.schraube,
                d == null ? null : (d - 1 < 2 ? 2.0 : d - 1),
                screwDiameter: d, screwLength: _sizeL(mode.consumable)));
      case Chosen():
        _chosen(b, j, (spacing, min, perJoint) {
          return total((len) => _perPlace(len, spacing, min, perJoint));
        }, onSpec: (spec, row) {
          int nFor(int len) =>
              _perPlace(len, spec.spacing, spec.min, spec.perJoint);
          drill.joint(j.name, contacts, nFor, _drillSpec(spec, row));
        });
    }
    return true;
  }

  /// Durchmesser d aus „… d × L“ (Komma als Dezimaltrennzeichen erlaubt).
  static double? _sizeD(String consumable) {
    final m = RegExp(r'(\d+(?:[.,]\d+)?)\s*×\s*\d+').firstMatch(consumable);
    if (m == null) return null;
    return double.tryParse(m.group(1)!.replaceAll(',', '.'));
  }

  /// Länge L aus „… d × L“.
  static int? _sizeL(String consumable) {
    final m = RegExp(r'\d+(?:[.,]\d+)?\s*×\s*(\d+)').firstMatch(consumable);
    return m == null ? null : int.parse(m.group(1)!);
  }

  static DrillSpec _drillSpec(JoinSpec spec, SizeRow? row) {
    switch (spec.joinType) {
      case 'duebel':
        final m = row == null
            ? null
            : RegExp(r'(\d+)\s*×\s*(\d+)').firstMatch(row.consumable);
        return DrillSpec(FastenerKind.duebel,
            m == null ? null : double.parse(m.group(1)!),
            dowelLength: m == null ? null : int.parse(m.group(2)!));
      case 'taschenloch':
        return const DrillSpec(FastenerKind.taschenloch, 0);
      default:
        double? d;
        for (final id in spec.toolIds) {
          final m = RegExp(r'^bohrer-(\d+)$').firstMatch(id);
          if (m != null) {
            d = double.parse(m.group(1)!);
            break;
          }
        }
        return DrillSpec(FastenerKind.schraube, d,
            countersink: spec.stock == Stock.platte,
            screwDiameter: row == null ? null : _sizeD(row.consumable),
            screwLength: row == null ? null : _sizeL(row.consumable));
    }
  }

  void _chosen(String b, JointDef j,
      int Function(int? spacing, int min, int? perJoint) count,
      {void Function(JoinSpec spec, SizeRow? row)? onSpec}) {
    final stock = j.stock;
    if (stock == null) return;
    final thicknessCond = j.thickness;
    if (thicknessCond == null) return;
    final thickness = _evalInt(thicknessCond, '$b.thickness');
    if (thickness == null) return;
    final spec = Catalog.joinSpec(input.joinType, stock);
    if (spec == null) {
      warnings.add(
          'Verbindungsart ${input.joinType} ist für ${stock.jsonName} nicht verfügbar');
      return;
    }
    SizeRow? row;
    for (final r in spec.sizes) {
      if (thickness >= r.minMm && thickness <= r.maxMm) {
        row = r;
        break;
      }
    }
    final n = count(spec.spacing, spec.min, spec.perJoint);
    String? dowel;
    if (row != null) {
      _addConsumable(row.consumable, n, 'Stk');
      dowel = RegExp(r'(\d+)\s*×').firstMatch(row.consumable)?.group(1);
    } else {
      final String word;
      if (spec.sizes.isNotEmpty) {
        final c = spec.sizes.first.consumable;
        final idx = c.indexOf(' ');
        word = idx < 0 ? c : c.substring(0, idx);
      } else {
        word = spec.joinType;
      }
      _addConsumable('$word passend zu $thickness mm wählen', n, 'Stk');
      warnings.add('Für $thickness mm gibt es keine Standardgröße ($word)');
      dowel = null;
    }
    for (final id in spec.toolIds) {
      if (id == 'bohrer-duebel') {
        if (dowel != null) {
          final drill = 'bohrer-$dowel';
          if (Catalog.tool(drill) != null) {
            joinTools.add(_toolEntry(drill));
          } else {
            joinTools.add(MapEntry('name:Holzbohrer $dowel mm',
                ToolLine('Holzbohrer $dowel mm', null, false)));
          }
        }
      } else {
        joinTools.add(_toolEntry(id));
      }
    }
    for (final e in spec.extras) {
      if (extrasAdded.add(e)) _addConsumable(e, 1, 'Stk');
    }
    onSpec?.call(spec, row);
  }

  void _addConsumable(String name, int count, String unit) {
    if (count <= 0) return;
    final old = consumables[name];
    consumables[name] = old == null
        ? ConsumableLine(name, count, unit)
        : ConsumableLine(old.name, old.count + count, old.unit);
  }
}
