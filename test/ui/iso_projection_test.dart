import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:woodplanner/ui/projects/drawing/iso_projection.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

PartBox _box(int n, int x, int y, int z, int dx, int dy, int dz) =>
    PartBox(n, 'T$n', 0, x, y, z, dx, dy, dz);

void main() {
  test('isoProject', () {
    expect(isoProject(0, 0, 0), Offset.zero);
    final p = isoProject(100, 0, 0);
    expect(p.dx, closeTo(86.60, 0.01));
    expect(p.dy, closeTo(50.0, 0.001));
    final h = isoProject(0, 100, 0);
    expect(h.dx, 0);
    expect(h.dy, -100);
  });

  test('explode zieht Quader von der Hüllenmitte weg', () {
    // Hülle 0..300, Mitte 150; Quadermitten 50 und 250 → ±100 × 0,5 = ±50.
    final a = _box(1, 0, 0, 0, 100, 10, 10);
    final b = _box(2, 200, 0, 0, 100, 10, 10);
    final r = explode([a, b], 0.5);
    expect(r[0].x, -50);
    expect(r[1].x, 250);
    expect(r[0].y, 0);
    expect(r[0].dx, 100);
    expect(r[1].partNumber, 2);
  });

  test('explode mit Faktor 0 lässt alles unverändert', () {
    final boxes = [_box(1, 0, 0, 0, 100, 10, 10), _box(2, 200, 5, 7, 100, 10, 10)];
    expect(explode(boxes, 0), boxes);
  });

  test('explode rundet auf ganze mm', () {
    final r = explode([_box(1, 0, 0, 0, 1, 1, 1), _box(2, 2, 0, 0, 1, 1, 1)], 0.4);
    expect(r[0].x, isA<int>());
  });

  test('isoBounds umschließt alle Eckpunkte', () {
    final b = _box(1, 0, 0, 0, 100, 50, 200);
    final r = isoBounds([b]);
    // links: (0,*,z=200) → -173,2; rechts: (100,*,0) → 86,6
    expect(r.left, closeTo(-200 * 0.8660254, 0.01));
    expect(r.right, closeTo(100 * 0.8660254, 0.01));
    expect(r.top, closeTo(-50, 0.01));
    expect(r.bottom, closeTo(150, 0.01));
    expect(isoBounds([]), Rect.zero);
  });

  test('paintOrder: hinten vor vorne', () {
    final front = _box(1, 0, 0, 500, 10, 10, 10);
    final back = _box(2, 0, 0, 0, 10, 10, 10);
    expect(paintOrder([front, back]).map((b) => b.partNumber), [2, 1]);
  });

  test('IsoFit passt mit Rand ein', () {
    final fit = IsoFit.compute(const Rect.fromLTWH(-50, -50, 100, 50), const Size(232, 132));
    expect(fit.scale, closeTo(2, 1e-9));
    final tl = fit.apply(const Offset(-50, -50));
    expect(tl.dx, closeTo(16, 1e-9));
    expect(tl.dy, closeTo(16, 1e-9));
  });

  List<PartBox> builtin(String id, double f, [Map<String, int> v = const {}]) {
    final def = BuiltinTypes.get(id)!;
    final d = defaults(def);
    final inp = d.copyWith(values: {
      ...d.values,
      for (final e in v.entries) e.key: NumValue(e.value),
    });
    return explode(Assembly.layout(def, inp).boxes, f);
  }

  test('paintOrder: Sideboard Abstand 0,4 – Fachboden vor beiden Türen', () {
    final order = paintOrder(builtin('sideboard', 0.4));
    final shelf = order.indexWhere((b) => b.name == 'Fachboden');
    final doors = [
      for (var i = 0; i < order.length; i++)
        if (order[i].name == 'Tür') i
    ];
    expect(doors.length, 2);
    for (final d in doors) {
      expect(shelf, lessThan(d));
    }
  });

  test('paintOrder: Werkbank Abstand 0 – Beine und Zargen oben vor Arbeitsplatte',
      () {
    final order = paintOrder(builtin('werkbank', 0));
    final top = order.indexWhere((b) => b.name == 'Arbeitsplatte');
    final before = [
      for (var i = 0; i < order.length; i++)
        if (order[i].name == 'Bein' || order[i].name.endsWith('zarge oben')) i
    ];
    expect(before.length, 8);
    for (final i in before) {
      expect(i, lessThan(top), reason: order[i].toString());
    }
  });

  // Silhouetten überlappen echt (Trennachsen x−z, y−x, y−z).
  bool screenOverlap(PartBox a, PartBox b) {
    (double, double) proj(PartBox q, int ax, int ay, int az) {
      var lo = double.infinity, hi = -double.infinity;
      for (final x in [q.x, q.x + q.dx]) {
        for (final y in [q.y, q.y + q.dy]) {
          for (final z in [q.z, q.z + q.dz]) {
            final v = (ax * x + ay * y + az * z).toDouble();
            lo = math.min(lo, v);
            hi = math.max(hi, v);
          }
        }
      }
      return (lo, hi);
    }

    for (final (ax, ay, az) in const [(1, 0, -1), (-1, 1, 0), (0, 1, -1)]) {
      final p = proj(a, ax, ay, az), q = proj(b, ax, ay, az);
      if (p.$2 <= q.$1 || q.$2 <= p.$1) return false;
    }
    return true;
  }

  bool behind(PartBox a, PartBox b) =>
      a.x + a.dx <= b.x || a.y + a.dy <= b.y || a.z + a.dz <= b.z;

  for (final f in [0.0, 0.4, 1.0]) {
    for (final (id, v) in const [
      ('sideboard', <String, int>{}),
      ('sideboard', {'sockel': 100}),
      ('nachtschrank', <String, int>{}),
      ('werkbank', <String, int>{}),
    ]) {
      test('paintOrder: keine falsch sortierten Paare ($id $v, Abstand $f)', () {
        final order = paintOrder(builtin(id, f, v));
        final bad = <String>[];
        for (var i = 0; i < order.length; i++) {
          for (var j = i + 1; j < order.length; j++) {
            final a = order[i], b = order[j];
            // b liegt vor a gezeichnet hinten, obwohl es hinter a liegt.
            if (behind(b, a) && !behind(a, b) && screenOverlap(a, b)) {
              bad.add('${b.name}#${b.instance} vor ${a.name}#${a.instance}');
            }
          }
        }
        expect(bad, isEmpty);
      });
    }
  }
}
