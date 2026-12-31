/* Light. A path tracer for the street: slanted parallel view, soft sun, sky light, one bounce, lamps.
   Runs in node workers; the scene is shared memory. */
const { parentPort, workerData, isMainThread } = require('worker_threads');
const { noise, fbm, h3 } = require('./noise.js');
const K = .18, GROUND = 472, SCALE = 1.6 * (+process.env.ZOOM || 1);

/* ---- Bounding boxes in a tree, so a ray looks at few triangles ---- */
function pack(g) {
  const n = g.n, P = g.P, lo = new Float32Array(n * 3), hi = new Float32Array(n * 3), ce = new Float32Array(n * 3), idx = new Uint32Array(n);
  for (let i = 0; i < n; i++) { idx[i] = i; for (let a = 0; a < 3; a++) { const p = P[i * 9 + a], q = P[i * 9 + 3 + a], r = P[i * 9 + 6 + a]; lo[i * 3 + a] = Math.min(p, q, r); hi[i * 3 + a] = Math.max(p, q, r); ce[i * 3 + a] = (lo[i * 3 + a] + hi[i * 3 + a]) / 2; } }
  const nb = new SharedArrayBuffer(n * 2 * 32 + 64), F = new Float32Array(nb), I = new Int32Array(nb); let used = 1; const B = 14, stack = [[0, 0, n]];
  const bl = new Float32Array(B * 3), bh = new Float32Array(B * 3), bc = new Uint32Array(B), ar = new Float32Array(B);
  while (stack.length) { const [node, s, e] = stack.pop(), o = node * 8; let l0 = 1e9, l1 = 1e9, l2 = 1e9, h0 = -1e9, h1 = -1e9, h2 = -1e9; const cl = [1e9, 1e9, 1e9], ch = [-1e9, -1e9, -1e9];
    for (let i = s; i < e; i++) { const t = idx[i] * 3; l0 = Math.min(l0, lo[t]); l1 = Math.min(l1, lo[t + 1]); l2 = Math.min(l2, lo[t + 2]); h0 = Math.max(h0, hi[t]); h1 = Math.max(h1, hi[t + 1]); h2 = Math.max(h2, hi[t + 2]); for (let a = 0; a < 3; a++) { const c = ce[t + a]; if (c < cl[a]) cl[a] = c; if (c > ch[a]) ch[a] = c; } }
    F[o] = l0 - 1e-3; F[o + 1] = l1 - 1e-3; F[o + 2] = l2 - 1e-3; F[o + 4] = h0 + 1e-3; F[o + 5] = h1 + 1e-3; F[o + 6] = h2 + 1e-3;
    let best = 1e30, ba = -1, bs = 0; if (e - s > 3) for (let a = 0; a < 3; a++) { const w = ch[a] - cl[a]; if (w < 1e-5) continue; const k = B / w * .9999; bl.fill(1e9); bh.fill(-1e9); bc.fill(0);
      for (let i = s; i < e; i++) { const t = idx[i] * 3, b = Math.floor((ce[t + a] - cl[a]) * k); bc[b]++; for (let q = 0; q < 3; q++) { if (lo[t + q] < bl[b * 3 + q]) bl[b * 3 + q] = lo[t + q]; if (hi[t + q] > bh[b * 3 + q]) bh[b * 3 + q] = hi[t + q]; } }
      const sweep = (from, to, st) => { let c = 0; const L = [1e9, 1e9, 1e9], H = [-1e9, -1e9, -1e9]; for (let b = from; b !== to; b += st) { c += bc[b]; for (let q = 0; q < 3; q++) { L[q] = Math.min(L[q], bl[b * 3 + q]); H[q] = Math.max(H[q], bh[b * 3 + q]); } const x = Math.max(0, H[0] - L[0]), y = Math.max(0, H[1] - L[1]), z = Math.max(0, H[2] - L[2]), A = c ? c * (x * y + y * z + z * x) : 0; if (st > 0) ar[b] = A; else if (b > 0 && ar[b - 1] + A < best && c && c < e - s) { best = ar[b - 1] + A; ba = a; bs = b / k + cl[a]; } } };
      sweep(0, B, 1); sweep(B - 1, -1, -1); }
    let mid = s; if (ba >= 0) { let i = s, j = e - 1; while (i <= j) { if (ce[idx[i] * 3 + ba] < bs) i++; else { const t = idx[i]; idx[i] = idx[j]; idx[j--] = t; } } mid = i; }
    if (e - s <= 3 || mid === s || mid === e) { if (e - s > 6 && (mid === s || mid === e)) mid = (s + e) >> 1; else { I[o + 3] = s; I[o + 7] = e - s; continue; } }
    const c = used; used += 2; I[o + 3] = c; I[o + 7] = 0; stack.push([c, s, mid], [c + 1, mid, e]); }
  const S = (T, m) => new T(new SharedArrayBuffer(n * m * T.BYTES_PER_ELEMENT)), V = S(Float32Array, 9), N = S(Float32Array, 9), C = S(Uint8Array, 9), U = S(Float32Array, 6), M = S(Uint16Array, 1);
  for (let i = 0; i < n; i++) { const t = idx[i], a = i * 9, b = t * 9; for (let q = 0; q < 3; q++) { V[a + q] = P[b + q]; V[a + 3 + q] = P[b + 3 + q] - P[b + q]; V[a + 6 + q] = P[b + 6 + q] - P[b + q]; } for (let q = 0; q < 9; q++) { N[a + q] = g.N[b + q]; C[a + q] = g.C[b + q]; } for (let q = 0; q < 6; q++) U[i * 6 + q] = g.U[t * 6 + q]; M[i] = g.M[t]; }
  return { F: nb, V, N, C, U, M, mats: g.mats, lights: g.lights };
}

