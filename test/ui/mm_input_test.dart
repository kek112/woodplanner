import 'package:flutter_test/flutter_test.dart';
import 'package:woodplanner/ui/projects/mm_input.dart';

void main() {
  test('parseMm', () {
    expect(parseMm('18,5'), isNull);
    expect(parseMm(' 450 '), 450);
    expect(parseMm(''), isNull);
    expect(parseMm('-5'), isNull);
    expect(parseMm('abc'), isNull);
  });
}
