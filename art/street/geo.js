/* A small modelling kit: boxes, tubes, sheets and meshes, collected into flat arrays. Units are street units (x right, y up, z towards the viewer). */
const hex = h => typeof h !== 'string' ? h : [1, 3, 5].map(i => Math.pow(parseInt(h.slice(i, i + 2), 16) / 255, 2.2));
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], add = (a, b, k = 1) => [a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], len = a => Math.hypot(a[0], a[1], a[2]);
const norm = a => { const l = len(a) || 1; return [a[0] / l, a[1] / l, a[2] / l]; }, lerp = (a, b, k) => [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k];
const basis = d => { const n = norm(d), a = norm(cross(Math.abs(n[1]) < .9 ? [0, 1, 0] : [1, 0, 0], n)); return [a, cross(n, a), n]; };
class Geo {
  constructor() { this.n = 0; this.cap = 1 << 16; this.P = new Float32Array(this.cap * 9); this.N = new Float32Array(this.cap * 9); this.C = new Uint8Array(this.cap * 9); this.U = new Float32Array(this.cap * 6); this.M = new Uint16Array(this.cap); this.mats = []; this.ids = {}; this.lights = []; this.halos = []; this.st = []; this.t = null; }
  mat(name, spec) { this.ids[name] = this.mats.length; this.mats.push(spec); return name; }
  // move/turn everything drawn inside f: position, turn about y, tilt about z, lean about x, size
  at(x, y, z, o, f) { const t = this.t, { ry = 0, rz = 0, rx = 0, s = 1 } = o, cy = Math.cos(ry), sy = Math.sin(ry), cz = Math.cos(rz), sz = Math.sin(rz), cx = Math.cos(rx), sx = Math.sin(rx);
    const sc = Array.isArray(s) ? s : [s, s, s];
    const R = v => { let [a, b, c] = v; [b, c] = [b * cx - c * sx, b * sx + c * cx]; [a, b] = [a * cz - b * sz, a * sz + b * cz]; [a, c] = [a * cy + c * sy, -a * sy + c * cy]; return [a, b, c]; };
    this.t = { p: v => { const q = R([v[0] * sc[0], v[1] * sc[1], v[2] * sc[2]]); const w = [q[0] + x, q[1] + y, q[2] + z]; return t ? t.p(w) : w; }, n: v => { const q = norm(R([v[0] / sc[0], v[1] / sc[1], v[2] / sc[2]])); return t ? t.n(q) : q; } };
    f(); this.t = t; }
  grow() { this.cap *= 2; for (const k of ['P', 'N', 'C', 'U', 'M']) { const o = this[k], a = new o.constructor(o.length * 2); a.set(o); this[k] = a; } }
  tri(a, b, c, na, nb, nc, ca, cb, cc, m, ua, ub, uc) {
    if (this.n === this.cap) this.grow(); const i = this.n++, T = this.t; if (T) { a = T.p(a); b = T.p(b); c = T.p(c); if (na) { na = T.n(na); nb = T.n(nb); nc = T.n(nc); } }
    if (!na) na = nb = nc = norm(cross(sub(b, a), sub(c, a)));
    const { P, N, C, U } = this, k = i * 9; P[k] = a[0]; P[k + 1] = a[1]; P[k + 2] = a[2]; P[k + 3] = b[0]; P[k + 4] = b[1]; P[k + 5] = b[2]; P[k + 6] = c[0]; P[k + 7] = c[1]; P[k + 8] = c[2];
    N[k] = na[0]; N[k + 1] = na[1]; N[k + 2] = na[2]; N[k + 3] = nb[0]; N[k + 4] = nb[1]; N[k + 5] = nb[2]; N[k + 6] = nc[0]; N[k + 7] = nc[1]; N[k + 8] = nc[2];
    for (let q = 0; q < 3; q++) { C[k + q] = Math.sqrt(Math.max(0, Math.min(1, ca[q]))) * 255; C[k + 3 + q] = Math.sqrt(Math.max(0, Math.min(1, cb[q]))) * 255; C[k + 6 + q] = Math.sqrt(Math.max(0, Math.min(1, cc[q]))) * 255; }
    if (ua) { const j = i * 6; U[j] = ua[0]; U[j + 1] = ua[1]; U[j + 2] = ub[0]; U[j + 3] = ub[1]; U[j + 4] = uc[0]; U[j + 5] = uc[1]; }
    const id = this.ids[m]; if (id === undefined) throw Error('no material ' + m); this.M[i] = id; }
  quad(a, b, c, d, col, m, uv) { col = hex(col); const n = this.t ? null : norm(cross(sub(b, a), sub(c, a))); const [p, q, r, s] = uv === 1 ? [[0, 0], [1, 0], [1, 1], [0, 1]] : uv || [];
    this.tri(a, b, c, n, n, n, col, col, col, m, p, q, r); this.tri(a, c, d, n, n, n, col, col, col, m, p, r, s); }
  box(x0, y0, z0, x1, y1, z1, col, m = 'paint', b = 0) { // b: bevel
    if (x0 > x1) [x0, x1] = [x1, x0]; if (y0 > y1) [y0, y1] = [y1, y0]; if (z0 > z1) [z0, z1] = [z1, z0]; col = hex(col);
    const q = (a, bb, c, d) => this.quad(a, bb, c, d, col, m), X0 = x0 + b, X1 = x1 - b, Y0 = y0 + b, Y1 = y1 - b, Z0 = z0 + b, Z1 = z1 - b;
    q([X0, Y0, z1], [X1, Y0, z1], [X1, Y1, z1], [X0, Y1, z1]); q([X1, Y0, z0], [X0, Y0, z0], [X0, Y1, z0], [X1, Y1, z0]);
    q([x1, Y0, Z1], [x1, Y0, Z0], [x1, Y1, Z0], [x1, Y1, Z1]); q([x0, Y0, Z0], [x0, Y0, Z1], [x0, Y1, Z1], [x0, Y1, Z0]);
    q([X0, y1, Z1], [X1, y1, Z1], [X1, y1, Z0], [X0, y1, Z0]); q([X0, y0, Z0], [X1, y0, Z0], [X1, y0, Z1], [X0, y0, Z1]);
    if (b) { q([X1, Y0, z1], [x1, Y0, Z1], [x1, Y1, Z1], [X1, Y1, z1]); q([x0, Y0, Z1], [X0, Y0, z1], [X0, Y1, z1], [x0, Y1, Z1]); q([X0, Y1, z1], [X1, Y1, z1], [X1, y1, Z1], [X0, y1, Z1]); q([X0, y0, Z1], [X1, y0, Z1], [X1, Y0, z1], [X0, Y0, z1]); q([x1, Y1, Z1], [x1, Y1, Z0], [X1, y1, Z0], [X1, y1, Z1]); q([x0, Y1, Z0], [x0, Y1, Z1], [X0, y1, Z1], [X0, y1, Z0]); } }
  grid(f, nu, nv, col, m, uv) { // a smooth sheet; f(u,v) gives a point, col may be a function too
    const P = [], C = [], cf = typeof col === 'function' ? col : (c => () => c)(hex(col)); for (let j = 0; j <= nv; j++) for (let i = 0; i <= nu; i++) { P.push(f(i / nu, j / nv)); C.push(cf(i / nu, j / nv)); }
    const at = (i, j) => P[Math.max(0, Math.min(nv, j)) * (nu + 1) + Math.max(0, Math.min(nu, i))], N = []; for (let j = 0; j <= nv; j++) for (let i = 0; i <= nu; i++) N.push(norm(cross(sub(at(i + 1, j), at(i - 1, j)), sub(at(i, j + 1), at(i, j - 1)))));
    for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) { const a = j * (nu + 1) + i, b = a + 1, c = b + nu + 1, d = a + nu + 1, U = k => [(k % (nu + 1)) / nu, Math.floor(k / (nu + 1)) / nv];
      this.tri(P[a], P[b], P[c], N[a], N[b], N[c], C[a], C[b], C[c], m, U(a), U(b), U(c)); this.tri(P[a], P[c], P[d], N[a], N[c], N[d], C[a], C[c], C[d], m, U(a), U(c), U(d)); } }
  tube(pts, rad, col, m = 'paint', n = 8, caps = true) { // through a list of points, with a radius for each
    const cf = typeof col === 'function' ? col : (c => () => c)(hex(col)), rr = i => Array.isArray(rad) ? rad[i] : rad; let B = basis(sub(pts[1], pts[0])); const R = [];
    pts.forEach((p, i) => { const d = norm(sub(pts[Math.min(pts.length - 1, i + 1)], pts[Math.max(0, i - 1)])); let a = sub(B[0], [0, 1, 2].map(q => d[q] * (B[0][0] * d[0] + B[0][1] * d[1] + B[0][2] * d[2]))); a = norm(a); B = [a, cross(d, a), d]; R.push([...Array(n)].map((_, k) => { const w = k / n * Math.PI * 2, nn = [0, 1, 2].map(q => B[0][q] * Math.cos(w) + B[1][q] * Math.sin(w)); return [add(p, nn, rr(i)), nn]; })); });
    for (let i = 0; i + 1 < pts.length; i++) for (let k = 0; k < n; k++) { const l = (k + 1) % n, [a, na] = R[i][k], [b, nb] = R[i][l], [c, nc] = R[i + 1][l], [d, nd] = R[i + 1][k], c0 = cf(i / (pts.length - 1)), c1 = cf((i + 1) / (pts.length - 1)), u = [i, k / n], v = [i, (k + 1) / n], w = [i + 1, (k + 1) / n], x = [i + 1, k / n];
      this.tri(a, b, c, na, nb, nc, c0, c0, c1, m, u, v, w); this.tri(a, c, d, na, nc, nd, c0, c1, c1, m, u, w, x); }
    if (caps) for (const [i, s] of [[0, -1], [pts.length - 1, 1]]) { const c = pts[i], q = cf(i ? 1 : 0); for (let k = 0; k < n; k++) { const a = R[i][k][0], b = R[i][(k + 1) % n][0]; s > 0 ? this.tri(c, a, b, 0, 0, 0, q, q, q, m) : this.tri(c, b, a, 0, 0, 0, q, q, q, m); } } }
  ball(x, y, z, rx, ry, rz, col, m = 'paint', n = 10) { const f = (u, v) => { const a = u * Math.PI * 2, b = (v - .5) * Math.PI; return [Math.cos(b) * Math.sin(a), Math.sin(b), Math.cos(b) * Math.cos(a)]; }, cc = hex(col), nn = q => norm([q[0] / rx, q[1] / ry, q[2] / rz]), pp = q => [x + q[0] * rx, y + q[1] * ry, z + q[2] * rz], k = Math.max(4, n >> 1);
    for (let j = 0; j < k; j++) for (let i = 0; i < n; i++) { const a = f(i / n, j / k), b = f((i + 1) / n, j / k), c = f((i + 1) / n, (j + 1) / k), d = f(i / n, (j + 1) / k); if (j) this.tri(pp(a), pp(b), pp(c), nn(a), nn(b), nn(c), cc, cc, cc, m); if (j < k - 1) this.tri(pp(a), pp(c), pp(d), nn(a), nn(c), nn(d), cc, cc, cc, m); } }
  lathe(x, y, z, prof, col, m = 'paint', n = 16) { const cf = typeof col === 'function' ? col : (c => () => c)(hex(col)); this.grid((u, v) => { const k = v * (prof.length - 1), i = Math.min(prof.length - 2, Math.floor(k)), q = k - i, r = prof[i][0] + (prof[i + 1][0] - prof[i][0]) * q, h = prof[i][1] + (prof[i + 1][1] - prof[i][1]) * q, a = u * Math.PI * 2; return [x + Math.sin(a) * r, y + h, z + Math.cos(a) * r]; }, n, (prof.length - 1) * 2, (u, v) => cf(v, u), m); }
  // corrugated sheet in the x-y plane, facing the viewer
  corr(x0, y0, x1, y1, z, col, m = 'sheet', pitch = 7, depth = 1.6) { const n = Math.max(6, Math.round((x1 - x0) / pitch * 6)); col = hex(col); const w = 2 * Math.PI / pitch; let pa, pn;
    for (let i = 0; i <= n; i++) { const x = x0 + (x1 - x0) * i / n, zz = z + Math.cos(x * w) * depth, nn = norm([Math.sin(x * w) * depth * w, 0, 1]); if (i) { const a = [pa[0], y0, pa[1]], b = [x, y0, zz], c = [x, y1, zz], d = [pa[0], y1, pa[1]]; this.tri(a, b, c, pn, nn, nn, col, col, col, m); this.tri(a, c, d, pn, nn, pn, col, col, col, m); } pa = [x, zz]; pn = nn; } }
  light(x, y, z, col, o = {}) { this.lights.push({ x, y, z, col, r: o.r || 4, reach: o.reach || 260, day: o.day === undefined ? .15 : o.day, down: o.down || 0 }); }
}
module.exports = { Geo, hex, sub, add, cross, norm, len, lerp, basis };
