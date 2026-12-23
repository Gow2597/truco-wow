// Dibuja las cartas como SVG y las guarda como .tga de 32 bits sin comprimir
// (3.3.5a pide lados potencia de 2). Uso: npm install && node generar.js [lamina.png]
const fs = require('fs'), path = require('path');
const { Resvg } = require('@resvg/resvg-js');
const OUT = path.join(__dirname, '..', 'Truco', 'Textures');
const INK = '#2a1c14';

// Símbolos centrados en 0,0 dentro de una caja de alto 100.
const PIP = {
  O: `<circle r="46" fill="#e9a81c" stroke="${INK}" stroke-width="4"/>
      <circle r="35" fill="#ffd95a" stroke="#a86a08" stroke-width="4"/>
      ${[...Array(8)].map((_, i) => `<path d="M0,-31 L7,-12 L-7,-12Z" fill="#c8321e" transform="rotate(${i * 45})"/>`).join('')}
      <circle r="12" fill="#c8321e" stroke="#7d1a0e" stroke-width="3"/>`,
  C: `<path d="M-34,-46 H34 C34,-8 22,8 7,12 V28 C18,30 27,36 28,46 H-28 C-27,36 -18,30 -7,28 V12 C-22,8 -34,-8 -34,-46Z"
        fill="#d42a22" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
      <path d="M-34,-46 H34 L32,-30 H-32Z" fill="#ffcf45" stroke="${INK}" stroke-width="3"/>
      <rect x="-13" y="12" width="26" height="9" rx="4" fill="#ffcf45" stroke="${INK}" stroke-width="3"/>
      <path d="M-20,-22 C-19,-8 -14,0 -8,4" fill="none" stroke="#ff9a8a" stroke-width="5" stroke-linecap="round"/>`,
  E: `<path d="M0,-50 L9,-36 V18 H-9 V-36Z" fill="#7fb4ee" stroke="${INK}" stroke-width="3.5" stroke-linejoin="round"/>
      <path d="M0,-42 V16" stroke="#e8f4ff" stroke-width="4"/>
      <path d="M-25,14 Q0,24 25,14 L25,23 Q0,33 -25,23Z" fill="#f2b92c" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>
      <rect x="-5" y="27" width="10" height="14" fill="#1f4fa8" stroke="${INK}" stroke-width="3"/>
      <circle cy="44" r="6" fill="#f2b92c" stroke="${INK}" stroke-width="3"/>`,
  B: `<path d="M-7,49 L-15,-30 C-17,-48 17,-52 16,-30 L7,49Z" fill="#4f9a35" stroke="${INK}" stroke-width="3.5" stroke-linejoin="round"/>
      <path d="M-13,-12 L-25,-22 L-17,-29Z M14,-2 L26,-12 L16,-19Z M-10,20 L-21,11 L-13,4Z" fill="#4f9a35" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>
      <path d="M-5,-34 L-2,40" stroke="#a5da7b" stroke-width="5" stroke-linecap="round"/>
      <circle cx="6" cy="-24" r="4" fill="#2c6a1c"/><circle cx="4" cy="8" r="3.5" fill="#2c6a1c"/>`,
};
const COLOR = { O: '#a8690a', C: '#b51d18', E: '#1d4fa6', B: '#2b701d' };
const CLOTH = { O: ['#d9921a', '#b0301f'], C: ['#c42a22', '#2456a5'], E: ['#2a5fb5', '#c43a26'], B: ['#3c8a2c', '#c98a16'] };
// Cortes del marco: la "pinta" tradicional que distingue los palos.
const GAPS = { O: 0, C: 1, E: 2, B: 3 };

const at = (s, x, y, k) => `<g transform="translate(${x},${y}) scale(${k})">${PIP[s]}</g>`;

const L = 56, R = 144;
const LAYOUT = {
  1: [1.55, [[100, 150]]],
  2: [0.95, [[100, 92], [100, 208]]],
  3: [0.85, [[100, 90], [L, 206], [R, 206]]],
  4: [0.82, [[L, 95], [R, 95], [L, 205], [R, 205]]],
  5: [0.72, [[L, 90], [R, 90], [100, 150], [L, 210], [R, 210]]],
  6: [0.62, [[L, 82], [R, 82], [L, 150], [R, 150], [L, 218], [R, 218]]],
  7: [0.56, [[L, 88], [R, 88], [100, 118], [L, 154], [R, 154], [L, 220], [R, 220]]],
};

