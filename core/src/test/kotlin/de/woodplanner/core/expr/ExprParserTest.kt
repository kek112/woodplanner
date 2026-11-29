package de.woodplanner.core.expr

import org.junit.jupiter.api.Test
import org.junit.jupiter.api.assertThrows
import org.junit.jupiter.api.Assertions.assertEquals

class ExprParserTest {
    @Test fun arithmetic() = assertEquals(1564.0, ExprParser.parse("B - 2*s").eval(mapOf("B" to 1600.0, "s" to 18.0)))
    @Test fun precedence() = assertEquals(7.0, ExprParser.parse("1 + 2 * 3").eval(emptyMap()))
    @Test fun ifIsLazy() = assertEquals(2.0, ExprParser.parse("if(x <= 900, 2, 1/0)").eval(mapOf("x" to 796.0)))
    @Test fun logic() = assertEquals(1.0, ExprParser.parse("not a and (b > 1 or c == 3)").eval(mapOf("a" to 0.0, "b" to 0.0, "c" to 3.0)))
    @Test fun functions() = assertEquals(796.0, ExprParser.parse("floor((1600 - 7) / 2)").eval(emptyMap()))
    @Test fun variables() = assertEquals(setOf("H", "sockel"), ExprParser.parse("H - sockel - 4").variables())
    @Test fun divByZero() { assertThrows<EvalException> { ExprParser.parse("1 / x").eval(mapOf("x" to 0.0)) } }
    @Test fun unknownVariable() { assertThrows<EvalException> { ExprParser.parse("y").eval(emptyMap()) } }
    @Test fun syntaxErrorHasPosition() { val e = assertThrows<ExprParseException> { ExprParser.parse("B - * 2") }; assertEquals(4, e.position) }
    @Test fun unknownFunction() { assertThrows<ExprParseException> { ExprParser.parse("sqrt(4)") } }
    @Test fun tooDeep() { assertThrows<ExprParseException> { ExprParser.parse("(".repeat(60) + "1" + ")".repeat(60)) } }

    @Test fun tooLong() { assertThrows<ExprParseException> { ExprParser.parse("1+".repeat(300) + "1") } }
    @Test fun wrongArgCount() { assertThrows<ExprParseException> { ExprParser.parse("min(1)") } }
    @Test fun comparisonNotChained() { assertThrows<ExprParseException> { ExprParser.parse("1 < 2 < 3") } }
    @Test fun unaryMinusAndDecimals() = assertEquals(-2.5, ExprParser.parse("-(1.5 + 1)").eval(emptyMap()))
    @Test fun roundHalfUp() = assertEquals(3.0, ExprParser.parse("round(2.5)").eval(emptyMap()))
    @Test fun minMaxCeil() = assertEquals(5.0, ExprParser.parse("max(min(9, 4), ceil(4.2))").eval(emptyMap()))
    @Test fun trailingGarbage() { val e = assertThrows<ExprParseException> { ExprParser.parse("1 2") }; assertEquals(2, e.position) }
    @Test fun invalidChar() { val e = assertThrows<ExprParseException> { ExprParser.parse("1 $ 2") }; assertEquals(2, e.position) }
}
