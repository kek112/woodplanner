package de.woodplanner.core.prompt

import de.woodplanner.core.builtin.BuiltinTypes
import de.woodplanner.core.catalog.Catalog
import de.woodplanner.core.catalog.MaterialKind

/** Erzeugt den deutschen KI-Prompt für „Neuer Projekttyp“. Deterministisch. */
object PromptGenerator {
    private val format: String by lazy {
        PromptGenerator::class.java.getResource("/prompt/format.md")!!.readText(Charsets.UTF_8).trim()
    }

    fun generate(): String = buildString {
        append("Du erstellst eine Projekttyp-Definition für die App Woodplanner, eine Holzbau-Planungs-App. ")
        append("Aus der Beschreibung eines Werkstücks am Ende dieses Textes erzeugst du ein JSON-Dokument in genau dem ")
        append("unten beschriebenen Format. Die App berechnet daraus Stückliste, Verbrauchsmaterial und Werkzeuge ")
        append("und prüft dein JSON streng. Halte dich deshalb exakt an Feldnamen, Formelsprache und Katalog-IDs.\n\n")

        append(format).append("\n\n")

        append("## Kataloge\n\n")
        append("Verwende ausschließlich diese IDs.\n\n")
        append("### Materialien (id – Name, Art und Stärke)\n\n")
        for (m in Catalog.materials) {
            val kind = when (m.kind) { MaterialKind.KANTHOLZ -> "kantholz, Kante ${m.thicknessMm} mm"; else -> "${m.kind.jsonName}, ${m.thicknessMm} mm" }
            append("- ${m.id} – ${m.name} ($kind)\n")
        }
        append("\n### Werkzeuge\n\n")
        append("Die Grundwerkzeuge (massband, winkel, bleistift, saege, schleifer) und die Werkzeuge der gewählten Verbindungsart ")
        append("kommen automatisch dazu. Liste sie nicht auf.\n\n")
        for (t in Catalog.tools) if (t.id != "bohrer-duebel") append("- ${t.id} – ${t.name}\n")
        append("\n### Verbindungsarten (id – Name, erlaubter stock)\n\n")
        for ((id, name) in Catalog.joinTypes) {
            val stocks = Catalog.joinSpecs.filter { it.joinType == id }.joinToString(", ") { it.stock.jsonName }
            append("- $id – $name ($stocks)\n")
        }

        append("\n## Regeln\n\n")
        append("- Alle Maße in Millimetern.\n")
        append("- Als Parameter nur Außenmaße und echte Wahlmöglichkeiten (Breite, Höhe, Tiefe, Anzahl, Material). Innenmaße und Zuschnitte werden per Formel berechnet.\n")
        append("- Ziehe die Materialstärke ab, wo Teile zwischen anderen Teilen liegen (z. B. Innenbreite = B - 2*s).\n")
        append("- Verwende nur Katalog-IDs aus den Listen oben und nur die beschriebene Formelsprache.\n")
        append("- Das Feld example mit von Hand nachgerechneten Werten ist Pflicht.\n")
        append("- Jede Kombination aus kleinsten und größten Längenwerten, die ein Maß von 0 oder weniger ergäbe, braucht eine Warnung mit passendem when.\n")
        append("- Antworte ausschließlich mit genau einem ```json-Codeblock, ohne weiteren Text.\n\n")

        append("## Beispiel\n\n")
        append("Vollständige Definition eines Nachtschranks:\n\n")
        append("```json\n")
        append(BuiltinTypes.get("nachtschrank")!!.sourceJson.trim()).append("\n")
        append("```\n\n")

        append("Mein Werkstück: ")
    }
}
