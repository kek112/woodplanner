import 'package:woodplanner_core/woodplanner_core.dart' hide Material;

/// Ein Abschnitt des Bohrplans: ein Teil, ein Exemplar oder eine Gruppe
/// spiegelbildlicher Exemplare.
class DrillSection {
  final int partNumber;

  /// z. B. "1 Seitenwand – 2× (spiegelbildlich)" oder "1 Seitenwand links".
  final String title;

  /// Exemplare, die dieser Abschnitt abdeckt; das erste ist die Vorlage.
  final List<int> instances;
  final Map<Face, List<Hole>> faces;
  final String dims;

  /// Quader des ersten Exemplars (Flächenmaße für die Ansicht).
  final PartBox? box;

  const DrillSection({
    required this.partNumber,
    required this.title,
    required this.instances,
    required this.faces,
    required this.dims,
    this.box,
  });
}

Face _swap(Face f, Set<int> axes) =>
    axes.contains(f.axis) ? Face.of(f.axis, !f.isMax) : f;

/// Lage einer Bohrung in kanonischen Koordinaten: Abstand von der Min-Kante
/// je Achse in der Fläche (Index = Weltachse, Normale bleibt 0). Gespiegelte
/// Achsen: d → Spanne − d.
List<double> _canon(Hole h, PartBox box, Set<int> mirror) {
  final c = [0.0, 0.0, 0.0];
  for (final (e, d) in [(h.edgeA, h.distA), (h.edgeB, h.distB)]) {
    final span = boxSize(box, e.axis).toDouble();
    var v = e.isMax ? span - d : d;
    if (mirror.contains(e.axis)) v = span - v;
    c[e.axis] = v;
  }
  return c;
}

/// Gleiche Bohrung bis auf die Lage? Texte werden als String verglichen.
bool _sameKind(Hole a, Hole b, Set<int> mirrorA) =>
    _swap(a.face, mirrorA) == b.face &&
    (a.diameter - b.diameter).abs() <= 0.01 &&
    a.depth == b.depth &&
    a.countersink == b.countersink &&
    a.visible == b.visible &&
    a.kind == b.kind &&
    a.note == b.note;

/// Ist das Bohrbild [ha] (Exemplar [ba]), an [mirror] gespiegelt, gleich dem
/// Bohrbild [hb] (Exemplar [bb])? Lagen mit 0,01 mm Toleranz.
bool _samePattern(
    List<Hole> ha, PartBox ba, List<Hole> hb, PartBox bb, Set<int> mirror) {
  if (ha.length != hb.length) return false;
  for (var k = 0; k < 3; k++) {
    if (boxSize(ba, k) != boxSize(bb, k)) return false;
  }
  final used = List<bool>.filled(hb.length, false);
  for (final a in ha) {
    final ca = _canon(a, ba, mirror);
    var found = false;
    for (var j = 0; j < hb.length; j++) {
      if (used[j] || !_sameKind(a, hb[j], mirror)) continue;
      final cb = _canon(hb[j], bb, const {});
      if ((ca[0] - cb[0]).abs() <= 0.01 &&
          (ca[1] - cb[1]).abs() <= 0.01 &&
          (ca[2] - cb[2]).abs() <= 0.01) {
        used[j] = true;
        found = true;
        break;
      }
    }
    if (!found) return false;
  }
  return true;
}

/// Alle Teilmengen von [axes], die leere zuerst.
List<Set<int>> _subsets(Set<int> axes) {
  final l = axes.toList()..sort();
  return [
    for (var m = 0; m < (1 << l.length); m++)
      {for (var k = 0; k < l.length; k++) if (m & (1 << k) != 0) l[k]}
  ]..sort((a, b) => a.length.compareTo(b.length));
}

String _side(int axis, bool high) => switch (axis) {
      0 => high ? 'rechts' : 'links',
      1 => high ? 'oben' : 'unten',
      _ => high ? 'vorne' : 'hinten',
    };

