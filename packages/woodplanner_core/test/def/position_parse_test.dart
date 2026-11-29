import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

const _params =
    '{"key":"B","label":"Breite","type":"length","default":450,"min":200,"max":1200}';

String _json(String part) => '''{"format":1,"id":"t","name":"T","version":1,
  "parameters":[$_params],"joinTypes":["schrauben"],
  "parts":[$part]}''';

String _part({String extra = '', String length = '"B"'}) =>
    '{"name":"Brett","count":2,"length":$length,"width":100,"thickness":18$extra}';

ParseResult _parse(String part) => DefinitionParser.parse(_json(part));

List<String> _paths(ParseResult r) =>
    (r as ParseFailed).errors.map((e) => e.path).toList();

void main() {
  test('pos mit Zahl und String wird geparst', () {
    final r = _parse(_part(extra: ',"pos":{"x":"i*B","y":0,"z":5.0}'));
    final p = (r as ParseOk).def.parts.single;
    expect(p.pos!.x.src, 'i*B');
    expect(p.pos!.y.src, '0');
    expect(p.pos!.z.src, '5');
    expect(p.orient, 'xzy');
    expect(p.step, isNull);
  });

  test('orient und step werden geparst', () {
    final r = _parse(_part(extra: ',"orient":"yzx","step":2'));
    final p = (r as ParseOk).def.parts.single;
    expect(p.orient, 'yzx');
    expect(p.step, 2);
  });

  test('fehlendes pos.y', () {
    final r = _parse(_part(extra: ',"pos":{"x":0,"z":0}'));
    expect(_paths(r), ['parts[0].pos.y']);
    expect((r as ParseFailed).errors.single.message, 'Pflichtfeld fehlt');
  });

  test('orient keine Permutation', () {
    final r = _parse(_part(extra: ',"orient":"xxy"'));
    expect(_paths(r), ['parts[0].orient']);
    expect((r as ParseFailed).errors.single.message,
        'orient muss eine Anordnung von x, y und z sein (z. B. "yzx")');
  });

  test('step 0 ist ein Fehler', () {
    expect(_paths(_parse(_part(extra: ',"step":0'))), ['parts[0].step']);
  });

  test('i nur in pos erlaubt', () {
    final bad = (_parse(_part(length: '"i"')) as ParseOk).def;
    final e = StaticChecks.check(bad);
    expect(e.map((x) => x.path), ['parts[0].length']);
    expect(e.single.message, 'unbekannte Variable "i"');
    final good =
        (_parse(_part(extra: ',"pos":{"x":"i","y":0,"z":0}')) as ParseOk).def;
    expect(StaticChecks.check(good), isEmpty);
  });
}
