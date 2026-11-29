import 'package:flutter_test/flutter_test.dart';
import 'package:woodplanner/ui/projects/drilling/grouping.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

(CalcResult, AssemblyResult) run(String id, {String? join}) {
  final def = BuiltinTypes.get(id)!;
  final d = defaults(def);
  final r = Calculator.calculateRun(def, d.copyWith(joinType: join));
  return (r.result, Assembly.layoutFromRun(def, r));
}

Hole copy(Hole h, {double? distA, String? note, int? instance}) => Hole(
    partNumber: h.partNumber,
    instance: instance ?? h.instance,
    face: h.face,
    diameter: h.diameter,
    depth: h.depth,
    countersink: h.countersink,
    visible: h.visible,
    kind: h.kind,
    edgeA: h.edgeA,
    distA: distA ?? h.distA,
    edgeB: h.edgeB,
    distB: h.distB,
    joint: h.joint,
    note: note ?? h.note);

int partNo(CalcResult r, String name) =>
    r.parts.indexWhere((p) => p.name == name) + 1;

void main() {
  test('Sideboard: Seitenwand spiegelbildlich zusammengefasst', () {
    final (r, a) = run('sideboard');
    final s = groupHoles(a, r);
    final side = s.where((e) => e.partNumber == 1).toList();
    expect(side.length, 1);
    expect(side.single.title, '1 Seitenwand – 2× (spiegelbildlich)');
    expect(side.single.instances, [0, 1]);
  });

  test('Sideboard: Türen links/rechts spiegelbildlich', () {
    final (r, a) = run('sideboard');
    final n = r.parts.indexWhere((p) => p.name == 'Tür') + 1;
    final s = groupHoles(a, r).where((e) => e.partNumber == n).toList();
    expect(s.length, 1);
    expect(s.single.title, '$n Tür – 2× (spiegelbildlich)');
    expect(s.single.faces[Face.hinten], isNotEmpty);
  });

  test('Asymmetrische Bohrungen: getrennte Abschnitte links/rechts', () {
    final (r, a) = run('sideboard');
    final holes = [
      for (final h in a.holes)
        if (h.partNumber == 1 && h.instance == 1 && h.kind == FastenerKind.schraube)
          Hole(
              partNumber: h.partNumber,
              instance: h.instance,
              face: h.face,
              diameter: h.diameter,
              depth: h.depth,
              countersink: h.countersink,
              visible: h.visible,
              kind: h.kind,
              edgeA: h.edgeA,
              distA: h.distA + 5,
              edgeB: h.edgeB,
              distB: h.distB,
              joint: h.joint)
        else
          h
    ];
    final b = AssemblyResult(a.boxes, a.unplaced, a.warnings,
        fasteners: a.fasteners, holes: holes, unlocated: a.unlocated);
    final side = groupHoles(b, r).where((e) => e.partNumber == 1).toList();
    expect(side.map((e) => e.title).toList(),
        ['1 Seitenwand links', '1 Seitenwand rechts']);
    expect(side.map((e) => e.instances).toList(), [[0], [1]]);
  });

  test('Werkbank: Beine als ein Abschnitt (spiegelbildlich), keine Nummern', () {
    final (r, a) = run('werkbank');
    final n = partNo(r, 'Bein');
    final s = groupHoles(a, r).where((e) => e.partNumber == n).toList();
    expect(s.map((e) => e.title).toList(), ['$n Bein – 4× (spiegelbildlich)']);
    expect(s.single.instances, [0, 1, 2, 3]);
  });

  test('Dübel: Boden/Deckel gleich gebohrt → 2× ohne spiegelbildlich', () {
    final (r, a) = run('sideboard', join: 'duebel');
    final n = partNo(r, 'Boden/Deckel');
    final s = groupHoles(a, r).where((e) => e.partNumber == n).toList();
    expect(s.map((e) => e.title).toList(), ['$n Boden/Deckel – 2×']);
  });

  test('Mittige Bohrung (Kante bei Gleichstand) bricht die Spiegelung nicht', () {
    final (r, a) = run('sideboard');
    // Seitenwand rechts: eine Bohrung von der anderen Kante bemaßt, gleiche Lage.
    final box = a.boxes.firstWhere((b) => b.partNumber == 1 && b.instance == 1);
    var done = false;
    final holes = [
      for (final h in a.holes)
        if (!done && h.partNumber == 1 && h.instance == 1 && h.kind == FastenerKind.schraube)
          () {
            done = true;
            final span = boxSize(box, h.edgeA.axis).toDouble();
            return Hole(
                partNumber: h.partNumber,
                instance: h.instance,
                face: h.face,
                diameter: h.diameter,
                depth: h.depth,
                countersink: h.countersink,
                visible: h.visible,
                kind: h.kind,
                edgeA: Face.of(h.edgeA.axis, !h.edgeA.isMax),
                distA: span - h.distA,
                edgeB: h.edgeB,
                distB: h.distB,
                joint: h.joint);
          }()
        else
          h
    ];
    final b = AssemblyResult(a.boxes, a.unplaced, a.warnings,
        fasteners: a.fasteners, holes: holes, unlocated: a.unlocated);
    final side = groupHoles(b, r).where((e) => e.partNumber == 1).toList();
    expect(side.map((e) => e.title).toList(), ['1 Seitenwand – 2× (spiegelbildlich)']);
  });

  test('Mehr als zwei Abschnitte: Lagenamen aus allen Achsen', () {
    final (r, a) = run('werkbank');
    final n = partNo(r, 'Bein');
    // Jedes Bein bekommt eine eigene, abweichende Bohrung → 4 Abschnitte.
    final extra = [
      for (final b in a.boxes)
        if (b.partNumber == n)
          copy(a.holes.firstWhere((h) => h.partNumber == n),
              instance: b.instance, distA: 300.0 + 10 * b.instance)
    ];
    final c = AssemblyResult(a.boxes, a.unplaced, a.warnings,
        fasteners: a.fasteners, holes: [...a.holes, ...extra], unlocated: a.unlocated);
    final titles = [for (final e in groupHoles(c, r)) if (e.partNumber == n) e.title];
    expect(titles.toSet(), {
      '$n Bein links hinten',
      '$n Bein rechts hinten',
      '$n Bein links vorne',
      '$n Bein rechts vorne',
    });
  });

  test('Verschiedene Hinweistexte: kein Absturz, getrennte Abschnitte', () {
    final (r, a) = run('sideboard');
    final holes = [
      for (final h in a.holes)
        if (h.partNumber == 1 && h.kind == FastenerKind.montageplatte)
          copy(h, note: 'Hinweis ${h.instance}')
        else
          h
    ];
    final b = AssemblyResult(a.boxes, a.unplaced, a.warnings,
        fasteners: a.fasteners, holes: holes, unlocated: a.unlocated);
    final side = groupHoles(b, r).where((e) => e.partNumber == 1).toList();
    expect(side.map((e) => e.title).toList(),
        ['1 Seitenwand links', '1 Seitenwand rechts']);
  });

  test('Exemplare ohne Bohrungen ergeben keinen Abschnitt', () {
    final (r, a) = run('sideboard');
    final holes = [
      for (final h in a.holes)
        if (!(h.partNumber == 1 && h.instance == 1)) h
    ];
    final b = AssemblyResult(a.boxes, a.unplaced, a.warnings,
        fasteners: a.fasteners, holes: holes, unlocated: a.unlocated);
    final side = groupHoles(b, r).where((e) => e.partNumber == 1).toList();
    expect(side.map((e) => e.instances).toList(), [[0]]);
    expect(side.single.title, '1 Seitenwand');
  });
}
