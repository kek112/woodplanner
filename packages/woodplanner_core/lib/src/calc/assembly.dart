import '../def/project_type_def.dart';
import 'calculator.dart';
import 'param_values.dart';

/// Quader eines Teils im Zusammenbau (mm).
final class PartBox {
  final int partNumber;
  final String name;
  final int instance;
  final int x, y, z, dx, dy, dz;
  const PartBox(this.partNumber, this.name, this.instance, this.x, this.y,
      this.z, this.dx, this.dy, this.dz);

  @override
  bool operator ==(Object other) =>
      other is PartBox &&
      other.partNumber == partNumber &&
      other.name == name &&
      other.instance == instance &&
      other.x == x &&
      other.y == y &&
      other.z == z &&
      other.dx == dx &&
      other.dy == dy &&
      other.dz == dz;

  @override
  int get hashCode =>
      Object.hash(partNumber, name, instance, x, y, z, dx, dy, dz);

  @override
  String toString() =>
      'PartBox(partNumber=$partNumber, name=$name, instance=$instance, x=$x, y=$y, z=$z, dx=$dx, dy=$dy, dz=$dz)';
}

final class AssemblyResult {
  final List<PartBox> boxes;

  /// Teilnamen ohne Quader, in Stücklisten-Reihenfolge.
  final List<String> unplaced;
  final List<String> warnings;
  const AssemblyResult(this.boxes, this.unplaced, this.warnings);
}

/// Alle Paare (Reihenfolge wie in [boxes]), deren Quader sich echt
/// überschneiden; bloßes Berühren zählt nicht.
List<(PartBox, PartBox)> overlappingPairs(List<PartBox> boxes) {
  final pairs = <(PartBox, PartBox)>[];
  for (var i = 0; i < boxes.length; i++) {
    for (var j = i + 1; j < boxes.length; j++) {
      final p = boxes[i], q = boxes[j];
      if (p.x < q.x + q.dx &&
          q.x < p.x + p.dx &&
          p.y < q.y + q.dy &&
          q.y < p.y + p.dy &&
          p.z < q.z + q.dz &&
          q.z < p.z + p.dz) {
        pairs.add((p, q));
      }
    }
  }
  return pairs;
}

abstract final class Assembly {
  /// Höchstzahl an Quadern, die noch gezeichnet werden.
  static const int maxBoxes = 500;

  static const String tooManyBoxesWarning =
      'Zu viele Teile für die Zeichnung (über $maxBoxes).';

  /// Berechnet die 3D-Quader aller Teile mit `pos`. Wirft nie.
  static AssemblyResult layout(ProjectTypeDef def, ProjectInput input) =>
      layoutFromRun(def, Calculator.calculateRun(def, input));

  /// Wie [layout], aber aus einem bereits berechneten [run]. Wirft nie.
  /// Mehr als [maxBoxes] Quader: keine Quader, nur [tooManyBoxesWarning].
  static AssemblyResult layoutFromRun(ProjectTypeDef def, CalcRun run) {
    final lines = run.result.parts;
    final boxes = <PartBox>[];
    final unplaced = <String>[];
    final warnings = <String>[];
    var total = 0;
    for (var n = 0; n < lines.length; n++) {
      if (def.parts[run.partSources[n]].pos != null) total += lines[n].count;
    }
    if (total > maxBoxes) {
      return AssemblyResult(const [], [
        for (var n = 0; n < lines.length; n++)
          if (def.parts[run.partSources[n]].pos == null) lines[n].name,
      ], const [
        tooManyBoxesWarning
      ]);
    }
    for (var n = 0; n < lines.length; n++) {
      final line = lines[n];
      final idx = run.partSources[n];
      final src = def.parts[idx];
      final pos = src.pos;
      if (pos == null) {
        unplaced.add(line.name);
        continue;
      }
      final sizes = [line.lengthMm, line.widthMm, line.thicknessMm];
      final d = <String, int>{
        for (var k = 0; k < 3; k++) src.orient[k]: sizes[k],
      };
      final lineBoxes = <PartBox>[];
      var ok = true;
      for (var inst = 0; inst < line.count && ok; inst++) {
        final env = {...run.env, 'i': inst.toDouble()};
        final b = 'parts[$idx].pos';
        final x = evalFormulaInt(pos.x, '$b.x', env, warnings);
        final y = evalFormulaInt(pos.y, '$b.y', env, warnings);
        final z = evalFormulaInt(pos.z, '$b.z', env, warnings);
        if (x == null || y == null || z == null) {
          ok = false;
          break;
        }
        lineBoxes.add(PartBox(n + 1, line.name, inst, x, y, z, d['x']!,
            d['y']!, d['z']!));
      }
      if (ok) {
        boxes.addAll(lineBoxes);
      } else {
        unplaced.add(line.name);
      }
    }
    return AssemblyResult(boxes, unplaced, warnings);
  }
}
