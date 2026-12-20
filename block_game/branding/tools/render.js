// Рендер SVG -> PNG через Chromium (Playwright). Запуск: node render.js <папка_вывода>
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..', 'concepts');
const OUT = process.argv[2] || path.join(__dirname, '..', 'preview');
const NAMES = { c1: 'Сова-фонарь', c2: 'Подмигивающая луна', c3: 'Ночной взгляд', c4: 'Кристальная сова' };
const url = (f) => 'file://' + f;
const TMP = path.join(OUT, '_render.html');

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage();
  async function shot(html, w, h, file, transparent = false) {
    await page.setViewportSize({ width: w, height: h });
    fs.writeFileSync(TMP, `<html><body style="margin:0">${html}</body></html>`);
    await page.goto(url(TMP));
    await page.waitForTimeout(150);
    await page.screenshot({ path: file, omitBackground: transparent });
  }
  const ids = Object.keys(NAMES);
  for (const id of ids) {
    const d = path.join(ROOT, id);
    await shot(`<img src="${url(d + '/splash_1080x1920.svg')}" width="1080" height="1920">`, 1080, 1920, path.join(OUT, `${id}_splash_1080x1920.png`));
    // иконка 96 px: символ на тёмной скруглённой плашке
    await shot(`<div style="width:96px;height:96px;border-radius:22px;background:#120B24;display:flex;align-items:center;justify-content:center"><img src="${url(d + '/symbol_dark.svg')}" width="80" height="80"></div>`, 96, 96, path.join(OUT, `${id}_icon_96.png`), true);
    await shot(`<img src="${url(d + '/logo_dark.svg')}" style="width:1000px;background:#120B24">`, 1000, 1000, path.join(OUT, `${id}_logo_dark.png`));
  }
  // сравнительный лист
  const cell = (bg, inner) => `<div style="background:${bg};display:flex;align-items:center;justify-content:center;border-radius:16px">${inner}</div>`;
  let rows = '';
  for (const id of ids) {
    const d = path.join(ROOT, id);
    rows += `<div style="color:#E9E1FF;font:bold 28px sans-serif;grid-column:1/-1;padding-top:14px">${id.toUpperCase()} — ${NAMES[id]}</div>`;
    rows += cell('#120B24', `<img src="${url(d + '/logo_dark.svg')}" style="height:400px;padding:10px">`);
    rows += cell('#F7F4FB', `<img src="${url(d + '/logo_light.svg')}" style="height:400px;padding:10px">`);
    rows += cell('#120B24', `<div style="display:flex;gap:18px;align-items:center;padding:20px"><img src="${url(d + '/symbol_dark.svg')}" width="96"><img src="${url(d + '/symbol_dark.svg')}" width="48"><img src="${url(d + '/symbol_dark.svg')}" width="24"></div>`);
    rows += cell('#FFFFFF', `<div style="display:flex;gap:18px;align-items:center;padding:20px"><img src="${url(d + '/symbol_light.svg')}" width="96"><img src="${url(d + '/symbol_light.svg')}" width="48"><img src="${url(d + '/symbol_light.svg')}" width="24"></div>`);
    rows += cell('#120B24', `<img src="${url(d + '/splash_1080x1920.svg')}" style="height:400px">`);
  }
  const html = `<div style="background:#2b2540;padding:24px;display:grid;grid-template-columns:repeat(5,max-content);gap:16px;width:max-content">${rows}</div>`;
  await page.setViewportSize({ width: 1800, height: 800 });
  fs.writeFileSync(TMP, `<html><body style="margin:0;background:#2b2540">${html}</body></html>`);
  await page.goto(url(TMP));
  await page.waitForTimeout(300);
  await page.screenshot({ path: path.join(OUT, 'sheet.png'), fullPage: true });
  await browser.close();
  fs.unlinkSync(TMP);
  console.log('ok', OUT);
})();
