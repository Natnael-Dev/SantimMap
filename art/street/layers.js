/* What each layer is, and how far it sinks into the air. */
const near = require('./street.js'), back = require('./blocks.js'); const lin = (a, b, v) => Math.max(0, Math.min(1, (v - a) / (b - a)));
const halos = (g, [X, Y], S) => g.halos.map(([x, y]) => [x * S - X, (472 - y) * S - Y, 120 * S, .62, '255,226,160']);
const DAYH = [.80, .885, .94], DUSKH = [.80, .58, .62];
module.exports = { halos,
  near: { w: 800, build: near.near, dev: () => ({}) },
  mid: { w: 800, build: (g, a, b) => { g.mat('pier', { kind: 'concrete', seed: 4 }); g.mat('shed', { kind: 'sheet', seed: 9, rust: .66 }); back.mid(g, a, b); }, dev: m => ({ sat: 1, haze: (z, y) => [...(m === 'day' ? DAYH : DUSKH), m === 'day' ? (z > 60 ? .13 : .28) + .10 * lin(330, 470, y) : (z > 60 ? .10 : .20) + .06 * lin(330, 470, y)] }) },
  far: { w: 800, build: back.far, light: () => ({}), dev: m => ({ sat: .95, haze: (z, y) => { const k = lin(-1450, -150, z); return m === 'day' ? [.70 + .06 * k, .83 + .02 * k, .91 - .02 * k, .74 - .28 * k + .10 * lin(330, 480, y)] : [.76, .54, .62, .60 - .28 * k + .08 * lin(330, 480, y)]; } }) },
  train: { build: back.train, dev: m => ({ sat: 1, haze: () => [...(m === 'day' ? DAYH : DUSKH), .10] }) } };
