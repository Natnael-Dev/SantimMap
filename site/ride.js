/* What the ride is made of: ready-painted pictures, the taxi and its roof board, and the colours of the day.
   The pictures come from art/. They are painted once, ahead of time, so the page only has to move them. */
const Ride = (() => {
const clamp = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v)), mix = (a, b, k) => a + (b - a) * k;
const soft = (a, b, v) => { const k = clamp((v - a) / (b - a)); return k * k * (3 - 2 * k); };

/* ---- Pictures: fetched when the taxi comes near, decoded off the main thread at the size they are shown,
        and let go again when they are far behind. ---- */
const store = new Map, queue = [], later = []; let busy = 0, kind = 'avif';
function pic(name, width, ahead) {
  let e = store.get(name); if (!e) store.set(name, e = { name, img: null, at: 0, w: 0, blob: null, want: 0, wait: 0, tries: 0 });
  e.want = performance.now(); if (e.tries > 3 || (e.img && e.w >= width - 1 && e.w < width * 1.6)) return e;
  e.next = width; if (!e.wait) { e.wait = ahead ? 1 : 2; (ahead ? later : queue).push(e); work(); } else if (e.wait === 1 && !ahead && later.includes(e)) { later.splice(later.indexOf(e), 1); queue.push(e); e.wait = 2; }
  return e;
}
async function load(e) { const w = e.next, as = kind;
  try {
    e.blob ||= await fetch(`img/${e.name}.${as}`).then(r => { if (!r.ok) throw r.status; return r.blob(); });
    let img; try { img = await createImageBitmap(e.blob, { resizeWidth: w, resizeQuality: 'high' }); } catch { img = await createImageBitmap(e.blob); }
    e.img?.close(); if (!e.img) e.at = performance.now(); e.img = img; e.w = w; e.tries = 0;
  } catch (x) { e.blob = null; if (as === 'webp') throw x; if (e.tries || x instanceof DOMException) kind = 'webp'; throw x; } // no AVIF here: WebP from now on
}
function work() { // what is on the screen comes first; the road ahead waits for it
  while (busy < 4 && (queue.length || (later.length && !busy))) { const e = queue.shift() || later.shift(); busy++;
    load(e).catch(() => { e.tries++; }).then(() => { e.wait = 0; busy--; work(); Ride.changed?.(); }); }
}
setInterval(() => { const t = performance.now(); for (const e of store.values()) if (e.img && t - e.want > 6000 && e.name.startsWith('street')) { e.img.close(); e.img = null; } }, 3000);

/* ---- The board on the roof: real points of light, painted again only when the words change ---- */
const GLYPH = { 0: '0E11131519110E', 1: '040C040404040E', 2: '0E11010204081F', 3: '1F02040201110E', 4: '02060A121F0202', 5: '1F101E0101110E', 6: '0608101E11110E', 7: '1F010204080808', 8: '0E11110E11110E', 9: '0E11110F01020C', ',': '00000000000810', '.': '00000000001818', b: '1010161911111E', i: '04000C0404040E', r: '00001619101010', ' ': '00000000000000' };
const TAXI = { w: 640, h: 400, ground: 372, wheels: [[196, 335], [500, 335]], r: 37, screen: [212, 68, 306, 80], lamp: [593, 283], arm: [410.7, 223.4] }; // from art/taxi/meta.json
const bulbs = new Map; // one bulb that is lit and one that is off, painted once for each size
function bulb(d) { let b = bulbs.get(d); if (b) return b; const n = Math.ceil(d * 3), mk = f => { const c = document.createElement('canvas'); c.width = c.height = n; f(c.getContext('2d')); return c; }, dot = (x, c, r) => { x.fillStyle = c; x.beginPath(); x.arc(n / 2, n / 2, r, 0, 7); x.fill(); };
  b = [mk(x => dot(x, '#2A2119', d * .3)), mk(x => { const l = x.createRadialGradient(n / 2, n / 2, d * .3, n / 2, n / 2, n / 2); l.addColorStop(0, '#FF8A1F88'); l.addColorStop(.5, '#FF8A1F30'); l.addColorStop(1, '#FF8A1F00'); x.fillStyle = l; x.fillRect(0, 0, n, n); }), mk(x => dot(x, '#FFC93C', d * .47))]; bulbs.set(d, b); return b; }
function board(c, label, right, text, k) {
  const [, , w, h] = TAXI.screen, cw = Math.round(w * k), ch = Math.round(h * k); if (c.width !== cw) { c.width = cw; c.height = ch; }
  const x = c.getContext('2d'); x.setTransform(k, 0, 0, k, 0, 0); x.clearRect(0, 0, w, h); x.font = '800 22px Figtree, sans-serif'; x.fillStyle = '#fff'; x.textAlign = 'left'; x.fillText(label, 8, 21); x.textAlign = 'right'; x.fillText(right, w - 8, 21); x.setTransform(1, 0, 0, 1, 0, 0);
  const d = Math.min((h - 32) / 7, (w - 14) / 40) * k, [off, glow, lit] = bulb(d), x0 = 9 * k, y0 = (28 + (h - 32) / 2) * k - d * 3.5, put = (b, q, r) => x.drawImage(b, x0 + (q + .5) * d - b.width / 2, y0 + (r + .5) * d - b.width / 2);
  const on = []; let X = 0; for (const s of text) { const g = GLYPH[s], thin = s === '.' || s === ','; for (let r = 0; r < 7; r++) for (let q = 0; q < 5; q++) if (parseInt(g.slice(r * 2, r * 2 + 2), 16) >> (4 - q) & 1) on.push([X + q, r]); X += thin ? 3 : 6; }
  for (let q = 0; 9 * k + (q + 1) * d < (w - 6) * k; q++) for (let r = 0; r < 7; r++) put(off, q, r);
  for (const p of on) put(glow, ...p); for (const p of on) put(lit, ...p);
}

