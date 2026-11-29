bool _listEq<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

final class PartLine {
  final String name;
  final int count;
  final int lengthMm;
  final int widthMm;
  final int thicknessMm;
  final String material;
  final String? note;
  const PartLine(this.name, this.count, this.lengthMm, this.widthMm,
      this.thicknessMm, this.material, this.note);

  @override
  bool operator ==(Object other) =>
      other is PartLine &&
      other.name == name &&
      other.count == count &&
      other.lengthMm == lengthMm &&
      other.widthMm == widthMm &&
      other.thicknessMm == thicknessMm &&
      other.material == material &&
      other.note == note;
  @override
  int get hashCode =>
      Object.hash(name, count, lengthMm, widthMm, thicknessMm, material, note);
  @override
  String toString() =>
      'PartLine(name=$name, count=$count, lengthMm=$lengthMm, widthMm=$widthMm, thicknessMm=$thicknessMm, material=$material, note=$note)';
}

final class ToolLine {
  final String name;
  final String? note;
  final bool inCatalog;
  const ToolLine(this.name, this.note, this.inCatalog);

  @override
  bool operator ==(Object other) =>
      other is ToolLine &&
      other.name == name &&
      other.note == note &&
      other.inCatalog == inCatalog;
  @override
  int get hashCode => Object.hash(name, note, inCatalog);
  @override
  String toString() => 'ToolLine(name=$name, note=$note, inCatalog=$inCatalog)';
}

final class ConsumableLine {
  final String name;
  final int count;
  final String unit;
  const ConsumableLine(this.name, this.count, this.unit);

  @override
  bool operator ==(Object other) =>
      other is ConsumableLine &&
      other.name == name &&
      other.count == count &&
      other.unit == unit;
  @override
  int get hashCode => Object.hash(name, count, unit);
  @override
  String toString() => 'ConsumableLine(name=$name, count=$count, unit=$unit)';
}

final class CalcResult {
  final List<PartLine> parts;
  final List<ToolLine> tools;
  final List<ConsumableLine> consumables;
  final List<String> warnings;
  final List<String> notes;
  const CalcResult(
      this.parts, this.tools, this.consumables, this.warnings, this.notes);

  @override
  bool operator ==(Object other) =>
      other is CalcResult &&
      _listEq(other.parts, parts) &&
      _listEq(other.tools, tools) &&
      _listEq(other.consumables, consumables) &&
      _listEq(other.warnings, warnings) &&
      _listEq(other.notes, notes);
  @override
  int get hashCode => Object.hash(Object.hashAll(parts), Object.hashAll(tools),
      Object.hashAll(consumables), Object.hashAll(warnings), Object.hashAll(notes));
  @override
  String toString() =>
      'CalcResult(parts=$parts, tools=$tools, consumables=$consumables, warnings=$warnings, notes=$notes)';
}
