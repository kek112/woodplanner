import 'package:material_ui/material_ui.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'iso_projection.dart';

/// Vorberechnete Geometrie: Quader in Zeichenreihenfolge mit Silhouette.
/// Painter und Hit-Test benutzen dieselbe Instanz.
final class DrawingGeometry {
  final List<PartBox> ordered;
  final IsoFit fit;
  final List<Path> silhouettes;

  DrawingGeometry._(this.ordered, this.fit, this.silhouettes);

  factory DrawingGeometry.build(List<PartBox> exploded, Size size) {
    final ordered = paintOrder(exploded);
    final fit = IsoFit.compute(isoBounds(ordered), size);
    return DrawingGeometry._(
        ordered, fit, [for (final b in ordered) boxSilhouette(b, fit)]);
  }

  /// Teilnummer des vordersten Quaders unter [p], sonst null.
  int? hit(Offset p) {
    for (var i = ordered.length - 1; i >= 0; i--) {
      if (silhouettes[i].contains(p)) return ordered[i].partNumber;
    }
    return null;
  }
}

class DrawingPainter extends CustomPainter {
  final DrawingGeometry geometry;
  final ColorScheme scheme;
  final int? selected;

  DrawingPainter(this.geometry, this.scheme, this.selected);

  @override
  void paint(Canvas canvas, Size size) {
    final fit = geometry.fit;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round
      ..color = scheme.onSurface.withValues(alpha: 0.75);
    final selOutline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..color = scheme.onSurface;

    for (var i = 0; i < geometry.ordered.length; i++) {
      final b = geometry.ordered[i];
      final isSel = selected != null && b.partNumber == selected;
      final dim = selected != null && !isSel;
      final c = _colors(isSel, dim);
      final x0 = b.x.toDouble(), x1 = (b.x + b.dx).toDouble();
      final y0 = b.y.toDouble(), y1 = (b.y + b.dy).toDouble();
      final z0 = b.z.toDouble(), z1 = (b.z + b.dz).toDouble();
      Offset p(double x, double y, double z) => fit.apply(isoProject(x, y, z));

      final top = Path()
        ..addPolygon([p(x0, y1, z0), p(x1, y1, z0), p(x1, y1, z1), p(x0, y1, z1)], true);
      final front = Path()
        ..addPolygon([p(x0, y1, z1), p(x1, y1, z1), p(x1, y0, z1), p(x0, y0, z1)], true);
      final right = Path()
        ..addPolygon([p(x1, y1, z1), p(x1, y1, z0), p(x1, y0, z0), p(x1, y0, z1)], true);

      canvas.drawPath(top, Paint()..color = c.$1);
      canvas.drawPath(front, Paint()..color = c.$2);
      canvas.drawPath(right, Paint()..color = c.$3);
      final o = isSel ? selOutline : outline;
      for (final f in [top, front, right]) {
        canvas.drawPath(f, o);
      }

      // Nummer auf der Mitte der Vorderfläche.
      final center = p((x0 + x1) / 2, (y0 + y1) / 2, z1);
      canvas.drawCircle(center, 13, Paint()..color = scheme.surface);
      canvas.drawCircle(center, 11.5, Paint()..color = scheme.primary);
      final tp = TextPainter(
        text: TextSpan(
          text: '${b.partNumber}',
          style: TextStyle(
              color: scheme.onPrimary,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              height: 1),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    }
  }

  /// (oben, vorne, rechts)
  (Color, Color, Color) _colors(bool isSel, bool dim) {
    if (isSel) {
      return (
        Color.lerp(scheme.primary, Colors.white, 0.35)!,
        scheme.primary,
        Color.lerp(scheme.primary, Colors.black, 0.3)!,
      );
    }
    var top = scheme.surfaceContainerHighest;
    var front = scheme.secondaryContainer;
    var right = Color.lerp(scheme.secondaryContainer, Colors.black, 0.25)!;
    if (dim) {
      Color fade(Color c) =>
          Color.alphaBlend(c.withValues(alpha: 0.4), scheme.surface);
      top = fade(top);
      front = fade(front);
      right = fade(right);
    }
    return (top, front, right);
  }

  @override
  bool shouldRepaint(DrawingPainter old) =>
      old.geometry != geometry || old.selected != selected || old.scheme != scheme;
}