/// Fasst Bohrungen je Teil zusammen; spiegelbildliche Exemplare bilden einen
/// Abschnitt. Teile ohne Bohrungen erscheinen nicht.
List<DrillSection> groupHoles(AssemblyResult a, CalcResult r) {
  final sections = <DrillSection>[];
  final numbers = {for (final h in a.holes) h.partNumber}.toList()..sort();
  for (final n in numbers) {
    final name = (n >= 1 && n <= r.parts.length) ? r.parts[n - 1].name : '';
    final line = (n >= 1 && n <= r.parts.length) ? r.parts[n - 1] : null;
    final dims = line == null
        ? ''
        : '${line.lengthMm} × ${line.widthMm} × ${line.thicknessMm} mm';
    final boxes = {
      for (final b in a.boxes)
        if (b.partNumber == n) b.instance: b
    };
    List<Hole> of(int i) =>
        [for (final h in a.holes) if (h.partNumber == n && h.instance == i) h];
    // Exemplare ohne Bohrungen bekommen keinen Abschnitt.
    final insts = {for (final h in a.holes) if (h.partNumber == n) h.instance}
        .toList()
      ..sort();

    // Gruppen bilden: Vorlage plus Exemplare mit gleichem Bohrbild, gleich
    // oder gespiegelt an Achsen, in denen sich die Exemplare unterscheiden.
    final groups = <List<int>>[];
    final mirrored = <bool>[];
    for (final i in insts) {
      var placed = false;
      for (var gi = 0; gi < groups.length && !placed; gi++) {
        final g = groups[gi];
        final bi = boxes[i], bg = boxes[g.first];
        if (bi == null || bg == null) continue;
        final axes = {
          for (var ax = 0; ax < 3; ax++)
            if (boxMin(bi, ax) != boxMin(bg, ax)) ax
        };
        if (axes.isEmpty) continue;
        for (final m in _subsets(axes)) {
          if (_samePattern(of(g.first), bg, of(i), bi, m)) {
            g.add(i);
            if (m.isNotEmpty) mirrored[gi] = true;
            placed = true;
            break;
          }
        }
      }
      if (!placed) {
        groups.add([i]);
        mirrored.add(false);
      }
    }

    // Lagenamen für getrennte Abschnitte: alle Achsen, in denen sich die
    // Vorlagen unterscheiden (x, dann y, dann z).
    final lead = [for (final g in groups) boxes[g.first]];
    final diffAxes = [
      for (var ax = 0; ax < 3; ax++)
        if ({for (final b in lead) if (b != null) boxMin(b, ax)}.length > 1) ax
    ];
    String place(PartBox? b) {
      if (b == null) return '';
      final words = <String>[];
      for (final ax in diffAxes) {
        final vals = [for (final o in lead) if (o != null) boxMin(o, ax)];
        final lo = vals.reduce((p, q) => p < q ? p : q);
        final hi = vals.reduce((p, q) => p > q ? p : q);
        final v = boxMin(b, ax);
        words.add(v == lo ? _side(ax, false) : (v == hi ? _side(ax, true) : 'Mitte'));
      }
      return words.join(' ');
    }

    int cmpLead(int p, int q) {
      final bp = lead[p], bq = lead[q];
      if (bp == null || bq == null) return p.compareTo(q);
      for (final ax in diffAxes) {
        final c = boxMin(bp, ax).compareTo(boxMin(bq, ax));
        if (c != 0) return c;
      }
      return p.compareTo(q);
    }

    final order = [for (var k = 0; k < groups.length; k++) k]..sort(cmpLead);
    final names = [for (final k in order) place(lead[k])];
    for (var rank = 0; rank < order.length; rank++) {
      final g = groups[order[rank]];
      String title;
      if (g.length > 1) {
        title = mirrored[order[rank]]
            ? '$n $name – ${g.length}× (spiegelbildlich)'
            : '$n $name – ${g.length}×';
      } else if (groups.length == 1) {
        title = '$n $name';
      } else {
        final nm = names[rank];
        final dup = names.where((e) => e == nm).length > 1;
        title = nm.isEmpty || dup ? '$n $name ${rank + 1}.' : '$n $name $nm';
      }
      final faces = <Face, List<Hole>>{};
      for (final h in of(g.first)) {
        faces.putIfAbsent(h.face, () => []).add(h);
      }
      sections.add(DrillSection(
          partNumber: n,
          title: title,
          instances: g,
          faces: faces,
          dims: dims,
          box: boxes[g.first]));
    }
  }
  return sections;
}
