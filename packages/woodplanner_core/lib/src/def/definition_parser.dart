import 'dart:convert';

import '../catalog/catalog.dart';
import '../expr/expr.dart';
import '../expr/expr_parser.dart';
import 'project_type_def.dart';

sealed class ParseResult {
  const ParseResult();
}

final class ParseOk extends ParseResult {
  final ProjectTypeDef def;
  const ParseOk(this.def);
}

final class ParseFailed extends ParseResult {
  final List<DefError> errors;
  const ParseFailed(this.errors);
}

abstract final class DefinitionParser {
  static ParseResult parse(String json) {
    final Object? root;
    try {
      root = jsonDecode(json);
    } on FormatException catch (e) {
      // Der Detailtext stammt von dart:convert und weicht vom Kotlin-Text ab.
      final first = e.message.split('\n').first;
      return ParseFailed([
        DefError('\$', 'Kein gültiges JSON: ${first.isEmpty ? 'Syntaxfehler' : first}'),
      ]);
    }
    final p = _Parser();
    final def = p.top(root, json);
    return (p.errors.isEmpty && def != null)
        ? ParseOk(def)
        : ParseFailed(List.of(p.errors));
  }
}

typedef _Obj = Map<String, dynamic>;

class _Parser {
  final List<DefError> errors = [];
  static final RegExp _idPattern = RegExp(r'^[a-z0-9-]+$');

  void err(String path, String msg) => errors.add(DefError(path, msg));

  String _sub(String path, String key) => path.isEmpty ? key : '$path.$key';

  bool _hasErrorUnder(String prefix) => errors.any((e) => e.path.startsWith(prefix));

  // ---- primitives ----

  _Obj? _obj(Object? e, String path) {
    if (e is Map<String, dynamic>) return e;
    err(path, 'Objekt erwartet');
    return null;
  }

  String? _str(_Obj o, String key, String path, {bool required = true}) {
    final e = o[key];
    if (e == null) {
      if (required) err(_sub(path, key), 'Pflichtfeld fehlt');
      return null;
    }
    if (e is! String) {
      err(_sub(path, key), 'Text erwartet');
      return null;
    }
    if (required && e.trim().isEmpty) {
      err(_sub(path, key), 'Darf nicht leer sein');
      return null;
    }
    return e;
  }

  static const int _intMin = -2147483648;
  static const int _intMax = 2147483647;

  int? _intOf(Object? e) {
    if (e is int) return (e >= _intMin && e <= _intMax) ? e : null;
    if (e is double) {
      if (e.isFinite && e == e.floorToDouble() && e >= _intMin && e <= _intMax) return e.toInt();
      return null;
    }
    return null;
  }

  int? _int(_Obj o, String key, String path, {bool required = true}) {
    final e = o[key];
    if (e == null) {
      if (required) err(_sub(path, key), 'Pflichtfeld fehlt');
      return null;
    }
    final v = _intOf(e);
    if (v == null) err(_sub(path, key), 'Ganzzahl erwartet');
    return v;
  }

  List<dynamic>? _array(_Obj o, String key, bool required) {
    final e = o[key];
    if (e == null) {
      if (required) err(key, 'Pflichtfeld fehlt');
      return null;
    }
    if (e is! List) {
      err(key, 'Liste erwartet');
      return null;
    }
    if (required && e.isEmpty) {
      err(key, 'Darf nicht leer sein');
      return null;
    }
    return e;
  }

  List<T> _mapArray<T>(List<dynamic>? a, T? Function(Object?, String) f, String name) {
    if (a == null) return [];
    final out = <T>[];
    for (var i = 0; i < a.length; i++) {
      final r = f(a[i], '$name[$i]');
      if (r != null) out.add(r);
    }
    return out;
  }

  // ---- formulas ----

  String? _formulaText(Object? e) {
    if (e is String) return e;
    if (e is int) return e.toString();
    if (e is double) {
      if (e.isFinite && e == e.floorToDouble() && e.abs() < 1e15) return e.toInt().toString();
      return e.toString();
    }
    return null;
  }

  Cond? _cond(_Obj o, String key, String path, bool required) {
    final e = o[key];
    final p = _sub(path, key);
    if (e == null) {
      if (required) err(p, 'Pflichtfeld fehlt');
      return null;
    }
    final src = _formulaText(e);
    if (src == null) {
      err(p, 'Formel (Text oder Zahl) erwartet');
      return null;
    }
    return _condOf(src, p);
  }

