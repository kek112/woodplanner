import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  final prompt = PromptGenerator.generate();

  test('containsAllCatalogIds', () {
    for (final m in Catalog.materials) {
      expect(prompt, contains('- ${m.id} – ${m.name}'), reason: m.id);
    }
    for (final t in Catalog.tools.where((t) => t.id != 'bohrer-duebel')) {
      expect(prompt, contains('- ${t.id} – ${t.name}'), reason: t.id);
    }
    for (final j in Catalog.joinTypes.keys) {
      expect(prompt, contains('- $j – '), reason: j);
    }
    expect(prompt, contains('- schrauben – Verschrauben (platte, kantholz)'));
    expect(prompt, contains('- multiplex-18 – Multiplex 18 mm (platte, 18 mm)'));
    expect(prompt, isNot(contains('bohrer-duebel')));
  });

  test('containsFormulaLanguage', () {
    expect(prompt, contains('if(Bedingung, a, b)'));
    expect(prompt, contains('min, max, floor, ceil, round, if'));
    for (final v in ['join_schrauben', 'join_taschenloch', 'join_duebel']) {
      expect(prompt, contains(v));
    }
  });

  test('exampleIsNachtschrankAndValid', () {
    final j = JsonExtract.extract(prompt)!;
    expect(j, BuiltinTypes.get('nachtschrank')!.sourceJson.trim());
    final report = Validator.validate(j);
    expect(report.errors, isEmpty, reason: report.errors.toString());
    expect(RegExp('```json\n').allMatches(prompt).length, 1);
  });

  test('jointDropRule', () {
    expect(prompt, isNot(contains('`length` 0 oder kleiner')));
    expect(prompt, contains('Um eine Verbindungsstelle abzuschalten'));
  });

  test('rulesAndEnding', () {
    expect(prompt,
        contains('Antworte ausschließlich mit genau einem ```json-Codeblock, ohne weiteren Text.'));
    expect(prompt.endsWith('\nMein Werkstück: '), isTrue);
    expect(PromptGenerator.generate(), prompt);
  });

  test('documentsPositions', () {
    expect(prompt, contains('Position für die Explosionszeichnung'));
    expect(prompt, contains('orient'));
  });

  test('documentsDrillingRules', () {
    final flat = prompt.replaceAll(RegExp(r'\s+'), ' ');
    expect(flat, contains('dessen Stärke entlang der Flächen-Normalen zeigt'));
    expect(flat, contains('nur bei Gleichstand das zuerst genannte'));
    expect(flat, isNot(contains('wird das erste Teil gebohrt')));
    expect(flat, contains('Durchgangsbohrung im Flächen-Teil'));
    expect(flat, contains('Dübellänge'));
    expect(flat, contains('um Ø + 4 mm'));
    expect(flat, contains('Bohrungen kreuzen sich: <Teil>'));
    expect(flat, contains('(Länge − 100) < (n − 1) · 25'));
  });
}
