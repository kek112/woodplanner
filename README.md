# Woodplanner

Holzplanung für Heimwerker (Android und Web). Du wählst einen Projekttyp
(Sideboard, Nachtschrank, Werkbank oder einen eigenen), gibst Außenmaße und
wenige Optionen ein und bekommst Stückliste, Werkzeugliste und
Verbrauchsmaterial. Alles läuft lokal: offline, ohne Konto, ohne Server.

## Was die App kann

- Drei eingebaute Projekttypen, Verbindungsart (Verschrauben, Taschenlöcher,
  Holzdübel), Material und Stärke pro Projekt wählbar.
- Ändert sich ein Maß, werden alle Bauteile neu berechnet.
- Projekte speichern, umbenennen, bearbeiten, löschen.
- Eigene Projekttypen als JSON importieren und exportieren.

## Nutzen

- **Web:** https://kek112.github.io/woodplanner/
  (ausgeliefert vom Branch `gh-pages`; falls Pages nicht von selbst aktiv wird:
  Settings → Pages → Deploy from branch: `gh-pages`)
- **Android:** `Woodplanner-<Version>.apk` aus den
  [Releases](https://github.com/kek112/woodplanner/releases) installieren.
  Zwischenstände gibt es als Artefakt `woodplanner-apk` im CI-Lauf.
  Die APK fordert keine Internet-Berechtigung an.

## Entwickeln

```
flutter pub get
(cd packages/woodplanner_core && dart pub get)
flutter test
(cd packages/woodplanner_core && dart test)
flutter run -d chrome
```

Release-Signatur: Die Secrets `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`,
`KEY_ALIAS` und `KEY_PASSWORD` im Repo anlegen, dann den Workflow „Release“
mit einem Tag starten. Ohne Secrets wird mit dem Debug-Schlüssel signiert.
Lokal liest Gradle `android/key.properties` (nicht im Repo).

## Neuen Projekttyp mit KI erstellen

1. In der App „Neuer Projekttyp“ öffnen und **Prompt kopieren**.
2. Den Prompt bei einer KI deiner Wahl (ChatGPT, Claude …) einfügen.
3. Am Ende das Werkstück beschreiben („Mein Werkstück: …“).
4. Die Antwort (ein JSON-Block) kopieren und in der App **einfügen**.
5. Prüfung und Vorschau ansehen, Beispielwerte gegenrechnen, dann speichern.

## Spezifikation

[docs/superpowers/specs/2026-11-29-woodplanner-design.md](docs/superpowers/specs/2026-11-29-woodplanner-design.md)
