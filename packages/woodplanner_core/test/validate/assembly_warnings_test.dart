import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

String _def(String parts) =>
    '''{"format":1,"id":"kiste","name":"Kiste","version":1,"description":"d",
"parameters":[{"key":"B","type":"length","label":"Breite","default":400,"min":200,"max":800}],
"joinTypes":["schrauben"],"derived":{},"parts":[$parts],
"joints":[],"consumables":[],"tools":[],"warnings":[],"notes":[],
"example":{"inputs":{},"expectedParts":[]}}''';

const _side =
    '{"name":"Seitenwand","count":1,"length":100,"width":100,"thickness":18,"orient":"yzx","pos":{"x":0,"y":0,"z":0}}';

String _floor(int x) =>
    '{"name":"Boden","count":1,"length":100,"width":100,"thickness":18,"pos":{"x":$x,"y":0,"z":0}}';

void main() {
  test('overlap warns once', () {
    final r = Validator.validate(_def('$_side,${_floor(10)}'));
    final w = r.warnings.where((w) => w.startsWith('Teile überlappen'));
    expect(w.single, 'Teile überlappen: Seitenwand (1) und Boden (2)');
    expect(r.toAiFeedback(), contains('- Warnung: Teile überlappen'));
  });

  test('touching is fine', () {
    final r = Validator.validate(_def('$_side,${_floor(18)}'));
    expect(r.warnings.where((w) => w.startsWith('Teile überlappen')), isEmpty);
  });

  test('missing pos warns, canSave stays', () {
    final r = Validator.validate(_def(
        '{"name":"Boden","count":1,"length":100,"width":100,"thickness":18}'));
    expect(r.warnings, contains('Ohne Position (nicht in der Zeichnung): Boden'));
    expect(r.canSave, isTrue);
  });

  test('two instances of same part overlap', () {
    final r = Validator.validate(_def(
        '{"name":"Brett","count":2,"length":100,"width":100,"thickness":18,"pos":{"x":0,"y":0,"z":0}}'));
    expect(r.warnings, contains('Teile überlappen: Brett (1) und Brett (1)'));
  });

  test('über 500 Quader: Warnung, keine Überlappungsprüfung', () {
    final r = Validator.validate(_def(
        '{"name":"Klotz","count":501,"length":10,"width":10,"thickness":10,"pos":{"x":0,"y":0,"z":0}}'));
    expect(r.warnings, contains('Zu viele Teile für die Zeichnung (über 500).'));
    expect(r.warnings.where((w) => w.startsWith('Teile überlappen')), isEmpty);
    expect(r.warnings.where((w) => w.startsWith('Ohne Position')), isEmpty);
  });
}
