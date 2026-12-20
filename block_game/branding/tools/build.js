// OWLIGHT Games — генератор концептов логотипа (чистый SVG, всё нарисовано вручную кодом).
// Шрифты не используются: буквы надписи — собственные линии (пути), поэтому логотип целиком свой.
// Запуск: node block_game/branding/tools/build.js
const fs = require('fs');
const path = require('path');

const OUT = path.join(__dirname, '..', 'concepts');

// ---------- палитра ----------
const P = {
  night: '#120B24', night2: '#1C1238', deep: '#2A1A4F', violet: '#4B2D96', violet2: '#6A4BC4',
  lilac: '#B9A6F5', lilacPale: '#E9E1FF', amber: '#FFB547', amberDeep: '#F08A24', gold: '#FFD97A',
  warm: '#FFF4D6', ink: '#1A1033', amberOnLight: '#C2620A',
};

// ---------- собственная надпись (моноширинная геометрия, высота заглавной = 100) ----------
const k = 0.5523; // для кривых
const GLYPH = {
  O: { w: 100, d: 'M0,50 A50,50 0 1 1 100,50 A50,50 0 1 1 0,50 Z' },
  W: { w: 124, d: 'M0,0 L30,100 L62,22 L94,100 L124,0' },
  L: { w: 56, d: 'M0,0 V100 H56' },
  I: { w: 0, d: 'M0,0 V100' },
  G: { w: 100, d: 'M88.3,17.9 A50,50 0 1 0 100,50 H58' },
  H: { w: 74, d: 'M0,0 V100 M74,0 V100 M0,50 H74' },
  T: { w: 74, d: 'M0,0 H74 M37,0 V100' },
  A: { w: 88, d: 'M0,100 L44,0 L88,100 M17,62 H71' },
  M: { w: 100, d: 'M0,100 V0 L50,62 L100,0 V100' },
  E: { w: 58, d: 'M58,0 H0 V100 H58 M0,50 H50' },
  S: { w: 66, d: 'M62,18 C56,6 45,0 33,0 C16,0 4,10 4,25 C4,42 18,46 33,50 C50,54 64,60 64,76 C64,91 51,100 33,100 C18,100 6,93 0,80' },
};

// Возвращает {svg, w, h} — группа надписи с началом в (0,0) по внешнему краю линий.
function word(text, { h, sw, gap, colors, cap = 'round' }) {
  const s = h / 100; const lsw = sw / s; let x = lsw / 2; let out = '';
  const join = cap === 'round' ? 'round' : 'miter';
  [...text].forEach((ch, i) => {
    const g = GLYPH[ch];
    const col = Array.isArray(colors) ? colors[i] : colors;
    const tr = `transform="translate(${x.toFixed(2)},${(lsw / 2).toFixed(2)})"`;
    if (Array.isArray(col) && ch === 'L') {
      // общая буква L: ствол — цвет «OWL», основание — цвет «LIGHT»
      out += `<path d="M0,0 V100" ${tr} stroke="${col[0]}"/>`;
      out += `<path d="M${cap === 'round' ? 0 : (-lsw / 2).toFixed(2)},100 H${g.w}" ${tr} stroke="${col[1]}"/>`;
    } else {
      out += `<path d="${g.d}" ${tr} stroke="${col}"/>`;
    }
    x += g.w + lsw + gap / s;
  });
  const svg = `<g transform="scale(${s.toFixed(4)})" fill="none" stroke-width="${lsw.toFixed(2)}" stroke-linecap="${cap}" stroke-linejoin="${join}" stroke-miterlimit="2.2">${out}</g>`;
  return { svg, w: (x - gap / s - lsw / 2) * s, h: h + sw };
}

// ---------- концепты: каждый символ в квадрате 512×512 ----------
function glowFilter(id, std) {
  return `<filter id="${id}" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="${std}"/></filter>`;
}

