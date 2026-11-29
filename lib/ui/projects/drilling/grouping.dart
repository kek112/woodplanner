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

/// Vergleichsschlüssel eines Lochs (Abstände auf 0,01 mm gerundet).
List<Object?> _key(Hole h, Set<int> mirror) => [
      _swap(h.face, mirror).index,
      (h.diameter * 100).round(),
      h.depth,
      h.countersink,
      h.visible,
      h.kind.index,
      _swap(h.edgeA, mirror).index,
      (h.distA * 100).round(),
      _swap(h.edgeB, mirror).index,
      (h.distB * 100).round(),
      h.note,
    ];

int _cmp(List<Object?> a, List<Object?> b) {
  for (var i = 0; i < a.length; i++) {
    final x = a[i], y = b[i];
    if (x == y) continue;
    if (x == null) return -1;
    if (y == null) return 1;
    if (x is bool) return (x ? 1 : 0).compareTo(y as bool ? 1 : 0);
    return (x as num).compareTo(y as num);
  }
  return 0;
}

List<List<Object?>> _keys(List<Hole> hs, Set<int> mirror) =>
    ([for (final h in hs) _key(h, mirror)])..sort(_cmp);

bool _sameKeys(List<List<Object?>> a, List<List<Object?>> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (_cmp(a[i], b[i]) != 0) return false;
  }
  return true;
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
    final insts = {...boxes.keys, for (final h in a.holes) if (h.partNumber == n) h.instance}
        .toList()
      ..sort();
    List<Hole> of(int i) =>
        [for (final h in a.holes) if (h.partNumber == n && h.instance == i) h];

    // Gruppen bilden: Vorlage plus Exemplare, die Spiegelbild der Vorlage sind.
    final groups = <List<int>>[];
    for (final i in insts) {
      var placed = false;
      for (final g in groups) {
        final bi = boxes[i], bg = boxes[g.first];
        if (bi == null || bg == null) continue;
        final axes = {
          for (var ax = 0; ax < 3; ax++)
            if (boxMin(bi, ax) != boxMin(bg, ax)) ax
        };
        if (axes.isEmpty) continue;
        if (_sameKeys(_keys(of(g.first), axes), _keys(of(i), const {}))) {
          g.add(i);
          placed = true;
          break;
        }
      }
      if (!placed) groups.add([i]);
    }

    // Lagenamen für getrennte Abschnitte.
    final lead = [for (final g in groups) boxes[g.first]];
    var axis = 0;
    for (var ax = 0; ax < 3; ax++) {
      final vals = {for (final b in lead) if (b != null) boxMin(b, ax)};
      if (vals.length > 1) {
        axis = ax;
        break;
      }
    }
    final order = [for (var k = 0; k < groups.length; k++) k]..sort((p, q) {
        final bp = lead[p], bq = lead[q];
        if (bp == null || bq == null) return p.compareTo(q);
        return boxMin(bp, axis).compareTo(boxMin(bq, axis));
      });
    for (var rank = 0; rank < order.length; rank++) {
      final g = groups[order[rank]];
      String title;
      if (g.length > 1) {
        title = '$n $name – ${g.length}× (spiegelbildlich)';
      } else if (groups.length == 1) {
        title = '$n $name';
      } else if (groups.length == 2) {
        title = '$n $name ${_side(axis, rank == 1)}';
      } else {
        title = '$n $name ${rank + 1}.';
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