const st = `stroke="${INK}" stroke-width="3" stroke-linejoin="round"`;
const face = (x, y, r) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#f3c9a0" ${st}/>
  <circle cx="${x - r * .35}" cy="${y - 1}" r="1.8" fill="${INK}"/><circle cx="${x + r * .35}" cy="${y - 1}" r="1.8" fill="${INK}"/>
  <path d="M${x - 4},${y + r * .5} q4,3 8,0" fill="none" stroke="#a03a28" stroke-width="2.2"/>`;

function sota(s) {
  const [a, b] = CLOTH[s];
  return `<path d="M82,190 L78,248 H94 L99,200 L106,248 H122 L118,190Z" fill="${b}" ${st}/>
    <path d="M74,256 q2,-10 20,-9 v9Z M126,256 q-2,-10 -20,-9 v9Z" fill="#5a351c" ${st}/>
    <path d="M78,118 H122 L132,202 Q100,214 68,202Z" fill="${a}" ${st}/>
    <path d="M94,118 H106 V207 H94Z" fill="${b}"/><path d="M73,168 H127" stroke="#ffd95a" stroke-width="7"/>
    <path d="M80,120 L56,150 L64,160 L84,146Z M120,120 L146,140 L140,151 L117,146Z" fill="${a}" ${st}/>
    <path d="M80,86 Q78,112 86,114 H114 Q122,112 120,86Z" fill="#7a4420" ${st}/>
    ${face(100, 95, 17)}
    <path d="M74,84 Q100,70 126,84 L120,66 Q100,54 82,66Z" fill="${b}" ${st}/>
    <path d="M118,70 Q140,54 138,40 Q122,46 112,64Z" fill="#fff3d0" ${st}/>
    ${at(s, 52, 128, .62)}`;
}
function caballo(s) {
  const [a, b] = CLOTH[s];
  return `<path d="M148,176 Q168,184 160,226 Q150,214 146,196Z" fill="#4a2c18" ${st}/>
    <path d="M70,196 L58,226 L66,256 H78 L74,228 L88,204Z M130,200 L142,228 L136,256 H148 L156,226 L148,190Z" fill="#c9a27a" ${st}/>
    <path d="M88,206 L84,256 H96 L104,208Z M116,208 L120,256 H132 L132,202Z" fill="#e6c69e" ${st}/>
    <path d="M44,132 L30,158 L40,168 L58,158 L66,196 Q104,218 150,202 Q158,172 136,164 L88,164 L74,126 L66,112 L60,124Z" fill="#e6c69e" ${st}/>
    <path d="M68,116 L78,130 L92,166 L80,168 L70,140Z" fill="#4a2c18" ${st}/>
    <circle cx="54" cy="138" r="2.8" fill="${INK}"/><path d="M36,160 L64,146 L94,160" fill="none" stroke="#b0301f" stroke-width="4"/>
    <path d="M90,162 H134 L138,190 H92Z" fill="${b}" ${st}/>
    <path d="M100,160 L98,206 L88,214 H110 L118,164Z" fill="#5a351c" ${st}/>
    <path d="M94,102 H128 L134,168 H92Z" fill="${a}" ${st}/><path d="M94,150 H132" stroke="#ffd95a" stroke-width="6"/>
    <path d="M98,108 L78,146 L86,154 L108,130Z M124,106 L148,122 L142,134 L120,126Z" fill="${a}" ${st}/>
    ${face(111, 84, 15)}
    <path d="M90,76 Q111,64 132,76 L126,58 Q111,50 96,58Z" fill="${b}" ${st}/>
    ${at(s, 151, 102, .58)}`;
}
function rey(s) {
  const [a, b] = CLOTH[s];
  return `<path d="M72,122 L48,252 H152 L128,122Z" fill="${b}" ${st}/>
    <path d="M80,120 H120 L130,252 H70Z" fill="${a}" ${st}/>
    <path d="M94,122 H106 L110,252 H90Z" fill="#ffd95a" ${st}/>
    ${[150, 178, 206, 234].map(y => `<circle cx="100" cy="${y}" r="4" fill="${b}"/>`).join('')}
    <path d="M50,240 H150 L152,254 H48Z" fill="#fff3d0" ${st}/>
    <path d="M70,120 Q100,140 130,120 L126,108 H74Z" fill="#fff3d0" ${st}/>
    <path d="M76,128 L50,152 L60,166 L84,150Z M124,128 L150,158 L140,168 L116,150Z" fill="${b}" ${st}/>
    ${face(100, 90, 18)}
    <path d="M82,92 Q82,124 100,128 Q118,124 118,92 Q112,102 100,101 Q88,102 82,92Z" fill="#e9e2d2" ${st}/>
    <path d="M95,107 q5,4 10,0" fill="none" stroke="#a03a28" stroke-width="2.5"/>
    <path d="M78,78 L72,46 L87,60 L100,40 L113,60 L128,46 L122,78Z" fill="#ffcf33" ${st}/>
    <circle cx="100" cy="68" r="4.5" fill="#c8321e"/><circle cx="86" cy="70" r="3" fill="#2a5fb5"/><circle cx="114" cy="70" r="3" fill="#2a5fb5"/>
    ${at(s, 50, 134, .62)}`;
}

// ---- Baraja francesa (póker). Las claves llevan x para no chocar con los palos españoles.
const pip = (d, fill) => `<path d="${d}" fill="${fill}"/>`;
const RED = '#c8201c', BLACK = '#1b1b24';
const STEM = 'M-5,8 Q-3,34 -18,46 H18 Q3,34 5,8Z';
PIP.xP = pip('M0,-48 C10,-26 42,-10 42,14 C42,34 16,38 4,22 H-4 C-16,38 -42,34 -42,14 C-42,-10 -10,-26 0,-48Z', BLACK) + pip(STEM, BLACK);
PIP.xC = pip('M0,46 C-12,22 -44,4 -44,-20 C-44,-46 -10,-50 0,-24 C10,-50 44,-46 44,-20 C44,4 12,22 0,46Z', RED);
PIP.xD = pip('M0,-49 Q14,-20 36,0 Q14,20 0,49 Q-14,20 -36,0 Q-14,-20 0,-49Z', RED);
PIP.xT = `<g fill="${BLACK}"><circle cy="-25" r="21"/><circle cx="-23" cy="9" r="21"/><circle cx="23" cy="9" r="21"/><circle r="12"/></g>` + pip(STEM, BLACK);
Object.assign(COLOR, { xP: BLACK, xC: RED, xD: RED, xT: BLACK });
Object.assign(CLOTH, { xP: ['#2f4a8c', '#b0301f'], xC: ['#c42a22', '#2456a5'], xD: ['#d9921a', '#8c2f6b'], xT: ['#2f7a46', '#c98a16'] });
const POKER_LAYOUT = {
  ...LAYOUT,
  8: [0.5, [[L, 88], [R, 88], [100, 121], [L, 154], [R, 154], [100, 187], [L, 220], [R, 220]]],
  9: [0.45, [[L, 82], [R, 82], [L, 128], [R, 128], [100, 151], [L, 174], [R, 174], [L, 220], [R, 220]]],
  10: [0.45, [[L, 82], [R, 82], [100, 105], [L, 128], [R, 128], [L, 174], [R, 174], [100, 197], [L, 220], [R, 220]]],
};
function reina(s) {
  const [a, b] = CLOTH[s];
  return `<path d="M70,84 Q58,128 72,160 H128 Q142,128 130,84Z" fill="#b5651d" ${st}/>
    <path d="M80,124 H120 L128,172 L150,256 H50 L72,172Z" fill="${a}" ${st}/>
    <path d="M94,124 H106 L112,256 H88Z" fill="${b}"/>
    <path d="M71,176 H129" stroke="#ffd95a" stroke-width="7"/>
    <path d="M82,126 L58,158 L68,168 L86,150Z M118,126 L142,150 L134,162 L114,148Z" fill="${a}" ${st}/>
    <path d="M80,122 Q100,140 120,122 L116,112 H84Z" fill="#fff3d0" ${st}/>
    ${face(100, 94, 18)}
    <path d="M80,92 Q82,72 100,74 Q118,72 120,92 Q112,80 100,80 Q88,80 80,92Z" fill="#b5651d" ${st}/>
    <path d="M80,74 L76,50 L89,62 L100,44 L111,62 L124,50 L120,74Z" fill="#ffcf33" ${st}/>
    <circle cx="100" cy="66" r="4" fill="#c8321e"/><circle cx="76" cy="49" r="3.5" fill="#fff3d0" ${st}/><circle cx="124" cy="49" r="3.5" fill="#fff3d0" ${st}/>
    ${at(s, 48, 138, .62)}`;
}

const base = (fill) => `<rect x="2" y="2" width="196" height="296" rx="16" fill="${fill}" stroke="${INK}" stroke-width="4"/>`;
const svg = (body, w = 200, h = 300) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" preserveAspectRatio="none">${body}</svg>`;

