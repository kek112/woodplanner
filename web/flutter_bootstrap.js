{{flutter_js}}
{{flutter_build_config}}

// Eigener Bootstrap: kein flutter_service_worker.js (der von Flutter 3.50
// meldet sich selbst ab und würde sw.js verdrängen). Offline-Betrieb
// übernimmt sw.js, registriert in index.html.
_flutter.loader.load({
  config: {
    // Ersatzschriften lokal suchen statt beim Google-Fonts-CDN.
    fontFallbackBaseUrl: 'assets/fonts/fallback/',
  },
});