function tracer(sc) {
  const F = new Float32Array(sc.F), I = new Int32Array(sc.F), { V, N, C, U, M, mats, lights, light: E } = sc;
  const nm = mats.length, thru = new Float32Array(nm), tr = new Float32Array(nm); mats.forEach((m, i) => { thru[i] = m.shadow === undefined ? 0 : m.shadow; tr[i] = m.trans || 0; });
  const st = new Int32Array(128); let hT = 0, hI = -1, hU = 0, hV = 0;
  function hit(ox, oy, oz, dx, dy, dz, tm) { // nearest
    const ix = 1 / (dx || 1e-9), iy = 1 / (dy || 1e-9), iz = 1 / (dz || 1e-9); let sp = 0, node = 0; hT = tm; hI = -1;
    for (;;) { const o = node * 8, cnt = I[o + 7];
      if (cnt) { for (let i = I[o + 3], e = i + cnt; i < e; i++) { const a = i * 9, e1x = V[a + 3], e1y = V[a + 4], e1z = V[a + 5], e2x = V[a + 6], e2y = V[a + 7], e2z = V[a + 8], px = dy * e2z - dz * e2y, py = dz * e2x - dx * e2z, pz = dx * e2y - dy * e2x, det = e1x * px + e1y * py + e1z * pz; if (det > -1e-9 && det < 1e-9) continue;
        const inv = 1 / det, tx = ox - V[a], ty = oy - V[a + 1], tz = oz - V[a + 2], u = (tx * px + ty * py + tz * pz) * inv; if (u < 0 || u > 1) continue; const qx = ty * e1z - tz * e1y, qy = tz * e1x - tx * e1z, qz = tx * e1y - ty * e1x, v = (dx * qx + dy * qy + dz * qz) * inv; if (v < 0 || u + v > 1) continue; const t = (e2x * qx + e2y * qy + e2z * qz) * inv; if (t > .02 && t < hT) { hT = t; hI = i; hU = u; hV = v; } } }
      else if (I[o + 3]) { const l = I[o + 3], a = l * 8, b = a + 8; let t1 = (F[a] - ox) * ix, t2 = (F[a + 4] - ox) * ix, lo = t1 < t2 ? t1 : t2, hi = t1 < t2 ? t2 : t1; t1 = (F[a + 1] - oy) * iy; t2 = (F[a + 5] - oy) * iy; if (t1 > t2) { const q = t1; t1 = t2; t2 = q; } if (t1 > lo) lo = t1; if (t2 < hi) hi = t2; t1 = (F[a + 2] - oz) * iz; t2 = (F[a + 6] - oz) * iz; if (t1 > t2) { const q = t1; t1 = t2; t2 = q; } if (t1 > lo) lo = t1; if (t2 < hi) hi = t2; const A = hi >= lo && hi > 0 && lo < hT ? lo : 1e30;
        t1 = (F[b] - ox) * ix; t2 = (F[b + 4] - ox) * ix; lo = t1 < t2 ? t1 : t2; hi = t1 < t2 ? t2 : t1; t1 = (F[b + 1] - oy) * iy; t2 = (F[b + 5] - oy) * iy; if (t1 > t2) { const q = t1; t1 = t2; t2 = q; } if (t1 > lo) lo = t1; if (t2 < hi) hi = t2; t1 = (F[b + 2] - oz) * iz; t2 = (F[b + 6] - oz) * iz; if (t1 > t2) { const q = t1; t1 = t2; t2 = q; } if (t1 > lo) lo = t1; if (t2 < hi) hi = t2; const D = hi >= lo && hi > 0 && lo < hT ? lo : 1e30;
        if (A < 1e30) { if (D < 1e30) { if (A < D) { st[sp++] = l + 1; node = l; } else { st[sp++] = l; node = l + 1; } } else node = l; continue; } if (D < 1e30) { node = l + 1; continue; } }
      if (!sp) return hI; node = st[--sp]; } }
  function shade(ox, oy, oz, dx, dy, dz, tm) { // how much light gets through, 0..1
    const ix = 1 / (dx || 1e-9), iy = 1 / (dy || 1e-9), iz = 1 / (dz || 1e-9); let sp = 1, L = 1; st[0] = 0;
    while (sp) { const o = st[--sp] * 8; let t1 = (F[o] - ox) * ix, t2 = (F[o + 4] - ox) * ix, lo = t1 < t2 ? t1 : t2, hi = t1 < t2 ? t2 : t1; t1 = (F[o + 1] - oy) * iy; t2 = (F[o + 5] - oy) * iy; if (t1 > t2) { const q = t1; t1 = t2; t2 = q; } if (t1 > lo) lo = t1; if (t2 < hi) hi = t2; t1 = (F[o + 2] - oz) * iz; t2 = (F[o + 6] - oz) * iz; if (t1 > t2) { const q = t1; t1 = t2; t2 = q; } if (t1 > lo) lo = t1; if (t2 < hi) hi = t2; if (hi < lo || hi < 0 || lo > tm) continue;
      const cnt = I[o + 7]; if (cnt) { for (let i = I[o + 3], e = i + cnt; i < e; i++) { const a = i * 9, e1x = V[a + 3], e1y = V[a + 4], e1z = V[a + 5], e2x = V[a + 6], e2y = V[a + 7], e2z = V[a + 8], px = dy * e2z - dz * e2y, py = dz * e2x - dx * e2z, pz = dx * e2y - dy * e2x, det = e1x * px + e1y * py + e1z * pz; if (det > -1e-9 && det < 1e-9) continue;
        const inv = 1 / det, tx = ox - V[a], ty = oy - V[a + 1], tz = oz - V[a + 2], u = (tx * px + ty * py + tz * pz) * inv; if (u < 0 || u > 1) continue; const qx = ty * e1z - tz * e1y, qy = tz * e1x - tx * e1z, qz = tx * e1y - ty * e1x, v = (dx * qx + dy * qy + dz * qz) * inv; if (v < 0 || u + v > 1) continue; const t = (e2x * qx + e2y * qy + e2z * qz) * inv; if (t > .05 && t < tm) { L *= thru[M[i]]; if (L < .04) return 0; } } }
      else if (I[o + 3]) { st[sp++] = I[o + 3]; st[sp++] = I[o + 3] + 1; } }
    return L; }

  /* ---- What things are made of. Fills A (colour) and may bend the normal n. ---- */
  const A = [0, 0, 0], nn = [0, 0, 0]; let uu = 0, vv = 0;
  const mixTo = (c, k) => { A[0] += (c[0] - A[0]) * k; A[1] += (c[1] - A[1]) * k; A[2] += (c[2] - A[2]) * k; }, mul = k => { A[0] *= k; A[1] *= k; A[2] *= k; };
  const DUST = [.33, .22, .14], SOOT = [.05, .045, .04], RUST = [.23, .085, .03];
  function surf(i, x, y, z, full) { const w = 1 - hU - hV, a = i * 9, m = mats[M[i]]; for (let q = 0; q < 3; q++) { const c = (C[a + q] * w + C[a + 3 + q] * hU + C[a + 6 + q] * hV) / 255; A[q] = c * c; }
    uu = U[i * 6] * w + U[i * 6 + 2] * hU + U[i * 6 + 4] * hV; vv = U[i * 6 + 1] * w + U[i * 6 + 3] * hU + U[i * 6 + 5] * hV;
    if (m.tex !== undefined) { const T = sc.tex[m.tex], X = Math.min(T.w - 1.001, Math.max(0, uu * T.w - .5)), Y = Math.min(T.h - 1.001, Math.max(0, (1 - vv) * T.h - .5)), x0 = X | 0, y0 = Y | 0, fx = X - x0, fy = Y - y0; for (let q = 0; q < 3; q++) { const p = (y0 * T.w + x0) * 4 + q, l = T.w * 4, c = (T.d[p] * (1 - fx) + T.d[p + 4] * fx) * (1 - fy) + (T.d[p + l] * (1 - fx) + T.d[p + l + 4] * fx) * fy; A[q] *= Math.pow(c / 255, 2.2); } }
    if (!full) return m; const s = m.seed || 0;
    switch (m.kind) {
      case 'stone': { // uneven masonry
        const S = m.size || 17, gy = y / (S * .8), row = Math.floor(gy), gx = x / S + (row & 1) * .5 + noise(row * 3.1, x * .01, s) * .4, col = Math.floor(gx); let d1 = 9, d2 = 9, id = 0, cx = 0, cy = 0;
        for (let j = -1; j < 2; j++) for (let k = -1; k < 2; k++) { const c = col + k, r = row + j, px = c + .5 + (h3(c, r, 7) - .5) * .5 - gx, py = r + .5 + (h3(c, r, 9) - .5) * .45 - gy, d = Math.max(Math.abs(px) * .9, Math.abs(py)) * .75 + Math.hypot(px, py) * .25; if (d < d1) { d2 = d1; d1 = d; id = h3(c, r, 3); cx = px; cy = py; } else if (d < d2) d2 = d; }
        const e = d2 - d1, t = .72 + id * .5; A[0] *= t * (1 + (id - .5) * .2); A[1] *= t; A[2] *= t * (1 - (id - .5) * .22); mul(.72 + .5 * fbm(x * .22, y * .22, z * .22, 4)); if (e < .13) { mixTo([.30, .26, .21], .8 * (1 - e / .13)); mul(.6 + 3 * e); } nn[0] -= cx * .5; nn[1] -= cy * .5; nn[0] += (noise(x * .5, y * .5, 1) - .5) * .5; nn[1] += (noise(x * .5, y * .5, 8) - .5) * .5; break; }
      case 'asphalt': { const f = fbm(x * .012, z * .02, 3, 4); mul(.78 + .5 * f); const sp = noise(x * 1.3, z * .5, 2); mul(.92 + .16 * sp); if (h3(Math.floor(x * .9), Math.floor(z * .2), 4) > .975) mul(1.28);
        const cr = Math.abs(fbm(x * .011, z * .018, 9, 4) - .5); if (cr < .0035) mul(.55); const pt = fbm(x * .006 + 40, z * .009, 5, 2); if (pt > .64) mul(1 - .14 * Math.min(1, (pt - .64) * 60)); const o = fbm(x * .02, z * .06, 21, 3); if (o > .6) mul(1 - (o - .6) * 1.1);
        const tr = Math.exp(-Math.pow((z - 250) / 30, 2)) + Math.exp(-Math.pow((z - 380) / 26, 2)); mul(1 + .10 * tr); mixTo(DUST, Math.max(0, .5 - (z - 92) / 60) * (.4 + .6 * noise(x * .05, z * .1, 6)));
        const px = ((x % 160) + 160) % 160; if (z > 420 && z < 470 && px > (z - 420) * -.1 + 5 && px < 89 - (z - 420) * .1) { const we = fbm(x * .09, z * .12, 14, 4) + noise(x * .9, z * .5, 3) * .18; const k = Math.max(0, Math.min(1, (.78 - we) * 6)) * .84; mixTo([.72, .69, .6], k); } break; }
      case 'pave': { const S = 26, r = Math.floor(z / S), gx = x / S + (r & 1) * .5, c = Math.floor(gx), fx = Math.abs(gx - c - .5), fz = Math.abs(z / S - r - .5), id = h3(c, r, 5); mul(.8 + .3 * id); if (((c + r) % 5 + 5) % 5 === 0) { A[1] *= .84; A[2] *= .74; } mul(.72 + .5 * fbm(x * .06, z * .1, 1, 4)); mul(.9 + .2 * noise(x * .8, z * .5, 2)); if (fx > .465 || fz > .44) mul(.55); mixTo(DUST, .38 * Math.max(0, fbm(x * .02, z * .04, 8, 3) - .35) * 2.2 + .35 * Math.exp(-Math.abs(z) / 9)); break; }
      case 'plaster': { const f = fbm(x * .03 + s, y * .03, z * .03, 4), g = fbm(x * .3, y * .3, z * .3 + s, 3); mul(.8 + .3 * f + .12 * g); nn[0] += (noise(x * .35, y * .35, s) - .5) * .22 + (noise(x * 1.3, y * 1.3, s) - .5) * .16; nn[1] += (noise(x * .35, y * .35, s + 9) - .5) * .22 + (noise(x * 1.3, y * 1.3, s + 5) - .5) * .16;
        const st = noise(x * .22 + s, y * .012, 4) * noise(x * .06, y * .02, 7 + s), top = m.top || 260; mixTo([.11, .085, .065], Math.max(0, st - .33) * 1.0 * Math.min(1, Math.max(.25, 1 - (top - y) / 170)));
        const ch = fbm(x * .055 + s * 3, y * .055, 2, 5) + (y < 40 ? (40 - y) * .0035 : 0); if (m.chip && ch > m.chip) { mixTo([.46, .39, .31], .8); if (ch < m.chip + .013) mul(.68); } const ck = Math.abs(fbm(x * .018 + s, y * .018, 12, 4) - .5); if (ck < .0022) mul(.7); break; }
      case 'sheet': { const f = fbm(x * .04 + s, y * .02, 3, 4); mul(.82 + .34 * f); const pan = Math.floor((x + s * 13) / 58); mul(.93 + .14 * h3(pan, s, 2)); const ex = ((x + s * 13) / 58 - pan) * 58; if (ex < 1.1) mul(.6);
        const r = noise(x * .3, y * .03, s) * .5 + fbm(x * .05 + s, y * .05, 6, 4) * .7 + (y < 26 ? (26 - y) * .008 : 0), t = m.rust || .74; if (r > t) mixTo(RUST, Math.min(.85, (r - t) * 9)); else if (r > t - .035) mul(1.12); nn[0] += (noise(x * .1, y * .1, s) - .5) * .12; nn[1] += (noise(x * .1, y * .07, s + 3) - .5) * .2; const nx = ((x % 29) + 29) % 29, ny = ((y % 62) + 62) % 62; if (Math.hypot(nx - 14, ny - 30) < 1) mul(.45); break; }
      case 'roof': { const f = fbm(x * .03 + s, y * .06, z * .03, 4), pan = Math.floor(x / 46 + s); mul(.58 + .32 * h3(pan, s, 1) + .22 * f); A[2] *= 1.05; mixTo(RUST, Math.max(0, Math.min(.85, (fbm(x * .06, z * .012, s + 5, 4) - .52) * 3.4))); break; }
      case 'wood': { const g = noise(x * (m.v ? 1.4 : .05), y * (m.v ? .05 : 1.4), z * .9 + s), f = fbm(x * .1, y * .1, z * .1, 3); mul(.62 + .5 * g + .25 * f); break; }
      case 'concrete': { mul(.68 + .52 * fbm(x * .035 + s, y * .035, z * .035, 5)); mul(.93 + .14 * noise(x, y, z)); const st = noise(x * .3, y * .015, 4 + s); if (st > .7) mul(1 - (st - .7) * 1.2); break; }
      case 'cloth': { mul(.95 + .1 * noise(x * 1.1, y * 1.1, z * 1.1)); mul(.94 + .12 * fbm(x * .15, y * .15, z * .15, 3)); nn[0] += (noise(x * 1.5, y * 1.5, z * 1.5) - .5) * .08; nn[1] += (noise(x * 1.5, y * 1.5, z * 1.5 + 9) - .5) * .08; break; }
      case 'canvas': { mul(.74 + .24 * fbm(x * .06 + s, y * .06, z * .06, 4)); const st = fbm(x * .05, z * .05, s + 5, 4); if (st > .56) mixTo([.22, .17, .12], (st - .56) * 1.5); mul(.95 + .1 * noise(x * 2, y * 2, z * 2)); break; }
      case 'bark': { const f = noise(x * .5, y * .07, z * .5) * .6 + noise(x * 1.2, y * .2, z * 1.2) * .4; mul(.55 + .9 * f); nn[0] += (noise(x * .7, y * .12, z * .7) - .5) * 1.1; nn[2] += (noise(x * .7 + 9, y * .12, z * .7) - .5) * .6; break; }
      case 'skin': { mul(.94 + .12 * noise(x * .5, y * .5, z * .5)); break; }
      case 'leaf': break;
      case 'tex': { mul(.86 + .24 * fbm(x * .05 + s, y * .05, 3, 4)); break; }
      default: { mul(.88 + .22 * fbm(x * .08 + s, y * .08, z * .08, 3)); }
    }
    if (m.grime) { const h = y - (m.base || 0), k = m.grime * (Math.exp(-Math.max(0, h) / 13) * (.5 + .9 * noise(x * .07, y * .12, 3))); mixTo(DUST, Math.min(.85, k)); }
    return m; }

  const sun = E.sun, L0 = E.dir, sky = (x, y, z, o) => { const k = Math.max(0, y), r = E.sky; for (let q = 0; q < 3; q++) { let v = y > 0 ? r[1][q] + (r[0][q] - r[1][q]) * Math.sqrt(k) : r[2][q]; if (E.glow) v += E.glow[q] * Math.pow(Math.max(0, x * .85 + z * .2 + .35 * (1 - k)), 3); o[q] = v; } };
  // things mirrored in glass: sky above, a street on the other side below
  const mirror = (x, y, z, o, px) => { if (y > .12) { sky(x, y, z, o); const c = fbm(x * 3 + px * .004, y * 6, 2, 3); if (c > .5) for (let q = 0; q < 3; q++) o[q] *= 1 + (c - .5) * 1.4; } else { const b = h3(Math.floor(px * .02 + x * 6), 3, 1), t = -.06 + b * .15; if (y > t) sky(x, .1, z, o); else for (let q = 0; q < 3; q++) o[q] = E.sky[1][q] * (.16 + .22 * b) * (1 + .3 * noise(px * .1 + x * 30, y * 30, 1)); } };
  let rs = 1; const R = () => { rs = rs + 0x6D2B79F5 | 0; let t = Math.imul(rs ^ rs >>> 15, 1 | rs); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
  const D = [0, 0, 0], S = [0, 0, 0], T = [0, 0, 0], O = [0, 0, 0];
  const pool = {}; for (const l of lights) for (let b = Math.floor((l.x - l.reach) / 100); b <= Math.floor((l.x + l.reach) / 100); b++) (pool[b] = pool[b] || []).push(l);
  function lamps(x, y, z, nx, ny, nz, t, out, all) { const P = pool[Math.floor(x / 100)]; if (!P) return; for (const l of P) { const g = E.lamps ? 1 : l.day; if (!g || (!all && P.length > 2 && R() > .5)) continue; const u = l.x + (R() - .5) * 2 * l.r - x, v = l.y + (R() - .5) * 2 * l.r - y, w = l.z + (R() - .5) * 2 * l.r - z, d2 = u * u + v * v + w * w, d = Math.sqrt(d2); if (d > l.reach) continue; let c = (u * nx + v * ny + w * nz) / d; c = c > 0 ? c : -c * t; if (l.down) c *= Math.pow(Math.max(0, v / d), l.down); if (c < .01) continue;
      const f = c * g * (E.lampGain || 1) * Math.pow(1 - d / l.reach, 1.5) / (d2 + 400) * 400 * (!all && P.length > 2 ? 2 : 1); if (f < .002) continue; const s = shade(x + nx * .1, y + ny * .1, z + nz * .1, u / d, v / d, w / d, d - 1); if (s) for (let q = 0; q < 3; q++) out[q] += l.col[q] * f * s; } }
  const face = (i, dx, dy, dz) => { const a = i * 9, w = 1 - hU - hV; let x = N[a] * w + N[a + 3] * hU + N[a + 6] * hV, y = N[a + 1] * w + N[a + 4] * hU + N[a + 7] * hV, z = N[a + 2] * w + N[a + 5] * hU + N[a + 8] * hV; const l = 1 / (Math.sqrt(x * x + y * y + z * z) || 1); const s = x * dx + y * dy + z * dz > 0 ? -l : l; nn[0] = x * s; nn[1] = y * s; nn[2] = z * s; };
  const unit = () => { const l = 1 / (Math.hypot(nn[0], nn[1], nn[2]) || 1); nn[0] *= l; nn[1] *= l; nn[2] *= l; };

  /* One rectangle of pixels. Colour of the surface, direct light and soft light are kept apart, so the soft light can be smoothed later. */
  return function run(X0, Y0, W, H, spp, out) {
    const dl = 1 / Math.hypot(1, K), dy = -K * dl, dz = -dl, g1 = Math.ceil(Math.sqrt(spp)), inv = 1 / spp;
    for (let py = 0; py < H; py++) for (let px = 0; px < W; px++) { let al = 0, r0 = 0, r1 = 0, r2 = 0, d0 = 0, d1 = 0, d2 = 0, i0 = 0, i1 = 0, i2 = 0, e0 = 0, e1 = 0, e2 = 0, n0 = 0, n1 = 0, n2 = 0, zz = 0;
      const GX = X0 + px, GY = Y0 + py; rs = Math.imul(GX, 73856093) ^ Math.imul(GY, 19349663) | 0; const jx = R(), jy = R();
      for (let s = 0; s < spp; s++) { const sx = (GX + ((s % g1) + R()) / g1) / SCALE, sy = (GY + (Math.floor(s / g1) + R()) / g1 % 1) / SCALE; let ox = sx, oy = GROUND - sy + 900 * K, oz = 900, tl = 4000, i, m, x, y, z, ga = 1, gl = 0;
        for (let k = 0; k < 6; k++) { i = hit(ox, oy, oz, 0, dy, dz, tl); if (i < 0) break; x = ox; y = oy + dy * hT; z = oz + dz * hT; m = mats[M[i]]; if (m.kind !== 'glass') break;
          face(i, 0, dy, dz); nn[0] += (noise(x * .03, y * .03, 5) - .5) * .06; nn[1] += (noise(x * .03, y * .03, 9) - .5) * .06; unit(); const c = -(nn[1] * dy + nn[2] * dz), f = (m.refl || .09) + .6 * Math.pow(1 - c, 5); mirror(2 * c * nn[0], dy + 2 * c * nn[1], dz + 2 * c * nn[2], T, x); gl = 1; e0 += T[0] * f * ga; e1 += T[1] * f * ga; e2 += T[2] * f * ga; const du = m.dust ? m.dust * (.4 + fbm(x * .05, y * .05, 3, 3)) : 0; if (du) { e0 += du * .3 * E.sky[1][0] * ga; e1 += du * .28 * E.sky[1][1] * ga; e2 += du * .25 * E.sky[1][2] * ga; } ga *= (1 - f) * (1 - du) * (m.tint || 1); ox = x; oy = y + dy * .05; oz = z + dz * .05; }
        if (i < 0) { if (gl) al++; continue; } al++;
        face(i, 0, dy, dz); const gx = nn[0], gy = nn[1], gz = nn[2]; surf(i, x, y, z, 1); unit(); const a0 = A[0] * ga, a1 = A[1] * ga, a2 = A[2] * ga, tt = m.trans || 0, nx = nn[0], ny = nn[1], nz = nn[2];
        if (m.emit) { const v = E.lamps ? m.emit[1] : m.emit[0]; e0 += a0 * v; e1 += a1 * v; e2 += a2 * v; }
        if (m.glow && E.lamps) { const v = .7 + .5 * noise(x * .06, y * .06, 9); e0 += m.glow[0] * v; e1 += m.glow[1] * v; e2 += m.glow[2] * v; } r0 += a0; r1 += a1; r2 += a2; n0 += nx; n1 += ny; n2 += nz; zz += z;
        const bx = x + gx * .06, by = y + gy * .06, bz = z + gz * .06;
        // sun
        D[0] = D[1] = D[2] = 0; if (sun[0] > 0) { const q = E.soft, lx = L0[0] + (R() - .5) * q, ly = L0[1] + (R() - .5) * q, lz = L0[2] + (R() - .5) * q, ll = 1 / Math.sqrt(lx * lx + ly * ly + lz * lz), c = (nx * lx + ny * ly + nz * lz) * ll, wr = m.wrap || 0; let g = c > 0 ? (c + wr) / (1 + wr) : (wr && c > -wr ? (c + wr) / (1 + wr) : 0) + -c * tt;
          if (g > 0) { const v = shade(c >= 0 || !tt ? bx : x - gx * .06, c >= 0 || !tt ? by : y - gy * .06, c >= 0 || !tt ? bz : z - gz * .06, lx * ll, ly * ll, lz * ll, 3000); if (v) { D[0] = sun[0] * g * v; D[1] = sun[1] * g * v; D[2] = sun[2] * g * v; if (m.wrap && c < .35) { D[0] *= 1.12; D[2] *= .9; }
            if (m.spec) { const hx = lx * ll, hy = ly * ll - dy, hz = lz * ll - dz, hl = 1 / Math.sqrt(hx * hx + hy * hy + hz * hz), sp = Math.pow(Math.max(0, (nx * hx + ny * hy + nz * hz) * hl), m.gloss || 30) * m.spec * v * ga; e0 += sp * sun[0]; e1 += sp * sun[1]; e2 += sp * sun[2]; } } } }
        lamps(bx, by, bz, nx, ny, nz, tt, D, 1); d0 += a0 * D[0]; d1 += a1 * D[1]; d2 += a2 * D[2];
        if (m.sheen) { const c = -(ny * dy + nz * dz), f = m.sheen * (.35 + .65 * Math.pow(1 - Math.max(0, c), 3)) * ga; mirror(2 * c * nx, dy + 2 * c * ny, dz + 2 * c * nz, T, x); e0 += T[0] * f; e1 += T[1] * f; e2 += T[2] * f; }
        // one bounce
        { const u1 = ((s % g1) + R()) / g1, u2 = (Math.floor(s / g1) / g1 + jy + R() / g1) % 1, r = Math.sqrt(u1), ph = u2 * 6.2831853, sg = nz >= 0 ? 1 : -1, qa = -1 / (sg + nz), qb = nx * ny * qa; const cx = Math.cos(ph) * r, cy = Math.sin(ph) * r, cz = Math.sqrt(1 - u1); let vx = cx * (1 + sg * nx * nx * qa) + cy * qb + cz * nx, vy = cx * sg * qb + cy * (sg + ny * ny * qa) + cz * ny, vz = -cx * sg * nx - cy * ny + cz * nz, back = tt && R() < tt * .5; if (back) { vx = -vx; vy = -vy; vz = -vz; }
          const j = hit(back ? x - gx * .06 : bx, back ? y - gy * .06 : by, back ? z - gz * .06 : bz, vx, vy, vz, 700); if (j < 0) sky(vx, vy, vz, S); else { const X = (back ? x : bx) + vx * hT, Y = (back ? y : by) + vy * hT, Z = (back ? z : bz) + vz * hT; face(j, vx, vy, vz); const mm = surf(j, X, Y, Z, 0), b0 = A[0], b1 = A[1], b2 = A[2]; if (mm.kind === 'glass') sky(vx, Math.abs(vy) + .1, vz, S), S[0] *= .5, S[1] *= .5, S[2] *= .5; else {
              O[0] = O[1] = O[2] = 0; const f1 = Z < -1 && Y < 330 ? E.inner : E.amb, up = .55 + .45 * nn[1]; O[0] += E.sky[1][0] * f1 * up; O[1] += E.sky[1][1] * f1 * up; O[2] += E.sky[1][2] * f1 * up; let c = nn[0] * L0[0] + nn[1] * L0[1] + nn[2] * L0[2]; if (c < 0) c = -c * (mm.trans || 0); if (c > 0 && sun[0]) { const v = shade(X + nn[0] * .1, Y + nn[1] * .1, Z + nn[2] * .1, L0[0], L0[1], L0[2], 3000); O[0] += sun[0] * c * v; O[1] += sun[1] * c * v; O[2] += sun[2] * c * v; }
              lamps(X, Y, Z, nn[0], nn[1], nn[2], 0, O, 0); const ev = mm.emit ? (E.lamps ? mm.emit[1] : mm.emit[0]) : 0; for (let q = 0; q < 3; q++) S[q] = Math.min(6, (q ? q > 1 ? b2 : b1 : b0) * (O[q] + ev)); } }
          i0 += S[0]; i1 += S[1]; i2 += S[2]; } }
      const o = (py * W + px) * 16, k = al ? 1 / al : 0; out[o] = al * inv; out[o + 1] = r0 * k; out[o + 2] = r1 * k; out[o + 3] = r2 * k; out[o + 4] = d0 * k; out[o + 5] = d1 * k; out[o + 6] = d2 * k; out[o + 7] = i0 * k; out[o + 8] = i1 * k; out[o + 9] = i2 * k; out[o + 10] = e0 * k; out[o + 11] = e1 * k; out[o + 12] = e2 * k; out[o + 13] = zz * k; out[o + 14] = Math.atan2(n0, n2); out[o + 15] = n1 * k; }
  };
}
if (!isMainThread && workerData && workerData.trace) { const run = tracer(workerData.scene); parentPort.on('message', j => { const o = new Float32Array(j.W * j.H * 16); run(j.X, j.Y, j.W, j.H, j.spp, o); parentPort.postMessage({ id: j.id, o }, [o.buffer]); }); }
module.exports = { pack, tracer, K, GROUND, SCALE };
