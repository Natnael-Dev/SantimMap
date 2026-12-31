// Puts the layers together.
const mk = S => { const c = document.createElement('canvas'); c.width = W0 * S; c.height = H0 * S; return c; };
const seat = (x, y = 0) => `<path d="M${x},${270 + y} L${x - 9},${214 + y} Q${x - 10},${206 + y} ${x - 4},${205 + y} L${x + 2},${205 + y} Q${x + 7},${206 + y} ${x + 7},${213 + y} L${x + 13},${270 + y} Z" fill="url(#seat)"/><path d="M${x - 8},${214 + y} L${x + 1},${270 + y}" stroke="#7a7f88" stroke-width=".8" opacity=".5"/><path d="M${x - 9},${207 + y} q-1,-13 4,-14 q8,-1 9,6 l1,8 Z" fill="url(#seat)"/>`;
function interiorSVG(dusk) {
  const far = (x, w, x2 = x + w) => `M${x + 4},191 L${x2 - 4},191 Q${x2},191 ${x2},195 L${x2},234 Q${x2},238 ${x2 - 4},238 L${x + 4},238 Q${x},238 ${x},234 L${x},195 Q${x},191 ${x + 4},191 Z`;
  const fw = far(68, 74) + far(147, 80) + far(238, 90) + far(343, 84) + 'M438,192 L516,192 L560,234 Q562,238 556,238 L438,238 Z';
  const day = `<linearGradient id="fg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#94a3ad"/><stop offset=".45" stop-color="#818b8a"/><stop offset=".62" stop-color="#515a50"/><stop offset="1" stop-color="#45443e"/></linearGradient>`;
  const nit = `<linearGradient id="fg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#27304a"/><stop offset=".5" stop-color="#3b3444"/><stop offset="1" stop-color="#1d1b20"/></linearGradient>`;
  return svg(`<g clip-path="url(#ho)">
   <rect x="40" y="165" width="560" height="180" fill="url(#cab)"/>
   <rect x="40" y="176" width="560" height="13" fill="${dusk ? '#c08a4c' : '#4b4d4c'}" filter="url(#b1)"/>
   <path d="${fw}" fill="url(#fg)"/>
   <g clip-path="url(#fwc)" filter="url(#b1)" opacity="${dusk ? .5 : .8}">${[[80, 24, '#59674f'], [118, 14, '#8a7a68'], [160, 30, '#7d8a90'], [205, 18, '#4c5a45'], [255, 26, '#9b8b78'], [300, 24, '#54634e'], [360, 22, '#7b6c5e'], [402, 26, '#4e5c49'], [450, 30, '#8d9396'], [500, 40, '#59674f'], [545, 30, '#93887a']].map(([x, w, c], i) => `<rect x="${x}" y="${205 + (i * 37 % 14)}" width="${w}" height="40" fill="${c}"/>`).join('')}</g>
   <path d="${fw}" fill="none" stroke="#121416" stroke-width="2.4"/>
   <path d="M60,196.5 H430" stroke="#8b9092" stroke-width="1.1" opacity=".55"/>
   ${[64, 104, 163, 238, 283].map(x => seat(x)).join('')}${seat(330, 2)}
   <path d="M334,276 q24,-5 52,0 q6,2 5,8 l-2,7 h-56 Z" fill="url(#seat)"/><path d="M336,277 q24,-4 50,0" stroke="#8d8a86" stroke-width="1" fill="none" opacity=".6"/><path d="M344,291 V316 M382,291 V316" stroke="#4d5053" stroke-width="2.4"/>
   ${seat(441, 1)}${seat(481, 0)}
   <path d="M404,214 q-2,-10 6,-11 l13,0 q8,1 8,10 l0,90 h-26 Z" fill="url(#seat)"/>
   <rect x="336" y="312" width="96" height="26" fill="url(#floor)"/><path d="M340,316 H430" stroke="${dusk ? '#c79055' : '#a3a49f'}" stroke-width="1.6"/><path d="M344,322 H428 M344,326 H428 M344,330 H428" stroke="#1c1d1e" stroke-width=".8"/>
   <path d="M338,180 h92 v9 h-92 z" fill="${dusk ? '#8d6338' : '#2d2f30'}"/>
   ${dusk ? '<rect x="40" y="170" width="560" height="170" fill="url(#warm)" style="mix-blend-mode:screen"/>' : ''}
   <path d="M341,178 L352,178 L352,338 L341,338 Z" fill="#000" opacity=".45" filter="url(#b2)"/>
   </g>`, (dusk ? nit : day) + `<clipPath id="ho"><path d="${HOLES}"/></clipPath><clipPath id="fwc"><path d="${fw}"/></clipPath>
   <linearGradient id="cab" x1="0" y1="165" x2="0" y2="340" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="${dusk ? '#7a5530' : '#35373a'}"/><stop offset=".45" stop-color="${dusk ? '#4b3220' : '#232527'}"/><stop offset="1" stop-color="${dusk ? '#21160f' : '#131416'}"/></linearGradient>
   <linearGradient id="seat" x1="0" y1="0" x2="1" y2=".3"><stop offset="0" stop-color="${dusk ? '#5b4030' : '#4a4f58'}"/><stop offset=".5" stop-color="${dusk ? '#3a2a22' : '#30343b'}"/><stop offset="1" stop-color="#191b1f"/></linearGradient>
   <linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${dusk ? '#4d3826' : '#4c4b48'}"/><stop offset="1" stop-color="#1b1b1b"/></linearGradient>
   <radialGradient id="warm" cx=".5" cy="0" r=".8"><stop offset="0" stop-color="#7a4a1c"/><stop offset="1" stop-color="#000"/></radialGradient>`);
}
// things hanging or stuck on the inside of the glass
function dressSVG(dusk) {
  const k = dusk ? .62 : 1, cur = (x, w, h, a, b) => Array.from({ length: Math.round(w / 3) }, (_, i) => `<path d="M${x + i * 3},189 q${i % 2 ? 1.2 : -1},${h / 2} ${i % 2 ? .3 : 0},${h} h3.2 q-1,${-h / 2} 0,${-h} Z" fill="${i % 2 ? a : b}"/>`).join('');
  const tas = Array.from({ length: 22 }, (_, i) => { const x = 246 + i * 4; return `<path d="M${x},190 v${3 + (i % 2) * 1.2}" stroke="#caa33a" stroke-width=".6"/><circle cx="${x}" cy="${194.6 + (i % 2) * 1.2}" r="1.5" fill="${['#b8322c', '#d9a62c', '#2f7a4a'][i % 3]}"/>`; }).join('');
  return svg(`<g clip-path="url(#p)" style="filter:brightness(${k})">${cur(62, 13, 54, '#5f3a36', '#7a4e47')}${cur(213, 15, 54, '#5f3a36', '#7a4e47')}<path d="M244,188 h90 v3 h-90 z" fill="#9c2f2a"/>${tas}
   <path d="M151,189 V242" stroke="#15171a" stroke-width="2.6"/><path d="M152.8,189 V242" stroke="#8d9396" stroke-width=".7" opacity=".7"/><path d="M289,189 V242" stroke="#15171a" stroke-width="2.2"/><path d="M290.6,189 V242" stroke="#8d9396" stroke-width=".6" opacity=".7"/>
   <g transform="translate(164,234)"><rect x="-6" y="-4.6" width="17" height="9.4" rx="1" fill="#e8dfc8"/><path d="M-4,3 q3,-8 6,-2 q2,-6 7,2 Z" fill="#cf4a2c"/><rect x="-4" y="-3.2" width="12" height="1.2" fill="#2b5f93"/></g>
   <g transform="translate(323,231)"><circle r="6" fill="#d9ad35"/><circle r="4.8" fill="#b43a2c"/><path d="M0,-3.6 L1,-1 L3.6,-1 L1.5,.7 L2.3,3.3 L0,1.7 L-2.3,3.3 L-1.5,.7 L-3.6,-1 L-1,-1 Z" fill="#f1e3b8"/></g>
   <path d="M541,214 v7" stroke="#222" stroke-width=".6"/><path d="M539,221 h4 l1,9 h-6 Z" fill="#b5392f"/><path d="M539.4,224 h3.4" stroke="#e8c55a" stroke-width=".8"/>
   </g>`, `<clipPath id="p"><path d="${P.quarter}${P.doorWin}${P.frontWin}"/></clipPath>`);
}
const glassMask = () => svg(`<path d="${P.quarter}" fill="rgb(20,175,0)"/><g clip-path="url(#q2)"><path d="${P.quarter}" fill="rgb(60,225,0)"/></g><path d="${P.doorWin}" fill="rgb(110,215,0)"/><g clip-path="url(#q3)"><path d="${P.doorWin}" fill="rgb(150,120,0)"/></g><path d="${P.frontWin}" fill="rgb(200,150,0)"/>`, `<clipPath id="q2"><rect x="152" y="180" width="90" height="70"/></clipPath><clipPath id="q3"><rect x="290" y="180" width="50" height="70"/></clipPath>`);

