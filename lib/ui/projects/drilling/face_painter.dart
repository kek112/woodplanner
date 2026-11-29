import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

/// Zahl in mm mit Komma, Nachkommastellen nur wenn nötig (22,5).
String fmtMm(double v) {
  final r = (v * 100).round() / 100;
  if (r == r.roundToDouble()) return r.round().toString();
  var s = r.toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  return s.replaceFirst('.', ',');
}

/// Achsen einer Flächenansicht: waagerecht [h], senkrecht [v]
/// (0 = x, 1 = y, 2 = z). y steht senkrecht, sonst z.
({int h, int v}) faceAxes(Face f) => switch (f.axis) {
      0 => (h: 2, v: 1),
      1 => (h: 0, v: 2),
      _ => (h: 0, v: 1),
    };

/// Flächenmaße (waagerecht, senkrecht) in mm aus dem Quader.
(double, double) faceDims(PartBox b, Face f) {
  final ax = faceAxes(f);
  return (boxSize(b, ax.h).toDouble(), boxSize(b, ax.v).toDouble());
}

/// Wird die Fläche waagerecht gespiegelt gezeichnet, damit sie von außen
/// gesehen erscheint? (rechts, hinten, unten; sonst wäre es der Blick von
/// innen.)
bool faceFlipped(Face f) =>
    f == Face.rechts || f == Face.hinten || f == Face.unten;

/// Ab dieser Anzahl Bohrungen keine Maßzahlen in der Ansicht.
const int maxDimensionedHoles = 12;

/// Ansicht einer Fläche mit Bohrungen und Maßzahlen, von außen gesehen.
///
/// Waagerecht läuft x (bei Seitenflächen z), senkrecht y (unten unten); bei
/// Ober-/Unterseite läuft z von hinten (oben) nach vorne. Flächen rechts,
/// hinten und unten sind waagerecht gespiegelt (siehe [faceFlipped]).
/// [scaleX] und [scaleY] können verschieden sein (nicht maßstäblich).
class FacePainter extends CustomPainter {
  final Face face;
  final double wMm, hMm;
  final List<Hole> holes;
  final double scaleX, scaleY;
  final Color line, hole, dim, fill;
  static const margin = EdgeInsets.fromLTRB(44, 22, 44, 22);

  FacePainter({
    required this.face,
    required this.wMm,
    required this.hMm,
    required this.holes,
    required this.scaleX,
    required this.scaleY,
    required this.line,
    required this.hole,
    required this.dim,
    required this.fill,
  });

  /// Bildschirmgröße der Fläche ohne Rand.
  Size get rectSize => Size(wMm * scaleX, hMm * scaleY);

  /// Maßzahlen je Bohrung zeichnen? Nur bis [maxDimensionedHoles].
  bool get showDims => holes.length <= maxDimensionedHoles;

  bool get _flip => faceFlipped(face);

  /// Kantennamen an den vier Seiten der Ansicht.
  ({String left, String right, String top, String bottom}) get edgeLabels {
    final ax = faceAxes(face);
    String edgeName(int axis, bool max) => Face.of(axis, max).label;
    return (
      left: edgeName(ax.h, _flip),
      right: edgeName(ax.h, !_flip),
      top: ax.v == 1 ? edgeName(1, true) : edgeName(2, false),
      bottom: ax.v == 1 ? edgeName(1, false) : edgeName(2, true),
    );
  }

  /// Abstand [dist] von Kante [edge] in Bildpunkte auf der Achse.
  Offset pointOf(Hole h) {
    final ax = faceAxes(face);
    double wx = 0, wy = 0; // mm vom linken bzw. oberen Rand
    void put(Face e, double d) {
      final fromMin = !e.isMax;
      if (e.axis == ax.h) {
        wx = fromMin != _flip ? d : wMm - d;
      } else {
        // senkrecht: y wächst nach oben, z (hinten) liegt oben
        final fromTop = ax.v == 1 ? e.isMax : !e.isMax;
        wy = fromTop ? d : hMm - d;
      }
    }

    put(h.edgeA, h.distA);
    put(h.edgeB, h.distB);
    return Offset(wx * scaleX, wy * scaleY);
  }

