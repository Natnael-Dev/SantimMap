// Body shell, rack, sign: drawn as SVG "maps" (albedo, height, gloss, flat, wear, shadow) and relit by a shader.
const W0 = 640, H0 = 400;
const META = { frame: [640, 400], scale: 2, ground: 372, wheel: { r: 37, rear: [196, 335], front: [500, 335] }, sign: { outer: [200, 56, 330, 104], display: [212, 68, 306, 80] }, headlight: [593, 283], tail: [48, 284] };
const WR = META.wheel.rear, WF = META.wheel.front;

const P = {
  body: 'M54,344 L46.5,331 L44.5,302 L45,262 L47,240 L54.5,196 Q59,175 78,169.5 Q130,165.6 210,165 L470,165.6 Q513,166.6 529,174 L584,238.5 Q592.5,247 594,262 L596.4,300 L597,332 L590,344.5 Z',
  quarter: 'M71,189.5 L222,188.6 Q227,188.6 227,194 L227,236 Q227,241.5 222,241.5 L66,242 Q59.6,242 60.4,236 L64.6,195 Q65.4,189.6 71,189.5 Z',
  door: 'M236,177.5 L338,177.2 Q341.4,177.2 341.4,181 L341.4,331 Q341.4,336 337,336 L240,336.4 Q232.4,336.4 232.2,329 L231.6,182 Q231.6,177.5 236,177.5 Z',
  doorWin: 'M251,188.4 L326,188.2 Q332,188.2 332,194 L332,235.6 Q332,241.4 326,241.4 L250,241.6 Q244,241.6 244,235.6 L244.4,194.6 Q244.6,188.4 251,188.4 Z',
  hole: 'M338,180 L424,179.6 Q430,179.6 430,186 L430,330 Q430,335.5 425,335.5 L338,336 Z',
  frontWin: 'M445,188.4 L515,188.4 Q520.5,188.4 524,192 L568.5,235.4 Q572.4,240.6 566,241 L549,241 Q541,241 534,238 Q527,235.4 520,235.4 L444,235.6 Q438.6,235.6 438.6,230 L438.8,194.6 Q439,188.4 445,188.4 Z',
};
const HOLES = P.quarter + P.doorWin + P.hole + P.frontWin;
const archD = (c, r) => `M${c[0] - r},346 L${c[0] - r},${c[1]} A${r},${r} 0 0 1 ${c[0] + r},${c[1]} L${c[0] + r},346 Z`;

function rnd(seed) { let s = seed; return () => (s = (s * 16807) % 2147483647) / 2147483647; }
const svg = (body, defs = '') => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 400" width="640" height="400"><defs>
<filter id="b05"><feGaussianBlur stdDeviation=".5"/></filter><filter id="b1" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="1"/></filter><filter id="b2" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="2.2"/></filter><filter id="b5" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="5"/></filter><filter id="b9" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="9"/></filter>${defs}</defs>${body}</svg>`;
function raster(s, S) { return new Promise((ok, no) => { const i = new Image(); i.onload = () => { const c = document.createElement('canvas'); c.width = W0 * S; c.height = H0 * S; c.getContext('2d').drawImage(i, 0, 0, c.width, c.height); ok(c); }; i.onerror = () => no(new Error('svg ' + s.slice(0, 300))); i.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(s.replace('width="640" height="400"', `width="${W0 * S}" height="${H0 * S}"`)); }); }

const g = v => { const k = Math.round(v * 255); return `rgb(${k},${k},${k})`; };
const L = (d, stroke, w, extra = '') => `<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${extra}/>`;
const fillP = (d, f, extra = '') => `<path d="${d}" fill="${f}" ${extra}/>`;
const R = (x, y, w, h, r, f, extra = '') => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="${f}" ${extra}/>`;

