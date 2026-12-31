/* Splits a picture into strips for the workers, smooths the soft light, and turns light into colour. */
const { Worker } = require('worker_threads'), os = require('os'), path = require('path'); const { pack } = require('./trace.js');
const nrm = v => { const l = Math.hypot(...v); return v.map(q => q / l); };
const LIGHT = {
  day: { dir: nrm([.52, .78, .60]), soft: .035, sun: [1.22, 1.03, .76], sky: [[.24, .34, .54], [.40, .43, .49], [.22, .18, .145]], amb: .42, inner: .10, lamps: 0, expo: 1.06 },
  dusk: { dir: nrm([.64, .42, .5]), soft: .5, sun: [.30, .13, .09], sky: [[.135, .16, .38], [.25, .21, .39], [.08, .07, .12]], glow: [.70, .28, .15], amb: .42, inner: .10, lamps: 1, lampGain: 1.7, expo: 1.05 } };
async function trace(g, tex, rect, spp, mode, over = {}) {
  const sc = pack(g); sc.tex = tex; sc.light = { ...LIGHT[mode], ...over }; const [X0, Y0, W, H] = rect, n = Math.min(+process.env.JOBS || os.cpus().length, 8), rows = 24, jobs = []; for (let y = 0; y < H; y += rows) jobs.push({ id: y, X: X0, Y: Y0 + y, W, H: Math.min(rows, H - y), spp });
  const out = new Float32Array(W * H * 16); await Promise.all([...Array(n)].map(() => new Promise((ok, no) => { const w = new Worker(path.join(__dirname, 'trace.js'), { workerData: { trace: 1, scene: sc } }), next = () => { const j = jobs.shift(); j ? w.postMessage(j) : w.terminate().then(ok); }; w.on('error', no); w.on('message', m => { out.set(m.o, m.id * W * 16); next(); }); next(); })));
  return { b: out, W, H, light: sc.light }; }
/* Edge-aware smoothing of the bounced light only: guided by depth and direction of the surface. */
function smooth({ b, W, H }, rounds = 3) { let A = new Float32Array(W * H * 3), B = new Float32Array(W * H * 3); for (let i = 0; i < W * H; i++) for (let q = 0; q < 3; q++) A[i * 3 + q] = b[i * 16 + 7 + q]; const k = [1, .66, .16];
  for (let r = 0; r < rounds; r++) { const s = 1 << r; for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const i = y * W + x, o = i * 16; if (!b[o]) continue; const z = b[o + 13], an = b[o + 14], ny = b[o + 15], lum = A[i * 3] + A[i * 3 + 1] + A[i * 3 + 2]; let w = 0, s0 = 0, s1 = 0, s2 = 0;
    for (let dy = -2; dy < 3; dy++) { const Y = y + dy * s; if (Y < 0 || Y >= H) continue; for (let dx = -2; dx < 3; dx++) { const X = x + dx * s; if (X < 0 || X >= W) continue; const j = Y * W + X, p = j * 16; if (!b[p]) continue; const dz = Math.abs(b[p + 13] - z), da = Math.abs(b[p + 14] - an) + Math.abs(b[p + 15] - ny), l2 = Math.abs(A[j * 3] + A[j * 3 + 1] + A[j * 3 + 2] - lum); const c = k[Math.abs(dx)] * k[Math.abs(dy)] * Math.exp(-dz * .22 / s - da * 3.2 - l2 * 1.1 / (.35 + lum) * (r + .5)); w += c; s0 += A[j * 3] * c; s1 += A[j * 3 + 1] * c; s2 += A[j * 3 + 2] * c; } }
    B[i * 3] = s0 / w; B[i * 3 + 1] = s1 / w; B[i * 3 + 2] = s2 / w; } [A, B] = [B, A]; } return A; }
function develop(r, o = {}) { // light to colour, with haze for the layers further back
  const I = smooth(r, o.rounds === undefined ? 3 : o.rounds), { b, W, H } = r, px = new Uint8ClampedArray(W * H * 4), ex = r.light.expo * (o.expo || 1), sat = o.sat || 1.04;
  const tone = v => { v *= ex; const t = v < .5 ? v : .5 + .5 * (1 - Math.exp(-(v - .5) / .5)); return t <= .0031308 ? 12.92 * t : 1.055 * Math.pow(t, 1 / 2.4) - .055; }; // straight up to the middle, soft shoulder above
  for (let i = 0; i < W * H; i++) { const p = i * 16, a = b[p]; if (!a) continue; const c = [0, 1, 2].map(q => b[p + 4 + q] + b[p + 1 + q] * I[i * 3 + q] + b[p + 10 + q]); const l = c[0] * .3 + c[1] * .55 + c[2] * .15; for (let q = 0; q < 3; q++) c[q] = tone(Math.max(0, l + (c[q] - l) * sat));
    if (o.haze) { const h = o.haze(b[p + 13], (r.Y0 + Math.floor(i / W)) / 1.6); for (let q = 0; q < 3; q++) c[q] += (h[q] - c[q]) * h[3]; }
    for (let q = 0; q < 3; q++) px[i * 4 + q] = c[q] * 255; px[i * 4 + 3] = Math.min(1, a) * 255; } return px; }
module.exports = { trace, develop, LIGHT };
