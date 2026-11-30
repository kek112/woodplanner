import '../catalog/catalog.dart';
import '../expr/expr.dart';

final class DefError {
  final String path;
  final String message;
  const DefError(this.path, this.message);

  @override
  bool operator ==(Object other) =>
      other is DefError && other.path == path && other.message == message;

  @override
  int get hashCode => Object.hash(path, message);

  @override
  String toString() => 'DefError(path=$path, message=$message)';
}

// Hinweis: `default` ist in Dart ein reserviertes Wort, daher `defaultValue`.
sealed class ParamDef {
  String get key;
  String get label;
  const ParamDef();
}

final class LengthParam extends ParamDef {
  @override
  final String key;
  @override
  final String label;
  final int defaultValue;
  final int min;
  final int max;
  const LengthParam(this.key, this.label, this.defaultValue, this.min, this.max);
}

final class IntParam extends ParamDef {
  @override
  final String key;
  @override
  final String label;
  final int defaultValue;
  final int min;
  final int max;
  const IntParam(this.key, this.label, this.defaultValue, this.min, this.max);
}

final class BoolParam extends ParamDef {
  @override
  final String key;
  @override
  final String label;
  final bool defaultValue;
  const BoolParam(this.key, this.label, this.defaultValue);
}

final class ChoiceParam extends ParamDef {
  @override
  final String key;
  @override
  final String label;
  final int defaultValue;
  final List<int> options;
  final List<String>? labels;
  const ChoiceParam(this.key, this.label, this.defaultValue, this.options,
      {this.labels});
}

final class MaterialParam extends ParamDef {
  @override
  final String key;
  @override
  final String label;
  final MaterialKind kind;
  final String defaultValue;
  const MaterialParam(this.key, this.label, this.kind, this.defaultValue);
}

/// Geparste Formel samt Quelltext.
final class Cond {
  final String src;
  final Expr expr;
  const Cond(this.src, this.expr);
}

/// Position eines Teils im Zusammenbau (Formeln für x, y, z in mm; `i` = Exemplar).
final class PosDef {
  final Cond x, y, z;
  const PosDef(this.x, this.y, this.z);
}

/// Scharniere eines Teils: Anzahl, Seite (Formeln, `i` = Exemplar), Anbauteil.
final class HingeDef {
  final Cond count;
  final Cond side;
  final String mount;
  const HingeDef({required this.count, required this.side, required this.mount});
}

final class PartDef {
  final String name;
  final Cond count;
  final Cond length;
  final Cond? width;
  final Cond? thickness;
  final String? material;
  final String? note;
  final Cond? whenCond;
  final PosDef? pos;
  final HingeDef? hinges;

  /// Buchstabe k = Achse der k-ten Größe (Länge, Breite, Stärke).
  final String orient;
  final int? step;
  const PartDef(this.name, this.count, this.length, this.width, this.thickness,
      this.material, this.note, this.whenCond,
      {this.pos, this.orient = 'xzy', this.step, this.hinges});
}

sealed class JoinMode {
  const JoinMode();
}

final class Chosen extends JoinMode {
  const Chosen();
}

final class Fixed extends JoinMode {
  final String consumable;
  final int? spacing;
  final int min;
  final int? perJoint;
  const Fixed(this.consumable, this.spacing, this.min, this.perJoint);

  @override
  bool operator ==(Object other) =>
      other is Fixed &&
      other.consumable == consumable &&
      other.spacing == spacing &&
      other.min == min &&
      other.perJoint == perJoint;

  @override
  int get hashCode => Object.hash(consumable, spacing, min, perJoint);

  @override
  String toString() =>
      'Fixed(consumable=$consumable, spacing=$spacing, min=$min, perJoint=$perJoint)';
}

final class JointDef {
  final String name;
  /// Nur bei gesetztem [parts] optional.
  final Cond? count;
  final Cond? length;
  final JoinMode mode;
  final Stock? stock;
  final Cond? thickness;
  final Cond? whenCond;

  /// Genau zwei Teilnamen, die die Verbindung bilden.
  final List<String>? parts;
  const JointDef(this.name, this.count, this.length, this.mode, this.stock,
      this.thickness, this.whenCond,
      {this.parts});
}

final class ConsumableDef {
  final String name;
  final Cond count;
  final String unit;
  final Cond? whenCond;
  const ConsumableDef(this.name, this.count, this.unit, this.whenCond);
}

final class ToolRef {
  final String? id;
  final String? name;
  final Cond? whenCond;
  const ToolRef(this.id, this.name, this.whenCond);
}

final class TextDef {
  final String text;
  final Cond? whenCond;
  const TextDef(this.text, this.whenCond);
}

final class ExpectedPart {
  final String name;
  final int count;
  final int length;
  final int width;
  final int thickness;
  const ExpectedPart(this.name, this.count, this.length, this.width, this.thickness);

  @override
  bool operator ==(Object other) =>
      other is ExpectedPart &&
      other.name == name &&
      other.count == count &&
      other.length == length &&
      other.width == width &&
      other.thickness == thickness;

  @override
  int get hashCode => Object.hash(name, count, length, width, thickness);
}

final class ExampleDef {
  /// Werte: num, bool oder String.
  final Map<String, Object?> inputs;
  final String? joinType;
  final List<ExpectedPart> expectedParts;
  const ExampleDef(this.inputs, this.joinType, this.expectedParts);
}

final class ProjectTypeDef {
  final int format;
  final String id;
  final String name;
  final int version;
  final String description;
  final List<ParamDef> parameters;
  final List<String> joinTypes;
  final Map<String, Cond> derived;
  final List<PartDef> parts;
  final List<JointDef> joints;
  final List<ConsumableDef> consumables;
  final List<ToolRef> tools;
  final List<TextDef> warnings;
  final List<TextDef> notes;
  final ExampleDef? example;
  final String sourceJson;
  const ProjectTypeDef(
    this.format,
    this.id,
    this.name,
    this.version,
    this.description,
    this.parameters,
    this.joinTypes,
    this.derived,
    this.parts,
    this.joints,
    this.consumables,
    this.tools,
    this.warnings,
    this.notes,
    this.example,
    this.sourceJson,
  );
}
