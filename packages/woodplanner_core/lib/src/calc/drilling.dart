import 'assembly.dart';
import 'contacts.dart';

enum FastenerKind {
  schraube('schraube'),
  duebel('duebel'),
  taschenloch('taschenloch'),
  topfband('topfband'),
  montageplatte('montageplatte');

  final String jsonName;
  const FastenerKind(this.jsonName);
}

/// Verbindungsmittel im Zusammenbau, Weltpunkt in mm.
///
/// Schrauben: Punkt auf der Eintrittsfläche. Dübel: Punkt auf der
/// Berührungsfläche. Taschenloch: Markierung an der Kante. Topfband: Mitte
/// des Topfs auf der Rückseite der Tür. Montageplatte: Mitte auf der
/// Anbaufläche.
final class Fastener {
  final FastenerKind kind;
  final double x, y, z;

  /// Name der Verbindung (bei Topfband/Montageplatte: Name des Tür-Teils).
  final String joint;
  const Fastener(this.kind, this.x, this.y, this.z, this.joint);

  @override
  bool operator ==(Object other) =>
      other is Fastener &&
      other.kind == kind &&
      other.x == x &&
      other.y == y &&
      other.z == z &&
      other.joint == joint;

  @override
  int get hashCode => Object.hash(kind, x, y, z, joint);

  @override
  String toString() => 'Fastener($kind, $x, $y, $z, $joint)';
}

/// Bohrung bzw. Markierung auf einer Fläche eines Teil-Exemplars.
///
/// Lage: [distA] von Kante [edgeA] und [distB] von Kante [edgeB]; A ist die
/// in-Fläche-Achse mit kleinerem Index (x vor y vor z). [diameter] 0 heißt
/// reine Markierung (Taschenloch, Montageplatte).
final class Hole {
  final int partNumber;
  final int instance;
  final Face face;
  final double diameter;

  /// Tiefe in mm; null = durch (bei Markierungen: ohne Tiefe).
  final int? depth;
  final bool countersink;
  final bool visible;
  final FastenerKind kind;
  final Face edgeA;
  final double distA;
  final Face edgeB;
  final double distB;
  final String joint;
  final String? note;
  const Hole(
      {required this.partNumber,
      required this.instance,
      required this.face,
      required this.diameter,
      required this.depth,
      required this.countersink,
      required this.visible,
      required this.kind,
      required this.edgeA,
      required this.distA,
      required this.edgeB,
      required this.distB,
      required this.joint,
      this.note});

  @override
  bool operator ==(Object other) =>
      other is Hole &&
      other.partNumber == partNumber &&
      other.instance == instance &&
      other.face == face &&
      other.diameter == diameter &&
      other.depth == depth &&
      other.countersink == countersink &&
      other.visible == visible &&
      other.kind == kind &&
      other.edgeA == edgeA &&
      other.distA == distA &&
      other.edgeB == edgeB &&
      other.distB == distB &&
      other.joint == joint &&
      other.note == note;

  @override
  int get hashCode => Object.hash(partNumber, instance, face, diameter, depth,
      countersink, visible, kind, edgeA, distA, edgeB, distB, joint, note);

  @override
  String toString() =>
      'Hole(part=$partNumber#$instance, $face, Ø$diameter, depth=${depth ?? 'durch'}, '
      'senk=$countersink, sichtbar=$visible, $kind, $distA von $edgeA, $distB von $edgeB, '
      '$joint${note == null ? '' : ', $note'})';
}

/// Bohrangaben einer Verbindung (aus Katalog bzw. fester Verbindung).
final class DrillSpec {
  final FastenerKind kind;

  /// Bohrdurchmesser; null = keine Bohrungen bekannt (nur Verbindungsmittel).
  final double? diameter;
  final bool countersink;

  /// Dübellänge L (nur Dübel).
  final int? dowelLength;
  const DrillSpec(this.kind, this.diameter,
      {this.countersink = false, this.dowelLength});
}

const String doorTooLowWarning = 'Tür zu niedrig für Standard-Bandabstand';
const String mountPlateNote = 'Schrauben laut Hersteller';
const String pocketHoleNote = 'Taschenloch';

/// Höhen der Topfbänder auf einer Tür der Höhe [h], ab Unterkante.
List<double> hingeHeights(double h, int n) {
  if (n <= 0) return const [];
  if (n == 1) return [h / 2];
  final lo = h < 235 ? h / 4 : 100.0;
  final hi = h < 235 ? h * 3 / 4 : h - 100;
  final step = (hi - lo) / (n - 1);
  return [for (var k = 0; k < n; k++) lo + k * step];
}

int _axisOf(String c) => switch (c) { 'x' => 0, 'y' => 1, _ => 2 };

