package de.woodplanner.core.def

object JsonExtract {
    private val fence = Regex("```[A-Za-z]*[ \\t]*\\r?\\n(.*?)```", RegexOption.DOT_MATCHES_ALL)

    fun extract(text: String): String? {
        for (m in fence.findAll(text)) {
            val body = m.groupValues[1].trim()
            if (body.startsWith("{")) return body
        }
        val a = text.indexOf('{')
        val b = text.lastIndexOf('}')
        return if (a >= 0 && b > a) text.substring(a, b + 1) else null
    }
}
