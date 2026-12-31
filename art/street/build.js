/* Renders the whole street once and saves it as WebP.
     node build.js                 everything (about 20 minutes on 4 cores)
     node build.js near-2 mid-1    only these
   SPP=8 gives a quick rough look, OUT=/some/folder writes elsewhere, PROCS=4 tiles at a time. */
const fs = require('fs'), path = require('path'), { spawn } = require('child_process');
const OUT = process.env.OUT || path.join(__dirname, '../../site/img/street'), SPP = +process.env.SPP || 0, S = 1.6, PAD = 16, W = 1280, H = 960;
const JOBS = [...[...Array(10)].map((_, i) => ['near', i, i > 3]), ...[...Array(6)].map((_, i) => ['mid', i, i > 0]), ['far', 0, true], ['far', 1, true], ['train', 0, true]];
const Q = { near: 78, mid: 72, far: 66, train: 80 }, CAP = { near: 98e3, mid: 57e3, far: 42e3, train: 14e3 }, N = { near: 28, mid: 24, far: 20, train: 64 };
async function one([name, i, dusk]) {
  const { Geo } = require('./geo.js'), { trace, develop } = require('./render.js'), layers = require('./layers.js'), L = layers[name], pg = await require('./page.js').open(), { tex, ids } = await pg.boards(), g = new Geo(); g.tex = ids; require('./mats.js')(g);
  const tr = name === 'train', a = tr ? -1.875 : i * 800, w = tr ? 1008 : W, h = tr ? 112 : H, y0 = tr ? 404 * S - .4 : 0, X = Math.round(a * S), Y = Math.round(y0); L.build(g, a, a + 800);
  for (const mode of dusk ? ['day', 'dusk'] : ['day']) { const rect = [X - PAD, Y - PAD, w + 2 * PAD, h + 2 * PAD], r = await trace(g, tex, rect, SPP || N[name], mode); r.Y0 = Y - PAD; const big = develop(r, L.dev(mode)), px = new Uint8ClampedArray(w * h * 4); for (let y = 0; y < h; y++) px.set(big.subarray(((y + PAD) * rect[2] + PAD) * 4, ((y + PAD) * rect[2] + PAD + w) * 4), y * w * 4);
    for (let p = 3; p < px.length; p += 4) { const v = px[p]; px[p] = v < 26 ? 0 : v > 214 ? 255 : Math.round(v / 42.5) * 42.5; } // few edge steps: the cut-out costs a third less
    const hl = mode === 'dusk' ? layers.halos(g, [X, Y], S) : []; let q = Q[name], b; do { b = await pg.webp(px, w, h, q / 100, hl); q -= 2; } while (b.length > CAP[name] && q > 50); const f = tr ? `train${mode === 'dusk' ? '-dusk' : ''}` : `${name}-${i}${mode === 'dusk' ? '-dusk' : ''}`; fs.writeFileSync(path.join(OUT, f + '.webp'), b); console.log(f, `${w}x${h}`, Math.round(b.length / 1024) + ' KB', 'q' + (q + 2)); }
  await pg.close(); }
(async () => { fs.mkdirSync(OUT, { recursive: true }); if (process.env.TILE) return one(JOBS[process.env.TILE]); const want = process.argv.slice(2), todo = JOBS.map((j, k) => [j, k]).filter(([j]) => !want.length || want.includes(j[0]) || want.includes(`${j[0]}-${j[1]}`)).map(([, k]) => k);
  await Promise.all([...Array(+process.env.PROCS || 4)].map(async () => { for (let k; (k = todo.shift()) !== undefined;) await new Promise((ok, no) => spawn(process.execPath, [__filename], { env: { JOBS: '1', ...process.env, TILE: String(k) }, stdio: 'inherit' }).on('exit', c => c ? no(Error('tile ' + k)) : ok())); })); })().catch(e => { console.error(e); process.exit(1); });