/* Headlight: a soft cone with no hard edge, painted once. */
let light; function beam() { if (light) return light; light = document.createElement('canvas'); light.width = 420; light.height = 180; const x = light.getContext('2d'), im = x.createImageData(420, 180);
  for (let j = 0; j < 180; j++) for (let i = 0; i < 420; i++) { const d = i / 420, mid = 70 + 62 * d, half = 7 + 62 * d, q = Math.abs(j - mid) / half, n = (j * 420 + i) * 4; im.data[n] = 255; im.data[n + 1] = 236; im.data[n + 2] = 176; im.data[n + 3] = 190 * Math.pow(1 - d, 1.7) * Math.exp(-q * q * 2.2) * Math.min(1, i / 6) * soft(0, 26, 179 - j); }
  x.putImageData(im, 0, 0); return light; }
/* A taxi that draws itself with its tyres on (x, y). All angles in radians. */
function taxi(label) {
  const c = document.createElement('canvas'); let shown = '', when = 0;
  return (g, x, y, k, px, o) => { // k: size of one taxi unit on the page, px: how sharp pictures must be
    const w = TAXI.w * k, need = Math.round(w * px), p = n => pic('taxi/' + n, need).img, body = p('body'), under = p('under'), wheel = pic('taxi/wheel', Math.round(TAXI.r * 2 * k * px)).img, dark = o.dusk ? p('body-dusk') : null; if (!body || !under || !wheel) return false;
    const key = o.text + o.right + need; const t = performance.now(); if (key !== shown && (t - when > 60 || o.rest)) { shown = key; when = t; board(c, label, o.right || '', o.text, k * px); }
    g.save(); g.translate(x, y); g.scale(k, k); g.translate(-TAXI.w / 2, -TAXI.ground);
    g.drawImage(under, 0, 0, TAXI.w, TAXI.h);
    TAXI.wheels.forEach(([a, b], i) => { g.save(); g.translate(a, b); g.rotate(o.spin / TAXI.r + i * .7); g.drawImage(wheel, -TAXI.r, -TAXI.r, TAXI.r * 2, TAXI.r * 2); if (dark) { g.fillStyle = `rgba(14,11,32,${.56 * o.dusk})`; g.beginPath(); g.arc(0, 0, TAXI.r, 0, 7); g.fill(); } g.restore(); });
    g.translate(TAXI.w / 2, 300 + (o.bob || 0)); g.rotate(o.pitch || 0); g.translate(-TAXI.w / 2, -300);
    g.drawImage(body, 0, 0, TAXI.w, TAXI.h); if (dark) { g.globalAlpha = o.dusk; g.drawImage(dark, 0, 0, TAXI.w, TAXI.h); g.globalAlpha = 1; }
    g.drawImage(c, ...TAXI.screen);
    const arm = p('arm'), armNight = o.dusk ? p('arm-dusk') : null; if (arm) { const [ax, ay] = TAXI.arm; g.save(); g.translate(ax, ay); g.rotate((o.wave || 0) / 57.3); g.translate(-ax, -ay); g.drawImage(arm, 0, 0, TAXI.w, TAXI.h); if (armNight) { g.globalAlpha = o.dusk; g.drawImage(armNight, 0, 0, TAXI.w, TAXI.h); } g.restore(); }
    if (o.beam) { const [a, b] = TAXI.lamp; g.globalAlpha = o.beam; g.drawImage(beam(), a - 4, b - 70, 420, 180); g.globalAlpha = 1; }
    g.restore(); return true;
  };
}

/* ---- Light through the day ---- */
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
const SKYS = [[0, '#FFC08F', '#FFD3A8', '#FFE7C6', '#FFF1E2'], [.45, '#C4E4F2', '#FCE6CB', '#FFF3DF', '#FFFAF2'], [.65, '#A9DBF2', '#EEF4F0', '#FCF7EA', '#FFFFFF'], [.85, '#8FD3F4', '#B4E2F7', '#D9F1FA', '#FFFFFF'], [2.7, '#7FCBF3', '#9CD9F7', '#C3E9FA', '#FFFFFF'], [3.1, '#93D2F0', '#BFE4F0', '#FBEBC8', '#FFFFFF'], [3.350, '#F6D3A0', '#FFE0AE', '#FFEEC8', '#FFF1DC'], [3.600, '#FDBE80', '#FFD398', '#FFE8BF', '#FBDCC4'], [4, '#EC8C98', '#F9A98F', '#FFCD96', '#C9A3CB'], [5, '#EC8C98', '#F9A98F', '#FFCD96', '#C9A3CB']].map(([t, ...c]) => [t, c.map(hex)]);
const tone = (t, i) => { let k = 0; while (k < SKYS.length - 2 && t > SKYS[k + 1][0]) k++; const [a, A] = SKYS[k], [b, B] = SKYS[k + 1], q = clamp((t - a) / (b - a)); return `rgb(${A[i].map((v, n) => Math.round(mix(v, B[i][n], q)))})`; };

return { clamp, mix, soft, pic, taxi, tone, idle: () => !busy };
})();
