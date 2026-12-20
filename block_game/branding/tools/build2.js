// OWLIGHT — логотип студии, раунд 2. Плоский стиль: без градиентов, свечений и текстур.
// Один основной цвет + один акцент (свет в глазах). Все «дырки» — настоящая прозрачность,
// поэтому знак работает на любом фоне и в одноцветном варианте.
// Шрифты не используются: буквы надписи нарисованы линиями (пути).
// Запуск: node block_game/branding/tools/build2.js
const fs = require('fs');
const path = require('path');

const OUT = path.join(__dirname, '..', 'round2');

// ---------- палитра ----------
const C = {
  violet: '#2A1A4F',     // основной цвет на светлом фоне
  paper: '#F3EEFF',      // основной цвет на тёмном фоне
  amber: '#FFB547',      // акцент на тёмном фоне
  amberDeep: '#C2620A',  // акцент на светлом фоне (контраст с белым ~4.2:1)
  night: '#150D29',      // фон заставки
};
const VARIANTS = {
  dark: { main: C.paper, accent: C.amber },
  light: { main: C.violet, accent: C.amberDeep },
  mono_white: { main: '#FFFFFF', accent: '#FFFFFF' },
  mono_black: { main: '#000000', accent: '#000000' },
};

// окружность как подпуть (для составных фигур с отверстиями, fill-rule=evenodd)
const circ = (cx, cy, r) => `M${cx - r},${cy} A${r},${r} 0 1 0 ${cx + r},${cy} A${r},${r} 0 1 0 ${cx - r},${cy} Z`;

// ---------- надпись OWLIGHT (высота заглавной = 100) ----------
const GLYPH = {
  O: { w: 100, d: 'M0,50 A50,50 0 1 1 100,50 A50,50 0 1 1 0,50 Z' },
  W: { w: 124, d: 'M0,0 L30,100 L62,22 L94,100 L124,0' },
  L: { w: 56, d: 'M0,0 V100 H56' },
  I: { w: 0, d: 'M0,0 V100' },
  G: { w: 100, d: 'M88.3,17.9 A50,50 0 1 0 100,50 H58' },
  H: { w: 74, d: 'M0,0 V100 M74,0 V100 M0,50 H74' },
  T: { w: 74, d: 'M0,0 H74 M37,0 V100' },
};
function word(text, { h, sw, gap, color, cap }) {
  const s = h / 100; const lsw = sw / s; let x = lsw / 2; let out = '';
  for (const ch of text) {
    const g = GLYPH[ch];
    out += `<path d="${g.d}" transform="translate(${x.toFixed(2)},${(lsw / 2).toFixed(2)})"/>`;
    x += g.w + lsw + gap / s;
  }
  const join = cap === 'round' ? 'round' : 'miter';
  const svg = `<g transform="scale(${s.toFixed(4)})" fill="none" stroke="${color}" stroke-width="${lsw.toFixed(2)}" stroke-linecap="${cap}" stroke-linejoin="${join}" stroke-miterlimit="2.2">${out}</g>`;
  return { svg, w: (x - gap / s - lsw / 2) * s, h: h + sw };
}

