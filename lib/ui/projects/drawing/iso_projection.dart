import 'dart:math' as math;
import 'dart:ui';

import 'package:woodplanner_core/woodplanner_core.dart';

final double _cos30 = math.cos(math.pi / 6);
const double _sin30 = 0.5;

/// Isometrisch (30°) von vorn rechts oben. x = Breite, y = Höhe, z = Tiefe.
Offset isoProject(double x, double y, double z) =>
    Offset((x - z) * _cos30, -y + (x + z) * _sin30);

/// Zieht die Quader auseinander: Versatz = (Quadermitte − Hüllenmitte) ×
/// [factor], je Achse auf ganze mm gerundet.
List<PartBox> explode(List<PartBox> boxes, double factor) {
  if (boxes.isEmpty || factor == 0) return List.of(boxes);
  var minX = boxes.first.x, minY = boxes.first.y, minZ = boxes.first.z;
  var maxX = minX + boxes.first.dx;
  var maxY = minY + boxes.first.dy;
  var maxZ = minZ + boxes.first.dz;
  for (final b in boxes) {
    minX = math.min(minX, b.x);
    minY = math.min(minY, b.y);
    minZ = math.min(minZ, b.z);
    maxX = math.max(maxX, b.x + b.dx);
    maxY = math.max(maxY, b.y + b.dy);
    maxZ = math.max(maxZ, b.z + b.dz);
  }
  final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2, cz = (minZ + maxZ) / 2;
  int shift(int pos, int size, double c) =>
      pos + ((pos + size / 2 - c) * factor).round();
  return [
    for (final b in boxes)
      PartBox(b.partNumber, b.name, b.instance, shift(b.x, b.dx, cx),
          shift(b.y, b.dy, cy), shift(b.z, b.dz, cz), b.dx, b.dy, b.dz),
  ];
}

/// Die sechs Eckpunkte der Silhouette (oben hinten links beginnend, im
/// Uhrzeigersinn) in Zeichenkoordinaten vor Skalierung.
List<Offset> isoHexagon(PartBox b) {
  final x0 = b.x.toDouble(), x1 = (b.x + b.dx).toDouble();
  final y0 = b.y.toDouble(), y1 = (b.y + b.dy).toDouble();
  final z0 = b.z.toDouble(), z1 = (b.z + b.dz).toDouble();
  return [
    isoProject(x0, y1, z0),
    isoProject(x1, y1, z0),
    isoProject(x1, y0, z0),
    isoProject(x1, y0, z1),
    isoProject(x0, y0, z1),
    isoProject(x0, y1, z1),
  ];
}

/// Umgebendes Rechteck aller projizierten Quader.
Rect isoBounds(List<PartBox> boxes) {
  Rect? r;
  for (final b in boxes) {
    for (final p in isoHexagon(b)) {
      r = r == null ? Rect.fromPoints(p, p) : r.expandToInclude(Rect.fromPoints(p, p));
    }
  }
  return r ?? Rect.zero;
}

/// Zeichenreihenfolge hinten nach vorn. Der Betrachter sitzt bei +x, +y, +z:
/// A kommt vor B, wenn A auf einer Achse ganz hinter B liegt und sich die
/// Silhouetten überdecken (topologische Sortierung). Zyklen und freie Wahl
/// entscheidet die Summe der Mittelpunkt-Koordinaten. O(n²).
List<PartBox> paintOrder(List<PartBox> boxes) {
  final n = boxes.length;
  double key(PartBox b) => b.x + b.dx / 2 + b.y + b.dy / 2 + b.z + b.dz / 2;
  final keys = [for (final b in boxes) key(b)];
  final succ = List<List<int>>.generate(n, (_) => <int>[]);
  final indeg = List<int>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final a = boxes[i], b = boxes[j];
      final ab = _behind(a, b), ba = _behind(b, a);
      if (ab == ba || !_silhouettesOverlap(a, b)) continue;
      final (from, to) = ab ? (i, j) : (j, i);
      succ[from].add(to);
      indeg[to]++;
    }
  }
  bool better(int a, int b) =>
      keys[a] < keys[b] || (keys[a] == keys[b] && a < b);
  final done = List<bool>.filled(n, false);
  final result = <PartBox>[];
  for (var step = 0; step < n; step++) {
    var pick = -1;
    for (var i = 0; i < n; i++) {
      if (!done[i] && indeg[i] == 0 && (pick < 0 || better(i, pick))) pick = i;
    }
    if (pick < 0) {
      // Zyklus: kleinster Schlüssel unter den übrigen.
      for (var i = 0; i < n; i++) {
        if (!done[i] && (pick < 0 || better(i, pick))) pick = i;
      }
    }
    done[pick] = true;
    result.add(boxes[pick]);
    for (final t in succ[pick]) {
      indeg[t]--;
    }
  }
  return result;
}

