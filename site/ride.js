/* The ride: one street, drawn once, then moved by a single number (how far the taxi has gone).
   Everything on screen is worked out from that number, so it runs the same forwards and backwards. */
const Ride = (() => {
const GROUND = 472, START = 900, LEG = 1150, STOPS = 4;
const PAY = [95.63, 10, 150.61], CLOCK = [450, 605, 680, 734, 1080]; // 07:30, 10:05, 11:20, 12:14, 18:00
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v)), mix = (a, b, k) => a + (b - a) * k;
const soft = (a, b, v) => { const k = clamp((v - a) / (b - a)); return k * k * (3 - 2 * k); };

/* ---- Cut paper. Corners are nudged a little, always the same way, so edges look cut by hand. ---- */
let seed = 11, list, glow;
const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647, j = n => (rnd() - .5) * n;
const put = (to, p, f, x0, x1) => to.push({ p, f, x0, x1 });
function poly(pts, f, w = 3, to = list) {
  const p = new Path2D; let a = 1e9, b = -1e9;
  pts.forEach(([x, y], i) => { x += j(w); y += j(w); a = Math.min(a, x); b = Math.max(b, x); i ? p.lineTo(x, y) : p.moveTo(x, y); });
  p.closePath(); put(to, p, f, a, b); return p;
}
const box = (x, y, w, h, f, k = 2.5) => poly([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], f, k);
const blob = (x, y, r, f, n = 10, sq = 1, to = list) => poly([...Array(n)].map((_, i) => { const a = i / n * 6.283, q = r * (.9 + rnd() * .2); return [x + Math.cos(a) * q, y + Math.sin(a) * q * sq]; }), f, 0, to);
const lit = (x, y, w, h, f = '#FFD978') => { const o = 3; poly([[x + o, y + o], [x + w - o, y + o], [x + w - o, y + h - o], [x + o, y + h - o]], f, 1.5, glow); };
const layer = draw => { list = []; glow = []; draw(); return { list, glow }; };

/* ---- Far: hills with eucalyptus ---- */
const far = () => layer(() => {
  const ridge = (y0, a, f, step, amp = 1) => { const p = [[-20, 640]]; for (let x = -20; x <= 3300; x += step) p.push([x, y0 + (Math.sin(x / 310 + a) * 44 + Math.sin(x / 130 + a * 2) * 18) * amp + j(12)]); p.push([3300, 640]); poly(p, f, 0); };
  ridge(196, 1, '#A5CBD6', 96); ridge(238, 2.3, '#83B7B8', 80); ridge(286, 3.4, '#5FA38C', 70, .8);
  for (let x = 10; x < 3280; x += 30 + rnd() * 34) { const y = 318 + Math.sin(x / 310 + 3.4) * 30, h = 46 + rnd() * 40, c = rnd() < .5 ? ['#3F8570', '#4F967F'] : ['#4A9179', '#5BA48B'];
    poly([[x - 10, y + 50], [x, y - h], [x, y + 50]], c[0], 2); poly([[x, y - h], [x + 10, y + 50], [x, y + 50]], c[1], 2); }
});

