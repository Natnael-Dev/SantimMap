/* Puts the ride on the page: one canvas for the street, one SVG for the taxi, plain HTML for the words. */
{
const { GROUND, START, LEG, STOPS, PAY, CLOCK, clamp, mix, soft, led, tone } = Ride;
const $ = s => document.querySelector(s), root = document.documentElement;
const ride = $('#ride'), stage = $('#stage'), canvas = $('#street'), g = canvas.getContext('2d', { alpha: false });
const taxi = $('#taxi'); taxi.innerHTML = TAXI('Birr spent today');
const part = n => taxi.querySelector('.' + n), body = part('body'), arm = part('arm'), beam = part('beam'), brake = part('brake'), ledPath = part('led'), clock = part('clock');
const wheels = ['wheel-back', 'wheel-front'].map(part), tyre = +wheels[0].dataset.r;
const caps = [...document.querySelectorAll('.cap')];
const calm = matchMedia('(prefers-reduced-motion:reduce),(max-height:479px)');

const L = { far: Ride.far(), mid: Ride.mid(), near: Ride.near(), train: Ride.train() };
const CH = 800; // each layer is painted once in pieces, then only moved
let WR = 30, shift = 0, W = 0, H = 0, S = 0, u = 1, dpr = 1, bx = 0, len = 1, tiles = {}, queue = [];
function paint(name, i) {
  const k = u * dpr, c = document.createElement('canvas'); c.width = Math.ceil((CH + 2) * k); c.height = Math.ceil(600 * k);
  const x = c.getContext('2d'); x.setTransform(k, 0, 0, k, -i * CH * k, 0);
  for (const o of L[name].list) if (o.x1 >= i * CH && o.x0 <= (i + 1) * CH + 2) { x.fillStyle = o.f;
    if (o.text) { x.font = '42px Agbalumo, sans-serif'; x.textAlign = 'center'; x.fillText(o.text, o.x, o.y); } else x.fill(o.p); }
  return tiles[name][i] = c;
}
const DUSK = [206, 160, 206], shade = (h, k) => `rgb(${[1, 3, 5].map((q, i) => Math.round(parseInt(h.slice(q, q + 2), 16) * mix(1, DUSK[i] / 255, k)))})`;
function paintDusk(name, i) { // the same piece in evening light: multiplied, then cut back to its own shape
  const a = tiles[name][i] || paint(name, i), c = document.createElement('canvas'); c.width = a.width; c.height = a.height; const x = c.getContext('2d');
  x.drawImage(a, 0, 0); x.globalCompositeOperation = 'multiply'; x.fillStyle = `rgb(${DUSK})`; x.fillRect(0, 0, c.width, c.height); x.globalCompositeOperation = 'destination-in'; x.drawImage(a, 0, 0);
  return tiles[name + 'Dusk'][i] = c;
}
function size() {
  const w = stage.clientWidth, h = stage.clientHeight, was = len; len = ride.offsetHeight - h;
  if (was > 1 && len > 1 && was !== len && scrollY > 0 && scrollY < was && !calm.matches) scrollTo({ top: scrollY / was * len, behavior: 'instant' }); // turning the phone keeps your place
  if (w === W && h === H) return;
  W = w; H = h; S = $('#scale').offsetHeight; u = S / 600; dpr = Math.min(2, devicePixelRatio || 1);
  canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr); bx = W < 760 ? W * .5 : W * .36;
  WR = Math.max(10, tyre * taxi.offsetWidth / u / TAXI.width); shift = W < 760 ? 0 : Math.max(-330, bx / u - START + 20); // on wide screens the taxi waits just before the shop
  tiles = { far: [], mid: [], near: [], farDusk: [], midDusk: [], nearDusk: [] }; queue = [];
  for (const [n, f] of [['near', 1], ['mid', .4], ['far', .12]]) for (let i = 0; i <= Math.floor((START * f + STOPS * LEG * f + W / u + (n === 'near' ? 0 : 900)) / CH); i++) queue.push([n, i]);
  for (const [n, f, e] of [['near', 1, 0], ['mid', .4, 40], ['far', .12, 0]]) { const a = place(3.3) - START - shift, z = place(STOPS + .22) - START - shift, o = n === 'near' ? START + shift - bx / u : e; for (let i = Math.floor((a * f + o) / CH); i <= Math.floor((z * f + o + W / u) / CH); i++) queue.push([n, i, 1]); }
  clearTimeout(size.t); size.t = setTimeout(fill, 60); draw(performance.now());
}
function fill() { const q = queue.shift(); if (!q) return; if (q[2]) tiles[q[0] + 'Dusk'][q[1]] || paintDusk(...q); else tiles[q[0]][q[1]] || paint(...q); size.t = setTimeout(fill, 8); }