function bodyMaps() {
  const A = [], H = [], G = [], Fl = [], W = [], Sh = [], r = rnd(77);
  const white = '#e3e2dc', blue = '#0a4a82', bk = '#17181a';
  const clip = `<clipPath id="cb"><path d="${P.body}"/></clipPath><clipPath id="cd"><path d="${P.door}"/></clipPath>`;
  // ---- albedo
  A.push(`<g clip-path="url(#cb)">`, R(0, 150, 640, 220, 0, white), R(0, 248, 640, 120, 0, blue),
    R(232, 248, 110, 90, 0, '#0d518a'), R(431, 248, 150, 100, 0, '#0a477c'), R(0, 247.4, 640, .9, 0, '#123e78', 'opacity=".55"'), R(0, 337, 640, 9, 0, '#1b2f49'),
    L('M62,181 Q68,173.6 84,172.6 L506,171.6 Q519,172.4 527,179', '#a8322a', 1.5, 'stroke-dasharray="58 1.5 130 5 90 2 60 14 80 1"'), '</g>');
  // windscreen edge, wiper
  A.push(fillP('M522.5,171 L530.5,174.6 L588,241.5 L580,241 Z', '#0c1218'), L('M583,239 L572,227', '#101113', 1.2));
  Fl.push(fillP('M522.5,171 L530.5,174.6 L588,241.5 L580,241 Z', '#fff')); A.push(L('M527.5,174 L584.6,240', '#5d7284', 1, 'opacity=".8"'));
  // front lamp cluster
  A.push(fillP('M582,263 L595,263 L597.4,298 L583,298 Z', '#121315'), fillP('M584.6,265 L594.4,265 L595.4,277 L584.6,277 Z', '#d8690f'), fillP('M584.6,278.4 L595.6,278.4 L596.6,296 L584.6,296 Z', '#8e979d'), fillP('M586,280 L590,280 L590.4,294.6 L586,294.6 Z', '#e4e9ea'), L('M591.6,280 V295 M593.4,280 V295 M595.2,280 L595.6,295', '#5c656b', .5), L('M586.4,266 V276 M588.6,266 V276 M590.8,266 V276 M593,266 V276', '#a84d08', .5));
  // tail lamp
  A.push(fillP('M44.4,258 L55,258 L55,310 L44.6,310 Z', '#1c0f10'), fillP('M44.6,259.6 L53.6,259.6 L53.6,274 L44.4,274 Z', '#a5130f'), fillP('M44.4,275.2 L53.6,275.2 L53.6,288 L44.4,288 Z', '#c8640f'), fillP('M44.4,289.2 L53.6,289.2 L53.6,308 L44.5,308 Z', '#97110e'));
  // seals and glass rims
  for (const k of ['quarter', 'doorWin', 'frontWin']) A.push(L(P[k], '#101214', 4.8));
  A.push(L('M341.4,180 L424,179.6 Q430,179.6 430,186 L430,330', '#15171a', 3));
  // drip rail
  const drip = 'M56,193 Q61,179.4 79,178 L506,176.6 Q520,177.4 529,187.6 L577,241.4';
  A.push(L(drip, '#d2d1ca', 2.1));
  // mouldings
  const strip = (x, w, y = 299.5) => { A.push(R(x, y, w, 4.6, 1.4, '#26282b')); H.push(R(x, y, w, 4.6, 1.8, g(.72))); G.push(R(x, y, w, 4.6, 1, g(.25))); Sh.push(R(x, y + 4.4, w, 1.8, 0, g(.35), 'filter="url(#b05)"')); };
  // ---- height base (.5)
  H.push(R(0, 0, 640, 400, 0, g(.5)), R(232, 177, 110, 160, 3, g(.62)));
  strip(62, 82); strip(238, 60); strip(434, 24); strip(545, 35);
  A.push(R(299, 300, 37, 3.4, 0, '#8d8f8b', 'opacity=".55"')); // missing strip, primer line
  const gap = (d, w = 1.25, dark = .9) => { A.push(L(d, '#0a0d12', w, `opacity="${dark}"`)); H.push(L(d, g(.12), w * 1.25)); W.push(L(d, '#fff', 5, 'filter="url(#b1)" opacity=".55"')); };
  gap(P.door, 1.5);
  gap('M431.5,179 L431.5,291 Q432,304 441,309 L455,316', 1.4); // front door, rear edge bending ahead of the arch
  gap('M576.5,243 L578.6,262 L579.4,322', 1.2);
  gap('M543,320 L579,322', .9, .6);
  gap('M56.5,196 L56.5,258', .7, .45);
  gap('M60,250 L60,337', .8, .4);
  // character crease
  const cre = 'M57,256 L231,256 M234,256 L340,256 M433,256 L577,256';
  H.push(L(cre, g(.56), 1.2)); 
  const low = 'M57,318 L148,318 M236,318 L340,318 M545,318 L578,318'; H.push(L(low, g(.36), 1.6)); A.push(L(low, '#0f2c54', .8, 'opacity=".5"'));
  H.push(L(drip, g(.86), 2.2));
  Sh.push(L('M57,196 Q62,182.4 79,181 L506,179.6 Q519,180.4 527,189.6 L574,241', g(.55), 2.6, 'filter="url(#b05)"'));
  for (const k of ['quarter', 'doorWin', 'frontWin']) { H.push(L(P[k], g(.74), 4.6)); H.push(L(P[k], g(.3), 1.2)); G.push(L(P[k], g(.3), 5)); }
  // sliding door rail on the quarter panel
  A.push(R(64, 266.4, 167, 5, 1.6, '#0b0f15'), R(64, 266, 167, 1.1, .5, '#a9b1b5'), R(64, 270.9, 167, .8, .4, '#7d8890')); H.push(R(64, 266, 167, 5.6, 2, g(.18)), R(64, 265.6, 167, 1.3, .5, g(.75)));
  A.push(R(222, 265, 12, 8, 1.5, '#33373b')); H.push(R(222, 265, 12, 8, 1.5, g(.75)));
  // vent, fuel flap
  A.push(R(63, 249.8, 24, 12, 2, '#141619')); H.push(R(63, 249.8, 24, 12, 2, g(.35))); for (let i = 0; i < 5; i++) { A.push(R(65, 251.4 + i * 2.1, 20, .9, .4, '#3a3f44')); H.push(R(65, 251.2 + i * 2.1, 20, 1.1, .4, g(.7))); }
  gap('M100,276 h18 q3,0 3,3 v13 q0,3 -3,3 h-18 q-3,0 -3,-3 v-13 q0,-3 3,-3 z', .9); H.push(R(98, 277, 22, 17, 2.4, g(.545)));
  A.push(`<circle cx="117" cy="285.5" r="1.7" fill="#6d7376"/><circle cx="117" cy="285.5" r=".6" fill="#111"/>`);
  // handles
  const handle = (x, y, w) => { A.push(R(x - 1.6, y - 1.6, w + 3.2, 8.6, 2, '#0b2446')); H.push(R(x - 1.6, y - 1.6, w + 3.2, 8.6, 2, g(.26))); A.push(R(x, y, w, 4.2, 1.6, '#131416')); H.push(R(x, y, w, 4.2, 1.8, g(.92))); G.push(R(x, y, w, 4.2, 1.6, g(.55))); A.push(`<circle cx="${x + 3}" cy="${y + 12}" r="1.7" fill="#6d7376"/><circle cx="${x + 3}" cy="${y + 12}" r=".6" fill="#0b0c0d"/>`); H.push(`<circle cx="${x + 3}" cy="${y + 12}" r="1.8" fill="${g(.7)}"/>`); };
  handle(438, 260, 17); handle(318, 260, 17);
  // arches: raised lip
  for (const c of [WR, WF]) { const d = `M${c[0] - 44.6},345 L${c[0] - 44.6},${c[1]} A44.6,44.6 0 0 1 ${c[0] + 44.6},${c[1]} L${c[0] + 44.6},345`;
    H.push(L(d, g(.70), 5.2)); H.push(L(d.replace(/44\.6/g, '47.8'), g(.44), 1.2)); A.push(L(d.replace(/44\.6/g, '43'), '#0c1626', 1.4, 'opacity=".8"')); W.push(L(d, '#fff', 7, 'filter="url(#b1)" opacity=".8"')); }
  // bumpers
  const bf = 'M553,318 L596,315 Q604.6,315.4 605.4,322 L605.6,331 Q605,337.4 598,338 L556,338.6 Q551.6,338 551.6,334 L551.6,321 Z', br = 'M36.6,321 Q37,316.6 42,316.4 L84,317 L90,322 L90,334 Q89,337.6 85,337.6 L42,337.8 Q36.4,337 36,331 Z';
  for (const d of [bf, br]) { A.push(fillP(d, '#2a2c2f')); H.push(fillP(d, g(.8)), L(d, g(.62), 1.6)); G.push(fillP(d, g(.22))); Fl.push(fillP(d, g(0))); }
  A.push(L('M556,326.6 L603,325', '#111214', 1.3), L('M38,327 L88,327.4', '#111214', 1.3)); H.push(L('M556,326.6 L603,325', g(.45), 1.8), L('M38,327 L88,327.4', g(.45), 1.8));
  A.push(L('M590,318 L602,321', '#6f7170', 1, 'opacity=".7"'), L('M39,331 l9,2', '#75736d', .9, 'opacity=".7"'));
  // sill step below doorway
  A.push(R(341, 332.6, 90, 6.4, 1.4, '#34383c'), R(341, 332.4, 90, 1.3, .5, '#a7a9a6')); H.push(R(341, 332.6, 90, 6.4, 1.4, g(.8)));
  // mud flaps
  A.push(fillP('M150,339 L155,339 L154,357 L143,356 Z', '#141516'), fillP('M452,339 L457,339 L456,357 L446,356 Z', '#141516'));
  // side marker
  A.push(R(561, 284, 11, 5.6, 1.6, '#e07a16'), R(561, 284, 11, 1.6, .8, '#f2a44c')); H.push(R(560.4, 283.4, 12.2, 6.8, 2, g(.8))); G.push(R(561, 284, 11, 5.6, 1.6, g(1)));
  // mirror
  const mir = 'M573,214 Q580,212.6 582,217 L583,240 Q582.4,245.6 576,245.4 Q570.4,245 570.4,239 L570,219 Q570,214.8 573,214 Z';
  A.push(L('M562,240 L573,237 M563,238 L574,225', '#0e0f10', 3), fillP(mir, '#1b1d1f')); H.push(fillP(mir, g(.86)), L(mir, g(.6), 2)); Fl.push(fillP(mir, g(1))); G.push(fillP(mir, g(.35)));
  Sh.push(`<path d="${mir}" transform="translate(-13,14)" fill="${g(.45)}" filter="url(#b1)"/>`);
  // stickers on paint
  A.push(`<g transform="translate(536,270)"><circle r="8.4" fill="#e9e4d4"/><circle r="7" fill="#2f7d4a"/>${Array.from({ length: 12 }, (_, i) => `<path d="M0,-6.2 L1.1,-2.6 L-1.1,-2.6 Z" fill="#edc13c" transform="rotate(${i * 30})"/>`).join('')}<circle r="2.6" fill="#d7472c"/></g>`);
  A.push(`<g transform="translate(262,284) rotate(-3)" opacity=".92"><path d="M0,0 L30,-5 L27,0 L40,-1 L10,8 L14,3 Z" fill="#e9b52b"/><path d="M4,6 L36,2 L33,5 L16,9 Z" fill="#d95a25"/></g>`);
  // scuffs, chips, scratches
  for (let i = 0; i < 46; i++) { const x = 60 + r() * 520, y = 250 + r() * 82, l = 3 + r() * 20, a = (r() - .5) * 3; A.push(L(`M${x},${y} q${l / 2},${a} ${l},${a * .4}`, r() < .6 ? '#9db3cd' : '#11294b', .25 + r() * .5, `opacity="${(.2 + r() * .45).toFixed(2)}"`)); }
  for (let i = 0; i < 60; i++) { const e = r(); const x = e < .3 ? 232 + r() * 108 : e < .6 ? 431 + r() * 8 : 60 + r() * 520, y = e < .3 ? 322 + r() * 13 : e < .6 ? 250 + r() * 60 : 306 + r() * 34; A.push(`<ellipse cx="${x}" cy="${y}" rx="${.4 + r() * 1.5}" ry="${.3 + r() * .8}" fill="${['#b9bcb8', '#6d3a1d', '#8c5128', '#cdd2d4'][Math.floor(r() * 4)]}" opacity="${.5 + r() * .5}"/>`); }
  // wear + shadows
  W.push(R(40, 330, 560, 14, 0, '#fff', 'filter="url(#b2)" opacity=".75"'), L('M60,170 L525,170', '#fff', 2.5, 'filter="url(#b1)" opacity=".35"'), L('M250,243.5 L328,243.5 M66,244 L224,244 M442,238 L522,238', '#fff', 3, 'filter="url(#b1)" opacity=".4"'));
  Sh.push(R(224.5, 182, 8, 156, 0, g(.3), 'filter="url(#b1)"'), R(200, 164, 320, 4.5, 0, g(.35), 'filter="url(#b1)"'), R(56, 164, 146, 3.6, 0, g(.45), 'filter="url(#b1)"'));
  G.push(`<g>${fillP('M522.5,171 L530.5,174.6 L588,241.5 L580,241 Z', g(.25))}${R(583, 264, 15, 34, 0, g(1))}${R(44, 258, 10, 52, 0, g(1))}</g>`);
  const defs = clip + `<mask id="m"><rect width="640" height="400" fill="#fff"/><path d="${HOLES}" fill="#000"/><path d="${archD(WR, 42.6)}${archD(WF, 42.6)}" fill="#000"/><path d="${P.door}" fill="#fff"/><path d="${P.doorWin}" fill="#000"/><path d="${br}${bf}" fill="#fff"/><path d="M573,214 Q580,212.6 582,217 L583,240 Q582.4,245.6 576,245.4 Q570.4,245 570.4,239 L570,219 Q570,214.8 573,214 Z" fill="#fff"/><path d="M341,332.4 h90 v7 h-90 z" fill="#fff"/></mask>`;
  const over = rackBack();
  return { A: svg(`<g mask="url(#m)">${A.join('')}</g>${over.A}`, defs), H: svg(R(0, 0, 640, 400, 0, g(.5)) + H.join('') + over.H), G: svg(R(0, 0, 640, 400, 0, g(.62)) + G.join('') + over.G), F: svg(R(0, 0, 640, 400, 0, '#000') + Fl.join('') + over.F), W: svg(R(0, 0, 640, 400, 0, '#000') + W.join('')), S: svg(R(0, 0, 640, 400, 0, '#fff') + Sh.join('') + over.S) };
}