/// Sammelt Verbindungsmittel, Bohrungen und Lage-Warnungen eines Durchlaufs.
final class DrillingBuilder {
  final List<PartBox> boxes;

  /// Teilnummer → `orient` (Achsen von Länge, Breite, Stärke).
  final Map<int, String> orientByPart;
  final fasteners = <Fastener>[];
  final holes = <Hole>[];
  final warnings = <String>[];
  late final List<double> _hullMin, _hullMax;

  DrillingBuilder(this.boxes, this.orientByPart) {
    final mn = [double.infinity, double.infinity, double.infinity];
    final mx = [double.negativeInfinity, double.negativeInfinity, double.negativeInfinity];
    for (final b in boxes) {
      for (var k = 0; k < 3; k++) {
        if (boxMin(b, k) < mn[k]) mn[k] = boxMin(b, k).toDouble();
        if (boxMax(b, k) > mx[k]) mx[k] = boxMax(b, k).toDouble();
      }
    }
    _hullMin = mn;
    _hullMax = mx;
  }

  double _hullCenter(int k) => (_hullMin[k] + _hullMax[k]) / 2;

  void warn(String w) {
    if (!warnings.contains(w)) warnings.add(w);
  }

  int _lenAxis(PartBox b) => _axisOf((orientByPart[b.partNumber] ?? 'xzy')[0]);
  int _thickAxis(PartBox b) => _axisOf((orientByPart[b.partNumber] ?? 'xzy')[2]);

  /// Zeigt die Fläche [f] von [b] von der Mitte der Hülle weg?
  bool _pointsAway(PartBox b, Face f) {
    final k = f.axis;
    final plane = (f.isMax ? boxMax(b, k) : boxMin(b, k)).toDouble();
    final c = _hullCenter(k);
    return f.isMax ? plane > c : plane < c;
  }

  /// Fläche von [b] auf [axis], die zur Mitte der Hülle zeigt (Gleichstand: Min-Seite).
  Face _towardCenter(PartBox b, int axis) {
    final mid = (boxMin(b, axis) + boxMax(b, axis)) / 2;
    return Face.of(axis, _hullCenter(axis) > mid);
  }

  /// (Flächen-Teil, Stirnholz-Teil) einer Berührungsfläche.
  (PartBox, PartBox) _roles(Contact c) {
    final la = _lenAxis(c.a) == c.axis, lb = _lenAxis(c.b) == c.axis;
    if (lb && !la) return (c.a, c.b);
    if (la && !lb) return (c.b, c.a);
    final ta = _thickAxis(c.a) == c.axis, tb = _thickAxis(c.b) == c.axis;
    if (tb && !ta) return (c.b, c.a);
    return (c.a, c.b);
  }

  /// Fläche von [b], die auf der Berührungsebene liegt.
  Face _contactFace(PartBox b, Contact c) =>
      Face.of(c.axis, boxMax(b, c.axis).toDouble() == c.plane);

  /// Weltpunkte parallel zu [holes].
  final _holePts = <List<double>>[];

  void _addHole(PartBox box, Face face, List<double> pt, List<double?> refs,
      {required double diameter,
      required int? depth,
      required bool countersink,
      required bool visible,
      required FastenerKind kind,
      required String joint,
      Map<int, Face> forced = const {},
      String? note}) {
    final axes = [for (var k = 0; k < 3; k++) if (k != face.axis) k];
    final edges = <Face>[];
    final dists = <double>[];
    for (final w in axes) {
      final mn = boxMin(box, w).toDouble(), mx = boxMax(box, w).toDouble();
      Face e;
      final f = forced[w];
      if (f != null) {
        e = f;
      } else {
        final r = refs[w] ?? pt[w];
        e = Face.of(w, r - mn > mx - r);
      }
      edges.add(e);
      dists.add(e.isMax ? mx - pt[w] : pt[w] - mn);
    }
    holes.add(Hole(
        partNumber: box.partNumber,
        instance: box.instance,
        face: face,
        diameter: diameter,
        depth: depth,
        countersink: countersink,
        visible: visible,
        kind: kind,
        edgeA: edges[0],
        distA: dists[0],
        edgeB: edges[1],
        distB: dists[1],
        joint: joint,
        note: note));
    _holePts.add([...pt]);
  }