/* Slow near every stop, quicker between, and never quite still while you scroll. */
const glide = f => f - .86 * Math.sin(f * Math.PI * 2) / (Math.PI * 2);
const place = t => { const i = Math.min(STOPS, Math.floor(t)); return START + shift + LEG * (i + (i < STOPS ? glide(t - i) : (t - i) * .14)); };

const petals = [...Array(26)].map((_, i) => ({ a: (i * .618) % 1, b: (i * .377) % 1, s: 3 + i % 4 }));
let pos = 0, mid1 = 0, prevX = 0, speed = 0, pitch = 0, last = 0, raf = 0, seen = true, shown = '', trainX = 700;
const aim = () => calm.matches ? 4 : clamp(scrollY / len) * (STOPS + .22);

function layer(name, off, dusk) { // off: how far this layer has moved, in street units
  const a = Math.max(0, Math.floor(off / CH)), b = Math.floor((off + W / u) / CH), k = u;
  for (let i = a; i <= b; i++) { const x = (i * CH - off) * k, put = c => g.drawImage(c, x, H - S, c.width / dpr, c.height / dpr); put(tiles[name][i] || paint(name, i)); if (dusk) { g.globalAlpha = dusk; put(tiles[name + 'Dusk'][i] || paintDusk(name, i)); g.globalAlpha = 1; } }
}
function lights(o, off, k) { if (!k) return; g.save(); g.globalAlpha = k; g.translate(-off * u, H - S); g.scale(u, u); const r = off + W / u; for (const q of o) if (q.x1 > off && q.x0 < r) { if (q.lamp) { for (const [r, a] of [[70, .16], [40, .28], [13, 1]]) { g.globalAlpha = k * a; g.fillStyle = '#FFE9A8'; g.beginPath(); g.arc(q.x, q.y, r, 0, 7); g.fill(); } } else { g.globalAlpha = k * (q.a || 1); g.fillStyle = q.f; g.fill(q.p); } } g.restore(); }
function wave(y, amp, seed, col) { g.fillStyle = col; g.beginPath(); g.moveTo(0, H); for (let x = 0; x <= W + 40; x += 40) g.lineTo(x, y + Math.sin(x / W * 5 + seed) * amp + Math.sin(x / 90 + seed * 3) * 2.5); g.lineTo(W, H); g.fill(); }
function cloud(x, y, s, col) { g.fillStyle = col; g.beginPath(); for (const [dx, dy, r] of [[-52, 6, 24], [-22, -10, 34], [18, -4, 30], [50, 8, 20]]) { g.moveTo(x + (dx + r) * s, y + dy * s); g.arc(x + dx * s, y + dy * s, r * s, 0, 7); } g.rect(x - 60 * s, y + 6 * s, 118 * s, 22 * s); g.fill(); }