const drawTile = (g, spec, S, dusk, D = 1) => { const c = sdfTile({ ...spec, dusk }, S * D); g.imageSmoothingQuality = 'high'; g.drawImage(c, spec.x * S, spec.y * S, spec.w * S, spec.h * S); return c; };
let MAPS = null, TOP = null;
async function maps(S) { if (!MAPS) { const f = async m => { const o = {}; for (const k in m) o[k] = await raster(m[k], S); return o; }; MAPS = await f(bodyMaps()); TOP = await f(topMaps()); } }

async function renderBody(dusk, S = 4, opt = {}) {
  await maps(S);
  const c = mk(S), g = c.getContext('2d');
  g.drawImage(await raster(interiorSVG(dusk), S), 0, 0);
  // cabin people
  const pc = mk(S), pg = pc.getContext('2d');
  pg.save(); pg.scale(S, S); pg.clip(new Path2D(HOLES)); pg.scale(1 / S, 1 / S);
  for (const k of ['elder', 'student', 'phone', 'lad', 'hijab', 'uncle', 'driver', 'front']) drawTile(pg, person(CAST[k]), S, dusk, 2);
  // darker towards the cabin floor
  pg.globalCompositeOperation = 'source-atop'; const gr = pg.createLinearGradient(0, 205 * S, 0, 262 * S); gr.addColorStop(0, 'rgba(14,16,20,0)'); gr.addColorStop(1, `rgba(14,16,20,${dusk ? .35 : .42})`); pg.fillStyle = gr; pg.fillRect(0, 0, pc.width, pc.height); pg.restore();
  g.drawImage(pc, 0, 0);
  g.drawImage(await raster(dressSVG(dusk), S), 0, 0);
  g.drawImage(glassPass(await raster(glassMask(), S), S, dusk), 0, 0);
  // shell
  const sh = relight(MAPS, S, dusk);
  const half = c => { const o = document.createElement('canvas'); o.width = c.width / 2; o.height = c.height / 2; o.getContext('2d').drawImage(c, 0, 0, o.width, o.height); return o; };
  const wey = half(sdfTile({ ...person({ ...WEYALA, skip: ['wave'] }), ...(dusk ? { expo: 1.7 } : {}), dusk }, S * 2)), arm = half(sdfTile({ ...person({ ...WEYALA, only: 'wave' }), ...(dusk ? { expo: 1.7 } : {}), dusk }, S * 2)), T = person(WEYALA);
  if (!dusk) { // conductor's shadow on the bodywork
    const q = mk(S), qg = q.getContext('2d'); qg.filter = `blur(${3 * S}px)`; qg.drawImage(wey, (T.x - 19) * S, (T.y + 17) * S); qg.filter = 'none'; qg.globalCompositeOperation = 'source-in'; qg.fillStyle = 'rgba(8,14,30,.62)'; qg.fillRect(0, 0, q.width, q.height);
    const sg = sh.getContext('2d'); sg.globalCompositeOperation = 'source-atop'; sg.drawImage(q, 0, 0); sg.globalCompositeOperation = 'source-over'; }
  g.drawImage(sh, 0, 0);
  drawTile(g, CARGO, S, dusk, 2);
  g.drawImage(relight(TOP, S, dusk), 0, 0);
  g.drawImage(await raster(signGlass(dusk), S), 0, 0);
  g.drawImage(wey, T.x * S, T.y * S);
  if (dusk) g.drawImage(await raster(lampSVG(), S), 0, 0);
  const a = mk(S), ag = a.getContext('2d'); ag.drawImage(arm, T.x * S, T.y * S);
  return { body: c, arm: a };
}
const signGlass = dusk => { const [x, y, w, h] = META.sign.display; return svg(`<g clip-path="url(#d)"><rect x="${x}" y="${y}" width="${w}" height="${h}" fill="#0c0b12"/><rect x="${x - 3}" y="${y - 3}" width="${w + 6}" height="${h + 6}" fill="none" stroke="#000" stroke-width="7" filter="url(#b2)" opacity=".9"/><path d="M${x},${y} H${x + w * .62} L${x + w * .40},${y + h} H${x} Z" fill="url(#sh)" opacity="${dusk ? .35 : 1}"/></g>`, `<clipPath id="d"><rect x="${x}" y="${y}" width="${w}" height="${h}" rx="1.4"/></clipPath><linearGradient id="sh" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#cfdcf0" stop-opacity=".085"/><stop offset="1" stop-color="#cfdcf0" stop-opacity=".012"/></linearGradient>`); };
const lampSVG = () => { const [hx, hy] = META.headlight; const gl = (id, a, b) => `<radialGradient id="${id}"><stop offset="0" stop-color="${a}"/><stop offset=".25" stop-color="${b}" stop-opacity=".55"/><stop offset="1" stop-color="${b}" stop-opacity="0"/></radialGradient>`;
  return svg(`<path d="M584.6,278.4 L595.6,278.4 L596.6,296 L584.6,296 Z" fill="#fff6dc"/><path d="M584.6,265 L594.4,265 L595.4,277 L584.6,277 Z" fill="#ffa638"/><rect x="561" y="284" width="11" height="5.6" rx="1.6" fill="#ffb04a"/><path d="M44.6,259.6 L53.6,259.6 L53.6,274 L44.4,274 Z M44.4,289.2 L53.6,289.2 L53.6,308 L44.5,308 Z" fill="#ff4030"/>
   <ellipse cx="${hx}" cy="${hy + 4}" rx="38" ry="34" fill="url(#h)"/><ellipse cx="566" cy="287" rx="18" ry="15" fill="url(#o)"/><ellipse cx="48" cy="284" rx="30" ry="42" fill="url(#t)"/>`, gl('h', '#fffdf2', '#ffe3a0') + gl('o', '#ffd08a', '#ff9a2e') + gl('t', '#ff9a80', '#ff2a1c')); };
