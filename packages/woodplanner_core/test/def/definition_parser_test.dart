import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

String def({
  String format = '1',
  String? name = '"Test"',
  String? partLength = '"B"',
  String extraTop = '',
  String joints = '[]',
}) {
  final nameField = name != null ? '"name": $name,' : '';
  final lengthField = partLength != null ? ', "length": $partLength' : '';
  return '''
{"format": $format, "id": "test", $nameField "version": 1,
 "parameters": [{"key":"B","label":"Breite","type":"length","default":450,"min":200,"max":1200}],
 "joinTypes": ["schrauben"],
 "parts": [{"name":"Brett","count":"2"$lengthField,"width":"100","thickness":"18"}],
 "joints": $joints $extraTop}''';
}

ProjectTypeDef ok(String json) {
  final r = DefinitionParser.parse(json);
  expect(r, isA<ParseOk>(), reason: 'Erwartet ParseOk, war $r');
  return (r as ParseOk).def;
}

List<DefError> errors(String json) {
  final r = DefinitionParser.parse(json);
  expect(r, isA<ParseFailed>(), reason: 'Erwartet ParseFailed, war $r');
  return (r as ParseFailed).errors;
}

void main() {
  test('minimalValid', () {
    final json = def();
    final d = ok(json);
    expect(d.parts[0].length.src, 'B');
    expect(d.sourceJson, json);
    expect(d.parameters[0], isA<LengthParam>());
    expect(d.description, '');
  });

  test('missingNameAndLength', () {
    final e = errors(def(name: null, partLength: null));
    expect(e.map((x) => x.path).toSet(), {'name', 'parts[0].length'});
    expect(e.length, 2);
  });

  test('formulaError', () {
    final e = errors(def(partLength: '"B -"'));
    expect(e.length, 1);
    expect(e[0].path, 'parts[0].length');
    expect(e[0].message, contains('Formelfehler'));
  });

  test('numberFormula', () {
    final d = ok(def(partLength: '2.5'));
    expect(d.parts[0].length.src, '2.5');
  });

  test('integralDoubleFormulaPrintsAsInteger', () {
    expect(ok(def(partLength: '2')).parts[0].length.src, '2');
    expect(ok(def(partLength: '2.0')).parts[0].length.src, '2');
  });

  test('unsupportedFormat', () {
    final e = errors(def(format: '2'));
    expect(e.any((x) => x.message.contains('nicht unterstützt')), isTrue);
  });

  test('fixedJoin', () {
    final d = ok(def(
        joints:
            '[{"name":"R","count":"1","length":"B","join":{"consumable":"Schraube 3 × 16","spacing":150}}]'));
    final m = d.joints[0].mode;
    expect(m, isA<Fixed>());
    expect(m, const Fixed('Schraube 3 × 16', 150, 2, null));
  });

  test('fixedJoinWithoutSpacingOrPerJoint', () {
    final e = errors(def(
        joints:
            '[{"name":"R","count":"1","length":"B","join":{"consumable":"X"}}]'));
    expect(e.map((x) => x.path).toList(), ['joints[0].join']);
  });

  test('chosenJoinNeedsStockAndThickness', () {
    final e = errors(def(
        joints: '[{"name":"R","count":"1","length":"B","join":"chosen"}]'));
    expect(e.map((x) => x.path).toSet(), {'joints[0].stock', 'joints[0].thickness'});
    final d = ok(def(
        joints:
            '[{"name":"R","count":"1","length":"B","join":"chosen","stock":"platte","thickness":"18"}]'));
    expect(d.joints[0].mode, isA<Chosen>());
    expect(d.joints[0].mode, const Chosen());
  });

  test('invalidJson', () {
    final e = errors('das ist {kein json');
    expect(e.length, 1);
    expect(e[0].path, '\$');
    expect(e[0].message, startsWith('Kein gültiges JSON: '));
  });

  test('fullFeatures', () {
    const json = '''
{"format":1,"id":"x-1","name":"X","version":2,"description":"d",
 "parameters":[
  {"key":"n","label":"N","type":"int","default":1,"min":0,"max":6},
  {"key":"t","label":"T","type":"choice","default":1,"options":[0,1,2]},
  {"key":"b","label":"B","type":"bool","default":true},
  {"key":"s","label":"S","type":"material","kind":"platte","default":"multiplex-18"}],
 "joinTypes":["schrauben","duebel"],
 "derived":{"a":"n+1","c":"a*2"},
 "parts":[{"name":"P","count":1,"length":"n","note":"hinweis","when":"b","material":"s"}],
 "consumables":[{"name":"Topfband","count":"2","when":"t > 0"}],
 "tools":[{"id":"saege"},{"name":"Freies","when":"b"}],
 "warnings":[{"text":"w","when":"n<1"}],
 "notes":[{"text":"n"}],
 "example":{"inputs":{"n":1,"s":"multiplex-18","b":true},"joinType":"duebel",
   "expectedParts":[{"name":"P","count":1,"length":1,"width":2,"thickness":3}]}}''';
    final d = ok(json);
    expect(d.derived.keys.toList(), ['a', 'c']);
    expect(d.consumables[0].unit, 'Stk');
    expect(d.parts[0].count.src, '1');
    expect(d.parts[0].width, isNull);
    expect(d.parts[0].whenCond?.src, 'b');
    expect(d.tools[0].id, 'saege');
    expect(d.tools[1].name, 'Freies');
    expect((d.parameters[1] as ChoiceParam).options, [0, 1, 2]);
    expect((d.parameters[2] as BoolParam).defaultValue, true);
    expect(d.warnings.length, 1);
    expect(d.notes.length, 1);
    expect(d.example?.joinType, 'duebel');
    expect(d.example?.expectedParts[0].thickness, 3);
    expect(d.example?.inputs.length, 3);
  });

  test('badIdAndEmptyLists', () {
    final e = errors(
        '{"format":1,"id":"Bad Id","name":"n","version":0,"parameters":[],"joinTypes":[],"parts":[]}');
    expect(e.map((x) => x.path).toSet(),
        {'id', 'version', 'parameters', 'joinTypes', 'parts'});
  });

  test('parameterErrors', () {
    final e = errors('''{"format":1,"id":"a","name":"n","version":1,
      "parameters":[{"key":"B","label":"L","type":"length","default":1}, {"key":"s","label":"S","type":"material","kind":"zzz","default":"x"}],
      "joinTypes":["a"],"parts":[{"name":"P","count":"1","length":"1"}]}''');
    expect(e.map((x) => x.path).toSet(),
        {'parameters[0].min', 'parameters[0].max', 'parameters[1].kind'});
  });
}
