import 'dart:convert';

import '../catalog/catalog.dart';
import '../def/project_type_def.dart';

sealed class ParamValue {
  const ParamValue();
}

/// Zahl; Bool als 0/1, Auswahl als gewählter Wert.
final class NumValue extends ParamValue {
  final int value;
  const NumValue(this.value);

  @override
  bool operator ==(Object other) => other is NumValue && other.value == value;
  @override
  int get hashCode => value.hashCode;
  @override
  String toString() => 'NumValue(value=$value)';
}

/// Material aus dem Katalog (materialId) oder eigene Stärke (customMm).
final class MatValue extends ParamValue {
  final String? materialId;
  final int? customMm;
  final MaterialKind kind;
  const MatValue(this.materialId, this.customMm, this.kind);

  @override
  bool operator ==(Object other) =>
      other is MatValue &&
      other.materialId == materialId &&
      other.customMm == customMm &&
      other.kind == kind;
  @override
  int get hashCode => Object.hash(materialId, customMm, kind);
  @override
  String toString() =>
      'MatValue(materialId=$materialId, customMm=$customMm, kind=$kind)';
}

final class ProjectInput {
  final Map<String, ParamValue> values;
  final String joinType;
  const ProjectInput(this.values, this.joinType);

  ProjectInput copyWith({Map<String, ParamValue>? values, String? joinType}) =>
      ProjectInput(values ?? this.values, joinType ?? this.joinType);

  @override
  bool operator ==(Object other) =>
      other is ProjectInput &&
      other.joinType == joinType &&
      other.values.length == values.length &&
      values.entries.every((e) => other.values[e.key] == e.value &&
          other.values.containsKey(e.key));
  @override
  int get hashCode => Object.hash(
      joinType,
      Object.hashAllUnordered(
          values.entries.map((e) => Object.hash(e.key, e.value))));
  @override
  String toString() => 'ProjectInput(values=$values, joinType=$joinType)';
}

const int _intMin = -2147483648;
const int _intMax = 2147483647;

abstract final class ParamValuesCodec {
  static String encode(ProjectInput input) {
    final values = <String, Object?>{};
    input.values.forEach((k, v) {
      values[k] = switch (v) {
        NumValue() => v.value,
        MatValue() => v.materialId != null
            ? <String, Object?>{'material': v.materialId}
            : <String, Object?>{'customMm': v.customMm, 'kind': v.kind.jsonName},
      };
    });
    return jsonEncode(<String, Object?>{
      'joinType': input.joinType,
      'values': values,
    });
  }

  /// Wirft [FormatException] bei kaputtem JSON; inhaltliche Abweichungen behandelt [reconcile].
  static ProjectInput decode(String json) {
    try {
      final root = jsonDecode(json);
      if (root is! Map<String, dynamic>) {
        throw const FormatException('Kein JSON-Objekt');
      }
      final joinType =
          root.containsKey('joinType') ? _content(root['joinType']) : '';
      final values = <String, ParamValue>{};
      if (root.containsKey('values')) {
        final vs = root['values'];
        if (vs is! Map<String, dynamic>) {
          throw const FormatException('values ist kein Objekt');
        }
        for (final e in vs.entries) {
          values[e.key] = _decodeValue(e.value);
        }
      }
      return ProjectInput(values, joinType);
    } on FormatException catch (e) {
      throw FormatException('Ungültige Parameterwerte: ${e.message}');
    } catch (e) {
      throw FormatException('Ungültige Parameterwerte: $e');
    }
  }

  /// Entspricht Kotlin `jsonPrimitive.content`; Objekte/Listen sind ein Fehler.
  static String _content(Object? e) {
    if (e == null) return 'null';
    if (e is String) return e;
    if (e is num || e is bool) return e.toString();
    throw const FormatException('Primitive erwartet');
  }

  static int? _intOrNull(Object? e) {
    if (e is int) return (e >= _intMin && e <= _intMax) ? e : null;
    if (e is String) {
      final n = int.tryParse(e);
      return (n != null && n >= _intMin && n <= _intMax) ? n : null;
    }
    if (e is Map || e is List) throw const FormatException('Primitive erwartet');
    return null;
  }

  static ParamValue _decodeValue(Object? e) {
    if (e is! Map<String, dynamic>) {
      if (e is List) throw const FormatException('Objekt erwartet');
      final n = _intOrNull(e);
      if (n == null) throw FormatException('Keine Ganzzahl: $e');
      return NumValue(n);
    }
    String? id;
    if (e.containsKey('material') && e['material'] != null) {
      id = _content(e['material']);
    }
    MaterialKind? kind;
    if (e.containsKey('kind')) kind = MaterialKind.fromJson(_content(e['kind']));
    if (id != null) {
      return MatValue(id, null, kind ?? Catalog.material(id)?.kind ?? MaterialKind.platte);
    }
    final mm = e.containsKey('customMm') ? _intOrNull(e['customMm']) : null;
    return MatValue(null, mm, kind ?? MaterialKind.platte);
  }
}

ParamValue _defaultValue(ParamDef p) => switch (p) {
      LengthParam() => NumValue(p.defaultValue),
      IntParam() => NumValue(p.defaultValue),
      BoolParam() => NumValue(p.defaultValue ? 1 : 0),
      ChoiceParam() => NumValue(p.defaultValue),
      MaterialParam() => MatValue(p.defaultValue, null, p.kind),
    };

ProjectInput defaults(ProjectTypeDef def) => ProjectInput(
      {for (final p in def.parameters) p.key: _defaultValue(p)},
      def.joinTypes.isEmpty ? '' : def.joinTypes.first,
    );

/// Passt gespeicherte Werte an die (ggf. geänderte) Definition an.
ProjectInput reconcile(ProjectTypeDef def, ProjectInput stored) {
  final values = <String, ParamValue>{};
  for (final p in def.parameters) {
    final v = stored.values[p.key];
    values[p.key] = (v != null && _fits(p, v)) ? v : _defaultValue(p);
  }
  final jt = def.joinTypes.contains(stored.joinType)
      ? stored.joinType
      : (def.joinTypes.isEmpty ? '' : def.joinTypes.first);
  return ProjectInput(values, jt);
}

bool _fits(ParamDef p, ParamValue v) => switch (p) {
      LengthParam() || IntParam() => v is NumValue,
      BoolParam() => v is NumValue && (v.value == 0 || v.value == 1),
      ChoiceParam() => v is NumValue && p.options.contains(v.value),
      MaterialParam() => v is MatValue &&
          v.kind == p.kind &&
          (v.materialId != null
              ? Catalog.material(v.materialId!)?.kind == p.kind
              : (v.customMm ?? 0) > 0),
    };
