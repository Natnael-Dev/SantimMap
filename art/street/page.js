/* The browser half: paints the boards, and packs finished pictures as WebP. */
const fs = require('fs'), path = require('path'); const root = path.join(__dirname, '../..');
let chromium; try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('/opt/node-tools/node_modules/playwright')); }
async function open() { const b = await chromium.launch(), p = await b.newPage(); await p.addScriptTag({ path: path.join(__dirname, 'boards.js') });
  const f = q => fs.readFileSync(path.join(root, q)).toString('base64');
  return { page: p, close: () => b.close(), async boards() { const l = await p.evaluate(x => window.boards(x), { Eth: f('assets/fonts/Ethiopic-700.ttf'), Agb: f('site/fonts/agbalumo.woff2') }), tex = [], ids = {}; for (const t of l) { const d = Buffer.from(t.d, 'base64'), s = new Uint8Array(new SharedArrayBuffer(d.length)); s.set(d); ids[t.n] = tex.length; tex.push({ w: t.w, h: t.h, d: s }); } return { tex, ids }; },
    async webp(px, w, h, q, halos = []) { const s = await p.evaluate(async ({ d, w, h, q, halos }) => { const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d'), b = atob(d), i = g.createImageData(w, h); for (let k = 0; k < b.length; k++) i.data[k] = b.charCodeAt(k); g.putImageData(i, 0, 0);
      for (const [x, y, r, a, col] of halos) { const k = g.createRadialGradient(x, y, 0, x, y, r); k.addColorStop(0, `rgba(${col},${a})`); k.addColorStop(.12, `rgba(${col},${a * .55})`); k.addColorStop(.4, `rgba(${col},${a * .16})`); k.addColorStop(1, `rgba(${col},0)`); g.fillStyle = k; g.fillRect(x - r, y - r, r * 2, r * 2); }
      return c.toDataURL('image/webp', q).split(',')[1]; }, { d: Buffer.from(px.buffer, px.byteOffset, px.length).toString('base64'), w, h, q, halos }); return Buffer.from(s, 'base64'); } }; }
module.exports = { open };
