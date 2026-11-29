import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void _near(List<double> a, List<double> b) {
  expect(a.length, b.length);
  for (var i = 0; i < a.length; i++) {
    expect(a[i], closeTo(b[i], 1e-9), reason: 'Index $i');
  }
}

void main() {
  group('distribute', () {
    test('400, 3', () => _near(distribute(400, 3), [50, 200, 350]));
    test('800, 6',
        () => _near(distribute(800, 6), [50, 190, 330, 470, 610, 750]));
    test('70, 2', () => _near(distribute(70, 2), [70 / 3, 140 / 3]));
    test('300, 1', () => _near(distribute(300, 1), [150]));
    test('100, 2: zu kurz für 50-mm-Rand → gleichmäßig',
        () => _near(distribute(100, 2), [100 / 3, 200 / 3]));
    test('140, 3: (140−100) < 2·25 → gleichmäßig',
        () => _near(distribute(140, 3), [35, 70, 105]));
    test('150, 3: (150−100) = 2·25 → 50 vom Ende',
        () => _near(distribute(150, 3), [50, 75, 100]));
    test('0 Stück', () => expect(distribute(300, 0), isEmpty));
  });

  group('findContacts', () {
    const sides = [
      PartBox(1, 'Seitenwand', 0, 0, 0, 0, 18, 400, 300),
      PartBox(1, 'Seitenwand', 1, 582, 0, 0, 18, 400, 300),
    ];
    const floor = [PartBox(2, 'Boden', 0, 18, 0, 0, 564, 18, 300)];

    test('Korpus: 2 Flächen, axis 0, Länge 300 (z), Breite 18 (y)', () {
      final c = findContacts(sides, floor);
      expect(c.length, 2);
      for (final f in c) {
        expect(f.axis, 0);
        expect(f.lenAxis, 2);
        expect(f.widAxis, 1);
        expect(f.lenEnd - f.lenStart, 300);
        expect(f.widEnd - f.widStart, 18);
        expect(f.b, floor.single);
      }
      expect(c[0].plane, 18);
      expect(c[0].a.instance, 0);
      expect(c[1].plane, 582);
      expect(c[1].a.instance, 1);
    });

    test('Kantenberührung ohne Fläche → 0', () {
      const a = [PartBox(1, 'A', 0, 0, 0, 0, 10, 10, 10)];
      const b = [PartBox(2, 'B', 0, 10, 10, 0, 10, 10, 10)];
      expect(findContacts(a, b), isEmpty);
      const p = [PartBox(2, 'P', 0, 10, 10, 10, 10, 10, 10)];
      expect(findContacts(a, p), isEmpty);
    });

    test('Abstand → 0, Überlappung → 0', () {
      const a = [PartBox(1, 'A', 0, 0, 0, 0, 10, 10, 10)];
      expect(findContacts(a, const [PartBox(2, 'B', 0, 11, 0, 0, 10, 10, 10)]),
          isEmpty);
      expect(findContacts(a, const [PartBox(2, 'B', 0, 5, 0, 0, 10, 10, 10)]),
          isEmpty);
    });

    test('Gleichstand: y ist Länge, sonst x', () {
      const a = [PartBox(1, 'A', 0, 0, 0, 0, 70, 70, 70)];
      final cx = findContacts(a, const [PartBox(2, 'B', 0, 70, 0, 0, 70, 70, 70)]);
      expect(cx.single.lenAxis, 1);
      expect(cx.single.widAxis, 2);
      final cy = findContacts(a, const [PartBox(2, 'B', 0, 0, 70, 0, 70, 70, 70)]);
      expect(cy.single.axis, 1);
      expect(cy.single.lenAxis, 0);
      expect(cy.single.widAxis, 2);
    });

    test('Face-Namen', () {
      expect(Face.links.jsonName, 'links');
      expect(Face.hinten.label, 'hinten');
      expect(Face.of(2, true), Face.vorne);
      expect(Face.of(1, false), Face.unten);
    });
  });
}
