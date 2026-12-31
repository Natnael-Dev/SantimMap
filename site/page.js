/* Everything below the ride: the header, the machine, the month, the banks and the fare. */
{
const $ = i => document.getElementById(i), calm = matchMedia('(prefers-reduced-motion:reduce)'), { clamp, soft, led } = Ride;
const money = (v, d = 2) => v.toLocaleString('en-US', { minimumFractionDigits: v % 1 ? 2 : d, maximumFractionDigits: 2 });

/* ---- The machine ---- */
const M = {
  today: { from: 'Today, 3 messages', v: 256.24, why: 'Nothing came in', am: ['ዛሬ', 'ምንም አልገባም።'] }, month: { from: 'This month', v: 11038.07, why: '24,500 came in', am: ['ይህ ወር', '24,500 ብር ገብቷል።'] },
  cbe: { from: 'CBE, 12:14', v: 150.61, raw: 'Dear xyz You have successfully transferred ETB 150.00', why: '0.61 of it is charges' },
  tele: { from: 'Telebirr, 11:20', v: 10, raw: 'Dear xyz You have paid ETB 10.00 for package Daily', why: 'A phone package' },
  awash: { from: 'Awash, 10:05', v: 95.63, raw: 'Dear Customer , You have transferred to other bank ETB 95', why: '0.63 of it is charges' } };
let m = 'today', on = true, hid = false, am = false, used = false, A = null, B = null, N = 0, R = 0, raf = 0;
const c = $('lcd'), g = c.getContext('2d'), o = document.createElement('canvas'), h = o.getContext('2d', { willReadFrequently: true });
// Real type is drawn small, then every pixel becomes a dot, so Amharic works like English.
const dots = () => { const d = h.getImageData(0, 0, N, R).data; return Uint8Array.from({ length: N * R }, (_, i) => d[i * 4 + 3] > 118 ? 1 : 0); };
function sheet() { N = innerWidth <= 620 ? 84 : 132; R = N > 100 ? 53 : 51; o.width = N; o.height = R; h.fillStyle = '#000'; }
function words() {
  const n = hid ? '••••' : money(M[m].v, 0), l = am ? [n + ' ብር', 'ወጥቷል።'] : [n + ' birr', 'went out.'], lh = (R - 3) / 2; sheet();
  l.forEach((t, i) => { let s = am ? 21 : 25; do { h.font = `700 ${s}px Barlow, Eth, sans-serif`; s--; } while (h.measureText(t).width > N - 2); h.fillText(t, 1, lh * (i + 1) - (am ? 5 : 4)); });
  return dots();
}
function ticker(x) { sheet(); h.font = '700 17px Barlow, sans-serif'; h.fillText(M[m].raw, x, R / 2 + 6); return dots(); }
function plot(k) { // k: how far the new picture has swept in, left to right
  const w = c.clientWidth, dpr = Math.min(2, devicePixelRatio || 1), p = w / N, W = Math.round(w * dpr), H = Math.round(p * R * dpr);
  if (c.width !== W || c.height !== H) { c.width = W; c.height = H; c.style.height = p * R + 'px'; }
  g.setTransform(dpr, 0, 0, dpr, 0, 0); g.clearRect(0, 0, w, p * R);
  for (const pass of [0, 1]) { g.fillStyle = pass ? '#1F2718' : '#ABB98F'; g.beginPath(); for (let y = 0; y < R; y++) for (let x = 0; x < N; x++) if (((x / N < k || !A ? B : A)[y * N + x]) === pass) g.rect(x * p, y * p, p * .84, p * .84); g.fill(); }
}
function show(play) {
  const q = M[m]; const [who, why] = am && q.am || [q.from, q.why]; $('from').textContent = who; $('net').textContent = on ? 'Internet on' : 'Internet off'; $('why').textContent = why;
  $('saying').textContent = hid ? 'Amount hidden.' : `${who}: ${money(q.v, 0)} ${am ? 'ብር ወጥቷል።' : 'birr went out.'}`;
  document.querySelectorAll('[data-m]').forEach(b => b.setAttribute('aria-pressed', b.dataset.m === m));
  cancelAnimationFrame(raf); A = B && B.length === (innerWidth <= 620 ? 84 * 51 : 132 * 53) ? B : null; const end = words();
  if (!play || calm.matches || !A) { B = end; return plot(1); }
  const t0 = performance.now(), raw = play === 'raw' && q.raw, T = raw ? 1500 : 0; let len = 0; if (raw) { sheet(); h.font = '700 17px Barlow, sans-serif'; len = h.measureText(q.raw).width; }
  let from = A;
  (function f(t) { const e = Math.max(0, t - t0);
    if (e < T) { B = ticker(N - (N + len * .82) * e / T); A = null; plot(1); from = B; } // the bank's own words rush past first
    else { A = from; B = end; const k = clamp((e - T) / 420); plot(k); if (k === 1) return; }
    raf = requestAnimationFrame(f); })(t0);
}
const say = () => $('after').textContent = on ? 'The internet is on. SantimMap is not using it.' : used ? 'Still reading. Bank messages come over the phone network, so the app never needs the internet.' : 'The internet is off. Now press a bank.';
$('sw').onclick = () => { on = !on; used = false; $('sw').setAttribute('aria-checked', on); $('sws').textContent = on ? 'On' : 'Off'; say(); $('net').textContent = on ? 'Internet on' : 'Internet off'; };
document.querySelectorAll('[data-m]').forEach(b => b.onclick = () => { m = b.dataset.m; used = true; say(); show('raw'); });
$('hide').onclick = e => { hid = !hid; e.currentTarget.setAttribute('aria-pressed', hid); show('sweep'); };
$('am').onclick = e => { am = !am; e.currentTarget.setAttribute('aria-pressed', am); show('sweep'); };
sheet(); say(); show();
Promise.all([document.fonts.load('700 25px Barlow', 'a'), document.fonts.load('700 25px Eth', 'ብ')]).then(() => show());

/* ---- The month: stripes run side by side, the outer one leaves first, widths are shares of 24,500 ---- */
const IN = 24500, svg = $('river'), src = $('source'), sea = $('sea'), flow = $('flow'), left = $('left'), pools = [...document.querySelectorAll('[data-b]')].map(el => ({ el, b: +el.dataset.b })); let turns = [];
function draw() {
  const W = flow.clientWidth, phone = W < 760, lane = document.querySelector('.lane'), x0 = lane.offsetLeft, w = lane.offsetWidth / .5495, top = src.offsetTop, k = w / IN; let right = x0 + w, out = ''; turns = [];
  for (const { el, b } of pools) {
    const t = b * k, cx = right - t / 2, px = el.offsetLeft, thin = el.classList.contains('thin'), y = el.offsetTop + (thin ? 14 : Math.min(el.offsetHeight * .5, Math.max(t / 2 + 60, el.offsetHeight * .3))), r = Math.max(t / 2 + (phone ? 10 : 26), Math.min(px - cx - 2, phone ? 26 : 70));
    out += `<path d="M${cx} ${top}V${y - r}A${r} ${r} 0 0 0 ${cx + r} ${y}H${px + (thin ? 0 : 4)}" style="stroke:${el.style.getPropertyValue('--c')}" stroke-width="${Math.max(t, 2) + .6}"/>`;
    if (thin) out += `<circle cx="${px + 4}" cy="${y}" r="7" style="fill:${el.style.getPropertyValue('--c')}"/>`;
    turns.push([y - r / 2, b]); right -= t;
  }
  const lw = right - x0, mx = x0 + lw / 2; out += `<path d="M${mx} ${top}V${sea.offsetTop + 2}" stroke="#0F5C34" stroke-width="${lw + .6}"/><path d="M${mx} ${top + 14}V${sea.offsetTop}" stroke="#fff" stroke-opacity=".55" stroke-width="3" stroke-dasharray="22 24"/>`;
  svg.innerHTML = out; flow.style.setProperty('--from', top + 'px'); flow.style.setProperty('--to', flow.offsetHeight - sea.offsetTop + 'px');
}

/* ---- One loop for what follows the scroll: header, what is left, and the taxi under the fare ---- */
const bar = $('bar'), ride = $('ride'), road = document.querySelector('.road'), t2 = $('taxi2'); t2.innerHTML = TAXI('Your fare in birr');
t2.querySelector('.beam').remove();
const wh = [...t2.querySelectorAll('.wheel-back,.wheel-front')], WR = +wh[0].dataset.r; let y0 = scrollY, tick = 0, x2 = null, to2 = 0, before = 0;
t2.querySelector('.led').setAttribute('d', led('0.00', ...TAXI.led));
function follow(now) {
  tick = 0; const y = scrollY, past = y > ride.offsetHeight - innerHeight + 4;
  if (Math.abs(y - y0) > 6 || !past) { bar.classList.toggle('away', past && y > y0); y0 = y; } bar.classList.toggle('solid', past);
  const f = flow.getBoundingClientRect(), at = innerHeight * .6 - f.top; let rest = IN; for (const [ty, b] of turns) rest -= b * soft(-110, 110, at - ty); const s = money(rest); if (left.textContent !== s) left.textContent = s;
  const q = road.getBoundingClientRect(); if (q.top < innerHeight * 1.3) { const w = t2.offsetWidth; to2 = calm.matches ? (innerWidth - w) / 2 : mix2(-w * 1.1, (innerWidth - w) * .5, soft(0, 1, clamp(1 - (document.documentElement.scrollHeight - innerHeight - y) / (innerHeight * .8))));
    if (x2 === null || calm.matches) x2 = to2; const dt = clamp((now - before) / 1000, .001, .05); x2 += (to2 - x2) * (1 - Math.exp(-dt * 5)); t2.style.transform = `translateX(${x2.toFixed(1)}px)`;
    const d = x2 / (w / TAXI.width) / WR * 57.2958; wh.forEach(e => e.setAttribute('transform', `rotate(${d.toFixed(1)} ${e.dataset.cx} ${e.dataset.cy})`)); if (Math.abs(to2 - x2) > .3) go(); }
  before = now;
}
const mix2 = (a, b, k) => a + (b - a) * k, go = () => tick || (tick = requestAnimationFrame(follow));
addEventListener('scroll', go, { passive: true });
let lw = innerWidth; addEventListener('resize', () => { if (innerWidth !== lw) { lw = innerWidth; show(); } go(); });
new ResizeObserver(() => { draw(); go(); }).observe(flow);

}