const tube = (o, d, w, col = '#2b2e31', gl = .4) => { o.A += L(d, col, w); o.H += L(d, g(.62), w) + L(d, g(.76), w * .62) + L(d, g(.86), w * .28); o.G += L(d, g(gl), w); o.F += L(d, '#fff', w + .5); };
const bolt = (o, x, y, r = 1.5) => { o.A += `<circle cx="${x}" cy="${y}" r="${r}" fill="#9a9d9d"/><path d="M${x - r * .6},${y} h${r * 1.2}" stroke="#333" stroke-width="${r * .3}"/>`; o.H += `<circle cx="${x}" cy="${y}" r="${r * 1.3}" fill="${g(.45)}"/><circle cx="${x}" cy="${y}" r="${r}" fill="${g(.95)}"/>`; o.G += `<circle cx="${x}" cy="${y}" r="${r}" fill="${g(.8)}"/>`; };
function rackBack() { const o = { A: '', H: '', G: '', F: '', S: '' }; tube(o, 'M52,143 L198,143', 1.8, '#1f2224'); for (const x of [70, 112, 154, 192]) tube(o, `M${x},143 V161`, 1.5, '#1f2224'); return o; }

function topMaps() {
  const o = { A: '', H: '', G: '', F: '', S: '' };
  // rack
  tube(o, 'M50,147 Q50,146 52,146 L196,146', 2.6, '#33373a'); tube(o, 'M49,161.4 L524,161.4', 3, '#33373a'); tube(o, 'M50.4,147 V161', 2.6, '#33373a');
  for (const x of [86, 122, 158, 194]) tube(o, `M${x},146 V161`, 2, '#33373a');
  tube(o, 'M524,161.4 Q529,162 530,167', 2.4, '#33373a');
  for (const x of [62, 140, 222, 300, 380, 460, 514]) { o.A += fillP(`M${x - 2.4},160 h4.8 l1.2,9 q0,1.6 -1.6,1.6 h-4 q-1.6,0 -1.6,-1.6 Z`, '#3b3f42'); o.H += fillP(`M${x - 2.4},160 h4.8 l1.2,9 q0,1.6 -1.6,1.6 h-4 q-1.6,0 -1.6,-1.6 Z`, g(.8)); o.F += R(x - 4, 159, 8, 12, 0, '#fff'); bolt(o, x, 167.6, 1); }
  // lashing hooks
  o.A += L('M66,146 l-3,15 M97,146 l4,15 M126,146 l-2,15 M168,146 l3,15', '#2b5286', 1.3); o.H += L('M66,146 l-3,15 M97,146 l4,15 M126,146 l-2,15 M168,146 l3,15', g(.8), 1.3);
  // sign housing
  const [x, y, w, h] = META.sign.outer, [dx, dy, dw, dh] = META.sign.display;
  // brackets first
  for (const bx of [216, 300, 430, 514]) { o.A += R(bx - 6, 150, 12, 16, 1, '#6d7173'); o.H += R(bx - 6, 150, 12, 16, 1, g(.72)); o.G += R(bx - 6, 150, 12, 16, 1, g(.6)); o.F += R(bx - 6.5, 150, 13, 16.5, 0, '#fff'); }
  o.A += R(x, y, w, h - 1, 5, '#2c3034'); o.H += R(x, y, w, h - 1, 5, g(.55)) + R(x + 1.4, y + 1.4, w - 2.8, h - 3.8, 4.4, g(.78)) + R(x + 3, y + 3, w - 6, h - 7, 3.6, g(.84)); o.G += R(x, y, w, h - 1, 5, g(.42)); o.F += R(x - 1, y - 1, w + 2, h + 2, 5, '#fff');
  // hood lip along the top and side folds
  o.A += R(x - 2, y - 1.4, w + 4, 5, 1.8, '#3d4246'); o.H += R(x - 2, y - 1.4, w + 4, 5, 1.8, g(.95)); o.F += R(x - 3, y - 2, w + 6, 7, 1, '#fff'); o.G += R(x - 2, y - 1.4, w + 4, 5, 1.8, g(.5));
  o.S += R(x, y + 4, w, 2.6, 0, g(.4), 'filter="url(#b05)"');
  // recess
  o.H += R(dx - 3.4, dy - 3.4, dw + 6.8, dh + 6.8, 3, g(.5)) + R(dx - 1.4, dy - 1.4, dw + 2.8, dh + 2.8, 2, g(.22));
  o.A += R(dx - 3.4, dy - 3.4, dw + 6.8, dh + 6.8, 3, '#15171a') + R(dx - .6, dy - .6, dw + 1.2, dh + 1.2, 1.6, '#0c0b12'); o.G += R(dx - 1.4, dy - 1.4, dw + 2.8, dh + 2.8, 2, g(0));
  // rivets/bolts, vents, latch, wear on edges
  for (const bx of [207, 263, 318, 365, 412, 467, 523]) { bolt(o, bx, 154.4, 1.25); }
  for (const by of [66, 91, 125, 150]) { bolt(o, 205.6, by, 1.1); bolt(o, 524.4, by, 1.1); }
  for (const bx of [232, 282, 448, 498]) for (let i = 0; i < 6; i++) { o.A += R(bx - 8 + i * 3, 152.6, 1.3, 4, .6, '#07080a'); o.H += R(bx - 8 + i * 3, 152.6, 1.3, 4, .6, g(.3)); }
  const r = rnd(9); for (let i = 0; i < 70; i++) { const s = Math.floor(r() * 4); const px = s < 2 ? x + r() * w : s == 2 ? x + r() * 2 : x + w - r() * 2, py = s == 0 ? y + r() * 2 : s == 1 ? y + h - 2 - r() * 2.5 : y + r() * h; o.A += `<ellipse clip-path="url(#hs)" cx="${px}" cy="${py}" rx="${.4 + r() * 2.4}" ry="${.2 + r() * .5}" fill="${r() < .5 ? '#8f9496' : '#6a4630'}" opacity="${.35 + r() * .45}"/>`; }
  for (const bx of [216, 300, 430, 514]) { bolt(o, bx - 3, 162.6, 1.2); bolt(o, bx + 3, 162.6, 1.2); }
  // cable: out of the left cheek, clipped along the rack, into the cab
  const cab = 'M203,141 q-9,1 -9,8 q0,9 6,12.4 q12,3.4 40,2.2 q70,3 120,.6 q80,3 150,.4 q14,.8 19,7 q3,4.4 6,7.6'; o.A += L(cab, '#0b0c0e', 1.9); o.H += L(cab, g(.95), 1.5); o.G += L(cab, g(.5), 2); o.F += L(cab, '#fff', 2.4);
  o.A += R(200.6, 138.4, 6, 5.4, 1.4, '#17191b'); o.H += R(200.6, 138.4, 6, 5.4, 1.4, g(.95));
  for (const bx of [250, 340, 402, 480]) o.A += R(bx, 160.4, 1.6, 6, .5, '#c9ccc9');
  return { A: svg(o.A, `<clipPath id="hs"><rect x="${x}" y="${y}" width="${w}" height="${h - 1}" rx="5"/></clipPath>`), H: svg(R(0, 0, 640, 400, 0, g(.5)) + o.H), G: svg(R(0, 0, 640, 400, 0, g(.4)) + o.G), F: svg(R(0, 0, 640, 400, 0, '#fff') + o.F), W: svg(R(0, 0, 640, 400, 0, '#000') + R(200, 150, 330, 12, 0, '#fff', 'opacity=".28"')), S: svg(R(0, 0, 640, 400, 0, '#fff') + o.S) };
}

