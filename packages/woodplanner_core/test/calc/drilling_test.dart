import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'test_defs.dart';

String _params({int b = 600, int h = 400, int t = 300}) => '''
{"key":"B","label":"B","type":"length","default":$b,"min":100,"max":2000},
{"key":"H","label":"H","type":"length","default":$h,"min":100,"max":2000},
{"key":"T","label":"T","type":"length","default":$t,"min":100,"max":2000},
{"key":"s","label":"s","type":"length","default":18,"min":2,"max":40}''';

const _side =
    '{"name":"Seitenwand","count":2,"length":"H","width":"T","thickness":"s",'
    '"orient":"yzx","pos":{"x":"i*(B-s)","y":0,"z":0}}';
String _floor({String extra = '', String thickness = 's', String pos = '"x":"s","y":0,"z":0'}) =>
    '{"name":"Boden","count":1,"length":"B-2*s","width":"T","thickness":"$thickness",'
    '"orient":"xzy","pos":{$pos}$extra}';
const _joint =
    '{"name":"V","parts":["Seitenwand","Boden"],"join":"chosen","stock":"platte","thickness":"s"}';

ProjectTypeDef _def({String? parts, String joints = _joint, String? params}) =>
    testDef(
        params: params ?? _params(),
        parts: parts ?? '$_side,${_floor()}',
        joints: joints);

(CalcResult, AssemblyResult) _run(ProjectTypeDef d, [String jt = 'schrauben']) {
  final run = Calculator.calculateRun(d, ProjectInput(const {}, jt));
  return (run.result, Assembly.layoutFromRun(d, run));
}

int _qty(CalcResult r, String name) {
  for (final c in r.consumables) {
    if (c.name == name) return c.count;
  }
  return 0;
}

List<Hole> _holes(AssemblyResult a, int part, [int? inst]) => [
      for (final h in a.holes)
        if (h.partNumber == part && (inst == null || h.instance == inst)) h
    ];

