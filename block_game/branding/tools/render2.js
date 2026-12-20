// Рендер раунда 2: SVG -> PNG через Chromium (Playwright).
// Запуск: node render2.js <папка_вывода> [--sheet-only]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..', 'round2');
const OUT = process.argv[2] || path.join(__dirname, '..', 'preview2');
const SHEET_ONLY = process.argv.includes('--sheet-only');
const NAMES = { r1: 'R1 — Взгляд (монограмма OWL)', r2: 'R2 — Страж (фронтальный силуэт)', r3: 'R3 — Наблюдатель (три четверти)' };
const url = (f) => 'file://' + f;
const TMP = path.join(OUT, '_render.html');
const DARK = '#150D29'; const LIGHT = '#FFFFFF';

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage();
  async function shot(html, w, h, file, transparent = false) {
    await page.setViewportSize({ width: w, height: h });
    fs.writeFileSync(TMP, `<html><body style="margin:0;background:transparent">${html}</body></html>`);
    await page.goto(url(TMP));
    await page.waitForTimeout(120);
    await page.screenshot({ path: file, omitBackground: transparent });
  }
  const ids = Object.keys(NAMES);
  if (!SHEET_ONLY) {
    for (const id of ids) {
      const d = path.join(ROOT, id); const o = path.join(OUT, id); fs.mkdirSync(o, { recursive: true });
      await shot(`<img src="${url(d + '/symbol_dark.svg')}" width="1024" height="1024">`, 1024, 1024, path.join(o, 'symbol_1024.png'), true);
      await shot(`<img src="${url(d + '/symbol_light.svg')}" width="1024" height="1024">`, 1024, 1024, path.join(o, 'symbol_1024_light.png'), true);
      for (const [vn, file] of [['dark', 'logo_transparent.png'], ['light', 'logo_transparent_light.png']]) {
        const svg = fs.readFileSync(path.join(d, `logo_${vn}.svg`), 'utf8');
        const [, w, h] = svg.match(/viewBox="0 0 (\d+) (\d+)"/).map(Number);
        const W = 1600; const H = Math.round((W * h) / w);
        await shot(`<img src="${url(d + `/logo_${vn}.svg`)}" width="${W}" height="${H}">`, W, H, path.join(o, file), true);
      }
      await shot(`<img src="${url(d + '/splash_1920x1080.svg')}" width="1920" height="1080">`, 1920, 1080, path.join(o, 'splash_1920x1080.png'));
      await shot(`<img src="${url(d + '/splash_1080x1920.svg')}" width="1080" height="1920">`, 1080, 1920, path.join(o, 'splash_1080x1920.png'));
    }
  }
  // сравнительный лист
  const cell = (bg, inner, label) => `<div style="background:${bg};display:flex;flex-direction:column;align-items:center;justify-content:center;border-radius:14px;padding:14px;min-width:250px">${inner}<div style="font:13px sans-serif;color:#888;margin-top:6px">${label}</div></div>`;
  const sizes = (file, bg) => `<div style="display:flex;gap:16px;align-items:flex-end">${[96, 48, 24].map((s) => `<img src="${url(file)}" width="${s}" height="${s}">`).join('')}</div>`;
  const icon = (file) => `<div style="display:flex;gap:16px;align-items:flex-end">${[96, 48].map((s) => `<div style="width:${s}px;height:${s}px;border-radius:${s * 0.22}px;background:${DARK};display:flex;align-items:center;justify-content:center"><img src="${url(file)}" width="${s * 0.8}" height="${s * 0.8}"></div>`).join('')}</div>`;
  let rows = '';
  for (const id of ids) {
    const d = path.join(ROOT, id);
    rows += `<div style="color:#F3EEFF;font:bold 26px sans-serif;grid-column:1/-1;padding-top:10px">${NAMES[id]}</div>`;
    rows += cell(DARK, `<img src="${url(d + '/logo_dark.svg')}" style="height:300px">`, 'на тёмном');
    rows += cell(LIGHT, `<img src="${url(d + '/logo_light.svg')}" style="height:300px">`, 'на светлом');
    rows += cell(DARK, `<img src="${url(d + '/logo_mono_white.svg')}" style="height:300px">`, 'белый одноцветный');
    rows += cell(LIGHT, `<img src="${url(d + '/logo_mono_black.svg')}" style="height:300px">`, 'чёрный одноцветный');
    rows += cell(DARK, sizes(d + '/symbol_dark.svg') + '<div style="height:10px"></div>' + icon(d + '/symbol_dark.svg'), '96 / 48 / 24 px; иконка');
    rows += cell(LIGHT, sizes(d + '/symbol_light.svg') + '<div style="height:10px"></div>' + sizes(d + '/symbol_mono_black.svg'), '96 / 48 / 24 px; ч/б');
  }
  const html = `<div style="background:#3a3450;padding:20px;display:grid;grid-template-columns:repeat(6,max-content);gap:12px;width:max-content">${rows}</div>`;
  await page.setViewportSize({ width: 1800, height: 800 });
  fs.writeFileSync(TMP, `<html><body style="margin:0;background:#3a3450">${html}</body></html>`);
  await page.goto(url(TMP));
  await page.waitForTimeout(300);
  await page.screenshot({ path: path.join(OUT, 'sheet.png'), fullPage: true });
  await browser.close();
  fs.unlinkSync(TMP);
  console.log('ok', OUT);
})();