const down = (c, w, h) => { let s = c; while (s.width > w * 2) { const t = document.createElement('canvas'); t.width = s.width / 2; t.height = s.height / 2; t.getContext('2d').drawImage(s, 0, 0, t.width, t.height); s = t; } const o = document.createElement('canvas'); o.width = w; o.height = h; const g = o.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(s, 0, 0, w, h); return o; };

// ---------- under + wheel
const underSVG = () => svg(`<ellipse cx="322" cy="374" rx="296" ry="12" fill="#0b0d12" opacity=".34" filter="url(#b9)"/><ellipse cx="318" cy="371" rx="262" ry="6.5" fill="#07080b" opacity=".6" filter="url(#b5)"/>
  ${[WR, WF].map(c => `<ellipse cx="${c[0] - 2}" cy="372" rx="40" ry="4.4" fill="#000" opacity=".85" filter="url(#b2)"/>`).join('')}
  <path d="M60,330 H590 L578,349 Q540,353 470,352 L170,352 Q100,353 68,347 Z" fill="#0d0e10"/>
  <path d="M250,351 h96 v5 h-96 z M380,350 h50 v7 h-50 z" fill="#101113" filter="url(#b05)"/><path d="M92,351 q30,7 62,1" stroke="#1d1a18" stroke-width="4" fill="none"/><path d="M60,352 h34" stroke="#2a2522" stroke-width="3.6"/>
  ${[WR, WF].map(c => `<path d="${archD(c, 45)}" fill="#08090a"/><path d="M${c[0] - 41},352 L${c[0] - 41},${c[1]} A41,41 0 0 1 ${c[0] + 41},${c[1]}" fill="none" stroke="#2c2926" stroke-width="2.4" opacity=".7" filter="url(#b05)"/>`).join('')}`);
