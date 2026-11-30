import '../catalog/catalog.dart';
import 'project_type_def.dart';

/// Semantische Prüfungen einer geparsten Definition.
abstract final class StaticChecks {
  static const Set<String> _joinVars = {'join_schrauben', 'join_taschenloch', 'join_duebel'};

  static List<DefError> check(ProjectTypeDef def, {Set<String> reservedIds = const {}}) {
    final errors = <DefError>[];
    void err(String path, String msg) => errors.add(DefError(path, msg));

    if (reservedIds.contains(def.id)) err('id', 'ID ist bereits durch einen eingebauten Typ belegt');

    // Parameter
    final seen = <String>{};
    for (var i = 0; i < def.parameters.length; i++) {
      final p = def.parameters[i];
      final path = 'parameters[$i]';
      if (!seen.add(p.key)) err('$path.key', 'doppelter Parameter-Key "${p.key}"');
      switch (p) {
        case LengthParam():
          if (p.defaultValue < p.min || p.defaultValue > p.max) {
            err('$path.default',
                'Standardwert ${p.defaultValue} liegt nicht zwischen ${p.min} und ${p.max}');
          }
        case IntParam():
          if (p.defaultValue < p.min || p.defaultValue > p.max) {
            err('$path.default',
                'Standardwert ${p.defaultValue} liegt nicht zwischen ${p.min} und ${p.max}');
          }
        case ChoiceParam():
          if (!p.options.contains(p.defaultValue)) {
            err('$path.default', 'Standardwert ${p.defaultValue} ist nicht in den Optionen');
          }
        case MaterialParam():
          final m = Catalog.material(p.defaultValue);
          if (m == null) {
            err('$path.default', 'unbekanntes Material "${p.defaultValue}"');
          } else if (m.kind != p.kind) {
            err('$path.default',
                'Material "${p.defaultValue}" passt nicht zur Art "${p.kind.jsonName}"');
          }
        case BoolParam():
          break;
      }
    }

    // Join-Typen
    for (var i = 0; i < def.joinTypes.length; i++) {
      final t = def.joinTypes[i];
      if (!Catalog.joinTypes.containsKey(t)) err('joinTypes[$i]', 'unbekannte Verbindungsart "$t"');
    }

    // Variablen
    final known = <String>{
      ...def.parameters.map((p) => p.key),
      ...def.derived.keys,
      ..._joinVars,
    };
    void varsWith(String path, Cond? c, [String? extra]) {
      if (c == null) return;
      for (final v in c.expr.variables()) {
        if (v != extra && !known.contains(v)) err(path, 'unbekannte Variable "$v"');
      }
    }

    void vars(String path, Cond? c) => varsWith(path, c);

    def.derived.forEach((k, c) => vars('derived.$k', c));
    for (var i = 0; i < def.parts.length; i++) {
      final p = def.parts[i];
      final b = 'parts[$i]';
      vars('$b.count', p.count);
      vars('$b.length', p.length);
      vars('$b.width', p.width);
      vars('$b.thickness', p.thickness);
      vars('$b.when', p.whenCond);
      final pos = p.pos;
      if (pos != null) {
        varsWith('$b.pos.x', pos.x, 'i');
        varsWith('$b.pos.y', pos.y, 'i');
        varsWith('$b.pos.z', pos.z, 'i');
      }
      final h = p.hinges;
      if (h != null) {
        varsWith('$b.hinges.count', h.count, 'i');
        varsWith('$b.hinges.side', h.side, 'i');
      }
    }
    for (var i = 0; i < def.joints.length; i++) {
      final j = def.joints[i];
      final b = 'joints[$i]';
      vars('$b.count', j.count);
      vars('$b.length', j.length);
      vars('$b.thickness', j.thickness);
      vars('$b.when', j.whenCond);
    }
    for (var i = 0; i < def.consumables.length; i++) {
      vars('consumables[$i].count', def.consumables[i].count);
      vars('consumables[$i].when', def.consumables[i].whenCond);
    }
    for (var i = 0; i < def.tools.length; i++) {
      vars('tools[$i].when', def.tools[i].whenCond);
    }
    for (var i = 0; i < def.warnings.length; i++) {
      vars('warnings[$i].when', def.warnings[i].whenCond);
    }
    for (var i = 0; i < def.notes.length; i++) {
      vars('notes[$i].when', def.notes[i].whenCond);
    }

    // Zyklen
    errors.addAll(_cycles(def));

    // Teile: Material und Kantholz
    final materialParams = <String, MaterialParam>{
      for (final p in def.parameters)
        if (p is MaterialParam) p.key: p,
    };
    for (var i = 0; i < def.parts.length; i++) {
      final p = def.parts[i];
      final b = 'parts[$i]';
      final mat = p.material;
      MaterialKind? kind;
      if (mat == null) {
        kind = null;
      } else if (materialParams.containsKey(mat)) {
        kind = materialParams[mat]!.kind;
      } else {
        kind = Catalog.material(mat)?.kind;
        if (kind == null) err('$b.material', 'unbekanntes Material "$mat"');
      }
      if (p.width == null && kind != MaterialKind.kantholz) {
        err('$b.width', 'Breite darf nur bei Kantholz fehlen');
      }
      if (p.thickness == null && kind == null) {
        err('$b.thickness', 'Dicke fehlt (oder Material angeben)');
      }
    }

    // Teilnamen in Verbindungen und Scharnieren
    final partNames = def.parts.map((p) => p.name).toSet();
    for (var i = 0; i < def.parts.length; i++) {
      final h = def.parts[i].hinges;
      if (h != null && !partNames.contains(h.mount)) {
        err('parts[$i].hinges.mount', 'unbekanntes Teil "${h.mount}"');
      }
    }
    for (var i = 0; i < def.joints.length; i++) {
      final ps = def.joints[i].parts;
      if (ps == null) continue;
      for (var k = 0; k < ps.length; k++) {
        if (!partNames.contains(ps[k])) err('joints[$i].parts[$k]', 'unbekanntes Teil "${ps[k]}"');
      }
    }

    // Verbindungen
    for (var i = 0; i < def.joints.length; i++) {
      final j = def.joints[i];
      final stock = j.stock;
      if (j.mode is Chosen && stock != null) {
        for (final t in def.joinTypes) {
          if (Catalog.joinTypes.containsKey(t) && Catalog.joinSpec(t, stock) == null) {
            err('joints[$i].stock', 'keine Verbindungsdaten für "$t" bei ${stock.jsonName}');
          }
        }
      }
    }

    // Werkzeuge
    for (var i = 0; i < def.tools.length; i++) {
      final id = def.tools[i].id;
      if (id != null && Catalog.tool(id) == null) err('tools[$i].id', 'unbekanntes Werkzeug "$id"');
    }

    // Beispiel
    final ex = def.example;
    if (ex != null) {
      for (final k in ex.inputs.keys) {
        if (!seen.contains(k)) err('example.inputs.$k', 'kein Parameter mit Key "$k"');
      }
      final jt = ex.joinType;
      if (jt != null && !def.joinTypes.contains(jt)) {
        err('example.joinType', 'Verbindungsart "$jt" ist nicht in joinTypes');
      }
    }
    return errors;
  }

