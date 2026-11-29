import 'package:flutter_test/flutter_test.dart';
import 'package:woodplanner/ui/projects/drilling/grouping.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

(CalcResult, AssemblyResult) run(String id) {
  final def = BuiltinTypes.get(id)!;
  final r = Calculator.calculateRun(def, defaults(def));
  return (r.result, Assembly.layoutFromRun(def, r));
}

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
}