void main() {
  test('Schrauben: linke Seitenwand, 3 Löcher, Menge 6', () {
    final (r, a) = _run(_def());
    final hs = _holes(a, 1, 0);
    expect(hs.length, 3);
    for (final h in hs) {
      expect(h.face, Face.links);
      expect(h.diameter, 3);
      expect(h.depth, isNull);
      expect(h.countersink, isTrue);
      expect(h.visible, isTrue);
      expect(h.kind, FastenerKind.schraube);
      expect(h.edgeA, Face.unten);
      expect(h.distA, closeTo(9, 1e-9));
      expect(h.edgeB, Face.hinten);
      expect(h.joint, 'V');
    }
    expect(hs.map((h) => h.distB).toList()..sort(), [50, 150, 250]);
    // rechte Wand spiegelbildlich
    final right = _holes(a, 1, 1);
    expect(right.length, 3);
    expect(right.every((h) => h.face == Face.rechts && h.visible), isTrue);
    expect(_holes(a, 2), isEmpty);
    expect(_qty(r, 'Spanplattenschraube 4 × 40'), 6);
    expect(a.fasteners.length, 6);
    final f0 = a.fasteners.where((f) => f.x == 0).toList();
    expect(f0.length, 3);
    expect(f0.every((f) => f.y == 9 && f.kind == FastenerKind.schraube), isTrue);
    expect(f0.map((f) => f.z).toList()..sort(), [50, 150, 250]);
    expect(a.warnings, isEmpty);
    expect(a.unlocated, isEmpty);
  });

  test('Dübel: Seitenwand Ø8 Tiefe 12 rechts, Boden Ø8 Tiefe 30 links', () {
    final (r, a) = _run(_def(), 'duebel');
    final side = _holes(a, 1, 0);
    expect(side.length, 3);
    for (final h in side) {
      expect(h.face, Face.rechts);
      expect(h.diameter, 8);
      expect(h.depth, 12);
      expect(h.countersink, isFalse);
      expect(h.kind, FastenerKind.duebel);
    }
    final floor = _holes(a, 2, 0);
    expect(floor.length, 6);
    final left = floor.where((h) => h.face == Face.links).toList();
    expect(left.length, 3);
    for (final h in left) {
      expect(h.diameter, 8);
      expect(h.depth, 30);
    }
    expect(floor.where((h) => h.face == Face.rechts).length, 3);
    expect(_qty(r, 'Holzdübel 8 × 40'), 6);
    expect(a.fasteners.length, 6);
    expect(a.fasteners.where((f) => f.x == 18).length, 3);
  });

  test('Taschenloch: Markierung auf der Unterseite des Bodens an der Kante', () {
    final (r, a) = _run(_def(), 'taschenloch');
    expect(_holes(a, 1), isEmpty);
    final hs = _holes(a, 2, 0);
    expect(hs.length, 6);
    expect(hs.every((h) => h.face == Face.unten && h.kind == FastenerKind.taschenloch),
        isTrue);
    final left = hs.where((h) => h.edgeA == Face.links).toList();
    expect(left.length, 3);
    expect(left.every((h) => h.distA == 0 && h.edgeB == Face.hinten), isTrue);
    expect(left.map((h) => h.distB).toList()..sort(), [50, 150, 250]);
    expect(_qty(r, 'Taschenlochschraube 32 mm'), 6);
    expect(a.warnings, isEmpty);
  });

  test('Feste Verbindung d × L: Ø d−1 auf der Rückwand, durch, sichtbar', () {
    const back =
        '{"name":"Rückwand","count":1,"length":"H","width":"B","thickness":3,'
        '"orient":"yxz","pos":{"x":0,"y":0,"z":-3}}';
    const j = '{"name":"R","parts":["Rückwand","Seitenwand"],'
        '"join":{"consumable":"Schraube 3 × 16","spacing":150}}';
    final (r, a) = _run(_def(parts: '$_side,$back', joints: j));
    expect(_qty(r, 'Schraube 3 × 16'), 6);
    final hs = _holes(a, 2);
    expect(hs.length, 6);
    for (final h in hs) {
      expect(h.face, Face.hinten);
      expect(h.diameter, 2);
      expect(h.depth, isNull);
      expect(h.countersink, isFalse);
      expect(h.visible, isTrue);
    }
    expect(_holes(a, 1), isEmpty);
  });

  test('Teil entfällt über when: keine Holes, Menge 0, keine Warnung', () {
    final (r, a) = _run(_def(parts: '$_side,${_floor(extra: ',"when":"0"')}'));
    expect(a.holes, isEmpty);
    expect(a.fasteners, isEmpty);
    expect(_qty(r, 'Spanplattenschraube 4 × 40'), 0);
    expect(a.warnings, isEmpty);
    expect(r.warnings, isEmpty);
  });

  test('Keine Berührung: Warnung, Menge 0', () {
    final (r, a) = _run(_def(parts: '$_side,${_floor(pos: '"x":"s","y":0,"z":"T"')}'));
    expect(a.warnings,
        contains('Verbindung V: Seitenwand und Boden berühren sich nicht'));
    expect(a.holes, isEmpty);
    expect(_qty(r, 'Spanplattenschraube 4 × 40'), 0);
  });

  test('Joint ohne parts: unlocated, Zählung wie bisher', () {
    const j = '{"name":"Alt","count":4,"length":"T","join":"chosen","stock":"platte","thickness":"s"}';
    final (r, a) = _run(_def(joints: j));
    expect(a.unlocated, ['Alt']);
    expect(a.holes, isEmpty);
    expect(_qty(r, 'Spanplattenschraube 4 × 40'), 12);
  });

  test('Teil ohne pos: Lage unbekannt, Rückfall auf count/length', () {
    final noPos = '{"name":"Boden","count":1,"length":"B-2*s","width":"T","thickness":"s"}';
    const jFallback = '{"name":"V","parts":["Seitenwand","Boden"],"count":2,"length":"T",'
        '"join":"chosen","stock":"platte","thickness":"s"}';
    final (r1, a1) = _run(_def(parts: '$_side,$noPos', joints: jFallback));
    expect(a1.unlocated, ['V']);
    expect(_qty(r1, 'Spanplattenschraube 4 × 40'), 6);
    expect(r1.warnings, isEmpty);

    final (r2, a2) = _run(_def(parts: '$_side,$noPos'));
    expect(a2.unlocated, ['V']);
    expect(_qty(r2, 'Spanplattenschraube 4 × 40'), 0);
    expect(r2.warnings,
        contains('Verbindung V: Lage unbekannt (Teil ohne Position)'));
  });

  test('Zu nah am Rand: Warnung', () {
    final (_, a) = _run(_def(parts: '$_side,${_floor(thickness: '5')}'));
    expect(a.holes, isNotEmpty);
    expect(a.warnings, contains('Bohrung zu nah am Rand: Seitenwand'));
    final (_, ok) = _run(_def());
    expect(ok.warnings, isNot(contains('Bohrung zu nah am Rand: Seitenwand')));
  });

  group('Topfband', () {
    String door(int height) =>
        '{"name":"Tür","count":1,"length":$height,"width":"B-4","thickness":"s",'
        '"orient":"yxz","pos":{"x":2,"y":2,"z":"T"},'
        '"hinges":{"count":"2","side":"1","mount":"Seitenwand"}}';
    ProjectTypeDef d(int height) => _def(
        params: _params(b: 450, h: 550, t: 300),
        parts: '$_side,${door(height)}',
        joints: '');

    test('Tür 546, Anschlag rechts', () {
      final (_, a) = _run(d(546));
      final cups = _holes(a, 2);
      expect(cups.length, 2);
      for (final h in cups) {
        expect(h.kind, FastenerKind.topfband);
        expect(h.face, Face.hinten);
        expect(h.diameter, 35);
        expect(h.depth, 13);
        expect(h.countersink, isFalse);
        expect(h.visible, isFalse);
        expect(h.edgeA, Face.rechts);
        expect(h.distA, closeTo(22.5, 1e-9));
        expect(h.distB, closeTo(100, 1e-9));
      }
      expect(cups.map((h) => h.edgeB).toSet(), {Face.unten, Face.oben});

      final plates = _holes(a, 1);
      expect(plates.length, 2);
      for (final h in plates) {
        expect(h.instance, 1); // rechte Seitenwand x = 432 … 450
        expect(h.kind, FastenerKind.montageplatte);
        expect(h.face, Face.links);
        expect(h.edgeB, Face.vorne);
        expect(h.distB, closeTo(37, 1e-9));
        expect(h.note, 'Schrauben laut Hersteller');
      }
      final ft = a.fasteners.where((f) => f.kind == FastenerKind.topfband).toList();
      expect(ft.map((f) => f.y).toList(), [102, 448]);
      expect(ft.every((f) => f.x == 425.5 && f.z == 300), isTrue);
      final fm =
          a.fasteners.where((f) => f.kind == FastenerKind.montageplatte).toList();
      expect(fm.map((f) => f.y).toList(), [102, 448]);
      expect(fm.every((f) => f.x == 432 && f.z == 263), isTrue);
      expect(a.warnings, isEmpty);
    });

    test('Tür 200: Warnung, Bänder bei 50 und 150', () {
      final (_, a) = _run(d(200));
      expect(a.warnings, contains('Tür zu niedrig für Standard-Bandabstand'));
      final ft = a.fasteners.where((f) => f.kind == FastenerKind.topfband).toList();
      expect(ft.map((f) => f.y - 2).toList(), [50, 150]);
    });

    test('Anschlag links: 22,5 von links, Platte an linker Wand', () {
      final door0 = door(546).replaceFirst('"side":"1"', '"side":"0"');
      final (_, a) = _run(_def(
          params: _params(b: 450, h: 550, t: 300),
          parts: '$_side,$door0',
          joints: ''));
      final cups = _holes(a, 2);
      expect(cups.every((h) => h.edgeA == Face.links && h.distA == 22.5), isTrue);
      final plates = _holes(a, 1);
      expect(plates.every((h) => h.instance == 0 && h.face == Face.rechts), isTrue);
    });
  });

  test('Validator übernimmt die neuen Layout-Warnungen', () {
    final json = '''{"format":1,"id":"t","name":"T","version":1,
      "parameters":[${_params()}],"joinTypes":["schrauben"],"derived":{},
      "parts":[$_side,${_floor(pos: '"x":"s","y":0,"z":"T"')}],"joints":[$_joint],
      "consumables":[],"tools":[],"warnings":[],"notes":[]}''';
    final r = Validator.validate(json);
    expect(r.errors, isEmpty);
    expect(r.warnings,
        contains('Verbindung V: Seitenwand und Boden berühren sich nicht'));
  });
}
