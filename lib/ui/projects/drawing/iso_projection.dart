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

/// Zeichenreihenfolge: hinten nach vorn (aufsteigend nach Mitte x + y + z).
List<PartBox> paintOrder(List<PartBox> boxes) {
  double key(PartBox b) => b.x + b.dx / 2 + b.y + b.dy / 2 + b.z + b.dz / 2;
  final idx = List<int>.generate(boxes.length, (i) => i)
    ..sort((a, b) {
      final c = key(boxes[a]).compareTo(key(boxes[b]));
      return c != 0 ? c : a.compareTo(b);
    });
  return [for (final i in idx) boxes[i]];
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