/* ---- Middle: flats, towers still going up, and the light rail ---- */
const mid = () => layer(() => {
  const cols = [['#F6C48B', '#E3AC72'], ['#EFE7D8', '#D8CDBA'], ['#F2A48E', '#DB8B76'], ['#C3DDE2', '#A5C5CC'], ['#DCCBEA', '#C2AED6'], ['#F3D98C', '#DDC072']];
  for (let x = -30, i = 0; x < 4600; i++) {
    const n = 3 + Math.floor(rnd() * 3), m = 3 + Math.floor(rnd() * 3), w = n * 40 + 26, h = m * 46 + 26, y = GROUND - 30 - h, [c, d] = cols[i % 6];
    if (i % 6 === 4) { // floors, posts and eucalyptus poles
      for (let k = 0; k <= m; k++) box(x, y + k * h / m, w, 11, '#B9B5BF', 1.5);
      for (let k = 0; k < 5; k++) box(x + 6 + k * (w - 20) / 4, y, 8, h, '#A7A3AD', 1.5);
      for (let k = 0; k < 7; k++) { const px = x - 8 + k * (w + 10) / 6, t = y - 26 + j(20); poly([[px, t], [px + 5, t], [px + 7, GROUND], [px + 1, GROUND]], '#B07B4A', 1.5); }
      box(x - 14, y + h * .3, w + 30, 5, '#C08B58', 1.5); box(x - 14, y + h * .68, w + 30, 5, '#C08B58', 1.5);
    } else {
      box(x, y, w, h + 44, c); poly([[x + w - 15, y], [x + w, y], [x + w, y + h + 44], [x + w - 15, y + h + 44]], d, 1);
      box(x - 5, y - 6, w + 10, 9, d, 1.5);
      for (let a = 0; a < n; a++) for (let b = 0; b < m; b++) { const X = x + 13 + a * 40, Y = y + 18 + b * 46; box(X, Y, 23, 27, '#5B6C94', 1.5); if (rnd() < .5) lit(X, Y, 23, 27); if (i % 3 === 1) box(X - 4, Y + 24, 31, 7, d, 1.5); }
      if (i % 3 === 0) { box(x + w * .3, y - 32, 32, 28, '#3F6FB8', 3); box(x + w * .3 - 3, y - 35, 38, 6, '#345D9C', 1.5); } // water tank
      if (i % 4 === 1) { box(x + w * .6, y - 40, 3, 36, '#6B7083', 1); blob(x + w * .6 + 10, y - 26, 13, '#E8EAF0', 9, .9); }
    }
    x += w + 12 + rnd() * 26;
  }
  for (let x = 60; x < 4600; x += 235) { poly([[x - 16, 356], [x + 36, 356], [x + 22, GROUND], [x - 2, GROUND]], '#C6BFB8', 1.5); poly([[x + 14, 356], [x + 36, 356], [x + 22, GROUND], [x + 12, GROUND]], '#ADA59E', 1); }
  box(-30, 330, 4660, 20, '#D6D0C9', 1); box(-30, 349, 4660, 10, '#ADA59E', 1);
});
// the train is green and white, like the real one; it runs on its own
const train = () => layer(() => { for (let k = 0; k < 3; k++) { const x = 6 + k * 206;
  poly([[x + (k === 0 ? 22 : 0), 268], [x + (k === 2 ? 178 : 200), 268], [x + 200, 300], [x + 200, 331], [x, 331], [x, 300]], '#fff', 1); box(x, 306, 200, 22, '#2E9E6B', 1);
  for (let q = 0; q < 5; q++) { box(x + 14 + q * 36, 278, 27, 20, '#35406B', 1); lit(x + 12 + q * 36, 276, 31, 24); } } }).list;