  static Map<String, Set<String>> _deps(ProjectTypeDef def) => {
        for (final e in def.derived.entries)
          e.key: e.value.expr.variables().where(def.derived.containsKey).toSet(),
      };

  static List<DefError> _cycles(ProjectTypeDef def) {
    final deps = _deps(def);
    final result = <DefError>[];
    final done = <String>{};
    final stack = <String>[];
    void visit(String k) {
      final idx = stack.indexOf(k);
      if (idx >= 0) {
        final cyc = [...stack.sublist(idx), k];
        result.add(DefError('derived.${cyc.first}', 'Zyklus: ${cyc.join(' → ')}'));
        return;
      }
      if (done.contains(k)) return;
      stack.add(k);
      for (final d in deps[k]!) {
        visit(d);
      }
      stack.removeLast();
      done.add(k);
    }

    for (final k in def.derived.keys) {
      visit(k);
    }
    return result;
  }

  /// Abgeleitete Schlüssel, Abhängigkeiten zuerst. Bei Zyklus: Ordenbare, dann Rest in Deklarationsreihenfolge.
  static List<String> derivedOrder(ProjectTypeDef def) {
    final deps = _deps(def);
    final out = <String>[];
    final placed = <String>{};
    var progress = true;
    while (progress) {
      progress = false;
      for (final k in def.derived.keys) {
        if (!placed.contains(k) && deps[k]!.every(placed.contains)) {
          out.add(k);
          placed.add(k);
          progress = true;
        }
      }
    }
    for (final k in def.derived.keys) {
      if (!placed.contains(k)) out.add(k);
    }
    return out;
  }
}
