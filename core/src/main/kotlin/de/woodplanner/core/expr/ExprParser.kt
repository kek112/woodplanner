package de.woodplanner.core.expr

object ExprParser {
    private const val MAX_LENGTH = 500
    private const val MAX_DEPTH = 50
    private const val TOO_COMPLEX = "Formel zu lang/zu tief verschachtelt"

    private val arity = mapOf("min" to 2, "max" to 2, "floor" to 1, "ceil" to 1, "round" to 1, "if" to 3)

    private enum class T { NUM, ID, OP, LP, RP, COMMA, END }
    private class Tok(val type: T, val text: String, val pos: Int)

    fun parse(src: String): Expr {
        if (src.length > MAX_LENGTH) throw ExprParseException(TOO_COMPLEX, MAX_LENGTH)
        return Parser(tokenize(src)).parseAll()
    }

    private fun tokenize(s: String): List<Tok> {
        val out = ArrayList<Tok>()
        var i = 0
        while (i < s.length) {
            val c = s[i]
            when {
                c.isWhitespace() -> i++
                c in '0'..'9' || (c == '.' && i + 1 < s.length && s[i + 1] in '0'..'9') -> {
                    val st = i
                    while (i < s.length && s[i] in '0'..'9') i++
                    if (i < s.length && s[i] == '.') {
                        i++
                        while (i < s.length && s[i] in '0'..'9') i++
                    }
                    out += Tok(T.NUM, s.substring(st, i), st)
                }
                c in 'A'..'Z' || c in 'a'..'z' || c == '_' -> {
                    val st = i
                    while (i < s.length && (s[i] in 'A'..'Z' || s[i] in 'a'..'z' || s[i] == '_' || s[i] in '0'..'9')) i++
                    out += Tok(T.ID, s.substring(st, i), st)
                }
                c == '(' -> { out += Tok(T.LP, "(", i); i++ }
                c == ')' -> { out += Tok(T.RP, ")", i); i++ }
                c == ',' -> { out += Tok(T.COMMA, ",", i); i++ }
                c in "+-*/" -> { out += Tok(T.OP, c.toString(), i); i++ }
                c in "=!<>" -> {
                    val two = if (i + 1 < s.length && s[i + 1] == '=') "$c=" else null
                    when {
                        two != null && two != "=="  && two != "!=" && two != "<=" && two != ">=" ->
                            throw ExprParseException("Unerwartetes Zeichen '$c'", i)
                        two != null -> { out += Tok(T.OP, two, i); i += 2 }
                        c == '<' || c == '>' -> { out += Tok(T.OP, c.toString(), i); i++ }
                        else -> throw ExprParseException("Unerwartetes Zeichen '$c'", i)
                    }
                }
                else -> throw ExprParseException("Unerwartetes Zeichen '$c'", i)
            }
        }
        out += Tok(T.END, "", s.length)
        return out
    }

    private class Parser(val toks: List<Tok>) {
        var p = 0
        var depth = 0
        val cur get() = toks[p]

        fun fail(msg: String, t: Tok = cur): Nothing = throw ExprParseException(msg, t.pos)

        fun isKw(kw: String) = cur.type == T.ID && cur.text == kw

        fun parseAll(): Expr {
            val e = parseOr()
            if (cur.type != T.END) fail("Unerwartetes Token '${cur.text}'")
            return e
        }

        inline fun <R> nested(f: () -> R): R {
            if (++depth > MAX_DEPTH) throw ExprParseException(TOO_COMPLEX, cur.pos)
            try { return f() } finally { depth-- }
        }

        fun parseOr(): Expr {
            var l = parseAnd()
            while (isKw("or")) { p++; l = Binary("or", l, parseAnd()) }
            return l
        }

        fun parseAnd(): Expr {
            var l = parseNot()
            while (isKw("and")) { p++; l = Binary("and", l, parseNot()) }
            return l
        }

        fun parseNot(): Expr {
            if (isKw("not")) { p++; return nested { Not(parseNot()) } }
            return parseCmp()
        }

        fun parseCmp(): Expr {
            val l = parseAdd()
            if (cur.type == T.OP && cur.text in setOf("==", "!=", "<", "<=", ">", ">=")) {
                val op = cur.text; p++
                val r = parseAdd()
                if (cur.type == T.OP && cur.text in setOf("==", "!=", "<", "<=", ">", ">=")) {
                    fail("Vergleiche dürfen nicht verkettet werden")
                }
                return Binary(op, l, r)
            }
            return l
        }

        fun parseAdd(): Expr {
            var l = parseMul()
            while (cur.type == T.OP && (cur.text == "+" || cur.text == "-")) {
                val op = cur.text; p++
                l = Binary(op, l, parseMul())
            }
            return l
        }

        fun parseMul(): Expr {
            var l = parseUnary()
            while (cur.type == T.OP && (cur.text == "*" || cur.text == "/")) {
                val op = cur.text; p++
                l = Binary(op, l, parseUnary())
            }
            return l
        }

        fun parseUnary(): Expr {
            if (cur.type == T.OP && cur.text == "-") { p++; return nested { Neg(parseUnary()) } }
            return parsePrimary()
        }

        fun parsePrimary(): Expr {
            val t = cur
            when (t.type) {
                T.NUM -> { p++; return Num(t.text.toDouble()) }
                T.LP -> {
                    p++
                    val e = nested { parseOr() }
                    if (cur.type != T.RP) fail("')' erwartet")
                    p++
                    return e
                }
                T.ID -> {
                    p++
                    if (cur.type != T.LP) {
                        if (t.text in setOf("and", "or", "not")) fail("Unerwartetes Schlüsselwort '${t.text}'", t)
                        return Var(t.text)
                    }
                    val n = arity[t.text] ?: fail("Unbekannte Funktion '${t.text}'", t)
                    p++
                    val args = ArrayList<Expr>()
                    if (cur.type != T.RP) {
                        while (true) {
                            args += nested { parseOr() }
                            if (cur.type == T.COMMA) { p++; continue }
                            break
                        }
                    }
                    if (cur.type != T.RP) fail("')' erwartet")
                    p++
                    if (args.size != n) fail("Funktion '${t.text}' erwartet $n Argument(e)", t)
                    return Call(t.text, args)
                }
                else -> fail("Unerwartetes Token '${t.text}'")
            }
        }
    }
}
