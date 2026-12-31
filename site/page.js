/* Everything below the ride: the header, the month, the banks and the fare. */
{
const $ = i => document.getElementById(i), calm = matchMedia('(prefers-reduced-motion:reduce)'), { clamp, soft } = Ride;
const money = (v, d = 2) => v.toLocaleString('en-US', { minimumFractionDigits: v % 1 ? 2 : d, maximumFractionDigits: 2 });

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
const bar = $('bar'), ride = $('ride'), road = document.querySelector('.road'), lot = $('taxi2'), g2 = lot.getContext('2d'), fare = Ride.taxi('Your fare in birr');
let y0 = scrollY, tick = 0, x2 = null, to2 = 0, before = 0, w2 = 0;
function follow(now) {
  tick = 0; const y = scrollY, past = y > ride.offsetHeight - innerHeight + 4;
  if (Math.abs(y - y0) > 6 || !past) { bar.classList.toggle('away', past && y > y0); y0 = y; } bar.classList.toggle('solid', past);
  const f = flow.getBoundingClientRect(), at = innerHeight * .6 - f.top; let rest = IN; for (const [ty, b] of turns) rest -= b * soft(-110, 110, at - ty); const s = money(rest); if (left.textContent !== s) left.textContent = s;
  if (road.getBoundingClientRect().top < innerHeight * 1.6) { const w = lot.clientWidth, h = lot.clientHeight, px = Math.min(2, devicePixelRatio || 1), k = Math.min(w * .98, Math.max(330, Math.min(w * .3, 470))) / 640;
    if (w2 !== w) { w2 = w; lot.width = w * px; lot.height = h * px; }
    to2 = calm.matches ? w / 2 : mix2(-400 * k, w / 2, soft(0, 1, clamp(1 - (document.documentElement.scrollHeight - innerHeight - y) / (innerHeight * .8))));
    if (x2 === null || calm.matches) x2 = to2; const dt = clamp((now - before) / 1000, .001, .05); x2 += (to2 - x2) * (1 - Math.exp(-dt * 5));
    g2.setTransform(px, 0, 0, px, 0, 0); g2.clearRect(0, 0, w, h); const up = fare(g2, x2, h - 6, k, px, { spin: x2 / k, text: '0.00', rest: true }); if (!up || Math.abs(to2 - x2) > .3) go(); }
  before = now;
}
const mix2 = (a, b, k) => a + (b - a) * k, go = () => tick || (tick = requestAnimationFrame(follow));
addEventListener('scroll', go, { passive: true });
addEventListener('resize', go);
new ResizeObserver(() => { draw(); go(); }).observe(flow);

}
