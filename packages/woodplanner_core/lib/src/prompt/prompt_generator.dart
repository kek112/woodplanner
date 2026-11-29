import '../builtin/builtin_types.dart';
import '../catalog/catalog.dart';
import 'format_md.dart';

/// Erzeugt den deutschen KI-Prompt für „Neuer Projekttyp“. Deterministisch.
abstract final class PromptGenerator {
  static String generate() {
    final b = StringBuffer();
    b.write('Du erstellst eine Projekttyp-Definition für die App Woodplanner, eine Holzbau-Planungs-App. ');
    b.write('Aus der Beschreibung eines Werkstücks am Ende dieses Textes erzeugst du ein JSON-Dokument in genau dem ');
    b.write('unten beschriebenen Format. Die App berechnet daraus Stückliste, Verbrauchsmaterial und Werkzeuge ');
    b.write('und prüft dein JSON streng. Halte dich deshalb exakt an Feldnamen, Formelsprache und Katalog-IDs.\n\n');

    b.write(formatMd.trim());
    b.write('\n\n');

    b.write('## Kataloge\n\n');
    b.write('Verwende ausschließlich diese IDs.\n\n');
    b.write('### Materialien (id – Name, Art und Stärke)\n\n');
    for (final m in Catalog.materials) {
      final kind = m.kind == MaterialKind.kantholz
          ? 'kantholz, Kante ${m.thicknessMm} mm'
          : '${m.kind.jsonName}, ${m.thicknessMm} mm';
      b.write('- ${m.id} – ${m.name} ($kind)\n');
    }
    b.write('\n### Werkzeuge\n\n');
    b.write('Die Grundwerkzeuge (massband, winkel, bleistift, saege, schleifer) und die Werkzeuge der gewählten Verbindungsart ');
    b.write('kommen automatisch dazu. Liste sie nicht auf.\n\n');
    for (final t in Catalog.tools) {
      if (t.id != 'bohrer-duebel') b.write('- ${t.id} – ${t.name}\n');
    }
    b.write('\n### Verbindungsarten (id – Name, erlaubter stock)\n\n');
    for (final e in Catalog.joinTypes.entries) {
      final stocks = Catalog.joinSpecs
          .where((s) => s.joinType == e.key)
          .map((s) => s.stock.jsonName)
          .join(', ');
      b.write('- ${e.key} – ${e.value} ($stocks)\n');
    }

    b.write('\n## Regeln\n\n');
    b.write('- Alle Maße in Millimetern.\n');
    b.write('- Als Parameter nur Außenmaße und echte Wahlmöglichkeiten (Breite, Höhe, Tiefe, Anzahl, Material). Innenmaße und Zuschnitte werden per Formel berechnet.\n');
    b.write('- Ziehe die Materialstärke ab, wo Teile zwischen anderen Teilen liegen (z. B. Innenbreite = B - 2*s).\n');
    b.write('- Verwende nur Katalog-IDs aus den Listen oben und nur die beschriebene Formelsprache.\n');
    b.write('- Das Feld example mit von Hand nachgerechneten Werten ist Pflicht.\n');
    b.write('- Jede Kombination aus kleinsten und größten Längenwerten, die ein Maß von 0 oder weniger ergäbe, braucht eine Warnung mit passendem when.\n');
    b.write('- Antworte ausschließlich mit genau einem ```json-Codeblock, ohne weiteren Text.\n\n');

    b.write('## Beispiel\n\n');
    b.write('Vollständige Definition eines Nachtschranks:\n\n');
    b.write('```json\n');
    b.write(BuiltinTypes.get('nachtschrank')!.sourceJson.trim());
    b.write('\n');
    b.write('```\n\n');

    b.write('Mein Werkstück: ');
    return b.toString();
  }
}