const CONCEPTS = {
  // 1. Сова-фонарь: крыша фонаря = ушки, стекло светится, внутри — взгляд совы.
  c1: {
    name: 'Сова-фонарь',
    cap: 'round',
    symbol(t) {
      const dark = t === 'dark';
      const frame = dark ? P.lilac : P.deep;
      const frame2 = dark ? P.violet2 : P.violet;
      return `
<defs>
  <radialGradient id="c1glass" cx="50%" cy="45%" r="65%">
    <stop offset="0" stop-color="${P.warm}"/><stop offset="0.45" stop-color="${P.gold}"/>
    <stop offset="0.8" stop-color="${P.amber}"/><stop offset="1" stop-color="${P.amberDeep}"/>
  </radialGradient>
  ${glowFilter('c1blur', 26)}
</defs>
${dark ? `<path d="M140,186 H372 V326 C372,398 320,440 256,440 C192,440 140,398 140,326 Z" fill="${P.amber}" opacity="0.55" filter="url(#c1blur)"/>` : ''}
<circle cx="256" cy="60" r="30" fill="none" stroke="${frame}" stroke-width="18"/>
<rect x="244" y="86" width="24" height="34" rx="6" fill="${frame}"/>
<path d="M98,64 Q160,136 256,122 Q352,136 414,64 Q408,160 380,196 H132 Q104,160 98,64 Z" fill="${frame}" stroke="${frame}" stroke-width="10" stroke-linejoin="round"/>
<path d="M150,190 H362 V326 C362,392 316,430 256,430 C196,430 150,392 150,326 Z" fill="url(#c1glass)" stroke="${frame}" stroke-width="22" stroke-linejoin="round"/>
<circle cx="204" cy="282" r="52" fill="${P.ink}"/>
<circle cx="308" cy="282" r="52" fill="${P.ink}"/>
<circle cx="204" cy="282" r="32" fill="${P.amber}"/>
<circle cx="308" cy="282" r="32" fill="${P.amber}"/>
<circle cx="204" cy="282" r="21" fill="${P.warm}"/>
<circle cx="308" cy="282" r="21" fill="${P.warm}"/>
<path d="M234,338 H278 L256,372 Z" fill="${P.ink}" stroke="${P.ink}" stroke-width="8" stroke-linejoin="round"/>
<path d="M190,446 H322 L304,476 H208 Z" fill="${frame2}" stroke="${frame2}" stroke-width="10" stroke-linejoin="round"/>`;
    },
  },

  // 2. Луна-подмигивание: один глаз — полная луна, другой — полумесяц (подмигивает).
  c2: {
    name: 'Подмигивающая луна',
    cap: 'round',
    symbol(t) {
      const dark = t === 'dark';
      return `
<defs>
  <linearGradient id="c2head" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="${dark ? '#8A6CE6' : '#3D2680'}"/><stop offset="1" stop-color="${dark ? '#4B2D96' : P.deep}"/>
  </linearGradient>
  <radialGradient id="c2moon" cx="40%" cy="38%" r="70%">
    <stop offset="0" stop-color="${P.warm}"/><stop offset="0.55" stop-color="${P.gold}"/><stop offset="1" stop-color="${P.amber}"/>
  </radialGradient>
  ${glowFilter('c2blur', 18)}
</defs>
<path d="M256,132 Q328,124 400,58 Q444,160 446,292 C446,402 362,470 256,470 C150,470 66,402 66,292 Q68,160 112,58 Q184,124 256,132 Z" fill="url(#c2head)"/>
<circle cx="180" cy="282" r="96" fill="${P.ink}"/>
<circle cx="332" cy="282" r="96" fill="${P.ink}"/>
${dark ? `<circle cx="180" cy="282" r="62" fill="${P.amber}" opacity="0.8" filter="url(#c2blur)"/>
<path d="M278.03,251.48 A62,62 0 1 0 390.43,261.26 A60,60 0 0 1 278.03,251.48 Z" fill="${P.amber}" opacity="0.7" filter="url(#c2blur)"/>` : ''}
<circle cx="180" cy="282" r="62" fill="url(#c2moon)"/>
<circle cx="194" cy="276" r="24" fill="${P.ink}"/>
<circle cx="204" cy="266" r="8" fill="${P.warm}"/>
<path d="M278.03,251.48 A62,62 0 1 0 390.43,261.26 A60,60 0 0 1 278.03,251.48 Z" fill="url(#c2moon)"/>
<path d="M236,350 H276 L256,392 Z" fill="${P.amber}" stroke="${P.amber}" stroke-width="10" stroke-linejoin="round"/>`;
    },
  },

  // 3. Ночной взгляд: монограмма — брови-«W», глаза-«OO», клюв-«V». Зрачки светятся.
  c3: {
    name: 'Ночной взгляд (монограмма OWL)',
    cap: 'butt',
    symbol(t) {
      const dark = t === 'dark';
      const line = dark ? P.lilacPale : P.deep;
      return `
<defs>
  <radialGradient id="c3pupil" cx="50%" cy="50%" r="50%">
    <stop offset="0" stop-color="${P.warm}"/><stop offset="0.5" stop-color="${P.gold}"/><stop offset="1" stop-color="${P.amber}"/>
  </radialGradient>
  <radialGradient id="c3halo" cx="50%" cy="50%" r="50%">
    <stop offset="0" stop-color="${P.amber}" stop-opacity="0.75"/><stop offset="1" stop-color="${P.amber}" stop-opacity="0"/>
  </radialGradient>
</defs>
${dark ? `<circle cx="176" cy="300" r="120" fill="url(#c3halo)"/><circle cx="336" cy="300" r="120" fill="url(#c3halo)"/>` : ''}
<path d="M72,92 L176,200 L256,140 L336,200 L440,92" fill="none" stroke="${line}" stroke-width="40" stroke-linejoin="miter" stroke-miterlimit="4" stroke-linecap="butt"/>
<circle cx="176" cy="300" r="78" fill="${dark ? P.ink : '#FFFFFF'}" stroke="${line}" stroke-width="36"/>
<circle cx="336" cy="300" r="78" fill="${dark ? P.ink : '#FFFFFF'}" stroke="${line}" stroke-width="36"/>
<circle cx="176" cy="300" r="40" fill="url(#c3pupil)"/>
<circle cx="336" cy="300" r="40" fill="url(#c3pupil)"/>
<path d="M226,400 H286 L256,452 Z" fill="${dark ? P.amber : P.amberOnLight}"/>`;
    },
  },

  // 4. Кристальная сова: гранёная сова-самоцвет, светящиеся янтарные глаза.
  c4: {
    name: 'Кристальная сова',
    cap: 'butt',
    symbol(t) {
      const dark = t === 'dark';
      const V = { A: [104, 56], B: [196, 150], C: [316, 150], D: [408, 56], E: [432, 256], F: [384, 392], G: [256, 470], H: [128, 392], I: [80, 256], J: [256, 214], K: [256, 380], L: [176, 352], M: [336, 352] };
      const sh = dark
        ? ['#9C84F0', '#7C5FDC', '#6A4BC4', '#5838A8', '#4B2D96', '#3B2378', '#2E1B62', '#8A70E8']
        : ['#5A3CB0', '#4B2D96', '#40268A', '#36207A', '#2E1B66', '#261656', '#1F1248', '#4F33A0'];
      const tri = (a, b, c, f) => `<path d="M${V[a]} L${V[b]} L${V[c]} Z" fill="${f}" stroke="${f}" stroke-width="1.5" stroke-linejoin="round"/>`;
      return `
<defs>
  <radialGradient id="c4eye" cx="45%" cy="40%" r="65%">
    <stop offset="0" stop-color="${P.warm}"/><stop offset="0.5" stop-color="${P.gold}"/><stop offset="1" stop-color="${P.amberDeep}"/>
  </radialGradient>
  ${glowFilter('c4blur', 16)}
</defs>
${tri('A', 'B', 'I', sh[0])}${tri('B', 'J', 'I', sh[1])}${tri('B', 'C', 'J', sh[7])}${tri('C', 'D', 'E', sh[2])}${tri('C', 'E', 'J', sh[3])}
${tri('I', 'J', 'L', sh[1])}${tri('J', 'E', 'M', sh[4])}${tri('J', 'L', 'K', sh[2])}${tri('J', 'K', 'M', sh[5])}
${tri('I', 'L', 'H', sh[3])}${tri('E', 'M', 'F', sh[6])}${tri('H', 'L', 'G', sh[4])}${tri('L', 'K', 'G', sh[5])}${tri('K', 'M', 'G', sh[6])}${tri('M', 'F', 'G', sh[6])}
${dark ? `<circle cx="180" cy="268" r="56" fill="${P.amber}" opacity="0.7" filter="url(#c4blur)"/><circle cx="332" cy="268" r="56" fill="${P.amber}" opacity="0.7" filter="url(#c4blur)"/>` : ''}
<path d="M180,206 L234,237 L234,299 L180,330 L126,299 L126,237 Z" fill="url(#c4eye)"/>
<path d="M332,206 L386,237 L386,299 L332,330 L278,299 L278,237 Z" fill="url(#c4eye)"/>
<path d="M180,206 L234,237 L180,268 Z M332,206 L386,237 L332,268 Z" fill="#FFFFFF" opacity="0.28"/>
<path d="M180,268 L234,299 L180,330 Z M332,268 L386,299 L332,330 Z" fill="${P.amberDeep}" opacity="0.35"/>
<circle cx="180" cy="268" r="21" fill="${P.ink}"/><circle cx="332" cy="268" r="21" fill="${P.ink}"/>
<path d="M232,316 H280 L256,360 Z" fill="${P.amber}"/>`;
    },
  },
};

