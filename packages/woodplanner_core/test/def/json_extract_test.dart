import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  test('fencedBlock', () {
    const t = 'Hier ist dein Typ:\n```json\n{"a":1}\n```\nViel Spaß';
    expect(JsonExtract.extract(t), '{"a":1}');
  });

  test('firstOfTwoBlocks', () {
    const t = '```json\n{"a":1}\n```\ntext\n```json\n{"b":2}\n```';
    expect(JsonExtract.extract(t), '{"a":1}');
  });

  test('fenceWithoutLanguage', () {
    expect(JsonExtract.extract('x\n```\n{"a":1}\n```'), '{"a":1}');
  });

  test('noFence', () {
    expect(JsonExtract.extract('bla {"a":{"b":2}} bla'), '{"a":{"b":2}}');
  });

  test('none', () {
    expect(JsonExtract.extract('kein json'), isNull);
  });
}
