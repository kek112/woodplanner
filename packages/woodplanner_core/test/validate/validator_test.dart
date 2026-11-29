import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

String json({
  String warnings = '',
  String example = '',
  String length = 'B - 300',
  String extraParams = '',
  String joinTypes = '["schrauben"]',
}) =>
    '''{"format":1,"id":"kiste","name":"Kiste","version":1,"description":"d",
        "parameters":[{"key":"B","type":"length","label":"Breite","default":400,"min":200,"max":800}$extraParams],
        "joinTypes":$joinTypes,"derived":{},
        "parts":[{"name":"Seite","count":2,"length":"$length","width":"400","thickness":"18"}],
        "joints":[],"consumables":[],"tools":[],
        "warnings":[$warnings],"notes":[]$example}''';

String ex(int len) =>
    ',"example":{"inputs":{"B":700},"expectedParts":[{"name":"Seite","count":2,"length":$len,"width":400,"thickness":18}]}';

void main() {
  test('noJson', () {
    final r = Validator.validate('nur Text');
    expect(r.errors.single.path, r'$');
    expect(r.errors.single.message, 'Kein JSON gefunden');
    expect(r.canSave, isFalse);
  });

  test('probeFindsNonPositive', () {
    final r = Validator.validate(json());
    final e = r.errors.singleWhere((e) => e.path == 'probe');
    expect(e.message, contains('B=200'));
    expect(e.message, startsWith('Seite: Maß ≤ 0'));
    expect(r.errors.length, 1);
    expect(r.def, isNotNull);
  });

  test('definitionWarningSuppressesProbeError', () {
    final r = Validator.validate(json(warnings: '{"text":"Zu schmal","when":"B < 300"}'));
    expect(r.errors.where((e) => e.path == 'probe'), isEmpty);
  });

  test('exampleMismatchNeedsConfirmation', () {
    final r = Validator.validate(
        json(warnings: '{"text":"x","when":"B < 300"}', example: ex(999)));
    expect(r.exampleDiffs.length, 1);
    expect(r.canSave, isTrue);
    expect(r.needsConfirmation, isTrue);
    expect(r.toAiFeedback(),
        contains('- Beispiel, Teil "Seite": erwartet 2× 999×400×18, berechnet 2× 400×400×18'));
  });

  test('exampleMatches', () {
    final r = Validator.validate(
        json(warnings: '{"text":"x","when":"B < 300"}', example: ex(400)));
    expect(r.exampleDiffs, isEmpty);
    expect(r.exampleMissing, isFalse);
    expect(r.needsConfirmation, isFalse);
  });

  test('exampleMissing', () {
    final r = Validator.validate(json(length: 'B'));
    expect(r.exampleMissing, isTrue);
    expect(r.canSave, isTrue);
    expect(r.needsConfirmation, isTrue);
    expect(r.toAiFeedback(), contains('- Das Feld example fehlt.'));
  });

  test('feedbackListsErrors', () {
    final r = Validator.validate(json());
    final fb = r.toAiFeedback();
    expect(fb,
        startsWith('Die App hat beim Prüfen deiner Definition folgende Probleme gefunden.'));
    for (final e in r.errors) {
      expect(fb, contains('- ${e.path}: ${e.message}'));
    }
  });

  test('proseAroundCodeBlock', () {
    final text = 'Hier:\n```json\n${json(length: 'B')}\n```\nViel Spaß';
    final r = Validator.validate(text);
    expect(r.errors, isEmpty, reason: r.errors.toString());
    expect(r.def, isNotNull);
  });

  test('reservedIdSkipsProbe', () {
    final r = Validator.validate(json(), reservedIds: {'kiste'});
    expect(r.errors.single.path, 'id');
    expect(r.def, isNotNull);
  });

  test('manyLengthParamsReduced', () {
    final extra = [
      for (var n = 1; n <= 9; n++)
        ',{"key":"P$n","type":"length","label":"p","default":100,"min":50,"max":200}'
    ].join();
    final r = Validator.validate(json(length: 'B', extraParams: extra));
    expect(r.warnings.any((w) => w.contains('einzeln')), isTrue, reason: r.warnings.toString());
  });

  test('exampleComparedDespiteProbeError', () {
    final r = Validator.validate(json(example: ex(999)));
    expect(r.errors.any((e) => e.path == 'probe'), isTrue);
    expect(r.exampleDiffs.length, 1);
    expect(r.canSave, isFalse);
  });

  test('oneProbeErrorPerPart', () {
    const extra =
        ',{"key":"H","type":"length","label":"h","default":100,"min":50,"max":200},{"key":"T","type":"length","label":"t","default":100,"min":50,"max":200}';
    final r = Validator.validate(json(extraParams: extra));
    final probe = r.errors.where((e) => e.path == 'probe').toList();
    expect(probe.length, 1, reason: probe.toString());
    expect(probe.single.message, startsWith('Seite: Maß ≤ 0 bei B=200'));
  });

  test('formulaErrorIsProbeError', () {
    final r = Validator.validate(json(length: 'B / (B - B)'));
    final probe = r.errors.where((e) => e.path == 'probe').toList();
    expect(probe.length, 1, reason: r.errors.toString());
    expect(probe.single.message, startsWith('Formel in '));
    expect(probe.single.message, contains(' bei B='));
  });

  test('joinTypeSuffixWhenSeveral', () {
    final r = Validator.validate(json(joinTypes: '["schrauben","duebel"]'));
    expect(r.errors.singleWhere((e) => e.path == 'probe').message,
        endsWith(', Verbindung=schrauben'));
  });

  test('feedbackMissingAndExtraLines', () {
    const e =
        ',"example":{"inputs":{"B":700},"expectedParts":[{"name":"Boden","count":1,"length":10,"width":10,"thickness":10}]}';
    final r = Validator.validate(json(length: 'B', example: e));
    final fb = r.toAiFeedback();
    expect(fb, contains('- Beispiel, Teil "Boden": berechnet: fehlt'));
    expect(fb, contains('- Beispiel, Teil "Seite": erwartet: nicht im Beispiel'));
  });
}
