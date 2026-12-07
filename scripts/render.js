// Render every slide (JavaScript off, network blocked) and report flow content below y = 920.
// Run: PW=<playwright-core dir> CH=<chromium binary> node scripts/render.js
const fs = require('fs');
const path = require('path');
const { chromium } = require(process.env.PW);

const deck = path.join(__dirname, '..', 'deck');
const out = path.join(__dirname, '..', '.render');
const order = JSON.parse(fs.readFileSync(path.join(deck, 'deck.json'))).order;
const css = [
  '* { margin: 0 } body { font: 32px/1.2 sans-serif }',
  'body > section { width: 1920px !important; height: 1080px !important; overflow: hidden !important; box-sizing: border-box !important; position: relative; isolation: isolate }',
  'section[hidden], aside, noscript { display: none !important } h2 { font-size: 64px; font-weight: 600 }',
  'p, li, h1, h2, h3, td, th { overflow-wrap: break-word; text-wrap: pretty }',
  'table { width: 100%; border-collapse: separate; border-spacing: 0; border: solid #0003; border-width: 2px 0 0 2px }',
  'th, td { padding: .35em .6em; text-align: left; border: solid #0003; border-width: 0 2px 2px 0 }',
  'x-shape, x-icon, x-embed { display: block }',
].join('\n');
const slides = order.map((id) => fs.readFileSync(path.join(deck, 'slides', id + '.html'), 'utf8')).join('\n');
const html = `<!doctype html><html><head><meta charset="utf-8"><style>${css}</style><link rel="stylesheet" href="/deck.css"></head><body>${slides}</body></html>`;

(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ executablePath: process.env.CH, args: ['--host-resolver-rules=MAP * ^NOTFOUND'] });
  const context = await browser.newContext({ javaScriptEnabled: false, viewport: { width: 1920, height: 1080 } });
  const page = await context.newPage();
  let first = true;
  await page.route('**/*', (route) => {
    if (route.request().isNavigationRequest()) {
      if (!first) return route.abort('aborted');
      first = false;
      return route.fulfill({ body: html, contentType: 'text/html' });
    }
    if (new URL(route.request().url()).pathname === '/deck.css') {
      return route.fulfill({ body: fs.readFileSync(path.join(deck, 'deck.css')), contentType: 'text/css' });
    }
    return route.abort('aborted');
  });
  await page.goto('http://deck.local/');
  const bad = await page.evaluate(() => [...document.querySelectorAll('body>section')].flatMap((s) => {
    const top = s.getBoundingClientRect().top;
    let max = 0;
    for (const e of s.querySelectorAll('*')) {
      if (e.closest('aside') || e.closest('svg') || e.classList.contains('caption')) continue;
      if (getComputedStyle(e).position === 'absolute') continue;
      const r = e.getBoundingClientRect();
      if (r.height) max = Math.max(max, r.bottom - top);
    }
    return max > 920 ? [`${s.id} ${Math.round(max)}`] : [];
  }));
  const sections = await page.$$('body>section');
  for (const [i, s] of sections.entries()) {
    await s.scrollIntoViewIfNeeded();
    await s.screenshot({ path: path.join(out, `${String(i + 1).padStart(2, '0')}-${order[i]}.png`), animations: 'disabled' });
  }
  console.log(bad.length ? 'OVERFLOW ' + bad.join(', ') : `${sections.length} slides, none below y=920`);
  await browser.close();
  process.exit(bad.length ? 1 : 0);
})();