// ---------- сборка ----------
function svgDoc(w, h, body, bg) {
  return `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}">
${bg ? `<rect width="${w}" height="${h}" fill="${bg}"/>` : ''}${body}
</svg>
`;
}

function wordmark(c, t) {
  const dark = t === 'dark';
  const owl = dark ? P.lilacPale : P.deep;
  const light = dark ? P.amber : P.amberOnLight;
  const sub = dark ? P.lilac : P.violet;
  const top = word('OWLIGHT', { h: 100, sw: 19, gap: 22, cap: c.cap, colors: [owl, owl, [owl, light], light, light, light, light] });
  const bottom = word('GAMES', { h: 34, sw: 7, gap: 26, cap: c.cap, colors: sub });
  const W = top.w; const lineGap = 34;
  const by = top.h + 38;
  const bx = (W - bottom.w) / 2;
  const lineLen = bx - lineGap;
  const ly = by + bottom.h / 2;
  const body = `<g>${top.svg}</g>
<g transform="translate(${bx.toFixed(1)},${by})">${bottom.svg}</g>
<path d="M0,${ly} H${lineLen.toFixed(1)} M${(W - lineLen).toFixed(1)},${ly} H${W.toFixed(1)}" stroke="${sub}" stroke-width="5" stroke-linecap="${c.cap === 'round' ? 'round' : 'butt'}" opacity="0.7"/>`;
  return { body, w: W, h: by + bottom.h };
}