const ENV = `
// what stands behind the viewer: sky, a blurred skyline with trees, pale road
vec3 env(vec3 d,float px,float bl){float e=d.y;float a=px*.012+d.x*1.6;
 float sk=.055+.13*n2(vec2(a*2.1,3.))+.07*smoothstep(.3,.65,n2(vec2(a*3.,8.)))+.05*n2(vec2(a*9.,1.));
 vec3 sky=mix(vec3(1.25,1.24,1.2),vec3(.50,.72,1.10),smoothstep(.0,.75,e));sky*=.9+.35*smoothstep(.35,.8,f2(vec2(a*1.1,e*3.)));
 vec3 bld=mix(vec3(.20,.22,.17),vec3(.42,.38,.33),smoothstep(.3,.7,n2(vec2(a*3.,2.))));
 vec3 road=vec3(.50,.47,.43);
 vec3 c=mix(road,mix(bld,sky,smoothstep(sk-bl,sk+bl,e)),smoothstep(-.03-bl,-.0+bl,e));
 vec3 skn=mix(vec3(.30,.20,.24),vec3(.07,.10,.21),smoothstep(0.,.5,e));vec3 nc=mix(vec3(.055,.05,.06),mix(vec3(.04,.04,.055),skn,smoothstep(sk-bl,sk+bl,e)),smoothstep(-.03-bl,bl,e));
 nc+=vec3(.9,.55,.22)*.35*smoothstep(.93,1.,n2(vec2(a*14.,e*60.)))*step(e,sk)*step(0.,e);
 return mix(c,nc,dusk);}
`;
function relight(t, S, dusk) {
  return glRun(GL_COMMON + ENV + `
uniform sampler2D A,H,G,Fl,W,Sh;uniform vec2 px;varying vec2 uv;
float hh(vec2 o){return texture2D(H,uv+o*px).r;}
float dents(vec2 u){return (f2(u*vec2(.028,.05)+2.)-.5)*1.5+(f2(u*.09)-.5)*.42;}
void main(){
 vec4 ab=texture2D(A,uv);if(ab.a<.004){gl_FragColor=vec4(0);return;}
 vec2 u=vec2(uv.x*640.,(1.-uv.y)*400.);vec3 alb=lin(ab.rgb);float gl=texture2D(G,uv).r,fl=texture2D(Fl,uv).r,we=texture2D(W,uv).r,sh=texture2D(Sh,uv).r;
 vec2 gr=vec2(0);gr+=vec2(hh(vec2(1.2,0))-hh(vec2(-1.2,0)),hh(vec2(0,1.2))-hh(vec2(0,-1.2)));gr+=vec2(hh(vec2(3,0))-hh(vec2(-3,0)),hh(vec2(0,3))-hh(vec2(0,-3)))*.6;
 // cross-section of the body side
 float ny=.10+.88*pow(smoothstep(181.,164.5,u.y),1.6);ny+=.05*smoothstep(192.,180.,u.y);
 ny+=.09*smoothstep(247.,252.,u.y)*smoothstep(264.,254.,u.y);ny=mix(ny,-.02,smoothstep(262.,300.,u.y));ny=mix(ny,-.34,smoothstep(312.,346.,u.y));
 float fr=u.y<238.?smoothstep(-34.,6.,(u.x-529.)-(u.y-174.)*.845)*.42:smoothstep(556.,600.,u.x)*.86;
 float nx=fr-.86*smoothstep(66.,44.,u.x);
 vec2 dn=vec2(dents(u+vec2(1,0))-dents(u-vec2(1,0)),dents(u-vec2(0,1))-dents(u+vec2(0,1)))*.32;
 vec3 n=normalize(vec3((vec2(nx,ny)-dn)*(1.-fl)-gr*1.7,sqrt(max(.12,1.-nx*nx-ny*ny))));
 // dirt and rust
 float d=smoothstep(296.,346.,u.y)*.62;for(int i=0;i<2;i++){vec2 c=i==0?vec2(196,335):vec2(500,335);float r=length(u-c);d+=.45*smoothstep(76.,44.,r)*smoothstep(290.,325.,u.y);}
 d*=.45+1.1*f2(u*vec2(.09,.05));d+=.13*f2(u*vec2(.4,.03))*smoothstep(243.,300.,u.y);d+=.16*smoothstep(.52,.8,f2(u*vec2(.5,.045)+4.))*smoothstep(170.,240.,u.y)*step(u.y,262.);d+=.03;
 d=mix(d*.55,smoothstep(.22,.72,d+.35*(f2(u*vec2(.35,.6))-.5))*.74,.75);d=clamp(d,0.,.72)*mix(1.,.45,step(.7,1.-gl)*(1.-fl))*(1.-fl)+fl*.16*f2(u*.2);d*=1.-.8*smoothstep(.8,1.,gl);
 vec3 dust=lin(vec3(.47,.395,.25))*mix(1.,.55,smoothstep(333.,345.,u.y));
 float ru=smoothstep(.62,.74,f2(u*.33)*.7+f2(u*1.3)*.3+we*.11)*smoothstep(.25,.7,we);
 alb=mix(alb,lin(mix(vec3(.27,.14,.08),vec3(.38,.23,.13),n2(u*1.7))),ru*.85);alb=mix(alb,dust,d);gl*=(1.-d*.9)*(1.-ru);
 alb*=.94+.12*f2(u*.11);
 vec3 Ls=normalize(vec3(.42,.72,.62));float sd=max(dot(n,Ls),0.);
 vec3 sun=mix(vec3(2.25,2.08,1.82),vec3(.10,.08,.12),dusk),sky=mix(vec3(.50,.60,.76),vec3(.10,.135,.25),dusk),gnd=mix(vec3(.34,.30,.26),vec3(.05,.045,.06),dusk);
 vec3 c=alb*(sun*sd*sh+mix(gnd,sky,.5+.5*n.y)*(.45+.55*sh));
 vec3 rd=vec3(2.*n.z*n.x,2.*n.z*n.y,2.*n.z*n.z-1.);float f=.045+.95*pow(1.-n.z,4.);
 c+=env(rd,u.x,.012+.10*(1.-gl))*f*gl*gl*2.*(.35+.65*sh);
 c+=sun*pow(max(dot(n,normalize(Ls+vec3(0,0,1))),0.),70.)*gl*1.4*sh;
 gl_FragColor=vec4(tone(c)*ab.a,ab.a);
}`, W0 * S, H0 * S, { px: [1 / (W0 * S), 1 / (H0 * S)], dusk }, { A: t.A, H: t.H, G: t.G, Fl: t.F, W: t.W, Sh: t.S });
}

