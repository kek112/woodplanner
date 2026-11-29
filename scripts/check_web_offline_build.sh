#!/usr/bin/env bash
# Prüft den Web-Build (build/web) auf Offline-Fähigkeit:
# - index.html registriert sw.js, sw.js und precache_manifest.json existieren
# - Flutters selbst-abmeldender flutter_service_worker.js wird nicht registriert
# - CanvasKit kommt lokal, Ersatzschriften nicht vom Google-CDN
# - keine Verweise auf gstatic.com, außer Flutters zwei unbenutzten
#   Standardwerten, die nur greifen, wenn die beiden Punkte davor nicht gelten.
set -euo pipefail
WEB=${1:-build/web}
fail() { echo "::error::$*"; exit 1; }

[ -f "$WEB/index.html" ] || fail "$WEB/index.html fehlt"
grep -q "serviceWorker" "$WEB/index.html" && grep -q "register('sw.js" "$WEB/index.html" \
  || fail "index.html registriert sw.js nicht"
[ -f "$WEB/sw.js" ] || fail "sw.js fehlt im Build"
[ -f "$WEB/precache_manifest.json" ] || fail "precache_manifest.json fehlt (--web-content-hash?)"
grep -q '"canvaskit/canvaskit.wasm"' "$WEB/precache_manifest.json" \
  || fail "CanvasKit nicht lokal im Build (--no-web-resources-cdn?)"
if grep -Eq "serviceWorkerSettings *: *\{" "$WEB/flutter_bootstrap.js"; then
  fail "flutter_bootstrap.js registriert flutter_service_worker.js"
fi
grep -q '"useLocalCanvasKit":true' "$WEB/flutter_bootstrap.js" \
  || fail "useLocalCanvasKit ist nicht gesetzt (--no-web-resources-cdn?)"
grep -q "fontFallbackBaseUrl: 'assets/fonts/fallback/'" "$WEB/flutter_bootstrap.js" \
  || fail "fontFallbackBaseUrl ist nicht auf lokal gesetzt"

# Bekannte, durch die Prüfungen oben unwirksame Standardwerte entfernen,
# dann darf nichts mehr auf gstatic.com zeigen.
hits=$(grep -rl "gstatic\.com" "$WEB" || true)
bad=""
for f in $hits; do
  if sed -e 's#https://www\.gstatic\.com/flutter-canvaskit##g' \
         -e 's#https://fonts\.gstatic\.com/s/##g' "$f" | grep -q "gstatic\.com"; then
    bad="$bad $f"
  fi
done
[ -z "$bad" ] || fail "Build verweist auf gstatic.com:$bad"
echo "Web-Build ist offline-fähig konfiguriert."
