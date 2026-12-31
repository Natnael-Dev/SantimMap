/* The ride. One canvas, and everything on it follows from one number: how far the taxi has gone. */
{
const { clamp, mix, soft, pic, tone } = Ride;
const START = 900, LEG = 1150, STOPS = 4, TILE = 800;
const PAY = [95.63, 10, 150.61], CLOCK = [450, 605, 680, 734, 1080]; // 07:30, 10:05, 11:20, 12:14, 18:00
const TREES = [[1420, 1.35], [2510, 1.25], [4030, 1.35], [5920, 1.35], [7330, 1.25]]; // the ones that drop petals
const $ = s => document.querySelector(s), root = document.documentElement;
const ride = $('#ride'), stage = $('#stage'), canvas = $('#street'), g = canvas.getContext('2d', { alpha: false }), car = Ride.taxi('Birr spent today');
const caps = [...document.querySelectorAll('.cap')], calm = matchMedia('(prefers-reduced-motion:reduce),(max-height:479px)');

let W = 0, H = 0, S = 0, u = 1, dpr = 1, sharp = 2, bx = 0, len = 1, shift = 0, sprites = null;
function size() {
  const w = stage.clientWidth, h = stage.clientHeight, was = len; len = ride.offsetHeight - h;
  if (was > 1 && len > 1 && was !== len && scrollY > 0 && scrollY < was && !calm.matches) scrollTo({ top: scrollY / was * len, behavior: 'instant' }); // turning the phone keeps your place
  if (w === W && h === H) return;
  W = w; H = h; S = $('#scale').offsetHeight; u = S / 600; dpr = Math.min(sharp, devicePixelRatio || 1, Math.max(1, 1.75 / u)); // the pictures hold no more detail than this
  canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr); bx = W < 760 ? W * .5 : W * .36;
  shift = W < 760 ? 0 : Math.max(-330, bx / u - START + 20); // on wide screens the taxi waits just before the shop
  draw(performance.now());
}
Ride.changed = () => { if (calm.matches && W) draw(performance.now()); };

/* Slow near every stop, quicker between, and never quite still while you scroll. */
const glide = f => f - .86 * Math.sin(f * Math.PI * 2) / (Math.PI * 2);
const place = t => { const i = Math.min(STOPS, Math.floor(t)); return START + shift + LEG * (i + (i < STOPS ? glide(t - i) : (t - i) * .14)); };
const aim = () => calm.matches ? 4 : clamp(scrollY / len) * (STOPS + .22);
let pos = 0, mid1 = 0, prevX = 0, life = 0, awake = 0, speed = 0, speedUp = 0, pitch = 0, last = 0, raf = 0, seen = true, odd = 0, said = -1, slow = 0;

/* One layer of the street, cut in pieces of 800 units. off: how far it has moved. Everything lands on whole pixels,
   and only the rows that can be seen are painted, so the browser copies pixels instead of calculating them. */
