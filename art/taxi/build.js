// Renders the taxi artwork: node art/taxi/build.js   (needs playwright with chromium)
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const out = path.resolve(__dirname, '../../site/img/taxi');
const src = ['lib.js', 'people.js', 'cast.js', 'cargo.js', 'shell.js', 'compose.js'].map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n');
(async () => {
  const b = await chromium.launch(); fs.mkdirSync(out, { recursive: true });
  const run = async js => { const p = await b.newPage(); try { return await p.evaluate(`(async()=>{${src}\n${js}})()`); } finally { await p.close(); } };
  const enc = `const W=(c,q)=>c.toDataURL('image/webp',q);`;
  const put = (n, d) => { const buf = Buffer.from(d.split(',')[1], 'base64'); fs.writeFileSync(path.join(out, n), buf); console.log(n, buf.length); return buf.length; };
  let total = 0;
  for (const [dusk, body, arm] of [[0, 'body.webp', 'arm.webp'], [1, 'body-dusk.webp', 'arm-dusk.webp']]) {
    const r = await run(enc + `const r=await renderBody(${dusk},4);return [W(down(r.body,1280,800),.92),W(down(r.arm,1280,800),.92)];`);
    total += put(body, r[0]) + put(arm, r[1]);
  }
  const r = await run(enc + `const u=await raster(underSVG(),2);return {u:W(u,.8),w:W(down(wheel(),200,200),.88),m:{...META,armPivot:META_ARM()}};`);
  total += put('under.webp', r.u) + put('wheel.webp', r.w);
  const m = r.m, rect = ([x, y, w, h]) => ({ x, y, w, h });
  fs.writeFileSync(path.join(__dirname, 'meta.json'), JSON.stringify({
    units: { width: 640, height: 400, pxPerUnit: 2, groundY: m.ground },
    wheel: { radius: m.wheel.r, rear: m.wheel.rear, front: m.wheel.front, note: 'wheel.webp is square; draw it 2 x radius wide, centred on these points' },
    sign: { outer: rect(m.sign.outer), display: rect(m.sign.display), background: '#0c0b12' },
    arm: { pivot: m.armPivot, safeRotationDeg: [-7, 7] },
    headlight: m.headlight, sideMarker: [566, 287], tailLamp: m.tail,
    order: ['under', 'wheel rear', 'wheel front', 'body', 'arm'],
  }, null, 2) + '\n');
  console.log('total', total); await b.close();
})().catch(e => { console.error(e); process.exit(1); });