const wheel = (n = 800) => glRun(GL_COMMON + `varying vec2 uv;
const float T=6.2831853;
float ri(float a,float b,float x,float s){return smoothstep(a-s,a+s,x)*(1.-smoothstep(b-s,b+s,x));}
float H(vec2 p){float r=length(p),a=atan(p.y,p.x);float h=0.;
 h+=.115*smoothstep(1.,.90,r)*smoothstep(.60,.72,r);                 // tyre shoulder / sidewall bulge
 float tr=abs(fract(a/T*46.)-.5)*2.;h-=.030*smoothstep(.935,.955,r)*smoothstep(.55,.75,tr);
 h+=.010*ri(.895,.903,r,.003)+.012*ri(.70,.71,r,.004)+.008*ri(.80,.806,r,.003);
 float tx=step(.4,h2(vec2(floor(a/T*150.),1.)))*step(.32,fract(a/T*4.+.1))*ri(.775,.835,r,.004);h+=.007*tx*smoothstep(.0,.3,fract(a/T*150.));
 h-=.09*(1.-smoothstep(.605,.625,r));
 h+=.075*ri(.565,.606,r,.010);                                        // rim flange
 h-=.05*ri(.47,.55,r,.03);
 h+=.075*(1.-smoothstep(.40,.47,r));h-=.05*(1.-smoothstep(.22,.31,r));
 float k=fract(a/T*10.)-.5;vec2 v=vec2(k*T/10.*.425,r-.425);float hole=length(v/vec2(.062,.034));h-=.16*(1.-smoothstep(.85,1.02,hole));h+=.012*ri(1.05,1.25,hole,.08);
 float k6=fract(a/T*6.+.25)-.5;vec2 w=vec2(k6*T/6.*.215,r-.215);float nl=length(w);h+=.06*(1.-smoothstep(.026,.034,nl))-.012*ri(.036,.048,nl,.004);h-=.03*(1.-smoothstep(.010,.014,nl));
 h+=.085*(1.-smoothstep(.105,.13,r));h+=.02*(1.-smoothstep(.0,.10,r));h-=.018*ri(.06,.068,r,.004);
 return h;}
void main(){vec2 p=(uv-.5)*2.04;float r=length(p),a=atan(p.y,p.x);if(r>1.01){gl_FragColor=vec4(0);return;}
 vec2 e=vec2(.0035,0);vec3 n=normalize(vec3(H(p-e)-H(p+e),H(p-e.yx)-H(p+e.yx),.0095));
 vec2 rd=p/max(r,.001);float slope=dot(n.xy,rd),tang=dot(n.xy,vec2(-rd.y,rd.x));
 float hh=H(p);float occ=0.;for(int i=0;i<12;i++){float t=float(i)/12.*T;vec2 o=vec2(cos(t),sin(t));occ+=max(H(p+o*.03)-hh,0.)*2.+max(H(p+o*.075)-hh,0.)*1.2;}occ=clamp(1.-occ/2.1,.12,1.);
 bool ty=r>.612;float k=fract(a/T*10.)-.5;float hole=length(vec2(k*T/10.*.425,r-.425)/vec2(.062,.034));
 float gr=f2(p*9.),fi=f2(p*30.),st=f2(vec2(r*46.,a*2.5));
 vec3 alb;float gl;
 if(ty){alb=mix(vec3(.105,.103,.102),vec3(.42,.36,.29),clamp(.17+.55*smoothstep(.55,.9,gr*.6+fi*.5)+.30*smoothstep(.90,.99,r)*fi+.25*smoothstep(.70,.62,r),0.,.8));gl=.05;}
 else{alb=mix(vec3(.52,.515,.49),vec3(.61,.595,.56),fi);alb=mix(alb,vec3(.40,.24,.13),smoothstep(.50,.66,gr*.55+fi*.35+.16*ri(.44,.56,r,.03)+.12*smoothstep(1.7,1.,hole))*.85);alb=mix(alb,vec3(.46,.39,.31),.42*smoothstep(.35,.7,f2(p*5.+4.)));gl=.32;
  if(r<.105){alb=mix(vec3(.36,.34,.31),vec3(.2,.17,.14),fi);}if(hole<1.)alb=mix(vec3(.02),alb,smoothstep(.88,1.02,hole));}
 alb=lin(alb);
 // light: frontal + soft ring from outside, so any rotation looks the same
 float d=.55+.45*n.z;float ring=.5+.5*slope;vec3 c=alb*(vec3(1.15,1.12,1.06)*d*d+vec3(.55,.60,.68)*ring*(1.-n.z)*1.4+.06)*occ;
 c+=gl*vec3(1.0,1.02,1.05)*(pow(n.z,30.)*.16+pow(max(0.,1.-abs(slope-.55)*2.4),3.)*.55)*occ;
 c+=alb*abs(tang)*.12;
 c*=mix(1.,.62,smoothstep(.90,1.,r));
 float al=1.-smoothstep(.985,.998,r);gl_FragColor=vec4(tone(c)*al,al);}`, n, n, { dusk: 0 });