// ---------- концепты: знак в квадрате 512×512 ----------
const CONCEPTS = {
  // R1. «Взгляд» — доработанный C3: брови-«W» переходят в ушки, глаза-кольца, клюв-«V».
  // Контур головы (щит) делает из «очков» сову и держит знак на 48 px.
  r1: {
    name: 'Взгляд (монограмма OWL)',
    cap: 'butt', wsw: 19,
    symbol({ main, accent }) {
      return `
<path d="M256,474 C204,460 160,440 126,404 C60,330 58,190 92,76 L178,180 L256,126 L334,180 L420,76 C454,190 452,330 386,404 C352,440 308,460 256,474 Z" fill="none" stroke="${main}" stroke-width="36" stroke-linejoin="miter" stroke-miterlimit="5"/>
<circle cx="182" cy="272" r="64" fill="none" stroke="${main}" stroke-width="34"/>
<circle cx="330" cy="272" r="64" fill="none" stroke="${main}" stroke-width="34"/>
<circle cx="182" cy="272" r="28" fill="${accent}"/>
<circle cx="330" cy="272" r="28" fill="${accent}"/>
<path d="M232,358 H280 L256,404 Z" fill="${main}"/>`;
    },
  },

  // R2. «Страж» — цельный фронтальный силуэт (голова-щит с ушками), глаза — прорези со «светом».
  r2: {
    name: 'Страж (фронтальный силуэт)',
    cap: 'butt', wsw: 22,
    symbol({ main, accent }) {
      // цельная фигура совы: ушки-перья, «V» между ними, тело-яйцо, крылья намечены прорезями
      const body = 'M118,34 L214,124 Q256,140 298,124 L394,34 C420,110 432,170 436,232 C446,372 380,478 256,486 C132,478 66,372 76,232 C80,170 92,110 118,34 Z';
      // лицевой диск — два слитых круга (одно отверстие-«восьмёрка»)
      const disc = 'M256,174 A66,66 0 1 0 256,262 A66,66 0 1 0 256,174 Z';
      const beak = 'M234,278 H278 L256,318 Z';
      const wingL = 'M118,296 C118,370 148,420 196,452 C168,410 150,362 144,296 Z';
      const wingR = 'M394,296 C394,370 364,420 316,452 C344,410 362,362 368,296 Z';
      return `
<path d="${body} ${disc} ${beak} ${wingL} ${wingR}" fill="${main}" fill-rule="evenodd"/>
<circle cx="200" cy="218" r="38" fill="${accent}"/>
<circle cx="312" cy="218" r="38" fill="${accent}"/>`;
    },
  },

  // R3. «Наблюдатель» — голова в три четверти, один видимый яркий глаз.
  r3: {
    name: 'Наблюдатель (три четверти)',
    cap: 'butt', wsw: 19,
    symbol({ main, accent }) {
      const head = 'M118,52 C150,100 190,124 240,126 C300,126 344,112 380,90 L426,48 C434,110 430,156 416,190 C436,222 446,256 442,282 L466,300 C470,326 462,348 446,366 C440,346 430,336 414,332 C400,414 352,462 290,476 C210,492 130,470 96,410 C62,350 64,260 82,200 C94,156 110,110 118,52 Z';
      const eye = circ(310, 252, 70);
      // край лицевого диска — серп за глазом
      const rim = 'M214,150 C174,226 182,332 276,400 C210,330 204,234 240,158 Z';
      return `
<path d="${head} ${eye} ${rim}" fill="${main}" fill-rule="evenodd"/>
<circle cx="322" cy="254" r="42" fill="${accent}"/>
<path d="M236,150 H400 V210 L236,202 Z" fill="${main}"/>`;
    },
  },
};

// ---------- сборка ----------
function svgDoc(w, h, body, bg) {
  return `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}">
${bg ? `<rect width="${w}" height="${h}" fill="${bg}"/>\n` : ''}${body}
</svg>
`;
}

// Вертикальная композиция: знак над надписью. Возвращает {body, w, h}.
function lockup(c, v) {
  const wm = word('OWLIGHT', { h: 100, sw: c.wsw, gap: 24, color: v.main, cap: c.cap });
  const symSize = 440; const gap = 56;
  const W = Math.max(wm.w, symSize);
  const body = `<g transform="translate(${((W - symSize) / 2).toFixed(1)},0) scale(${(symSize / 512).toFixed(4)})">${c.symbol(v)}</g>
<g transform="translate(${((W - wm.w) / 2).toFixed(1)},${symSize + gap})">${wm.svg}</g>`;
  return { body, w: W, h: symSize + gap + wm.h };
}

function logoDoc(c, v) {
  const L = lockup(c, v); const pad = 40;
  return svgDoc(Math.ceil(L.w + pad * 2), Math.ceil(L.h + pad * 2), `<g transform="translate(${pad},${pad})">${L.body}</g>`);
}

function splashDoc(c, w, h) {
  const L = lockup(c, VARIANTS.dark);
  const target = Math.min(w * 0.62, h * 0.5); // высота логотипа
  const s = Math.min(target / L.h, (w * 0.7) / L.w);
  const x = (w - L.w * s) / 2; const y = (h - L.h * s) / 2;
  return svgDoc(w, h, `<g transform="translate(${x.toFixed(1)},${y.toFixed(1)}) scale(${s.toFixed(4)})">${L.body}</g>`, C.night);
}

const only = process.argv[2];
for (const [id, c] of Object.entries(CONCEPTS)) {
  if (only && only !== id) continue;
  const dir = path.join(OUT, id); fs.mkdirSync(dir, { recursive: true });
  for (const [vn, v] of Object.entries(VARIANTS)) {
    fs.writeFileSync(path.join(dir, `symbol_${vn}.svg`), svgDoc(512, 512, c.symbol(v)));
    fs.writeFileSync(path.join(dir, `logo_${vn}.svg`), logoDoc(c, v));
  }
  fs.writeFileSync(path.join(dir, 'splash_1920x1080.svg'), splashDoc(c, 1920, 1080));
  fs.writeFileSync(path.join(dir, 'splash_1080x1920.svg'), splashDoc(c, 1080, 1920));
  console.log(id, c.name);
}
module.exports = { CONCEPTS, C };
