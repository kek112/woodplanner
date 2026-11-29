import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

ProjectTypeDef def({
  String id = 'test',
  String params =
      '{"key":"B","label":"Breite","type":"length","default":450,"min":200,"max":1200}',
  String joinTypes = '["schrauben"]',
  String derived = '{}',
  String part =
      '{"name":"Brett","count":"2","length":"B","width":"100","thickness":"18"}',
  String joints = '[]',
  String tools = '[]',
  String warnings = '[]',
  String? example,
}) {
  final ex = example != null ? ',"example":$example' : '';
  final json = '''{"format":1,"id":"$id","name":"T","version":1,
    "parameters":[$params],"joinTypes":$joinTypes,"derived":$derived,
    "parts":[$part],"joints":$joints,"tools":$tools,"warnings":$warnings$ex}''';
  final r = DefinitionParser.parse(json);
  if (r is ParseOk) return r.def;
  throw StateError('Parser: ${(r as ParseFailed).errors}');
}

List<DefError> check(ProjectTypeDef d, [Set<String> reserved = const {}]) =>
    StaticChecks.check(d, reservedIds: reserved);

List<String> paths(List<DefError> e) => e.map((x) => x.path).toList();

const _b =
    '{"key":"B","label":"B","type":"length","default":450,"min":200,"max":1200}';

void main() {
  test('validMinimal', () => expect(check(def()), <DefError>[]));

  test('unknownVariable', () {
    final e = check(def(
        part:
            '{"name":"Brett","count":"2","length":"Hoehe - 4","width":"100","thickness":"18"}'));
    expect(e, [const DefError('parts[0].length', 'unbekannte Variable "Hoehe"')]);
  });

  test('joinVariablesAndDerivedAreKnown', () {
    final d = def(
      derived: '{"innen":"B - 2"}',
      part:
          '{"name":"Brett","count":"join_schrauben + 1","length":"innen","width":"100","thickness":"18"}',
    );
    expect(check(d), <DefError>[]);
  });

  test('unknownVariableInWarningAndDerived', () {
    final e = check(def(
        derived: '{"x":"Q"}',
        warnings: '[{"text":"w","when":"Z > 1"}]'));
    expect(paths(e).toSet(), {'derived.x', 'warnings[0].when'});
  });

  test('duplicateParamKeys', () {
    const p =
        '{"key":"B","label":"a","type":"length","default":450,"min":200,"max":1200}';
    expect(
        check(def(params: '$p,$p')).any((x) =>
            x.path == 'parameters[1].key' && x.message.contains('doppelt')),
        isTrue);
  });

  test('cycle', () {
    final e = check(def(derived: '{"a":"b+1","b":"a+1"}'));
    expect(e.where((x) => x.message.contains('Zyklus')).length, 1);
    expect(e.any((x) => 'Zyklus: a → b → a' == x.message), isTrue);
  });

  test('derivedOrderDependenciesFirst', () {
    final d = def(derived: '{"a":"b+1","b":"B+1","c":"a+b"}');
    expect(StaticChecks.derivedOrder(d), ['b', 'a', 'c']);
  });

  test('derivedOrderWithCycle', () {
    final d = def(derived: '{"a":"b+1","b":"a+1","c":"B"}');
    expect(StaticChecks.derivedOrder(d), ['c', 'a', 'b']);
  });

  test('unknownMaterialParamDefaultAndKind', () {
    String m(String v) =>
        '{"key":"M","label":"Mat","type":"material","kind":"platte","default":"$v"}';
    final e1 = check(def(params: '$_b,${m('gold-1')}'));
    expect(paths(e1), ['parameters[1].default']);
    final e2 = check(def(params: '$_b,${m('kantholz-45')}'));
    expect(paths(e2), ['parameters[1].default']);
    expect(check(def(params: '$_b,${m('multiplex-18')}')), <DefError>[]);
  });

  test('partMaterial', () {
    final e = check(def(
        part:
            '{"name":"Brett","count":"2","length":"B","width":"100","thickness":"18","material":"gold"}'));
    expect(paths(e), ['parts[0].material']);
    const m =
        '{"key":"M","label":"Mat","type":"material","kind":"platte","default":"multiplex-18"}';
    final ok = check(def(
        params: '$_b,$m',
        part:
            '{"name":"Brett","count":"2","length":"B","width":"100","thickness":"18","material":"M"}'));
    expect(ok, <DefError>[]);
  });

  test('missingWidthNeedsKantholz', () {
    final e = check(def(
        part:
            '{"name":"Latte","count":"2","length":"B","material":"multiplex-18"}'));
    expect(paths(e), ['parts[0].width']);
    expect(e.single.message, 'Breite darf nur bei Kantholz fehlen');
    expect(
        check(def(
            part:
                '{"name":"Latte","count":"2","length":"B","material":"kantholz-45"}')),
        <DefError>[]);
    const m =
        '{"key":"M","label":"Mat","type":"material","kind":"kantholz","default":"kantholz-60"}';
    final viaParam = check(def(
        params: '$_b,$m',
        part: '{"name":"Latte","count":"2","length":"B","material":"M"}'));
    expect(viaParam, <DefError>[]);
  });

  test('thicknessFromMaterial', () {
    final ok = check(def(
        part:
            '{"name":"Brett","count":"2","length":"B","width":"100","material":"multiplex-18"}'));
    expect(ok, <DefError>[]);
    final e = check(
        def(part: '{"name":"Brett","count":"2","length":"B","width":"100"}'));
    expect(paths(e), ['parts[0].thickness']);
    expect(e.single.message, 'Dicke fehlt (oder Material angeben)');
  });

  test('unknownTool', () {
    final e = check(def(tools: '[{"id":"laser"}]'));
    expect(paths(e), ['tools[0].id']);
  });

  test('unknownJoinType', () {
    final e = check(def(joinTypes: '["klebeband"]'));
    expect(paths(e), ['joinTypes[0]']);
  });

  test('chosenJointWithoutSpec', () {
    const j =
        '[{"name":"R","count":"1","length":"B","join":"chosen","stock":"kantholz","thickness":"45"}]';
    final e = check(def(joinTypes: '["taschenloch"]', joints: j));
    expect(paths(e), ['joints[0].stock']);
    expect(check(def(joinTypes: '["schrauben"]', joints: j)), <DefError>[]);
  });

  test('paramRanges', () {
    final e = check(def(
        params:
            '{"key":"B","label":"B","type":"length","default":100,"min":200,"max":1200}'));
    expect(paths(e), ['parameters[0].default']);
    final c = check(def(
        params:
            '{"key":"B","label":"B","type":"choice","default":5,"options":[1,2]}'));
    expect(paths(c), ['parameters[0].default']);
  });

  test('reservedId', () {
    final e = check(def(id: 'sideboard'), {'sideboard'});
    expect(e, [const DefError('id', 'ID ist bereits durch einen eingebauten Typ belegt')]);
  });

  test('exampleChecks', () {
    final e = check(def(
        example:
            '{"inputs":{"B":500,"X":1},"joinType":"duebel","expectedParts":[]}'));
    expect(e.any((x) => x.path == 'example.inputs.X'), isTrue);
    expect(e.any((x) => x.path == 'example.joinType'), isTrue);
  });
}