/* ---- Near: the street with the stops ---- */
const jacaranda = [];
const near = () => layer(() => {
  const tree = (x, s, kind) => { const [a, b, c] = kind ? ['#8E6BE0', '#A98BEF', '#7552C8'] : ['#2E9E6B', '#4DB785', '#23835A'];
    if (kind) jacaranda.push([x, s]);
    poly([[x - 9, GROUND + 2], [x - 5, GROUND - 160 * s], [x + 5, GROUND - 160 * s], [x + 11, GROUND + 2]], '#7A4E3A', 2);
    poly([[x - 4, GROUND - 90 * s], [x - 36 * s, GROUND - 150 * s], [x - 30 * s, GROUND - 154 * s], [x + 3, GROUND - 104 * s]], '#7A4E3A', 1);
    for (const [dx, dy, r, f] of [[-6, -150, 54, c], [-44, -164, 44, a], [38, -170, 48, a], [-4, -212, 52, a], [-60, -196, 28, b], [60, -206, 32, b], [-14, -226, 34, b], [22, -180, 30, b]]) blob(x + dx * s, GROUND + dy * s, r * s, f, 11, .84);
    if (kind) for (let i = 0; i < 16; i++) blob(x + j(190) * s, GROUND + 6 + j(12), 3.500, rnd() < .5 ? a : b, 5, .6); };
  const person = (x, skin, top, leg, o = {}) => { const h = o.h || 1, y = v => GROUND + 4 - v * h;
    if (o.dress) { poly([[x - 12, y(80)], [x + 12, y(80)], [x + 21, y(10)], [x - 21, y(10)]], top, 1.5); poly([[x - 20, y(17)], [x + 20, y(17)], [x + 21, y(10)], [x - 21, y(10)]], leg, 1); box(x - 2.5, y(80), 5, 62 * h, leg, .5); box(x - 8, y(10), 6, 10 * h, skin, 1); box(x + 3, y(10), 6, 10 * h, skin, 1); }
    else { box(x - 10, y(40), 8, 40 * h, leg, 1); box(x + 3, y(40), 8, 40 * h, leg, 1); box(x - 12, y(4), 12, 5, '#1C1A33', 1); box(x + 2, y(4), 12, 5, '#1C1A33', 1); poly([[x - 14, y(36)], [x - 12, y(78)], [x - 6, y(83)], [x + 7, y(83)], [x + 13, y(78)], [x + 15, y(36)]], top, 1.5); }
    box(x - 4, y(90), 8, 10 * h, skin, .5); blob(x, y(98), 11.500 * h, skin, 12);
    if (o.scarf) { poly([[x - 13, y(94)], [x - 9, y(110)], [x + 5, y(113)], [x + 12, y(103)], [x + 6, y(102)], [x - 4, y(104)], [x - 8, y(82)], [x - 15, y(80)]], o.scarf, 1); }
    else { poly([[x - 12, y(98)], [x - 11, y(108)], [x - 3, y(113)], [x + 7, y(111)], [x + 12, y(102)], [x + 3, y(104)]], '#241B22', 1); if (o.bun) blob(x - 11, y(110), 6.500, '#241B22'); }
    poly([[x + 9, y(77)], [x + 14, y(74)], [x + 19, y(48)], [x + 13, y(47)]], top, 1); blob(x + 16, y(45), 4, skin, 7);
    if (o.bag) { box(x + 8, y(44), 19, 19, o.bag, 2); } };
  const shop = (x, w, h, [wall, shade], sign, ink, name, a1, a2, fill) => { const y = GROUND - h, W = w * .56;
    box(x, y, w, h, wall, 3); poly([[x + w - 16, y], [x + w, y], [x + w, GROUND], [x + w - 16, GROUND]], shade, 1); box(x, GROUND - 26, w, 26, shade, 1.5);
    for (let i = 0; i < w / 15; i++) box(x - 8 + i * 15.600, y - 22, 16, 26, i % 2 ? '#8D96A8' : '#B1B9C8', 1.5);
    box(x + 20, y + 20, w - 40, 58, shade, 1); box(x + 17, y + 15, w - 40 + 3, 58, sign, 2); list.push({ text: name, x: x + w / 2 - 1, y: y + 58, f: ink, x0: x, x1: x + w });
    const gy = y + 112, gh = GROUND - 56 - gy; box(x + 20, gy - 6, W + 8, gh + 14, '#fff', 1.5); box(x + 24, gy, W, gh, '#35406B', 1.5); poly([[x + 24, gy + 17], [x + 24 + W, gy + 17], [x + 24 + W, gy + gh], [x + 24, gy + gh]], '#FFD978', 1, glow); glow[glow.length - 1].a = .5;
    fill(x + 26, GROUND - 58, W - 4); box(x + 16, GROUND - 56, W + 16, 9, '#fff', 1.5);
    const dx = x + w * .69; box(dx - 5, y + 108, w * .22 + 10, h - 108, '#fff', 1); box(dx, y + 114, w * .22, h - 114, '#5A3A2E', 1); poly([[dx + 6, y + 126], [dx + w * .22 - 6, y + 126], [dx + w * .22 - 6, GROUND - 4], [dx + 6, GROUND - 4]], '#FFB95E', 1, glow); blob(dx + w * .22 - 9, GROUND - 60, 4, '#FFD978', 8);
    const n = Math.round((w + 14) / 27), aw = (w + 16) / n; for (let i = 0; i < n; i++) { const ax = x - 8 + i * aw; poly([[ax + 5, y + 86], [ax + aw + 3, y + 86], [ax + aw, y + 118], [ax + aw * .8, y + 126], [ax + aw / 2, y + 129], [ax + aw * .2, y + 126], [ax, y + 118]], i % 2 ? a1 : a2, .8); } };
  const PINK = ['#FF9BB8', '#EE7F9F'], MINT = ['#7FD3A8', '#62BD90'], SUN = ['#FFD04A', '#EDB92C'], SKY = ['#8CCBEF', '#6FB4DD'], CLAY = ['#F9A65A', '#E58E41'];
  const loaf = (x, y, w) => { for (let q = 0; q < 2; q++) { for (let i = 0; i < 6; i++) { const X = x + 14 + i * (w - 26) / 5, Y = y - 10 - q * 48; blob(X, Y, 16, i % 2 ? '#D9924A' : '#E8AB62', 12, .7); box(X - 6, Y - 6, 12, 2.500, '#F6CF97', 1); } box(x, y - 2 - q * 48, w, 6, '#C98B52', 1); } };
  const fruit = (x, y, w) => { for (let q = 0; q < 2; q++) { for (let i = 0; i < 7; i++) blob(x + 13 + i * (w - 24) / 6, y - 12 - q * 48 - (i % 2) * 3, 13, ['#F0503A', '#FFB52E', '#2E9E6B'][(i + q) % 3], 11); box(x, y - 2 - q * 48, w, 6, '#C98B52', 1); } };
  const card = (x, y, w) => { for (let q = 0; q < 2; q++) for (let i = 0; i < 5; i++) { const X = x + 8 + i * (w - 12) / 5, f = ['#FFB52E', '#F0503A', '#2E9E6B', '#8E6BE0', '#fff'][(i + q * 2) % 5]; box(X, y - 88 + q * 42, w / 5 - 11, 32, f, 1.5); box(X + 4, y - 80 + q * 42, w / 5 - 21, 4, '#1C1A33', .5); } };
  const cloth = (x, y, w) => [0, 1, 2].forEach(i => { const X = x + 8 + i * (w - 8) / 3; poly([[X + 14, y - 90], [X + 30, y - 90], [X + 32, y - 62], [X + 44, y - 4], [X, y - 4], [X + 12, y - 62]], ['#fff', '#F0503A', '#FFB52E'][i], 1.5); });
  const gate = (x, w) => { // a compound wall with a corrugated gate and bougainvillea over the top
    box(x, GROUND - 128, w, 128, '#D9CDBB', 2); for (let i = 0; i < w / 26; i++) for (let q = 0; q < 4; q++) if (rnd() < .5) box(x + 6 + i * 26, GROUND - 120 + q * 30, 20, 24, q % 2 ? '#C9BBA6' : '#E5DBCB', 3);
    const g = x + w * .32; box(g - 8, GROUND - 150, w * .44 + 16, 150, '#B9AB96', 1.5); for (let i = 0; i < 9; i++) box(g + i * w * .44 / 9, GROUND - 142, w * .44 / 9 + 1, 142, i % 2 ? '#1D5FCB' : '#3B7BE0', .6);
    for (let i = 0; i < 26; i++) blob(x + w * .8 + j(w * .42), GROUND - 126 + j(46), 9 + rnd() * 9, ['#E94E9C', '#F47DB6', '#2E9E6B'][i % 3], 7); };
  const umbrella = (x, c, d) => { box(x - 4, GROUND - 124, 8, 126, '#5A3A2E', 1); poly([[x - 74, GROUND - 114], [x - 32, GROUND - 150], [x, GROUND - 162], [x, GROUND - 114]], c, 2); poly([[x, GROUND - 162], [x + 34, GROUND - 150], [x + 74, GROUND - 114], [x, GROUND - 114]], d, 2); box(x - 36, GROUND - 46, 72, 8, '#fff', 1.5); box(x - 3, GROUND - 40, 6, 42, '#fff', 1); blob(x - 14, GROUND - 52, 6, '#FFB52E'); };
  const lamp = x => { box(x - 4, GROUND - 292, 8, 294, '#4B4966', 1); box(x - 4, GROUND - 292, 62, 7, '#4B4966', 1); box(x + 36, GROUND - 288, 30, 9, '#fff', 1); glow.push({ lamp: 1, x: x + 51, y: GROUND - 276, x0: x - 20, x1: x + 122 }); };

  for (const x of [330, 1480, 2420, 3510, 4130, 5150, 6400, 7130]) lamp(x);
  shop(50, 250, 250, SUN, '#1D5FCB', '#fff', 'Barber', '#fff', '#F0503A', card);
  tree(410, 1.150); shop(560, 300, 268, MINT, '#fff', '#1C1A33', 'Tailor', '#fff', '#8E6BE0', cloth);
  person(905, '#6E4630', '#fff', '#F0503A', { dress: 1, scarf: '#fff' }); person(948, '#8A5A3C', '#FFB52E', '#35406B', { h: .78 });
  gate(1010, 330); tree(1420, 1.350, 1); person(1540, '#6E4630', '#1D5FCB', '#35406B', { bag: '#FFB52E' }); umbrella(1660, '#F0503A', '#D63E2A'); tree(1800, 1.080);
  shop(1920, 350, 300, PINK, '#1D5FCB', '#fff', 'Bakery', '#fff', '#F0503A', loaf); person(2310, '#8A5A3C', '#2E9E6B', '#35406B', { bag: '#fff' }); person(2350, '#5F3B2A', '#FFD04A', '#8E6BE0', { dress: 1, bun: 1 });
  tree(2510, 1.250, 1); shop(2640, 260, 252, SUN, '#fff', '#1C1A33', 'Keys', '#F0503A', '#fff', card); tree(2985, 1.120);
  shop(3070, 340, 298, SKY, '#F0503A', '#1C1A33', 'Airtime', '#1D5FCB', '#fff', card); person(3455, '#5F3B2A', '#8E6BE0', '#1C1A33'); person(3580, '#8A5A3C', '#fff', '#2E9E6B', { dress: 1, bun: 1 });
  gate(3640, 300); tree(4030, 1.350, 1);
  shop(4220, 360, 306, CLAY, '#2E9E6B', '#1C1A33', 'Lunch', '#fff', '#2E9E6B', fruit); umbrella(4680, '#F0503A', '#D63E2A'); person(4745, '#6E4630', '#1D5FCB', '#35406B'); umbrella(4820, '#FFB52E', '#EDA11A'); tree(4960, 1.200); tree(5080, .9);
  { // home: flats with washing on the balconies
    const x = 5220, y = GROUND - 312, w = 490; box(x, y, w, 312, '#F2A48E', 3); poly([[x + w - 20, y], [x + w, y], [x + w, GROUND], [x + w - 20, GROUND]], '#DB8B76', 1); box(x - 8, y - 10, w + 16, 14, '#DB8B76', 1.5);
    for (let r = 0; r < 3; r++) for (let c = 0; c < 4; c++) { const X = x + 26 + c * 113, Y = y + 24 + r * 92; box(X - 4, Y - 4, 66, 62, '#fff', 1.5); box(X, Y, 58, 54, '#35406B', 1.5); if ((r * 3 + c) % 4 !== 1) poly([[X, Y], [X + 58, Y], [X + 58, Y + 54], [X, Y + 54]], '#FFD978', 1, glow);
      box(X + 27, Y, 4, 54, '#fff', .8); box(X - 11, Y + 46, 80, 16, '#fff', 1.5); box(X - 11, Y + 56, 80, 6, '#DCE4F0', 1);
      if ((r + c) % 3 === 0) for (let q = 0; q < 3; q++) box(X - 5 + q * 25, Y + 62, 19, 22, ['#1D5FCB', '#FFD04A', '#8E6BE0'][q], 2.5); } }
  person(5765, '#8A5A3C', '#fff', '#2E9E6B', { dress: 1, scarf: '#fff' }); person(5802, '#6E4630', '#F0503A', '#35406B', { h: .72 });
  tree(5920, 1.350, 1); shop(6040, 310, 270, MINT, '#FFB52E', '#1C1A33', 'Corner shop', '#fff', '#1D5FCB', fruit); tree(6480, 1.150);
  shop(6600, 280, 256, PINK, '#fff', '#1C1A33', 'Books', '#FFB52E', '#fff', card); gate(6910, 330); tree(7330, 1.250, 1); shop(7440, 300, 268, SKY, '#1D5FCB', '#fff', 'Shoes', '#fff', '#F0503A', card);
});

