package de.woodplanner.core.expr

class EvalException(message: String) : RuntimeException(message)

class ExprParseException(message: String, val position: Int) : RuntimeException(message)

sealed interface Expr {
    fun eval(env: Map<String, Double>): Double
    fun variables(): Set<String>
}

private fun Boolean.toDouble() = if (this) 1.0 else 0.0

class Num(val value: Double) : Expr {
    override fun eval(env: Map<String, Double>) = value
    override fun variables(): Set<String> = emptySet()
}

class Var(val name: String) : Expr {
    override fun eval(env: Map<String, Double>) =
        env[name] ?: throw EvalException("Unbekannte Variable: $name")
    override fun variables(): Set<String> = setOf(name)
}

class Neg(val operand: Expr) : Expr {
    override fun eval(env: Map<String, Double>) = -operand.eval(env)
    override fun variables() = operand.variables()
}

class Not(val operand: Expr) : Expr {
    override fun eval(env: Map<String, Double>) = (operand.eval(env) == 0.0).toDouble()
    override fun variables() = operand.variables()
}

class Binary(val op: String, val left: Expr, val right: Expr) : Expr {
    override fun eval(env: Map<String, Double>): Double {
        when (op) {
            "and" -> return (left.eval(env) != 0.0 && right.eval(env) != 0.0).toDouble()
            "or" -> return (left.eval(env) != 0.0 || right.eval(env) != 0.0).toDouble()
        }
        val a = left.eval(env)
        val b = right.eval(env)
        return when (op) {
            "+" -> a + b
            "-" -> a - b
            "*" -> a * b
            "/" -> if (b == 0.0) throw EvalException("Division durch 0") else a / b
            "==" -> (a == b).toDouble()
            "!=" -> (a != b).toDouble()
            "<" -> (a < b).toDouble()
            "<=" -> (a <= b).toDouble()
            ">" -> (a > b).toDouble()
            ">=" -> (a >= b).toDouble()
            else -> throw EvalException("Unbekannter Operator: $op")
        }
    }
    override fun variables() = left.variables() + right.variables()
}

class Call(val name: String, val args: List<Expr>) : Expr {
    override fun eval(env: Map<String, Double>): Double {
        if (name == "if") {
            return if (args[0].eval(env) != 0.0) args[1].eval(env) else args[2].eval(env)
        }
        val v = args.map { it.eval(env) }
        return when (name) {
            "min" -> minOf(v[0], v[1])
            "max" -> maxOf(v[0], v[1])
            "floor" -> Math.floor(v[0])
            "ceil" -> Math.ceil(v[0])
            "round" -> Math.round(v[0]).toDouble()
            else -> throw EvalException("Unbekannte Funktion: $name")
        }
    }
    override fun variables(): Set<String> = args.flatMapTo(LinkedHashSet()) { it.variables() }
}