  /// Verbindung [joint] mit Berührungsflächen [contacts]; [nFor] liefert die
  /// Anzahl je Fläche aus der Verbindungslänge.
  void joint(String joint, List<Contact> contacts, int Function(int length) nFor,
      DrillSpec spec) {
    for (final c in contacts) {
      final n = nFor(c.length.round());
      var positions = [for (final p in distribute(c.length, n)) c.lenStart + p];
      final wMid = (c.widStart + c.widEnd) / 2;
      // Bezugspunkt für die Wahl der Bemaßungskanten: Mitte der Fläche.
      final refs = List<double?>.filled(3, null);
      refs[c.axis] = c.plane;
      refs[c.lenAxis] = (c.lenStart + c.lenEnd) / 2;
      refs[c.widAxis] = wMid;
      final (flat, end) = _roles(c);
      final d = spec.diameter;
      if (spec.kind == FastenerKind.schraube && d != null && d > 0) {
        positions = _staggered(joint, c, flat, positions, wMid, d);
      }
      for (var k = 0; k < positions.length; k++) {
        final p = positions[k];
        final pt = List<double>.filled(3, 0);
        pt[c.axis] = c.plane;
        pt[c.lenAxis] = p;
        pt[c.widAxis] = wMid;
        switch (spec.kind) {
          case FastenerKind.duebel:
            _dowel(joint, c, spec, flat, end, pt, refs);
          case FastenerKind.taschenloch:
            _pocket(joint, c, end, pt, refs, positions.length, k);
          default:
            _screw(joint, c, spec, flat, pt, refs);
        }
      }
    }
  }

  /// Versetzt eine Reihe von Durchgangsbohrungen (Ø [d]) in [flat], die
  /// Durchgangsbohrungen einer früheren Verbindung im selben Exemplar kreuzen
  /// würde: um Ø + 4 entlang der Länge, zuerst weg von der Bemaßungskante,
  /// sonst zu ihr hin. Kreuzt es danach noch: Warnung.
  List<double> _staggered(String joint, Contact c, PartBox flat,
      List<double> positions, double wMid, double d) {
    bool crosses(List<double> ps) {
      for (var i = 0; i < holes.length; i++) {
        final h = holes[i];
        if (h.partNumber != flat.partNumber ||
            h.instance != flat.instance ||
            h.joint == joint ||
            h.depth != null ||
            h.diameter <= 0 ||
            h.face.axis == c.axis) {
          continue;
        }
        final shared = 3 - h.face.axis - c.axis;
        final limit = d > h.diameter ? d : h.diameter;
        for (final p in ps) {
          final v = shared == c.lenAxis ? p : wMid;
          if ((v - _holePts[i][shared]).abs() < limit) return true;
        }
      }
      return false;
    }

    if (positions.isEmpty || !crosses(positions)) return positions;
    final m = d / 2 + 2;
    final la = c.lenAxis;
    bool valid(List<double> ps) => ps.every((p) =>
        p >= c.lenStart + m &&
        p <= c.lenEnd - m &&
        p >= boxMin(flat, la) + m &&
        p <= boxMax(flat, la) - m);
    final mn = boxMin(flat, la).toDouble(), mx = boxMax(flat, la).toDouble();
    final ref = (c.lenStart + c.lenEnd) / 2;
    final edgeIsMax = ref - mn > mx - ref;
    final away = edgeIsMax ? -1.0 : 1.0;
    for (final sign in [away, -away]) {
      final cand = [for (final p in positions) p + sign * (d + 4)];
      if (!valid(cand)) continue;
      if (crosses(cand)) warn('Bohrungen kreuzen sich: ${flat.name}');
      return cand;
    }
    warn('Bohrungen kreuzen sich: ${flat.name}');
    return positions;
  }

  void _screw(String joint, Contact c, DrillSpec spec, PartBox flat,
      List<double> pt, List<double?> refs) {
    final entry = Face.of(c.axis, boxMin(flat, c.axis).toDouble() == c.plane);
    final ept = [...pt];
    ept[c.axis] =
        (entry.isMax ? boxMax(flat, c.axis) : boxMin(flat, c.axis)).toDouble();
    fasteners.add(Fastener(spec.kind, ept[0], ept[1], ept[2], joint));
    final d = spec.diameter;
    if (d == null) return;
    _addHole(flat, entry, ept, refs,
        diameter: d,
        depth: null,
        countersink: spec.countersink,
        visible: _pointsAway(flat, entry),
        kind: spec.kind,
        joint: joint);
  }

  void _dowel(String joint, Contact c, DrillSpec spec, PartBox flat,
      PartBox end, List<double> pt, List<double?> refs) {
    fasteners.add(Fastener(FastenerKind.duebel, pt[0], pt[1], pt[2], joint));
    final d = spec.diameter, l = spec.dowelLength;
    if (d == null || l == null) return;
    final t = boxSize(flat, c.axis);
    var flatDepth = t - 6 < l ~/ 2 ? t - 6 : l ~/ 2;
    if (flatDepth < 8) flatDepth = 8;
    final endDepth = l - flatDepth + 2;
    for (final (box, depth) in [(flat, flatDepth), (end, endDepth)]) {
      _addHole(box, _contactFace(box, c), pt, refs,
          diameter: d,
          depth: depth,
          countersink: false,
          visible: false,
          kind: FastenerKind.duebel,
          joint: joint);
    }
  }