/* ---- LED board on the roof ---- */
const GLYPH = { 0: '0E11131519110E', 1: '040C040404040E', 2: '0E11010204081F', 3: '1F02040201110E', 4: '02060A121F0202', 5: '1F101E0101110E', 6: '0608101E11110E', 7: '1F010204080808', 8: '0E11110E11110E', 9: '0E11110F01020C', ',': '00000000000408', '.': '00000000000006', b: '1010161911111E', i: '04000C0404040E', r: '00001619101010', ' ': '00000000000000' };
function led(s, x, y, d) { let p = ''; for (const c of s) { const g = GLYPH[c], thin = c === '.' || c === ','; for (let r = 0; r < 7; r++) { const row = parseInt(g.slice(r * 2, r * 2 + 2), 16); for (let q = 0; q < 5; q++) if (row >> (4 - q) & 1) p += `M${(x + (q - (thin ? 1.5 : 0)) * d).toFixed(1)} ${(y + r * d).toFixed(1)}h${d * .82}v${d * .82}h-${d * .82}z`; } x += d * (thin ? 3 : c === ' ' ? 3 : 6); } return p; }

/* ---- Light through the day ---- */
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
const SKYS = [[0, '#FFC08F', '#FFD3A8', '#FFE7C6', '#FFF1E2'], [.45, '#C4E4F2', '#FCE6CB', '#FFF3DF', '#FFFAF2'], [.65, '#A9DBF2', '#EEF4F0', '#FCF7EA', '#FFFFFF'], [.85, '#8FD3F4', '#B4E2F7', '#D9F1FA', '#FFFFFF'], [2.7, '#7FCBF3', '#9CD9F7', '#C3E9FA', '#FFFFFF'], [3.1, '#93D2F0', '#BFE4F0', '#FBEBC8', '#FFFFFF'], [3.350, '#F6D3A0', '#FFE0AE', '#FFEEC8', '#FFF1DC'], [3.600, '#FDBE80', '#FFD398', '#FFE8BF', '#FBDCC4'], [4, '#EC8C98', '#F9A98F', '#FFCD96', '#C9A3CB'], [5, '#EC8C98', '#F9A98F', '#FFCD96', '#C9A3CB']].map(([t, ...c]) => [t, c.map(hex)]);
const tone = (t, i) => { let k = 0; while (k < SKYS.length - 2 && t > SKYS[k + 1][0]) k++; const [a, A] = SKYS[k], [b, B] = SKYS[k + 1], q = clamp((t - a) / (b - a)); return `rgb(${A[i].map((v, n) => Math.round(mix(v, B[i][n], q)))})`; };

return { GROUND, START, LEG, STOPS, PAY, CLOCK, clamp, mix, soft, far, mid, train, near, jacaranda, led, tone };
})();