// El número va grande: en pantalla la carta mide unos 50-66 píxeles de ancho.
function corners(label, w, s, fill) {
  const num = `<rect x="7" y="7" width="${w}" height="46" rx="8" fill="${fill}"/>
    <text x="${7 + w / 2}" y="47" text-anchor="middle" font-family="Arial" font-weight="bold" font-size="44" letter-spacing="-2" fill="${COLOR[s]}">${label}</text>`;
  return num + `<g transform="rotate(180 100 150)">${num}</g>`;
}
function card(n, s) {
  let body = base('#fbf5e3');
  body += `<rect x="13" y="13" width="174" height="274" rx="8" fill="none" stroke="${COLOR[s]}" stroke-width="3"/>`;
  for (let i = 0; i < GAPS[s]; i++) {
    const x = 100 + (i - (GAPS[s] - 1) / 2) * 24;
    for (const y of [13, 287]) body += `<rect x="${x - 6}" y="${y - 4}" width="12" height="8" fill="#fbf5e3"/>`;
  }
  if (n <= 7) {
    const [k, pts] = LAYOUT[n];
    body += pts.map(([x, y]) => at(s, x, y, k)).join('');
  } else body += { 10: sota, 11: caballo, 12: rey }[n](s);
  return svg(body + corners(n, n > 9 ? 50 : 32, s, '#fbf5e3'));
}
function pokerCard(r, s) {
  let body = base('#fdfdfa');
  if (r === 14) body += at(s, 100, 150, 1.5);
  else if (r <= 10) body += POKER_LAYOUT[r][1].map(([x, y]) => at(s, x, y, POKER_LAYOUT[r][0])).join('');
  else body += `<rect x="13" y="13" width="174" height="274" rx="8" fill="#fbf1d6" stroke="${COLOR[s]}" stroke-width="3"/>` + { 11: sota, 12: reina, 13: rey }[r](s);
  return svg(body + corners({ 11: 'J', 12: 'Q', 13: 'K', 14: 'A' }[r] || r, r === 10 ? 50 : 38, s, '#fdfdfa'));
}
function back() {
  let d = '';
  for (let y = 0; y < 7; y++) for (let x = 0; x < 5; x++)
    d += `<path d="M${36 + x * 32},${24.5 + y * 36.5} l13,16 l-13,16 l-13,-16Z" fill="${(x + y) % 2 ? '#c9962c' : '#7d1a18'}" stroke="#e8bf55" stroke-width="2"/>`;
  return svg(base('#fbf5e3') + `<rect x="13" y="13" width="174" height="274" rx="8" fill="#5e1012" stroke="#c9962c" stroke-width="3"/>${d}
    <circle cx="100" cy="150" r="38" fill="#5e1012" stroke="#e8bf55" stroke-width="5"/>
    <text x="100" y="170" text-anchor="middle" font-family="Georgia" font-weight="bold" font-size="54" fill="#ffd95a">T</text>`);
}
// Grupo de 1 a 5 fósforos: cuadrado y diagonal.
function matches(n) {
  const seg = [[14, 84, 14, 16], [16, 12, 84, 12], [86, 16, 86, 84], [84, 88, 16, 88], [24, 76, 76, 24]];
  return svg(seg.slice(0, n).map(([a, b, c, d]) => {
    const t = 0.18, x = c + (a - c) * t, y = d + (b - d) * t;
    return `<path d="M${a},${b} L${c},${d}" stroke="#3a2412" stroke-width="13" stroke-linecap="round"/>
      <path d="M${a},${b} L${c},${d}" stroke="#f0d49a" stroke-width="8" stroke-linecap="round"/>
      <path d="M${x},${y} L${c},${d}" stroke="#e0301e" stroke-width="12" stroke-linecap="round"/>`;
  }).join(''), 100, 100);
}
const glow = () => svg([...Array(12)].map((_, i) =>
  `<rect x="${2 + i * 1.6}" y="${2 + i * 1.6}" width="${196 - i * 3.2}" height="${296 - i * 3.2}" rx="${26 - i}" fill="none" stroke="#ffd34d" stroke-opacity="${(0.08 + i * 0.075).toFixed(2)}" stroke-width="3"/>`).join(''));