function glassPass(mask, S, dusk) { // mask: R pane id, A coverage
  return glRun(GL_COMMON + ENV + `
uniform sampler2D M;varying vec2 uv;
void main(){vec4 m=texture2D(M,uv);if(m.a<.01){gl_FragColor=vec4(0);return;}
 vec2 u=vec2(uv.x*640.,(1.-uv.y)*400.);float id=m.r*10.;
 vec2 t=(vec2(h1(id*3.+1.),h1(id*5.+2.))-.5);
 float yy=(238.-u.y)/50.;vec3 n=normalize(vec3(t.x*.10+.03*(f2(u*.03+id)-.5),.055+.045*yy+t.y*.05+.03*(f2(u*.05)-.5),1.));
 vec3 r=vec3(2.*n.x,2.*n.y,1.);
 vec3 e=env(r,u.x+id*40.,.02);float str=m.g;
 vec3 c=e*(.05+.13*smoothstep(.10,.24,r.y))*str*1.15*mix(1.,1.7,dusk);
 float sw=smoothstep(.55,.72,sin((u.x+u.y*.62)*.045+id*2.1)*.5+.5)*smoothstep(242.,192.,u.y)*(id>4.&&id<6.5?.45:.85);c+=mix(vec3(.10,.115,.13),vec3(.012,.016,.03),dusk)*sw*str;
 float dirt=smoothstep(224.,243.,u.y)*.5*f2(u*vec2(.2,.35))+.07*f2(u*.4);vec3 du=lin(vec3(.58,.52,.44))*mix(1.,.10,dusk);
 float a=.34+dirt*.5;c=c+du*dirt*.40;
 gl_FragColor=vec4(tone(c)*m.a,a*m.a);
}`, W0 * S, H0 * S, { dusk }, { M: mask });
}