  Cond? _condOf(String src, String path) {
    try {
      return Cond(src, ExprParser.parse(src));
    } on ExprParseException catch (ex) {
      err(path, 'Formelfehler an Stelle ${ex.position}: ${ex.message}');
      return null;
    }
  }

  // ---- top level ----

  ProjectTypeDef? top(Object? root, String source) {
    if (root is! _Obj) {
      err('\$', 'JSON-Objekt erwartet');
      return null;
    }
    final o = root;

    final format = _int(o, 'format', '');
    if (format != null && format != 1) err('format', 'Format $format wird nicht unterstützt');
    final id = _str(o, 'id', '');
    if (id != null && !_idPattern.hasMatch(id)) {
      err('id', 'Nur Kleinbuchstaben, Ziffern und Bindestrich erlaubt');
    }
    final name = _str(o, 'name', '');
    final version = _int(o, 'version', '');
    if (version != null && version < 1) err('version', 'Muss mindestens 1 sein');
    final description = _str(o, 'description', '', required: false) ?? '';

    final params = _mapArray(_array(o, 'parameters', true), _param, 'parameters');
    final joinTypes = <String>[];
    final jt = _array(o, 'joinTypes', true);
    if (jt != null) {
      for (var i = 0; i < jt.length; i++) {
        final e = jt[i];
        if (e is String && e.trim().isNotEmpty) {
          joinTypes.add(e);
        } else {
          err('joinTypes[$i]', 'Text erwartet');
        }
      }
    }

    final derived = <String, Cond>{};
    final d = o['derived'];
    if (d != null) {
      if (d is! _Obj) {
        err('derived', 'Objekt erwartet');
      } else {
        for (final entry in d.entries) {
          final src = _formulaText(entry.value);
          if (src == null) {
            err('derived.${entry.key}', 'Formel (Text oder Zahl) erwartet');
          } else {
            final c = _condOf(src, 'derived.${entry.key}');
            if (c != null) derived[entry.key] = c;
          }
        }
      }
    }

    final parts = _mapArray(_array(o, 'parts', true), _part, 'parts');
    final joints = _mapArray(_array(o, 'joints', false), _joint, 'joints');
    final consumables = _mapArray(_array(o, 'consumables', false), _consumable, 'consumables');
    final tools = _mapArray(_array(o, 'tools', false), _tool, 'tools');
    final warnings = _mapArray(_array(o, 'warnings', false), _text, 'warnings');
    final notes = _mapArray(_array(o, 'notes', false), _text, 'notes');
    final ex = o['example'];
    final example = ex == null ? null : _example(ex, 'example');

    if (errors.isNotEmpty || format == null || id == null || name == null || version == null) {
      return null;
    }
    return ProjectTypeDef(format, id, name, version, description, params, joinTypes, derived,
        parts, joints, consumables, tools, warnings, notes, example, source);
  }

  ParamDef? _param(Object? e, String path) {
    final o = _obj(e, path);
    if (o == null) return null;
    final key = _str(o, 'key', path);
    final label = _str(o, 'label', path);
    final type = _str(o, 'type', path);
    switch (type) {
      case null:
        return null;
      case 'length' || 'int':
        final d = _int(o, 'default', path);
        final mn = _int(o, 'min', path);
        final mx = _int(o, 'max', path);
        if (key == null || label == null || d == null || mn == null || mx == null) return null;
        return type == 'length'
            ? LengthParam(key, label, d, mn, mx)
            : IntParam(key, label, d, mn, mx);
      case 'bool':
        final de = o['default'];
        bool? d;
        if (de is bool) {
          d = de;
        } else if (_intOf(de) == 1) {
          d = true;
        } else if (_intOf(de) == 0) {
          d = false;
        } else {
          err(_sub(path, 'default'), de == null ? 'Pflichtfeld fehlt' : 'true oder false erwartet');
        }
        if (key == null || label == null || d == null) return null;
        return BoolParam(key, label, d);
      case 'choice':
        final d = _int(o, 'default', path);
        List<int>? opts;
        final oe = o['options'];
        if (oe == null) {
          err(_sub(path, 'options'), 'Pflichtfeld fehlt');
        } else if (oe is! List || oe.isEmpty) {
          err(_sub(path, 'options'), 'Nichtleere Liste von Zahlen erwartet');
        } else {
          final list = <int?>[];
          for (var i = 0; i < oe.length; i++) {
            final v = _intOf(oe[i]);
            if (v == null) err('${_sub(path, 'options')}[$i]', 'Ganzzahl erwartet');
            list.add(v);
          }
          if (list.every((x) => x != null)) opts = list.cast<int>();
        }
        List<String>? labels;
        final le = o['labels'];
        if (le != null) {
          final lp = _sub(path, 'labels');
          if (le is! List || le.any((x) => x is! String)) {
            err(lp, 'Liste von Texten erwartet');
          } else if (opts != null && le.length != opts.length) {
            err(lp, 'Anzahl der labels (${le.length}) muss zu options (${opts.length}) passen');
          } else {
            labels = le.cast<String>();
          }
        }
        if (key == null || label == null || d == null || opts == null) return null;
        if (le != null && labels == null) return null;
        return ChoiceParam(key, label, d, opts, labels: labels);
      case 'material':
        final kindName = _str(o, 'kind', path);
        MaterialKind? kind;
        if (kindName != null) {
          kind = MaterialKind.fromJson(kindName);
          if (kind == null) {
            err(_sub(path, 'kind'),
                "Unbekannte Materialart '$kindName' (platte, rueckwand oder kantholz)");
          }
        }
        final d = _str(o, 'default', path);
        if (key == null || label == null || kind == null || d == null) return null;
        return MaterialParam(key, label, kind, d);
      default:
        err(_sub(path, 'type'),
            "Unbekannter Typ '$type' (length, int, bool, choice oder material)");
        return null;
    }
  }