  void _pocket(String joint, Contact c, PartBox end, List<double> pt,
      List<double?> refs, int n, int k) {
    final m = _thickAxis(end);
    if (m == c.axis) {
      fasteners.add(Fastener(FastenerKind.taschenloch, pt[0], pt[1], pt[2], joint));
      return;
    }
    final face = m == 1 ? Face.unten : _towardCenter(end, m);
    final mpt = [...pt];
    mpt[m] = (face.isMax ? boxMax(end, m) : boxMin(end, m)).toDouble();
    // Steht die Markierungsfläche quer zur Verbindungslänge, liegen die
    // Markierungen entlang der Breite der Fläche.
    if (m == c.lenAxis) {
      mpt[c.widAxis] = c.widStart + distribute(c.width, n)[k];
    }
    fasteners.add(Fastener(FastenerKind.taschenloch, mpt[0], mpt[1], mpt[2], joint));
    _addHole(end, face, mpt, refs,
        diameter: 0,
        depth: null,
        countersink: false,
        visible: false,
        kind: FastenerKind.taschenloch,
        joint: joint,
        note: pocketHoleNote);
  }

  /// Topfbänder an [door]: [count] Bänder, [side] 0 = Anschlag links,
  /// sonst rechts; Montageplatten am nächstliegenden Quader aus [mounts].
  void hinges(PartBox door, int count, int side, String mountName,
      List<PartBox> mounts) {
    if (count <= 0) return;
    final right = side != 0;
    final h = door.dy.toDouble();
    if (h < 235) warn(doorTooLowWarning);
    final edgeX = (right ? door.x + door.dx : door.x).toDouble();
    final cx = right ? edgeX - 22.5 : edgeX + 22.5;
    final cz = door.z.toDouble();
    PartBox? mount;
    var best = double.infinity;
    for (final m in mounts) {
      final d1 = (m.x - edgeX).abs(), d2 = (m.x + m.dx - edgeX).abs();
      final d = d1 < d2 ? d1 : d2;
      if (d < best) {
        best = d;
        mount = m;
      }
    }
    if (mount == null) warn('Topfband: Montageteil $mountName fehlt oder hat keine Position');
    for (final hh in hingeHeights(h, count)) {
      final y = door.y + hh;
      final pt = [cx, y, cz];
      fasteners.add(Fastener(FastenerKind.topfband, cx, y, cz, door.name));
      _addHole(door, Face.hinten, pt, const [null, null, null],
          diameter: 35,
          depth: 13,
          countersink: false,
          visible: false,
          kind: FastenerKind.topfband,
          joint: door.name,
          forced: {0: right ? Face.rechts : Face.links});
      final m = mount;
      if (m == null) continue;
      final face = _towardCenter(m, 0);
      final px = (face.isMax ? m.x + m.dx : m.x).toDouble();
      final pz = (m.z + m.dz) - 37.0;
      fasteners.add(Fastener(FastenerKind.montageplatte, px, y, pz, door.name));
      _addHole(m, face, [px, y, pz], const [null, null, null],
          diameter: 0,
          depth: null,
          countersink: false,
          visible: false,
          kind: FastenerKind.montageplatte,
          joint: door.name,
          forced: const {2: Face.vorne},
          note: mountPlateNote);
    }
  }

  /// Prüft alle Bohrungen auf Abstand Mitte–Kante < Ø/2 + 2.
  void checkEdges() {
    final names = <int, String>{for (final b in boxes) b.partNumber: b.name};
    for (final h in holes) {
      final box = boxes.firstWhere(
          (b) => b.partNumber == h.partNumber && b.instance == h.instance);
      if (h.diameter <= 0) {
        // Markierungen: Mitte muss auf der Fläche liegen (Montageplatte).
        if (h.kind != FastenerKind.montageplatte) continue;
        final sa = _span(box, h.edgeA.axis), sb = _span(box, h.edgeB.axis);
        if (h.distA < 0 || h.distA > sa || h.distB < 0 || h.distB > sb) {
          warn('Bohrung zu nah am Rand: ${names[h.partNumber]}');
        }
        continue;
      }
      final limit = h.diameter / 2 + 2;
      final a = _span(box, h.edgeA.axis), b = _span(box, h.edgeB.axis);
      final da = h.distA, db = h.distB;
      final tooClose = da < limit ||
          a - da < limit ||
          db < limit ||
          b - db < limit;
      if (tooClose) warn('Bohrung zu nah am Rand: ${names[h.partNumber]}');
    }
  }

  double _span(PartBox b, int axis) => boxSize(b, axis).toDouble();
}