  /// Gesamtgröße inklusive Rand für die Beschriftung.
  Size get total => Size(rectSize.width + margin.horizontal,
      rectSize.height + margin.vertical);

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(margin.left, margin.top);
    canvas.translate(origin.dx, origin.dy);
    final rect = Offset.zero & rectSize;
    canvas.drawRect(rect, Paint()..color = fill);
    canvas.drawRect(
        rect,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);

    final ax = faceAxes(face);
    final labels = edgeLabels;
    final leftE = labels.left, rightE = labels.right;
    final topE = labels.top, botE = labels.bottom;
    final scale = scaleX < scaleY ? scaleX : scaleY;
    _text(canvas, leftE, Offset(-4, rect.center.dy), line, 11,
        anchor: const Offset(1, .5));
    _text(canvas, rightE, Offset(rect.right + 4, rect.center.dy), line, 11,
        anchor: const Offset(0, .5));
    _text(canvas, topE, Offset(rect.center.dx, -3), line, 11,
        anchor: const Offset(.5, 1));
    _text(canvas, botE, Offset(rect.center.dx, rect.bottom + 3), line, 11,
        anchor: const Offset(.5, 0));

    final dimPaint = Paint()
      ..color = dim.withValues(alpha: .6)
      ..strokeWidth = 0.8;
    final holePaint = Paint()
      ..color = hole
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final h in holes) {
      final p = pointOf(h);
      // Maßlinien zu den Bezugskanten
      final horizDist = h.edgeA.axis == ax.h ? h.distA : h.distB;
      final vertDist = h.edgeA.axis == ax.h ? h.distB : h.distA;
      final hEdge = h.edgeA.axis == ax.h ? h.edgeA : h.edgeB;
      final vEdge = h.edgeA.axis == ax.h ? h.edgeB : h.edgeA;
      final hx = hEdge.isMax != _flip ? rect.right : 0.0;
      final vTop = ax.v == 1 ? vEdge.isMax : !vEdge.isMax;
      final vy = vTop ? 0.0 : rect.bottom;
      if (showDims) {
        canvas.drawLine(p, Offset(hx, p.dy), dimPaint);
        canvas.drawLine(p, Offset(p.dx, vy), dimPaint);
        _text(canvas, fmtMm(horizDist), Offset((p.dx + hx) / 2, p.dy), dim,
            10,
            anchor: const Offset(.5, 1.05));
        _text(canvas, fmtMm(vertDist), Offset(p.dx, (p.dy + vy) / 2), dim, 10,
            anchor: const Offset(-.1, .5));
      }

      switch (h.kind) {
        case FastenerKind.taschenloch:
          final r = Rect.fromCenter(center: p, width: 14, height: 7);
          canvas.drawRect(r, holePaint);
          _text(canvas, 'Taschenloch', p.translate(0, 6), hole, 10,
              anchor: const Offset(.5, 0));
        case FastenerKind.montageplatte:
          final r = Rect.fromCenter(
              center: p,
              width: (45 * scale).clamp(14, 90).toDouble(),
              height: (16 * scale).clamp(8, 36).toDouble());
          canvas.drawRect(r, holePaint);
          _text(canvas, 'Montageplatte', p.translate(0, r.height / 2 + 2),
              hole, 10,
              anchor: const Offset(.5, 0));
        default:
          final rad = (h.diameter * scale / 2).clamp(2.0, double.infinity);
          canvas.drawCircle(p, rad, holePaint);
          if (h.countersink) {
            canvas.drawCircle(p, rad + 3, holePaint..strokeWidth = 0.8);
            holePaint.strokeWidth = 1.6;
          }
          canvas.drawCircle(p, 1, Paint()..color = hole);
      }
    }
  }

  void _text(Canvas c, String s, Offset at, Color color, double size,
      {required Offset anchor}) {
    final tp = TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(
                color: color, fontSize: size, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(c, at - Offset(tp.width * anchor.dx, tp.height * anchor.dy));
  }

  @override
  bool shouldRepaint(FacePainter old) =>
      old.face != face ||
      old.wMm != wMm ||
      old.hMm != hMm ||
      old.scaleX != scaleX ||
      old.scaleY != scaleY ||
      old.holes != holes ||
      old.line != line ||
      old.hole != hole;
}