function draw(now) {
  const t = pos, X = place(t), day = clamp(t / STOPS), top = H - S, dusk = soft(3.350, 4, t), drift = calm.matches ? 0 : now / 1000;
  g.setTransform(dpr, 0, 0, dpr, 0, 0);
  g.fillStyle = tone(t, 0); g.fillRect(0, 0, W, H);
  wave(H * .2, 14, 1, tone(t, 1)); wave(top + S * .02, 16, 2.6, tone(t, 2));
  // the sun comes up from behind the hills and goes down behind them
  const phone = W < 760, sr = phone ? 40 : Math.min(74, H * .085), hill = top + S * .33, peak = phone ? H * .4 : H * .2;
  const arc = Math.sin(clamp((t + .55) / (STOPS + .75)) * Math.PI), sx = W * mix(phone ? .74 : .68, phone ? .82 : .86, day), sy = mix(hill + sr * .5, peak, Math.pow(Math.max(0, arc), .8));
  const heat = clamp(soft(3, 4, t) + 1 - soft(0, .6, t)), sun = [255, Math.round(mix(222, 150, heat)), Math.round(mix(92, 84, heat))];
  for (const [r, a] of [[1.9, .16], [1.45, .26], [1, 1]]) { g.fillStyle = `rgba(${a === 1 ? sun : '255,244,214'},${a})`; g.beginPath(); g.arc(sx, sy, sr * r, 0, 7); g.fill(); }
  const cc = tone(t, 3); for (const [a, y, s, v] of phone ? [[.1, .47, .5, 5], [.7, .42, .4, 3]] : [[.52, .13, .75, 7], [.88, .37, 1, 5], [.18, .42, .62, 4], [1.2, .2, .55, 6]]) { const span = W + 260; cloud(((a * span - t * 46 * v / 5 - drift * v) % span + span * 2) % span - 130, H * y, s, cc); }
  if (dusk < .9) { g.strokeStyle = '#35406B'; g.lineWidth = 2.5; g.lineCap = 'round'; g.globalAlpha = 1 - dusk; for (let i = 0; i < 5; i++) { const x = ((drift * 26 + t * 120 + i * 34 + 100 + W * .7) % (W + 400)) - 100, y = top + S * .17 + Math.abs(i - 2) * 13 + Math.sin(drift + i) * 5, f = Math.sin(drift * 7 + i * 1.3) * 5; g.beginPath(); g.moveTo(x - 9, y - f); g.quadraticCurveTo(x - 4, y - 4, x, y); g.quadraticCurveTo(x + 4, y - 4, x + 9, y - f); g.stroke(); } g.globalAlpha = 1; }

  const off = X - bx / u, go = X - START - shift, oN = off, oM = go * .4 + 40, oF = go * .12;
  const lamps = soft(3.600, 3.950, t); layer('far', oF, dusk); layer('mid', oM, dusk); lights(L.mid.glow, oM, lamps);
  if (!calm.matches) { trainX = 620 - 700 + (drift * 95) % 6200; }
  g.save(); g.translate((trainX - oM) * u, top); g.scale(u, u); for (const o of L.train) { g.fillStyle = dusk ? shade(o.f, dusk) : o.f; g.fill(o.p); } g.restore();
  g.fillStyle = shade('#E3D9C9', dusk); g.fillRect(0, top + GROUND * u, W, 24 * u); g.fillStyle = shade('#BFB29E', dusk); g.fillRect(0, top + (GROUND + 17) * u, W, 8 * u);
  g.fillStyle = shade('#4A4862', dusk); g.fillRect(0, top + (GROUND + 25) * u, W, H); g.fillStyle = shade('#403E57', dusk); g.fillRect(0, top + (GROUND + 25) * u, W, 9 * u);
  g.fillStyle = shade('#F4F1EA', dusk); for (let x = Math.floor(off / 160) * 160; x < off + W / u; x += 160) { g.beginPath(); g.moveTo((x - off) * u, top + 556 * u); g.lineTo((x + 84 - off) * u, top + 556 * u); g.lineTo((x + 80 - off) * u, top + 565 * u); g.lineTo((x - 5 - off) * u, top + 565 * u); g.fill(); }
  layer('near', oN, dusk); lights(L.near.glow, oN, lamps);
  for (const [tx, s] of Ride.jacaranda) if (tx > off - 160 && tx < off + W / u + 160) for (const p of petals) { const f = (p.a + drift * (.035 + p.b * .03)) % 1; g.fillStyle = p.s % 2 ? '#A98BEF' : '#8E6BE0'; g.save(); g.translate((tx - off + (p.b - .5) * 210 * s + Math.sin(f * 9 + p.a * 6) * 16) * u, top + (GROUND - 190 * s + f * (190 * s + 14)) * u); g.rotate(f * 8 + p.b * 6); g.globalAlpha = Math.min(1, f * 6, (1 - f) * 6); g.fillRect(-p.s * u, -p.s * .5 * u, p.s * 2 * u, p.s * u); g.restore(); }
  /* the taxi */
  const d = go / WR * 57.2958, v = clamp(Math.abs(speed) / 900), bob = Math.sin(go / 19) * 1.7 * v + Math.sin(go / 47) * 1.5 * v;
  wheels.forEach((w, i) => w.setAttribute('transform', `rotate(${(d + i * 40).toFixed(2)} ${w.dataset.cx} ${w.dataset.cy})`));
  body.setAttribute('transform', `translate(0 ${bob.toFixed(2)}) rotate(${pitch.toFixed(3)} 257 262)`);
  const n = Math.round(t), near = 1 - soft(.1, .3, Math.abs(t - n)), wv = n > 0 && n < 4 ? near : near * .5; arm.setAttribute('transform', `rotate(${(wv * (calm.matches ? 0 : Math.sin(drift * 9) * 11)).toFixed(2)} ${arm.dataset.cx} ${arm.dataset.cy})`);
  beam.style.opacity = soft(3.450, 3.800, t) * .75; brake.style.opacity = clamp(-speedUp / 1400) * (v > .02 ? 1 : 0);
  /* what the board says */
  const leg = Math.min(STOPS - 1, Math.floor(t)), f = t - leg, sum = i => PAY.slice(0, i).reduce((a, b) => a + b, 0);
  const amount = t >= STOPS ? sum(3) : mix(sum(leg), sum(leg + 1), soft(.66, .86, f)), mins = Math.round(t >= STOPS ? CLOCK[4] : mix(CLOCK[leg], CLOCK[leg + 1], soft(.12, .84, f)));
  const text = amount % 1 > .004 ? amount.toFixed(2) : String(Math.round(amount)), at = `${String(Math.floor(mins / 60)).padStart(2, 0)}:${String(mins % 60).padStart(2, 0)}`;
  if (text + at !== shown) { shown = text + at; ledPath.setAttribute('d', led(text, TAXI.led[0], TAXI.led[1], TAXI.led[2])); clock.textContent = at; }
}
let speedUp = 0, said = -1;
function speak(t) { // the words for the stop you are heading to, with a little slack so they never flicker
  const i = Math.min(STOPS, Math.round(t)); if (i === said || (said >= 0 && Math.abs(t - said) < .54)) return;
  said = i; caps.forEach((c, n) => { c.classList.toggle('on', n === i); c.inert = n !== i; });
}
function frame(now) {
  raf = 0; const dt = clamp((now - last) / 1000, .001, .05); last = now;
  const to = aim(), e = 1 - Math.exp(-dt * 13); mid1 += (to - mid1) * e; pos += (mid1 - pos) * e; if (Math.abs(to - pos) < .00005) pos = mid1 = to;
  const X = place(pos), sp = (X - prevX) / dt; prevX = X; const s0 = speed; speed += (sp - speed) * (1 - Math.exp(-dt * 10)); speedUp += ((speed - s0) / dt - speedUp) * (1 - Math.exp(-dt * 7)); pitch += (clamp(-speedUp / 2600, -1, 1) * 1.5 - pitch) * (1 - Math.exp(-dt * 8));
  draw(now); speak(to); if (seen && !calm.matches && !document.hidden) raf = requestAnimationFrame(frame);
}
const wake = () => { if (!raf && seen && !document.hidden) { last = performance.now(); if (calm.matches) { pos = mid1 = 4; draw(last); } else raf = requestAnimationFrame(frame); } };
new IntersectionObserver(([e]) => { seen = e.intersectionRatio > 0; if (seen) wake(); }, { threshold: [0, .01] }).observe(stage);
document.addEventListener('visibilitychange', wake);
const mode = () => { root.classList.toggle('calm', calm.matches); W = 0; if (calm.matches) caps.forEach(c => c.inert = false); else said = -1; size(); wake(); };
calm.addEventListener('change', mode);
pos = mid1 = aim(); mode(); pos = mid1 = aim(); prevX = place(pos);
new ResizeObserver(size).observe(stage); addEventListener('resize', size);
document.fonts.load('42px Agbalumo', 'Bakery').then(() => { W = 0; size(); });
}