/// [a] liegt auf mindestens einer Achse vollständig hinter [b].
bool _behind(PartBox a, PartBox b) =>
    a.x + a.dx <= b.x || a.y + a.dy <= b.y || a.z + a.dz <= b.z;

/// Die Sechsecke überdecken sich echt (Berühren zählt nicht). Ihre Kanten
/// laufen parallel zu den projizierten Achsen, also genügen die drei
/// Trennrichtungen x−z, y−x und y−z (exakter Polygontest).
bool _silhouettesOverlap(PartBox a, PartBox b) {
  bool separated(int Function(int x, int y, int z) f, PartBox p, PartBox q) {
    (int, int) range(PartBox r) {
      var lo = f(r.x, r.y, r.z), hi = lo;
      for (final x in [r.x, r.x + r.dx]) {
        for (final y in [r.y, r.y + r.dy]) {
          for (final z in [r.z, r.z + r.dz]) {
            final v = f(x, y, z);
            if (v < lo) lo = v;
            if (v > hi) hi = v;
          }
        }
      }
      return (lo, hi);
    }

    final (pl, ph) = range(p);
    final (ql, qh) = range(q);
    return ph <= ql || qh <= pl;
  }

  return !separated((x, y, z) => x - z, a, b) &&
      !separated((x, y, z) => y - x, a, b) &&
      !separated((x, y, z) => y - z, a, b);
}

/// Skalierung und Verschiebung, die [bounds] mit [margin] in [size] einpasst
/// und zentriert.
final class IsoFit {
  final double scale;
  final Offset origin;
  const IsoFit(this.scale, this.origin);

  factory IsoFit.compute(Rect bounds, Size size, {double margin = 16}) {
    final aw = math.max(1.0, size.width - 2 * margin);
    final ah = math.max(1.0, size.height - 2 * margin);
    final bw = math.max(bounds.width, 1e-6), bh = math.max(bounds.height, 1e-6);
    final s = math.min(aw / bw, ah / bh);
    final origin = Offset(
      size.width / 2 - bounds.center.dx * s,
      size.height / 2 - bounds.center.dy * s,
    );
    return IsoFit(s, origin);
  }

  Offset apply(Offset p) => Offset(p.dx * scale + origin.dx, p.dy * scale + origin.dy);
}

/// Silhouette von [b] in Pixelkoordinaten.
Path boxSilhouette(PartBox b, IsoFit fit) {
  final pts = isoHexagon(b).map(fit.apply).toList();
  return Path()..addPolygon(pts, true);
}

/// Teil-Exemplar, auf dessen Fläche [f] liegt, sonst null. Topfband: die Tür
/// (Name = joint); Montageplatte: ein anderes Teil als die Tür; sonst das
/// erste Teil, dessen Oberfläche den Punkt enthält.
PartBox? fastenerOwner(List<PartBox> boxes, Fastener f) {
  const eps = 0.01;
  bool onSurface(PartBox b) {
    final lo = [b.x, b.y, b.z], size = [b.dx, b.dy, b.dz];
    final p = [f.x, f.y, f.z];
    var onFace = false;
    for (var a = 0; a < 3; a++) {
      if (p[a] < lo[a] - eps || p[a] > lo[a] + size[a] + eps) return false;
      if ((p[a] - lo[a]).abs() <= eps || (p[a] - lo[a] - size[a]).abs() <= eps) {
        onFace = true;
      }
    }
    return onFace;
  }

  for (final b in boxes) {
    if (f.kind == FastenerKind.topfband && b.name != f.joint) continue;
    if (f.kind == FastenerKind.montageplatte && b.name == f.joint) continue;
    if (onSurface(b)) return b;
  }
  return null;
}
