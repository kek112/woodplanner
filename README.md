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

Web-Build wie in CI (Engine, CanvasKit und Schrift kommen aus dem Build,
nichts vom CDN; `precache_manifest.json` für den Service Worker):

```
flutter build web --release --base-href /woodplanner/ --no-web-resources-cdn --web-content-hash
scripts/check_web_offline_build.sh build/web
node scripts/web_offline_check.js build/web   # optional, braucht Playwright + Chromium
```

Offline im Browser: `web/sw.js` (registriert in `web/index.html`) lädt beim
ersten Besuch alle Dateien aus `precache_manifest.json` in einen Cache pro
Build-Version und liefert danach aus dem Cache. `index.html` und
`flutter_bootstrap.js` kommen zuerst aus dem Netz, damit neue Versionen
ankommen. `web/flutter_bootstrap.js` registriert Flutters eigenen
`flutter_service_worker.js` bewusst nicht (der meldet sich in Flutter 3.50
nur selbst ab). `scripts/web_offline_check.js` lädt die App einmal in
Chromium, schaltet Server und Netz ab, lädt neu und erwartet „Projekte“.

Release-Signatur: Die Secrets `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`,
`KEY_ALIAS` und `KEY_PASSWORD` im Repo anlegen, dann den Workflow „Release“
mit einem Tag starten. Ohne Secrets wird mit dem Debug-Schlüssel signiert.
Lokal liest Gradle `android/key.properties` (nicht im Repo).

Hinweis Update: Eine mit dem Debug-Schlüssel signierte APK lässt sich nicht
durch eine Release-signierte ersetzen (und umgekehrt). Android meldet dann
„App nicht installiert“. Die alte App vorher deinstallieren; dabei gehen die
lokal gespeicherten Projekte verloren (vorher eigene Typen exportieren).

## Neuen Projekttyp mit KI erstellen

1. In der Projektliste oben rechts **Projekttypen** öffnen und **Prompt kopieren**
   antippen.
2. Den Prompt bei einer KI deiner Wahl (ChatGPT, Claude …) einfügen.
3. Am Ende das Werkstück beschreiben („Mein Werkstück: …“).
4. Die Antwort (ein JSON-Block) kopieren und in der App unter
   **Projekttypen** auf **Einfügen** tippen. Die App übernimmt die
   Zwischenablage in das Importfeld (klappt das nicht, Text dort von Hand
   einfügen).
5. **Prüfen** antippen, Fehler, Warnungen und Vorschau ansehen,
   Beispielwerte gegenrechnen, dann **Speichern**.

## Schrift und Lizenzen

Die App bringt die Schrift Roboto mit (`fonts/`, Quelle: Google Fonts,
https://github.com/googlefonts/roboto-classic), lizenziert unter der
SIL Open Font License 1.1 (`fonts/OFL.txt`). So lädt auch die Web-Version
keine Schrift aus dem Netz.

## Spezifikation

[docs/superpowers/specs/2026-11-29-woodplanner-design.md](docs/superpowers/specs/2026-11-29-woodplanner-design.md)