const COUNT = { near: 10, mid: 6, far: 2 }, NIGHT = { near: 4, mid: 1, far: 0 }, ROWS = { near: [98, 600], mid: [40, 474], far: [114, 474] };
function layer(name, off, dusk, now) {
  const px = Math.round(TILE * u * dpr), hi = px * .75, y = canvas.height - hi, o = Math.round(off * px / TILE), a = Math.floor(o / px), b = Math.floor((o + canvas.width) / px), n = COUNT[name], r0 = Math.floor(ROWS[name][0] / 600 * hi), rh = Math.ceil(ROWS[name][1] / 600 * hi) - r0;
  for (let i = a; i <= b; i++) { if ((i < 0 || i >= n) && name === 'near') continue; // hills and flats go on past the last piece, mirrored
    const m = ((i % (2 * n)) + 2 * n) % (2 * n), j = m < n ? m : 2 * n - 1 - m, x = i * px - o, put = (e, k) => { const q = e.img; if (!q) return; g.globalAlpha = k * (calm.matches ? 1 : clamp((now - e.at) / 260)); const f = q.width / px; g.imageSmoothingEnabled = f !== 1; if (m < n) g.drawImage(q, 0, r0 * f, q.width, rh * f, x, y + r0, px, rh); else { g.save(); g.translate(x + px, 0); g.scale(-1, 1); g.drawImage(q, 0, r0 * f, q.width, rh * f, 0, y + r0, px, rh); g.restore(); } g.globalAlpha = 1; };
    const night = dusk && pic(`street/${name}-${j}-dusk`, px); if (!(dusk === 1 && night.img && now - night.at > 300)) put(pic(`street/${name}-${j}`, px), 1); if (dusk) put(night, dusk); }
  if (b + 1 < n) pic(`street/${name}-${b + 1}`, px, true); if (a > 0 && a <= n) pic(`street/${name}-${a - 1}`, px, true); // have the neighbours ready
  if (pos > 2.4) for (let i = Math.max(a, NIGHT[name]); i <= Math.min(b + 1, n - 1); i++) pic(`street/${name}-${i}-dusk`, px, true);
}

/* Soft clouds, painted once from many round puffs. */
function clouds() { let s = 7; const r = () => (s = s * 16807 % 2147483647) / 2147483647;
  return [0, 1, 2].map(() => ['255,255,255', '236,170,186'].map(col => { const keep = s, c = document.createElement('canvas'); c.width = 520; c.height = 220; const x = c.getContext('2d');
    for (let i = 0; i < 90; i++) { const a = r(), px = 70 + a * 380, up = Math.sin(a * Math.PI), py = 160 - r() * 95 * up, R = 16 + r() * 44 * up, l = x.createRadialGradient(px, py, 0, px, py, R); l.addColorStop(0, `rgba(${col},.34)`); l.addColorStop(1, `rgba(${col},0)`); x.fillStyle = l; x.fillRect(px - R, py - R, R * 2, R * 2); }
    if (col[0] === '2' && col[2] === '5') s = keep; return c; })); }
const petals = [...Array(22)].map((_, i) => ({ a: (i * .618) % 1, b: (i * .377) % 1, s: 2.4 + i % 3 }));

function sky(t, top, dusk, drift) {
  const l = g.createLinearGradient(0, 0, 0, top + S * .55); l.addColorStop(0, tone(t, 0)); l.addColorStop(.5, tone(t, 1)); l.addColorStop(1, tone(t, 2)); g.fillStyle = l; g.fillRect(0, 0, W, top + S * .8);
  // the sun comes up from behind the hills and goes down behind them
  const phone = W < 760, sr = phone ? 34 : Math.min(58, H * .068), hill = top + S * .33, peak = phone ? H * .4 : H * .2, day = clamp(t / STOPS);
  const arc = Math.sin(clamp((t + .55) / (STOPS + .75)) * Math.PI), sx = W * mix(phone ? .74 : .68, phone ? .82 : .86, day), sy = mix(hill + sr * .5, peak, Math.pow(Math.max(0, arc), .8));
  const heat = clamp(soft(3, 4, t) + 1 - soft(0, .6, t)), col = `255,${Math.round(mix(238, 170, heat))},${Math.round(mix(168, 92, heat))}`, R = sr * 5.5;
  const s = g.createRadialGradient(sx, sy, 0, sx, sy, R); for (const [q, a] of [[0, 1], [.16, 1], [.19, .62], [.3, .3], [.55, .1], [1, 0]]) s.addColorStop(q, `rgba(${q < .17 ? (heat > .5 ? '255,226,170' : '255,252,232') : col},${a})`);
  g.fillStyle = s; g.fillRect(sx - R, sy - R, R * 2, R * 2);
  sprites ||= clouds();
  for (const [i, [a, y, k, v]] of (phone ? [[.1, .5, .55, 5], [.7, .43, .45, 3]] : [[.5, .1, .8, 7], [.9, .36, 1.05, 5], [.2, .44, .7, 4], [1.2, .2, .6, 6]]).entries()) { const span = W + 560, x = (((a * span - t * 9 * v - drift * v) % span) + span) % span - 540, q = sprites[i % 3], w = 520 * k, h = 220 * k; g.globalAlpha = .95 * (1 - dusk); g.drawImage(q[0], x, H * y - h / 2, w, h); if (dusk) { g.globalAlpha = .9 * dusk; g.drawImage(q[1], x, H * y - h / 2, w, h); } g.globalAlpha = 1; }
  if (dusk < .9) { g.strokeStyle = '#3B4566'; g.lineWidth = 2; g.lineCap = 'round'; g.globalAlpha = .8 * (1 - dusk); g.beginPath(); for (let i = 0; i < 5; i++) { const x = ((drift * 26 + t * 120 + i * 34 + 100 + W * .7) % (W + 400)) - 100, y = top + S * .14 + Math.abs(i - 2) * 13 + Math.sin(drift + i) * 5, f = Math.sin(drift * 7 + i * 1.3) * 4; g.moveTo(x - 8, y - f); g.quadraticCurveTo(x - 4, y - 4, x, y); g.quadraticCurveTo(x + 4, y - 4, x + 8, y - f); } g.stroke(); g.globalAlpha = 1; }
}

