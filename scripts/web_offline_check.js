#!/usr/bin/env node
// Prüft im echten Browser, dass die Web-App nach einmaligem Laden offline
// läuft. Voraussetzung: Playwright (npm i playwright; npx playwright install
// chromium) und ein Build mit
//   flutter build web --release --base-href /woodplanner/ \
//     --no-web-resources-cdn --web-content-hash
// Aufruf: node scripts/web_offline_check.js [build/web]
//
// Ablauf: build/web unter /woodplanner/ ausliefern, einmal laden, warten bis
// der Service Worker aktiv ist, Server beenden und Browser offline schalten,
// neu laden, „Projekte“ muss erscheinen. Zusätzlich darf schon der erste
// Aufruf keine fremden Hosts kontaktieren.
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const net = require('net');

const buildDir = path.resolve(process.argv[2] || 'build/web');

function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer();
    s.listen(0, '127.0.0.1', () => {
      const { port } = s.address();
      s.close(() => resolve(port));
    });
    s.on('error', reject);
  });
}

async function waitForServer(url, tries = 50) {
  for (let i = 0; i < tries; i++) {
    try {
      const res = await fetch(url);
      if (res.ok) return;
    } catch (_) {}
    await new Promise((r) => setTimeout(r, 100));
  }
  throw new Error('Server startet nicht: ' + url);
}

async function expectText(page, text) {
  // Flutter zeichnet auf ein Canvas; Texte stehen erst nach Einschalten der
  // Semantik im DOM.
  await page.waitForSelector('flt-semantics-placeholder, flt-semantics-host', {
    state: 'attached',
    timeout: 60000,
  });
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await page.getByText(text, { exact: true }).first().waitFor({ timeout: 30000 });
}

(async () => {
  if (!fs.existsSync(path.join(buildDir, 'index.html'))) {
    throw new Error('Kein Build unter ' + buildDir);
  }
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'woodplanner-web-'));
  fs.symlinkSync(buildDir, path.join(root, 'woodplanner'));
  const port = await freePort();
  const origin = `http://127.0.0.1:${port}`;
  const server = spawn('python3', ['-m', 'http.server', String(port), '--bind', '127.0.0.1'], {
    cwd: root,
    stdio: 'ignore',
  });
  const browser = await chromium.launch();
  let ok = false;
  try {
    await waitForServer(`${origin}/woodplanner/index.html`);
    const context = await browser.newContext();
    const foreign = [];
    context.on('request', (r) => {
      const u = r.url();
      if (!u.startsWith(origin) && !u.startsWith('data:') && !u.startsWith('blob:')) foreign.push(u);
    });
    const page = await context.newPage();
    page.on('console', (m) => {
      if (m.type() === 'error') console.log('[console]', m.text());
    });

    await page.goto(`${origin}/woodplanner/`);
    await expectText(page, 'Projekte');
    console.log('Online geladen: „Projekte“ sichtbar.');

    const sw = await page.evaluate(async () => {
      const reg = await navigator.serviceWorker.ready;
      const keys = await caches.keys();
      let entries = 0;
      for (const k of keys) entries += (await (await caches.open(k)).keys()).length;
      return { scope: reg.scope, script: reg.active && reg.active.scriptURL, keys, entries };
    });
    console.log('Service Worker aktiv:', JSON.stringify(sw));
    if (!sw.script || !sw.script.includes('/woodplanner/sw.js')) {
      throw new Error('sw.js ist nicht der aktive Service Worker');
    }
    if (foreign.length) throw new Error('Fremde Hosts angefragt: ' + foreign.join(', '));

    server.kill();
    await context.setOffline(true);
    await page.reload();
    await expectText(page, 'Projekte');
    console.log('Offline neu geladen (Server aus): „Projekte“ sichtbar.');
    if (foreign.length) throw new Error('Fremde Hosts angefragt: ' + foreign.join(', '));
    ok = true;
  } finally {
    await browser.close();
    server.kill();
    fs.rmSync(root, { recursive: true, force: true });
  }
  console.log(ok ? 'OK: Web-App läuft offline.' : 'FEHLER');
  process.exit(ok ? 0 : 1);
})().catch((e) => {
  console.error('FEHLER:', e.message);
  process.exit(1);
});
