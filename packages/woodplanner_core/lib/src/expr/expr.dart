import 'dart:math' as math;

class EvalException implements Exception {
  final String message;
  EvalException(this.message);
  @override
  String toString() => 'EvalException: $message';
}

class ExprParseException implements Exception {
  final String message;
  final int position;
  ExprParseException(this.message, this.position);
  @override
  String toString() => 'ExprParseException: $message (Position $position)';
}

double _b(bool v) => v ? 1.0 : 0.0;

sealed class Expr {
  const Expr();
  double eval(Map<String, double> env);
  Set<String> variables();
}

final class Num extends Expr {
  final double value;
  const Num(this.value);
  @override
  double eval(Map<String, double> env) => value;
  @override
  Set<String> variables() => <String>{};
}

final class Var extends Expr {
  final String name;
  const Var(this.name);
  @override
  double eval(Map<String, double> env) =>
      env[name] ?? (throw EvalException('Unbekannte Variable: $name'));
  @override
  Set<String> variables() => {name};
}

final class Neg extends Expr {
  final Expr operand;
  const Neg(this.operand);
  @override
  double eval(Map<String, double> env) => -operand.eval(env);
  @override
  Set<String> variables() => operand.variables();
}

final class Not extends Expr {
  final Expr operand;
  const Not(this.operand);
  @override
  double eval(Map<String, double> env) => _b(operand.eval(env) == 0.0);
  @override
  Set<String> variables() => operand.variables();
}

final class Binary extends Expr {
  final String op;
  final Expr left;
  final Expr right;
  const Binary(this.op, this.left, this.right);

  @override
  double eval(Map<String, double> env) {
    switch (op) {
      case 'and':
        return _b(left.eval(env) != 0.0 && right.eval(env) != 0.0);
      case 'or':
        return _b(left.eval(env) != 0.0 || right.eval(env) != 0.0);
    }
    final a = left.eval(env);
    final b = right.eval(env);
    switch (op) {
      case '+':
        return a + b;
      case '-':
        return a - b;
      case '*':
        return a * b;
      case '/':
        if (b == 0.0) throw EvalException('Division durch 0');
        return a / b;
      case '==':
        return _b(a == b);
      case '!=':
        return _b(a != b);
      case '<':
        return _b(a < b);
      case '<=':
        return _b(a <= b);
      case '>':
        return _b(a > b);
      case '>=':
        return _b(a >= b);
      default:
        throw EvalException('Unbekannter Operator: $op');
    }
  }

  @override
  Set<String> variables() => {...left.variables(), ...right.variables()};
}

final class Call extends Expr {
  final String name;
  final List<Expr> args;
  const Call(this.name, this.args);

  @override
  double eval(Map<String, double> env) {
    if (name == 'if') {
      return args[0].eval(env) != 0.0 ? args[1].eval(env) : args[2].eval(env);
    }
    final v = args.map((e) => e.eval(env)).toList();
    switch (name) {
      case 'min':
        return math.min(v[0], v[1]);
      case 'max':
        return math.max(v[0], v[1]);
      case 'floor':
        return v[0].floorToDouble();
      case 'ceil':
        return v[0].ceilToDouble();
      case 'round':
        // Kotlin Math.round: floor(x + 0.5); NaN -> 0
        return v[0].isNaN ? 0.0 : (v[0] + 0.5).floorToDouble();
      default:
        throw EvalException('Unbekannte Funktion: $name');
    }
  }

  @override
  Set<String> variables() => {for (final a in args) ...a.variables()};
}