function draw(now) {
  const t = pos, X = place(t), top = H - S, dusk = soft(3.350, 4, t), drift = calm.matches ? 0 : life, off = X - bx / u, go = X - START - shift, oM = go * .4 + 40;
  g.setTransform(dpr, 0, 0, dpr, 0, 0); g.imageSmoothingQuality = 'low';
  sky(t, top, dusk, drift);
  g.setTransform(1, 0, 0, 1, 0, 0); layer('far', go * .12, dusk, now); layer('mid', oM, dusk, now); g.setTransform(dpr, 0, 0, dpr, 0, 0); g.imageSmoothingEnabled = true;
  const tx = (618 - 700 + (drift * 95) % 6200 - oM) * u, tw = 630 * u; if (!calm.matches && tx < W && tx > -tw) { const a = pic('street/train', tw * dpr).img, b = dusk && pic('street/train-dusk', tw * dpr).img, h = 70 * u, y = top + 262 * u; if (a) g.drawImage(a, tx, y, tw, h); if (b) { g.globalAlpha = dusk; g.drawImage(b, tx, y, tw, h); g.globalAlpha = 1; } }
  g.fillStyle = dusk > .5 ? '#4A4358' : '#77757C'; g.fillRect(0, top + 497 * u, W, H); // only seen before the street has loaded
  g.setTransform(1, 0, 0, 1, 0, 0); layer('near', off, dusk, now); g.setTransform(dpr, 0, 0, dpr, 0, 0); g.imageSmoothingEnabled = true;
  g.fillStyle = '#A98BEF'; for (const [x0, s] of TREES) if (x0 > off - 160 && x0 < off + W / u + 160) for (const p of petals) { const f = (p.a + drift * (.035 + p.b * .03)) % 1, x = (x0 - off + (p.b - .5) * 210 * s + Math.sin(f * 9 + p.a * 6) * 16) * u, y = top + (472 - 190 * s + f * (190 * s + 14)) * u; g.globalAlpha = Math.min(1, f * 6, (1 - f) * 6) * .9; g.beginPath(); g.ellipse(x, y, p.s * u, p.s * .55 * u, f * 8 + p.b * 6, 0, 7); g.fill(); } g.globalAlpha = 1;

  /* the taxi, and what its board says */
  const v = clamp(Math.abs(speed) / 900), leg = Math.min(STOPS - 1, Math.floor(t)), f = t - leg, sum = i => PAY.slice(0, i).reduce((a, b) => a + b, 0);
  const amount = t >= STOPS ? sum(3) : mix(sum(leg), sum(leg + 1), soft(.66, .86, f)), mins = Math.round(t >= STOPS ? CLOCK[4] : mix(CLOCK[leg], CLOCK[leg + 1], soft(.12, .84, f)));
  const k = Math.min(S * .92, W * (W < 760 ? .98 : 1)) / 640;
  car(g, bx, top + 566 * u, k, dpr, { rest: calm.matches || Math.abs(speed) < 3, spin: go * u / k, bob: (Math.sin(go / 19) * 1.5 + Math.sin(go / 47) * 1.3) * v, pitch: pitch / 57.3, wave: Math.sin(drift * 1.9) * 3 + Math.sin(drift * .7) * 2, dusk, beam: soft(3.450, 3.800, t),
    text: amount % 1 > .004 ? amount.toFixed(2) : String(Math.round(amount)), right: `${String(Math.floor(mins / 60)).padStart(2, 0)}:${String(mins % 60).padStart(2, 0)}` });
}
function speak(t) { // the words for the stop you are heading to, with a little slack so they never flicker
  const i = Math.min(STOPS, Math.round(t)); if (i === said || (said >= 0 && Math.abs(t - said) < .54)) return;
  said = i; caps.forEach((c, n) => { c.classList.toggle('on', n === i); c.inert = n !== i; });
}
function frame(now) {
  raf = 0; const gap = now - last, to = aim(), still = Math.abs(to - pos) < .0004 && Math.abs(speed) < 3;
  if (still && (odd = (odd + 1) % 3)) { raf = requestAnimationFrame(frame); return; } // at rest only clouds and petals move: a third of the work is enough
  const dt = clamp(gap / 1000, .001, .05), air = 1 - soft(14, 18, (now - awake) / 1000); last = now; if (!still) awake = now; life += dt * air;
  if (!air && Ride.idle()) { draw(now); speak(to); return; } // the air settles after a while, and then nothing runs at all
  if (!still) { slow = mix(slow, gap, .05); if (slow > 25 && sharp > 1 && now > 4000) { sharp = Math.max(1, Math.min(sharp, dpr) - .4); slow = 12; W = 0; size(); } } // a weak phone gets a softer picture, not a slower ride
  const e = 1 - Math.exp(-dt * 13); mid1 += (to - mid1) * e; pos += (mid1 - pos) * e; if (Math.abs(to - pos) < .00005) pos = mid1 = to;
  const X = place(pos), sp = (X - prevX) / dt; prevX = X; const s0 = speed; speed += (sp - speed) * (1 - Math.exp(-dt * 10)); speedUp += ((speed - s0) / dt - speedUp) * (1 - Math.exp(-dt * 7)); pitch += (clamp(-speedUp / 2600, -1, 1) * 1.1 - pitch) * (1 - Math.exp(-dt * 8));
  draw(now); speak(to); if (seen && !calm.matches && !document.hidden) raf = requestAnimationFrame(frame);
}
const wake = () => { if (!raf && seen && !document.hidden) { last = awake = performance.now(); if (calm.matches) { pos = mid1 = 4; draw(last); } else raf = requestAnimationFrame(frame); } };
new IntersectionObserver(([e]) => { seen = e.intersectionRatio > 0; if (seen) wake(); }, { threshold: [0, .01] }).observe(stage);
document.addEventListener('visibilitychange', wake); addEventListener('scroll', wake, { passive: true });
const mode = () => { root.classList.toggle('calm', calm.matches); W = 0; if (calm.matches) caps.forEach(c => c.inert = false); else said = -1; size(); wake(); };
calm.addEventListener('change', mode);
pos = mid1 = aim(); mode(); pos = mid1 = aim(); prevX = place(pos);
new ResizeObserver(size).observe(stage); addEventListener('resize', size);
}
