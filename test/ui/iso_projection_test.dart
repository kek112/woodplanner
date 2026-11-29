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
}
