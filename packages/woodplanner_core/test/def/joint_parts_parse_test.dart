import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

const _params =
    '{"key":"B","label":"Breite","type":"length","default":450,"min":200,"max":1200}';

String _json({
  String joint = '{"name":"V","parts":["A","B"],"join":"chosen","stock":"platte","thickness":18}',
  String partA = '',
  String param = _params,
}) =>
    '''{"format":1,"id":"t","name":"T","version":1,
  "parameters":[$param],"joinTypes":["schrauben"],
  "parts":[{"name":"A","count":1,"length":"B","width":100,"thickness":18$partA},
           {"name":"B","count":1,"length":"B","width":100,"thickness":18}],
  "joints":[$joint]}''';

ParseResult _parse(String json) => DefinitionParser.parse(json);

List<DefError> _checked(String json) {
  final r = _parse(json);
  if (r is ParseFailed) return r.errors;
  return StaticChecks.check((r as ParseOk).def);
}

List<String> _paths(List<DefError> e) => e.map((x) => x.path).toList();

void main() {
  test('parts mit 2 Namen, count/length duerfen fehlen', () {
    final d = (_parse(_json()) as ParseOk).def;
    expect(d.joints[0].parts, ['A', 'B']);
    expect(d.joints[0].count, isNull);
    expect(d.joints[0].length, isNull);
    expect(_checked(_json()), isEmpty);
  });

  test('ohne parts bleiben count/length Pflicht', () {
    final e = (_parse(_json(
            joint: '{"name":"V","join":"chosen","stock":"platte","thickness":18}'))
        as ParseFailed)
        .errors;
    expect(_paths(e), containsAll(['joints[0].count', 'joints[0].length']));
  });

  test('parts mit einem Namen ist Fehler', () {
    final e = (_parse(_json(
            joint: '{"name":"V","parts":["A"],"join":"chosen","stock":"platte","thickness":18}'))
        as ParseFailed)
        .errors;
    expect(e.single.path, 'joints[0].parts');
    expect(e.single.message, contains('genau zwei Teilnamen erwartet'));
  });

  test('unbekannter Teilname', () {
    final e = _checked(_json(
        joint: '{"name":"V","parts":["A","X"],"join":"chosen","stock":"platte","thickness":18}'));
    expect(e, [const DefError('joints[0].parts[1]', 'unbekanntes Teil "X"')]);
  });

  test('hinges wird geparst, i erlaubt in side und count', () {
    final j = _json(
        partA: ',"hinges":{"count":"2+i","side":"i","mount":"B"}');
    final d = (_parse(j) as ParseOk).def;
    final h = d.parts[0].hinges!;
    expect(h.count.src, '2+i');
    expect(h.side.src, 'i');
    expect(h.mount, 'B');
    expect(_checked(j), isEmpty);
  });

  test('unbekannte Variable in hinges', () {
    final e = _checked(_json(
        partA: ',"hinges":{"count":"Q","side":"i","mount":"B"}'));
    expect(_paths(e), ['parts[0].hinges.count']);
  });

  test('hinges: Pflichtfelder', () {
    final e = (_parse(_json(partA: ',"hinges":{"count":2}')) as ParseFailed).errors;
    expect(_paths(e), containsAll(['parts[0].hinges.side', 'parts[0].hinges.mount']));
  });

  test('mount unbekannt', () {
    final e = _checked(_json(
        partA: ',"hinges":{"count":2,"side":1,"mount":"Gibtsnicht"}'));
    expect(_paths(e), ['parts[0].hinges.mount']);
  });

  test('labels werden geparst und Laenge geprueft', () {
    const ok =
        '{"key":"C","label":"C","type":"choice","default":1,"options":[1,2],"labels":["eins","zwei"]}';
    final d = (_parse(_json(param: ok)) as ParseOk).def;
    expect((d.parameters[0] as ChoiceParam).labels, ['eins', 'zwei']);
    const bad =
        '{"key":"C","label":"C","type":"choice","default":1,"options":[1,2],"labels":["eins"]}';
    final e = (_parse(_json(param: bad)) as ParseFailed).errors;
    expect(_paths(e), ['parameters[0].labels']);
  });
}
