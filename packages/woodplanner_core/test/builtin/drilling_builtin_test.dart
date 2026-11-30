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

/// Alle Bohrungen (echte und interne) je Exemplar: keine zwei treffen sich.
void expectNoMeeting(AssemblyResult a) {
  final all = [...a.holes, ...a.internalHoles];
  final met = <String>[];
  for (final b in a.boxes) {
    final hs = [
      for (final h in all)
        if (h.partNumber == b.partNumber && h.instance == b.instance && h.diameter > 0) h
    ];
    for (var i = 0; i < hs.length; i++) {
      for (var j = i + 1; j < hs.length; j++) {
        if (hs[i].joint == hs[j].joint) continue;
        if (holesMeet(b, hs[i], hs[j])) met.add('${b.name}#${b.instance}: ${hs[i]} / ${hs[j]}');
      }
    }
  }
  expect(met, isEmpty);
}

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

  group('Schrauben im zweiten Teil (interne Bohrungen)', () {
    for (final id in ['sideboard', 'nachtschrank']) {
      test('$id Sockel 100: Rückwand- und Sockelschrauben im Boden', () {
        final (r, a) = run(id, v: {'sockel': 100});
        final boden = num(r, 'Boden/Deckel');
        final rw = [
          for (final h in a.internalHoles)
            if (h.partNumber == boden && h.joint == 'Rückwand an Boden/Deckel') h
        ];
        expect(rw, isNotEmpty);
        expect(rw.every((h) => h.internal && h.diameter == 2 && h.depth == 13), isTrue,
            reason: '$rw');
        expect(a.holes.every((h) => !h.internal), isTrue);
        expectNoMeeting(a);
        expect(a.warnings.where((w) => w.startsWith('Bohrungen kreuzen sich')), isEmpty);
        expect(cons(r, 'Schraube 4 × 30'), id == 'sideboard' ? 12 : 4);
        expect(cons(r, 'Schraube 3 × 16'), id == 'sideboard' ? 32 : 14);
      });
    }

    test('werkbank mit Ablage: Beinschrauben und Ablageschrauben in der Zarge', () {
      final (r, a) = run('werkbank');
      final qz = num(r, 'Querzarge unten');
      final leg = [
        for (final h in a.internalHoles)
          if (h.partNumber == qz && h.joint == 'Querzarge unten an Bein') h
      ];
      expect(leg, isNotEmpty);
      expect(leg.every((h) => h.diameter == 5 && h.depth == 50), isTrue, reason: '$leg');
      expectNoMeeting(a);
      expect(a.warnings.where((w) => w.startsWith('Bohrungen kreuzen sich')), isEmpty);
      expect(cons(r, 'Konstruktionsschraube 6 × 120'), 32);
      expect(cons(r, 'Schraube 4 × 40'), 16);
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