function render(s, w, h) {
  const src = s.replace('<svg ', `<svg width="${w}" height="${h}" `);
  const r = new Resvg(src, { font: { loadSystemFonts: true } }).render();
  if (r.width !== w || r.height !== h) throw new Error(`tamaño ${r.width}x${r.height}`);
  return r.pixels;
}
function tga(px, w, h) {
  const b = Buffer.alloc(18 + w * h * 4);
  b[2] = 2; b.writeUInt16LE(w, 12); b.writeUInt16LE(h, 14); b[16] = 32; b[17] = 8;
  let o = 18;
  for (let y = h - 1; y >= 0; y--) for (let x = 0; x < w; x++) { // de abajo hacia arriba
    const i = (y * w + x) * 4;
    const a = px[i + 3]; // resvg entrega el color multiplicado por alfa; WoW lo espera sin multiplicar
    for (const c of [2, 1, 0]) b[o++] = a ? Math.min(255, Math.round(px[i + c] * 255 / a)) : 0;
    b[o++] = a;
  }
  return b;
}

fs.mkdirSync(path.join(OUT, 'Poker'), { recursive: true });
const all = [];
for (const s of ['E', 'B', 'O', 'C']) for (const n of [1, 2, 3, 4, 5, 6, 7, 10, 11, 12]) all.push([n + s, card(n, s), 128, 256]);
all.push(['Dorso', back(), 128, 256], ['Brillo', glow(), 128, 256]);
for (let n = 1; n <= 5; n++) all.push(['Fosforos' + n, matches(n), 64, 64]);
const poker = [];
for (const s of ['P', 'C', 'D', 'T']) for (let r = 2; r <= 14; r++) poker.push(['Poker/' + r + s, pokerCard(r, 'x' + s), 128, 256]);
for (const [name, s, w, h] of [...all, ...poker]) fs.writeFileSync(path.join(OUT, name + '.tga'), tga(render(s, w, h), w, h));
console.log(all.length + poker.length + ' texturas en ' + OUT);