function fullLogo(c, t) {
  const wm = wordmark(c, t);
  const pad = 40; const symSize = 460;
  const W = wm.w + pad * 2;
  const symX = (W - symSize) / 2;
  const wmY = pad + symSize + 40;
  const H = wmY + wm.h + pad;
  const body = `<g transform="translate(${symX},${pad}) scale(${symSize / 512})">${c.symbol(t)}</g>
<g transform="translate(${pad},${wmY})">${wm.body}</g>`;
  return svgDoc(Math.ceil(W), Math.ceil(H), body);
}

function stars() {
  // детерминированные «звёзды»
  let seed = 7; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  let s = '';
  for (let i = 0; i < 46; i++) {
    const x = rnd() * 1080; const y = rnd() * 1920; const r = 1 + rnd() * 2.2;
    if (y > 380 && y < 1500 && x > 140 && x < 940) continue; // не мешаем логотипу
    s += `<circle cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" r="${r.toFixed(1)}" fill="${P.lilacPale}" opacity="${(0.25 + rnd() * 0.45).toFixed(2)}"/>`;
  }
  return s;
}

function splash(c) {
  const wm = wordmark(c, 'dark');
  const wmScale = 720 / wm.w;
  const symSize = 600; const symY = 470;
  const wmY = symY + symSize + 70;
  const body = `<defs><radialGradient id="sbg" cx="50%" cy="40%" r="60%"><stop offset="0" stop-color="#2A1A4F"/><stop offset="1" stop-color="${P.night}"/></radialGradient></defs>
<rect width="1080" height="1920" fill="url(#sbg)"/>${stars()}
<g transform="translate(${(1080 - symSize) / 2},${symY}) scale(${symSize / 512})">${c.symbol('dark')}</g>
<g transform="translate(${(1080 - 720) / 2},${wmY}) scale(${wmScale.toFixed(4)})">${wm.body}</g>`;
  return svgDoc(1080, 1920, body, P.night);
}

for (const [id, c] of Object.entries(CONCEPTS)) {
  const dir = path.join(OUT, id); fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, 'symbol_dark.svg'), svgDoc(512, 512, c.symbol('dark')));
  fs.writeFileSync(path.join(dir, 'symbol_light.svg'), svgDoc(512, 512, c.symbol('light')));
  fs.writeFileSync(path.join(dir, 'logo_dark.svg'), fullLogo(c, 'dark'));
  fs.writeFileSync(path.join(dir, 'logo_light.svg'), fullLogo(c, 'light'));
  fs.writeFileSync(path.join(dir, 'splash_1080x1920.svg'), splash(c));
  console.log(id, c.name);
}
module.exports = { CONCEPTS };