  PartDef? _part(Object? e, String path) {
    final o = _obj(e, path);
    if (o == null) return null;
    final name = _str(o, 'name', path);
    final count = _cond(o, 'count', path, true);
    final length = _cond(o, 'length', path, true);
    final width = _cond(o, 'width', path, false);
    final thickness = _cond(o, 'thickness', path, false);
    final material = _str(o, 'material', path, required: false);
    final note = _str(o, 'note', path, required: false);
    final w = _cond(o, 'when', path, false);
    PosDef? pos;
    final pe = o['pos'];
    if (pe != null) {
      final pp = _sub(path, 'pos');
      final po = _obj(pe, pp);
      if (po != null) {
        final x = _cond(po, 'x', pp, true);
        final y = _cond(po, 'y', pp, true);
        final z = _cond(po, 'z', pp, true);
        if (x != null && y != null && z != null) pos = PosDef(x, y, z);
      }
    }
    var orient = 'xzy';
    final oe = o['orient'];
    if (oe != null) {
      final op = _sub(path, 'orient');
      if (oe is String && (oe.split('')..sort()).join() == 'xyz') {
        orient = oe;
      } else {
        err(op, 'orient muss eine Anordnung von x, y und z sein (z. B. "yzx")');
      }
    }
    final step = _int(o, 'step', path, required: false);
    if (step != null && step < 1) err(_sub(path, 'step'), 'Muss mindestens 1 sein');
    HingeDef? hinges;
    final he = o['hinges'];
    if (he != null) {
      final hp = _sub(path, 'hinges');
      final ho = _obj(he, hp);
      if (ho != null) {
        final hc = _cond(ho, 'count', hp, true);
        final hs = _cond(ho, 'side', hp, true);
        final hm = _str(ho, 'mount', hp);
        if (hc != null && hs != null && hm != null) {
          hinges = HingeDef(count: hc, side: hs, mount: hm);
        }
      }
    }
    if (name == null || count == null || length == null) return null;
    if (_hasErrorUnder('$path.')) return null;
    return PartDef(name, count, length, width, thickness, material, note, w,
        pos: pos, orient: orient, step: step, hinges: hinges);
  }