if (process.argv[2]) { // lámina de control: grande arriba, tamaño real abajo
  const img = (s, x, y, w, h) => `<svg x="${x}" y="${y}" width="${w}" height="${h}" ${s.slice(5)}`;
  let b = '<rect width="1500" height="2230" fill="#14502a"/>';
  all.slice(0, 40).forEach(([, s], i) => { b += img(s, 10 + (i % 10) * 148, 10 + Math.floor(i / 10) * 216, 138, 207); });
  all.slice(0, 40).forEach(([, s], i) => { b += img(s, 10 + (i % 20) * 72, 885 + Math.floor(i / 20) * 105, 66, 99); });
  all.slice(40).forEach(([, s, w], i) => { b += img(s, 10 + i * 170, 1110, w === 64 ? 100 : 138, w === 64 ? 100 : 207); });
  poker.forEach(([, s], i) => { b += img(s, 10 + (i % 13) * 114, 1390 + Math.floor(i / 13) * 172, 106, 159); });
  poker.forEach(([, s], i) => { b += img(s, 10 + (i % 26) * 57, 2085 + Math.floor(i / 26) * 70, 42, 63); });
  const out = `<svg xmlns="http://www.w3.org/2000/svg" width="1500" height="2230">${b}</svg>`;
  fs.writeFileSync(process.argv[2], new Resvg(out).render().asPng());
}
