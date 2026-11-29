import 'package:test/test.dart';
import 'package:woodplanner_core/woodplanner_core.dart';

void main() {
  test('arithmetic', () => expect(ExprParser.parse('B - 2*s').eval({'B': 1600.0, 's': 18.0}), 1564.0));
  test('precedence', () => expect(ExprParser.parse('1 + 2 * 3').eval({}), 7.0));
  test('ifIsLazy', () => expect(ExprParser.parse('if(x <= 900, 2, 1/0)').eval({'x': 796.0}), 2.0));
  test('logic', () => expect(ExprParser.parse('not a and (b > 1 or c == 3)').eval({'a': 0.0, 'b': 0.0, 'c': 3.0}), 1.0));
  test('functions', () => expect(ExprParser.parse('floor((1600 - 7) / 2)').eval({}), 796.0));
  test('variables', () => expect(ExprParser.parse('H - sockel - 4').variables(), {'H', 'sockel'}));
  test('divByZero', () => expect(() => ExprParser.parse('1 / x').eval({'x': 0.0}), throwsA(isA<EvalException>())));
  test('unknownVariable', () => expect(() => ExprParser.parse('y').eval({}), throwsA(isA<EvalException>())));
  test('syntaxErrorHasPosition', () {
    final e = _parseError('B - * 2');
    expect(e.position, 4);
  });
  test('unknownFunction', () => expect(() => ExprParser.parse('sqrt(4)'), throwsA(isA<ExprParseException>())));
  test('tooDeep', () => expect(() => ExprParser.parse('${'(' * 60}1${')' * 60}'), throwsA(isA<ExprParseException>())));
  test('tooLong', () => expect(() => ExprParser.parse('1+' * 300 + '1'), throwsA(isA<ExprParseException>())));
  test('wrongArgCount', () => expect(() => ExprParser.parse('min(1)'), throwsA(isA<ExprParseException>())));
  test('comparisonNotChained', () => expect(() => ExprParser.parse('1 < 2 < 3'), throwsA(isA<ExprParseException>())));
  test('unaryMinusAndDecimals', () => expect(ExprParser.parse('-(1.5 + 1)').eval({}), -2.5));
  test('roundHalfUp', () => expect(ExprParser.parse('round(2.5)').eval({}), 3.0));
  test('minMaxCeil', () => expect(ExprParser.parse('max(min(9, 4), ceil(4.2))').eval({}), 5.0));
  test('trailingGarbage', () => expect(_parseError('1 2').position, 2));
  test('invalidChar', () => expect(_parseError(r'1 $ 2').position, 2));
}

ExprParseException _parseError(String src) {
  try {
    ExprParser.parse(src);
  } on ExprParseException catch (e) {
    return e;
  }
  fail('ExprParseException expected');
}