  JointDef? _joint(Object? e, String path) {
    final o = _obj(e, path);
    if (o == null) return null;
    final name = _str(o, 'name', path);
    List<String>? jparts;
    final pe = o['parts'];
    if (pe != null) {
      if (pe is List && pe.length == 2 && pe.every((x) => x is String && x.trim().isNotEmpty)) {
        jparts = pe.cast<String>();
      } else {
        err(_sub(path, 'parts'), 'genau zwei Teilnamen erwartet');
      }
    }
    final hasParts = jparts != null;
    final count = _cond(o, 'count', path, !hasParts && pe == null);
    final length = _cond(o, 'length', path, !hasParts && pe == null);
    final w = _cond(o, 'when', path, false);
    final joinPath = _sub(path, 'join');
    JoinMode? mode;
    final j = o['join'];
    if (j == null) {
      err(joinPath, 'Pflichtfeld fehlt ("chosen" oder Objekt mit consumable)');
    } else if (j is String) {
      if (j == 'chosen') {
        mode = const Chosen();
      } else {
        err(joinPath, '"chosen" oder Objekt mit consumable erwartet');
      }
    } else if (j is _Obj) {
      final cons = _str(j, 'consumable', joinPath);
      final spacing = _int(j, 'spacing', joinPath, required: false);
      final perJoint = _int(j, 'perJoint', joinPath, required: false);
      final min = _int(j, 'min', joinPath, required: false) ?? 2;
      if (j['spacing'] == null && j['perJoint'] == null) {
        err(joinPath, 'spacing oder perJoint fehlt');
      } else if (cons != null && !_hasErrorUnder(joinPath)) {
        mode = Fixed(cons, spacing, min, perJoint);
      }
    } else {
      err(joinPath, '"chosen" oder Objekt mit consumable erwartet');
    }
    final isChosen = mode is Chosen;
    final stockName = _str(o, 'stock', path, required: isChosen);
    Stock? stock;
    if (stockName != null) {
      stock = Stock.fromJson(stockName);
      if (stock == null) {
        err(_sub(path, 'stock'), "Unbekannte Stockart '$stockName' (platte oder kantholz)");
      }
    }
    final thickness = _cond(o, 'thickness', path, isChosen);
    if (name == null || mode == null) return null;
    if (!hasParts && (count == null || length == null)) return null;
    if (_hasErrorUnder('$path.')) return null;
    return JointDef(name, count, length, mode, stock, thickness, w, parts: jparts);
  }

  ConsumableDef? _consumable(Object? e, String path) {
    final o = _obj(e, path);
    if (o == null) return null;
    final name = _str(o, 'name', path);
    final count = _cond(o, 'count', path, true);
    final unit = _str(o, 'unit', path, required: false) ?? 'Stk';
    final w = _cond(o, 'when', path, false);
    if (name == null || count == null) return null;
    if (_hasErrorUnder('$path.')) return null;
    return ConsumableDef(name, count, unit, w);
  }

  ToolRef? _tool(Object? e, String path) {
    final o = _obj(e, path);
    if (o == null) return null;
    final id = _str(o, 'id', path, required: false);
    final name = _str(o, 'name', path, required: false);
    final w = _cond(o, 'when', path, false);
    if (id == null && name == null) {
      err(path, 'id oder name fehlt');
      return null;
    }
    if (_hasErrorUnder('$path.')) return null;
    return ToolRef(id, name, w);
  }

  TextDef? _text(Object? e, String path) {
    final o = _obj(e, path);
    if (o == null) return null;
    final t = _str(o, 'text', path);
    final w = _cond(o, 'when', path, false);
    if (t == null || _hasErrorUnder('$path.')) return null;
    return TextDef(t, w);
  }

  ExampleDef? _example(Object? e, String path) {
    final o = _obj(e, path);
    if (o == null) return null;
    final inputs = <String, Object?>{};
    final ie = o['inputs'];
    final inputsPath = _sub(path, 'inputs');
    if (ie == null) {
      err(inputsPath, 'Pflichtfeld fehlt');
    } else if (ie is! _Obj) {
      err(inputsPath, 'Objekt erwartet');
    } else {
      for (final entry in ie.entries) {
        final v = entry.value;
        if (v is num || v is bool || v is String) {
          inputs[entry.key] = v;
        } else {
          err('$inputsPath.${entry.key}', 'Zahl, Text oder true/false erwartet');
        }
      }
    }
    final joinType = _str(o, 'joinType', path, required: false);
    final expected = <ExpectedPart>[];
    final ee = o['expectedParts'];
    final expectedPath = _sub(path, 'expectedParts');
    if (ee == null) {
      err(expectedPath, 'Pflichtfeld fehlt');
    } else if (ee is! List) {
      err(expectedPath, 'Liste erwartet');
    } else {
      for (var i = 0; i < ee.length; i++) {
        final pp = '$expectedPath[$i]';
        final po = _obj(ee[i], pp);
        if (po == null) continue;
        final n = _str(po, 'name', pp);
        final c = _int(po, 'count', pp);
        final l = _int(po, 'length', pp);
        final w = _int(po, 'width', pp);
        final t = _int(po, 'thickness', pp);
        if (n != null && c != null && l != null && w != null && t != null) {
          expected.add(ExpectedPart(n, c, l, w, t));
        }
      }
    }
    if (_hasErrorUnder(path)) return null;
    return ExampleDef(inputs, joinType, expected);
  }
}
