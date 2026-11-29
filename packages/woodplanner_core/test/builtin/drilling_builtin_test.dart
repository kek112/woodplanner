import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

(CalcResult, AssemblyResult) run(String id, {Map<String, int> v = const {}}) {
  final def = BuiltinTypes.get(id)!;
  final d = defaults(def);
  final input = d.copyWith(values: {
    ...d.values,
    for (final e in v.entries) e.key: NumValue(e.value),
  });
  final r = Calculator.calculateRun(def, input);
  return (r.result, Assembly.layoutFromRun(def, r));
}

int? cons(CalcResult r, String name) {
  for (final c in r.consumables) {
    if (c.name == name) return c.count;
  }
  return null;
}

/// Teilnummer (1-basiert, Stücklistenreihenfolge) des ersten Teils mit Namen.
int num(CalcResult r, String name) =>
    r.parts.indexWhere((p) => p.name == name) + 1;

List<Hole> holes(CalcResult r, AssemblyResult a, String part,
        {int? inst, FastenerKind? kind, String? joint}) =>
    [
      for (final h in a.holes)
        if (h.partNumber == num(r, part) &&
            (inst == null || h.instance == inst) &&
            (kind == null || h.kind == kind) &&
            (joint == null || h.joint == joint))
          h
    ];

void main() {
  group('Sideboard', () {
    test('Mengen und Topfbänder', () {
      final (r, a) = run('sideboard');
      expect(cons(r, 'Schraube 3 × 16'), 34);
      expect(cons(r, 'Spanplattenschraube 4 × 40'), 12);
      final cups = holes(r, a, 'Tür', kind: FastenerKind.topfband);
      expect(cups.length, 4);
      for (final h in cups) {
        expect(h.distA, closeTo(22.5, 1e-9));
        expect(h.edgeA, h.instance == 0 ? Face.links : Face.rechts);
      }
      final plates =
          holes(r, a, 'Seitenwand', kind: FastenerKind.montageplatte);
      expect(plates.length, 4);
      expect(plates.map((h) => h.instance).toSet(), {0, 1});
      expect(a.unlocated, isEmpty);
    });

    test('Schraubenbohrungen linke Seitenwand', () {
      final (r, a) = run('sideboard');
      final hs = holes(r, a, 'Seitenwand',
          inst: 0, kind: FastenerKind.schraube, joint: 'Boden/Deckel an Seitenwand');
      expect(hs.length, 6);
      for (final h in hs) {
        expect(h.face, Face.links);
        expect(h.visible, isTrue);
        expect(h.distA, closeTo(9, 1e-9));
        expect(h.edgeB, Face.hinten);
      }
      expect(hs.map((h) => h.edgeA).toSet(), {Face.unten, Face.oben});
      expect(hs.map((h) => h.distB).toSet(), {50, 200, 350});
    });

    test('mit Sockel 100', () {
      final (r, a) = run('sideboard', v: {'sockel': 100});
      expect(cons(r, 'Schraube 4 × 30'), 12);
      final hs = holes(r, a, 'Sockelblende vorn/hinten', joint: 'Sockelecken');
      expect(hs, isNotEmpty);
      expect(hs.every((h) => h.visible), isTrue);
      expect(hs.map((h) => h.distB.toStringAsFixed(2)).toSet(),
          containsAll(['33.33', '66.67']));
      expect(a.unlocated, isEmpty);
    });
  });

  group('Nachtschrank', () {
    test('Sockel 100', () {
      final (r, _) = run('nachtschrank', v: {'sockel': 100});
      expect(cons(r, 'Schraube 4 × 30'), 4);
    });
    test('Anschlag rechts', () {
      final (r, a) = run('nachtschrank', v: {'anschlag': 1});
      final cups = holes(r, a, 'Tür', kind: FastenerKind.topfband);
      expect(cups, isNotEmpty);
      expect(cups.every((h) => h.edgeA == Face.rechts && h.distA == 22.5), isTrue);
      final plates = holes(r, a, 'Seitenwand', kind: FastenerKind.montageplatte);
      expect(plates, isNotEmpty);
      expect(plates.every((h) => h.instance == 1), isTrue);
    });
    test('Anschlag links ist Standard', () {
      final (r, a) = run('nachtschrank');
      final cups = holes(r, a, 'Tür', kind: FastenerKind.topfband);
      expect(cups.every((h) => h.edgeA == Face.links), isTrue);
    });
  });

  group('Werkbank', () {
    test('Mengen und Beinbohrungen', () {
      final (r, a) = run('werkbank');
      expect(cons(r, 'Konstruktionsschraube 6 × 120'), 32);
      expect(cons(r, 'Schraube 4 × 40'), 16);
      final hs = [
        for (final h in a.holes)
          if (h.partNumber == num(r, 'Bein') && h.joint == 'Längszarge oben an Bein') h
      ];
      expect(hs.length, 8); // 4 Beine x 2
      expect(hs.every((h) => h.diameter == 4), isTrue);
      final d = [
        for (final h in hs) h.edgeA == Face.oben ? h.distA : h.distB
      ];
      expect(d.every((x) => (x - 70 / 3).abs() < 1e-6 || (x - 140 / 3).abs() < 1e-6),
          isTrue,
          reason: '$d');
      final q = [
        for (final h in a.holes)
          if (h.partNumber == num(r, 'Bein') && h.joint == 'Querzarge oben an Bein')
            h.edgeA == Face.oben ? h.distA : h.distB
      ];
      expect(q.length, 8);
      expect(q.every((x) => (x - 70 / 3 - 8).abs() < 1e-6 || (x - 140 / 3 - 8).abs() < 1e-6),
          isTrue,
          reason: '$q');
    });
  });

  test('alle: valide, keine Abweichungen, nur erwartete Warnungen', () {
    for (final id in ['sideboard', 'nachtschrank', 'werkbank']) {
      final rep = Validator.validate(BuiltinTypes.get(id)!.sourceJson);
      expect(rep.errors, isEmpty, reason: id);
      expect(rep.exampleDiffs, isEmpty, reason: id);
      expect(rep.warnings.where((w) => !w.contains('überlappen')), isEmpty,
          reason: '$id ${rep.warnings}');
      final (r, a) = run(id);
      expect(a.warnings, isEmpty, reason: id);
      expect(r.warnings, isEmpty, reason: id);
    }
  });

  test('Prompt dokumentiert Lage', () {
    final p = PromptGenerator.generate();
    expect(p, contains('Verbindungen mit Lage'));
    expect(p, contains('hinges'));
  });
}
