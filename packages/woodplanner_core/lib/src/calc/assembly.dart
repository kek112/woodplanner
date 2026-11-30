import '../def/project_type_def.dart';
import 'calc_result.dart';
import 'calculator.dart';
import 'drilling.dart';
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

  /// Verbindungsmittel (Schrauben, Dübel, Taschenlöcher, Topfbänder,
  /// Montageplatten) als Weltpunkte.
  final List<Fastener> fasteners;

  /// Bohrungen und Markierungen pro Teil-Exemplar.
  final List<Hole> holes;

  /// Verbindungen ohne Lage (ohne `parts` oder mit Teil ohne Position).
  final List<String> unlocated;

  /// Interne Bohrungen (Schraubenweg im zweiten Teil, [Hole.internal]); nicht
  /// im Bohrplan, nur für Prüfungen.
  final List<Hole> internalHoles;
  const AssemblyResult(this.boxes, this.unplaced, this.warnings,
      {this.fasteners = const [],
      this.holes = const [],
      this.unlocated = const [],
      this.internalHoles = const []});
}

/// Quader eines Durchlaufs (ohne Obergrenze), siehe [computeBoxes].
final class BoxLayout {
  final List<PartBox> boxes;

  /// Teilnamen ohne Quader (ohne `pos` oder mit Formelfehler), Stücklisten-Reihenfolge.
  final List<String> unplaced;
  final List<String> warnings;
  const BoxLayout(this.boxes, this.unplaced, this.warnings);
}

/// Lage-Ergebnis eines Durchlaufs: Quader plus Verbindungsmittel/Bohrungen.
final class RunLayout {
  final BoxLayout boxes;
  final List<Fastener> fasteners;
  final List<Hole> holes;

  /// Warnungen zu Lage und Bohrungen (berühren sich nicht, zu nah am Rand, …).
  final List<String> warnings;
  final List<String> unlocated;
  final List<Hole> internalHoles;
  const RunLayout(
      this.boxes, this.fasteners, this.holes, this.warnings, this.unlocated,
      {this.internalHoles = const []});
}

/// Berechnet die Quader aller Teilzeilen mit `pos`. Wirft nie.
BoxLayout computeBoxes(ProjectTypeDef def, List<PartLine> lines,
    List<int> partSources, Map<String, double> env) {
  final boxes = <PartBox>[];
  final unplaced = <String>[];
  final warnings = <String>[];
  for (var n = 0; n < lines.length; n++) {
    final line = lines[n];
    final idx = partSources[n];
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
      final e = {...env, 'i': inst.toDouble()};
      final b = 'parts[$idx].pos';
      final x = evalFormulaInt(pos.x, '$b.x', e, warnings);
      final y = evalFormulaInt(pos.y, '$b.y', e, warnings);
      final z = evalFormulaInt(pos.z, '$b.z', e, warnings);
      if (x == null || y == null || z == null) {
        ok = false;
        break;
      }
      lineBoxes.add(
          PartBox(n + 1, line.name, inst, x, y, z, d['x']!, d['y']!, d['z']!));
    }
    if (ok) {
      boxes.addAll(lineBoxes);
    } else {
      unplaced.add(line.name);
    }
  }
  return BoxLayout(boxes, unplaced, warnings);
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
    final rl = run.layout;
    final unlocated = rl?.unlocated ?? const <String>[];
    var total = 0;
    for (var n = 0; n < lines.length; n++) {
      if (def.parts[run.partSources[n]].pos != null) total += lines[n].count;
    }
    if (total > maxBoxes) {
      return AssemblyResult(const [], [
        for (var n = 0; n < lines.length; n++)
          if (def.parts[run.partSources[n]].pos == null) lines[n].name,
      ], [
        tooManyBoxesWarning,
        ...?rl?.warnings,
      ], unlocated: unlocated);
    }
    if (rl == null) {
      final b = computeBoxes(def, lines, run.partSources, run.env);
      return AssemblyResult(b.boxes, b.unplaced, b.warnings);
    }
    return AssemblyResult(
        rl.boxes.boxes, rl.boxes.unplaced, [...rl.boxes.warnings, ...rl.warnings],
        fasteners: rl.fasteners,
        holes: rl.holes,
        unlocated: unlocated,
        internalHoles: rl.internalHoles);
  }
}
