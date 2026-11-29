import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

import 'test_defs.dart';

const _params = '''
{"key":"B","label":"B","type":"length","default":600,"min":100,"max":2000},
{"key":"H","label":"H","type":"length","default":400,"min":100,"max":2000},
{"key":"T","label":"T","type":"length","default":300,"min":100,"max":2000},
{"key":"s","label":"s","type":"length","default":18,"min":10,"max":40}''';

const _side =
    '{"name":"Seitenwand","count":2,"length":"H","width":"T","thickness":"s",'
    '"orient":"yzx","pos":{"x":"i*(B-s)","y":0,"z":0}}';
const _floor =
    '{"name":"Boden","count":1,"length":"B-2*s","width":"T","thickness":"s",'
    '"pos":{"x":"s","y":0,"z":0}}';

AssemblyResult _layout(String parts) {
  final d = testDef(params: _params, parts: parts);
  return Assembly.layout(d, ProjectInput(const {}, 'schrauben'));
}

void main() {
  test('Korpus-Quader', () {
    final r = _layout('$_side,$_floor');
    expect(r.boxes, [
      const PartBox(1, 'Seitenwand', 0, 0, 0, 0, 18, 400, 300),
      const PartBox(1, 'Seitenwand', 1, 582, 0, 0, 18, 400, 300),
      const PartBox(2, 'Boden', 0, 18, 0, 0, 564, 18, 300),
    ]);
    expect(r.unplaced, isEmpty);
    expect(r.warnings, isEmpty);
  });

  test('Teil mit when=0 davor verschiebt Nummern nicht', () {
    final skipped =
        '{"name":"Weg","count":1,"length":10,"width":10,"thickness":10,"when":"0"}';
    final r = _layout('$skipped,$_side,$_floor');
    expect(r.boxes.map((b) => b.partNumber), [1, 1, 2]);
  });

  test('Teil ohne pos ist unplaced', () {
    final r = _layout(
        '$_side,{"name":"Leiste","count":1,"length":100,"width":10,"thickness":10}');
    expect(r.unplaced, ['Leiste']);
    expect(r.boxes.length, 2);
  });

  test('Formelfehler in pos wirft nicht', () {
    final r = _layout(
        '{"name":"Bad","count":1,"length":10,"width":10,"thickness":10,"pos":{"x":"1/0","y":0,"z":0}}');
    expect(r.boxes, isEmpty);
    expect(r.unplaced, ['Bad']);
    expect(r.warnings.single, startsWith('Formel in parts['));
    expect(r.warnings.single, contains('parts[0].pos.x'));
  });

  test('layoutFromRun entspricht layout', () {
    final d = testDef(params: _params, parts: '$_side,$_floor');
    final input = ProjectInput(const {}, 'schrauben');
    final run = Calculator.calculateRun(d, input);
    expect(Assembly.layoutFromRun(d, run).boxes,
        Assembly.layout(d, input).boxes);
  });

  test('über 500 Quader: keine Quader, Warnung', () {
    final r = _layout(
        '{"name":"Klotz","count":501,"length":10,"width":10,"thickness":10,"pos":{"x":0,"y":0,"z":0}}');
    expect(r.boxes, isEmpty);
    expect(r.warnings, contains(Assembly.tooManyBoxesWarning));
    expect(Assembly.tooManyBoxesWarning,
        'Zu viele Teile für die Zeichnung (über 500).');
    expect(r.unplaced, isEmpty);
  });

  test('genau 500 Quader sind erlaubt', () {
    final r = _layout(
        '{"name":"Klotz","count":500,"length":10,"width":10,"thickness":10,"pos":{"x":"i*10","y":0,"z":0}}');
    expect(r.boxes.length, 500);
  });

  test('overlappingPairs: echte Überschneidung, Berühren zählt nicht', () {
    const a = PartBox(1, 'A', 0, 0, 0, 0, 10, 10, 10);
    const b = PartBox(2, 'B', 0, 5, 5, 5, 10, 10, 10);
    const c = PartBox(3, 'C', 0, 10, 0, 0, 10, 10, 10);
    expect(overlappingPairs([a, b, c]), [(a, b), (b, c)]);
    expect(overlappingPairs([a, c]), isEmpty);
  });
}
