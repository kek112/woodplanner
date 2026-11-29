import 'assembly.dart';

/// Fläche bzw. Kante eines Quaders in Weltrichtung (x rechts, y oben, z vorne).
enum Face {
  oben('oben'),
  unten('unten'),
  links('links'),
  rechts('rechts'),
  vorne('vorne'),
  hinten('hinten');

  final String jsonName;
  const Face(this.jsonName);

  /// Deutscher Name (gleich [jsonName]).
  String get label => jsonName;

  /// Achse der Flächen-Normalen (0 = x, 1 = y, 2 = z).
  int get axis => switch (this) {
        Face.links || Face.rechts => 0,
        Face.unten || Face.oben => 1,
        Face.hinten || Face.vorne => 2,
      };

  /// Liegt die Fläche auf der Seite des größeren Koordinatenwerts?
  bool get isMax => this == Face.rechts || this == Face.oben || this == Face.vorne;

  /// Fläche auf [axis], Max-Seite bei [max] (`rechts`, `oben`, `vorne`).
  static Face of(int axis, bool max) => switch (axis) {
        0 => max ? Face.rechts : Face.links,
        1 => max ? Face.oben : Face.unten,
        _ => max ? Face.vorne : Face.hinten,
      };

  static Face? fromJson(String name) {
    for (final f in values) {
      if (f.jsonName == name) return f;
    }
    return null;
  }
}

/// Anfang eines Quaders auf [axis].
int boxMin(PartBox b, int axis) => switch (axis) { 0 => b.x, 1 => b.y, _ => b.z };

/// Größe eines Quaders auf [axis].
int boxSize(PartBox b, int axis) =>
    switch (axis) { 0 => b.dx, 1 => b.dy, _ => b.dz };

/// Ende eines Quaders auf [axis].
int boxMax(PartBox b, int axis) => boxMin(b, axis) + boxSize(b, axis);

/// Berührungsfläche zweier Quader.
final class Contact {
  final PartBox a, b;

  /// Achse der Normalen (0 = x, 1 = y, 2 = z).
  final int axis;

  /// Koordinate der Fläche auf [axis].
  final double plane;
  final double lenStart, lenEnd, widStart, widEnd;
  final int lenAxis, widAxis;
  const Contact(this.a, this.b, this.axis, this.plane, this.lenStart,
      this.lenEnd, this.widStart, this.widEnd, this.lenAxis, this.widAxis);

  double get length => lenEnd - lenStart;
  double get width => widEnd - widStart;

  @override
  String toString() =>
      'Contact(${a.name}#${a.instance}, ${b.name}#${b.instance}, axis=$axis, plane=$plane, '
      'len[$lenAxis]=$lenStart..$lenEnd, wid[$widAxis]=$widStart..$widEnd)';
}

/// Alle Berührungsflächen zwischen je einem Quader aus [as] und einem aus [bs]
/// (exakter Vergleich, Schnittfläche > 0). Reihenfolge: [as] außen, [bs] innen.
/// Ist ein Quader in beiden Listen, wird er nicht mit sich selbst und jedes
/// Paar nur einmal verglichen.
List<Contact> findContacts(List<PartBox> as, List<PartBox> bs) {
  final out = <Contact>[];
  for (var i = 0; i < as.length; i++) {
    final a = as[i];
    for (var j = 0; j < bs.length; j++) {
      final b = bs[j];
      if (a == b) continue;
      final ia = bs.indexOf(a);
      final jb = as.indexOf(b);
      // Paar kommt in beiden Richtungen vor: nur einmal zählen.
      if (ia >= 0 && jb >= 0 && jb < i) continue;
      final c = _contact(a, b);
      if (c != null) out.add(c);
    }
  }
  return out;
}

Contact? _contact(PartBox a, PartBox b) {
  for (var k = 0; k < 3; k++) {
    final int plane;
    if (boxMax(a, k) == boxMin(b, k)) {
      plane = boxMax(a, k);
    } else if (boxMax(b, k) == boxMin(a, k)) {
      plane = boxMin(a, k);
    } else {
      continue;
    }
    final u = k == 0 ? 1 : 0;
    final v = k == 2 ? 1 : 2;
    final us = _max(boxMin(a, u), boxMin(b, u));
    final ue = _min(boxMax(a, u), boxMax(b, u));
    final vs = _max(boxMin(a, v), boxMin(b, v));
    final ve = _min(boxMax(a, v), boxMax(b, v));
    if (ue - us <= 0 || ve - vs <= 0) continue;
    final bool uIsLen;
    if (ue - us != ve - vs) {
      uIsLen = ue - us > ve - vs;
    } else if (u == 1 || v == 1) {
      uIsLen = u == 1;
    } else {
      uIsLen = u == 0;
    }
    return uIsLen
        ? Contact(a, b, k, plane.toDouble(), us.toDouble(), ue.toDouble(),
            vs.toDouble(), ve.toDouble(), u, v)
        : Contact(a, b, k, plane.toDouble(), vs.toDouble(), ve.toDouble(),
            us.toDouble(), ue.toDouble(), v, u);
  }
  return null;
}

int _max(int a, int b) => a > b ? a : b;
int _min(int a, int b) => a < b ? a : b;

/// Lage von [n] Verbindungsmitteln entlang [length], ab Längen-Anfang.
/// n = 1: Mitte. Länge ≥ 100: erstes/letztes 50 mm vom Ende, Rest gleichmäßig.
/// Länge < 100 oder (Länge − 100) < (n − 1) · 25: Abstand Länge / (n + 1).
List<double> distribute(double length, int n) {
  if (n <= 0) return const [];
  if (n == 1) return [length / 2];
  if (length >= 100 && length - 100 >= (n - 1) * 25) {
    final step = (length - 100) / (n - 1);
    return [for (var k = 0; k < n; k++) 50 + k * step];
  }
  final step = length / (n + 1);
  return [for (var k = 1; k <= n; k++) k * step];
}
