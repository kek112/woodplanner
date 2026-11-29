import 'expr.dart';

enum _T { num, id, op, lp, rp, comma, end }

class _Tok {
  final _T type;
  final String text;
  final int pos;
  const _Tok(this.type, this.text, this.pos);
}

const int _maxLength = 500;
const int _maxDepth = 50;
const String _tooComplex = 'Formel zu lang/zu tief verschachtelt';
const Map<String, int> _arity = {'min': 2, 'max': 2, 'floor': 1, 'ceil': 1, 'round': 1, 'if': 3};
const Set<String> _cmpOps = {'==', '!=', '<', '<=', '>', '>='};

bool _isDigit(String c) => c.compareTo('0') >= 0 && c.compareTo('9') <= 0 && c.length == 1;
bool _isAlpha(String c) {
  if (c.length != 1) return false;
  final u = c.codeUnitAt(0);
  return (u >= 65 && u <= 90) || (u >= 97 && u <= 122) || u == 95;
}

final RegExp _ws = RegExp(r'\s');

abstract final class ExprParser {
  static Expr parse(String src) {
    if (src.length > _maxLength) throw ExprParseException(_tooComplex, _maxLength);
    return _Parser(_tokenize(src)).parseAll();
  }

  static List<_Tok> _tokenize(String s) {
    final out = <_Tok>[];
    var i = 0;
    while (i < s.length) {
      final c = s[i];
      if (_ws.hasMatch(c)) {
        i++;
      } else if (_isDigit(c) || (c == '.' && i + 1 < s.length && _isDigit(s[i + 1]))) {
        final st = i;
        while (i < s.length && _isDigit(s[i])) {
          i++;
        }
        if (i < s.length && s[i] == '.') {
          i++;
          while (i < s.length && _isDigit(s[i])) {
            i++;
          }
        }
        out.add(_Tok(_T.num, s.substring(st, i), st));
      } else if (_isAlpha(c)) {
        final st = i;
        while (i < s.length && (_isAlpha(s[i]) || _isDigit(s[i]))) {
          i++;
        }
        out.add(_Tok(_T.id, s.substring(st, i), st));
      } else if (c == '(') {
        out.add(_Tok(_T.lp, '(', i));
        i++;
      } else if (c == ')') {
        out.add(_Tok(_T.rp, ')', i));
        i++;
      } else if (c == ',') {
        out.add(_Tok(_T.comma, ',', i));
        i++;
      } else if ('+-*/'.contains(c)) {
        out.add(_Tok(_T.op, c, i));
        i++;
      } else if ('=!<>'.contains(c)) {
        final two = (i + 1 < s.length && s[i + 1] == '=') ? '$c=' : null;
        if (two != null && !_cmpOps.contains(two)) {
          throw ExprParseException("Unerwartetes Zeichen '$c'", i);
        } else if (two != null) {
          out.add(_Tok(_T.op, two, i));
          i += 2;
        } else if (c == '<' || c == '>') {
          out.add(_Tok(_T.op, c, i));
          i++;
        } else {
          throw ExprParseException("Unerwartetes Zeichen '$c'", i);
        }
      } else {
        throw ExprParseException("Unerwartetes Zeichen '$c'", i);
      }
    }
    out.add(_Tok(_T.end, '', s.length));
    return out;
  }
}

class _Parser {
  final List<_Tok> toks;
  int p = 0;
  int depth = 0;
  _Parser(this.toks);

  _Tok get cur => toks[p];

  Never fail(String msg, [_Tok? t]) => throw ExprParseException(msg, (t ?? cur).pos);

  bool isKw(String kw) => cur.type == _T.id && cur.text == kw;

  Expr parseAll() {
    final e = parseOr();
    if (cur.type != _T.end) fail("Unerwartetes Token '${cur.text}'");
    return e;
  }

  R nested<R>(R Function() f) {
    if (++depth > _maxDepth) throw ExprParseException(_tooComplex, cur.pos);
    try {
      return f();
    } finally {
      depth--;
    }
  }

  Expr parseOr() {
    var l = parseAnd();
    while (isKw('or')) {
      p++;
      l = Binary('or', l, parseAnd());
    }
    return l;
  }

  Expr parseAnd() {
    var l = parseNot();
    while (isKw('and')) {
      p++;
      l = Binary('and', l, parseNot());
    }
    return l;
  }

  Expr parseNot() {
    if (isKw('not')) {
      p++;
      return nested(() => Not(parseNot()));
    }
    return parseCmp();
  }

  bool get _atCmp => cur.type == _T.op && _cmpOps.contains(cur.text);

  Expr parseCmp() {
    final l = parseAdd();
    if (_atCmp) {
      final op = cur.text;
      p++;
      final r = parseAdd();
      if (_atCmp) fail('Vergleiche dürfen nicht verkettet werden');
      return Binary(op, l, r);
    }
    return l;
  }

  Expr parseAdd() {
    var l = parseMul();
    while (cur.type == _T.op && (cur.text == '+' || cur.text == '-')) {
      final op = cur.text;
      p++;
      l = Binary(op, l, parseMul());
    }
    return l;
  }

  Expr parseMul() {
    var l = parseUnary();
    while (cur.type == _T.op && (cur.text == '*' || cur.text == '/')) {
      final op = cur.text;
      p++;
      l = Binary(op, l, parseUnary());
    }
    return l;
  }

  Expr parseUnary() {
    if (cur.type == _T.op && cur.text == '-') {
      p++;
      return nested(() => Neg(parseUnary()));
    }
    return parsePrimary();
  }

  Expr parsePrimary() {
    final t = cur;
    switch (t.type) {
      case _T.num:
        p++;
        return Num(double.parse(t.text));
      case _T.lp:
        p++;
        final e = nested(parseOr);
        if (cur.type != _T.rp) fail("')' erwartet");
        p++;
        return e;
      case _T.id:
        p++;
        if (cur.type != _T.lp) {
          if (const {'and', 'or', 'not'}.contains(t.text)) {
            fail("Unerwartetes Schlüsselwort '${t.text}'", t);
          }
          return Var(t.text);
        }
        final n = _arity[t.text] ?? fail("Unbekannte Funktion '${t.text}'", t);
        p++;
        final args = <Expr>[];
        if (cur.type != _T.rp) {
          while (true) {
            args.add(nested(parseOr));
            if (cur.type == _T.comma) {
              p++;
              continue;
            }
            break;
          }
        }
        if (cur.type != _T.rp) fail("')' erwartet");
        p++;
        if (args.length != n) fail("Funktion '${t.text}' erwartet $n Argument(e)", t);
        return Call(t.text, args);
      default:
        fail("Unerwartetes Token '${t.text}'");
    }
  }
}