const META_ARM = () => { const w = WEYALA, a = w.arms.find(q => q.name === 'wave').sh; return [+(w.x + a[0] * w.sc).toFixed(1), +(w.y - a[1] * w.sc).toFixed(1)]; };

async function testComposite(b, a, dusk, S = 2) {
  const c = mk(S), g = c.getContext('2d'); const sk = g.createLinearGradient(0, 0, 0, 330 * S); if (dusk) { sk.addColorStop(0, '#2a3050'); sk.addColorStop(1, '#8a5f62'); } else { sk.addColorStop(0, '#b9d2e4'); sk.addColorStop(1, '#e6e6dc'); }
  g.fillStyle = sk; g.fillRect(0, 0, c.width, c.height); g.fillStyle = dusk ? '#33323a' : '#85837f'; g.fillRect(0, 328 * S, c.width, 80 * S);
  g.drawImage(await raster(underSVG(), S), 0, 0); const w = wheel(); const R = META.wheel.r; g.imageSmoothingQuality = 'high'; if (dusk) g.filter = 'brightness(.42) saturate(.8)'; const wd = down(w, 200, 200);
  for (const q of [WR, WF]) g.drawImage(wd, (q[0] - R) * S, (q[1] - R) * S, 2 * R * S, 2 * R * S); g.filter = 'none';
  g.drawImage(b, 0, 0, c.width, c.height); g.drawImage(a, 0, 0, c.width, c.height); return c;
}
