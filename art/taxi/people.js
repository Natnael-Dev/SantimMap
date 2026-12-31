// Parametric people as distance fields, in centimetres. +z faces the viewer; head/body yaw 90 = facing right.
const D = Math.PI / 180, F = n => (n < 0 ? `(${(+n).toFixed(4)})` : (+n).toFixed(4));
const V = a => `vec3(${a.map(F).join(',')})`;
const add = (a, b, k = 1) => a.map((v, i) => v + b[i] * k), sub = (a, b) => a.map((v, i) => v - b[i]);
const nor = a => { const l = Math.hypot(...a) || 1; return a.map(v => v / l); };
const crs = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const yawed = (yaw, p) => { const c = Math.cos(yaw * D), s = Math.sin(yaw * D); return [p[0] * c + p[2] * s, p[1], -p[0] * s + p[2] * c]; };

const HEAD = `
float headSkin(vec3 q,float smile,float fem){
 vec3 s=vec3(abs(q.x),q.y,q.z);
 float d=ell(q-vec3(0,3.2,-1.2),vec3(7.2,8.6,9.2));
 d=sm(d,ell(q-vec3(0,-2.4,2.6),vec3(6.,7.8,6.4)),2.5);
 d=sm(d,ell(q-vec3(0,-7.1,3.5),vec3(4.7-.5*fem,3.6,4.9)),2.6);
 d=sm(d,length(q-vec3(0,-9.7,7.))-(1.9-.3*fem),2.4);
 d=sm(d,ell(s-vec3(3.9,-2.+smile*.5,6.3),vec3(2.3,1.9+smile*.3,2.2)),1.8);
 d=sm(d,ell(s-vec3(2.5,2.5,7.3),vec3(2.7,.8,1.3-.4*fem)),1.8);
 d=sx(d,-(ell(s-vec3(3.05,.55,10.),vec3(2.3,1.5,2.2))),1.3);
 float ns=cap(q,vec3(0,1.5,8.3),vec3(0,-2.6,10.2),.75,1.15);
 ns=sm(ns,length(s-vec3(1.35,-3.,9.1))-.95,.8);d=sm(d,ns,1.1);
 float my=-6.35+smile*.10*s.x*s.x;float mw=2.5+smile*.7;
 float lp=ell(vec3(q.x,q.y-(my+.55),q.z-(9.0-.07*q.x*q.x)),vec3(mw,.75,1.15));
 lp=min(lp,ell(vec3(q.x,q.y-(my-.75),q.z-(8.75-.07*q.x*q.x)),vec3(mw*.86,.9,1.2)));
 d=sm(d,lp,.55);
 d=sx(d,-(ell(vec3(q.x,q.y-my,q.z-(10.2-.09*q.x*q.x)),vec3(mw,.16+smile*.42,1.7))),.25);
 float lid=length(s-vec3(3.05,.45,6.95))-1.72;
 float op=abs(q.y-.38-.03*s.x)-(.74-.12*smile)*(1.-pow(abs(s.x-3.05)/1.75,2.));
 lid=max(lid,-op);d=sm(d,lid,.35);
 vec3 e=s-vec3(7.,-.4,-1.2);e.xz*=rot(.35);
 float er=max(ell(e,vec3(1.,3.1,1.9)),-(ell(e-vec3(.9,.3,.25),vec3(.7,1.9,1.05))));
 d=sm(d,er,.6);
 return d;}
float eyes(vec3 q){return length(vec3(abs(q.x),q.y,q.z)-vec3(3.05,.45,6.95))-1.5;}
// 0 on face, 1 in scalp
float scalp(vec3 q,float line){float f=q.y-(line-.05*q.x*q.x*.6);float front=smoothstep(-1.4,1.3,f+.5*(n3(q*1.7)-.5));float side=smoothstep(3.6,1.6,q.z+.10*(q.y))*smoothstep(-7.5,-4.6,q.y+max(0.,-q.z)*.25-.0);
 float ear=1.-smoothstep(1.2,0.,length((q.yz-vec2(-1.,-.6))/vec2(3.4,2.2)));return max(front,side*step(.0,-0.+1.));}
`;

// hair styles return distance; use skull q
const HAIR = {
  crop: (len, line) => `float hair(vec3 q){float s=scalp(q,${F(line)});float d=ell(q-vec3(0,3.2,-1.2),vec3(7.2,8.6,9.2))-${F(len)}*mix(.55,1.,smoothstep(0.,8.,q.y));d-=.28*(n3(q*2.6)-.5);return d+(1.-s)*2.2;}`,
  afro: (len, line) => `float hair(vec3 q){float s=scalp(q,${F(line)});float d=ell(q-vec3(0,4.2,-2.),vec3(7.6,8.4,9.2))-${F(len)};d-=.9*(n3(q*1.3)-.5)+.5*(n3(q*3.1)-.5);return d+(1.-s)*(1.6+${F(len)});}`,
  braids: (len, line) => `float hair(vec3 q){float s=scalp(q,${F(line)});float d=ell(q-vec3(0,3.2,-1.2),vec3(7.2,8.6,9.2))-.7;d-=.32*abs(sin(q.x*2.1+q.y*.25))-.1;d+=(1.-s)*2.;
   vec3 b=q-vec3(0,3.,-11.5);float k=length(b)-4.6;k-=.3*sin(b.y*3.+b.x*2.);d=sm(d,k,1.2);
   return d;}`,
  long: (len, line) => `float hair(vec3 q){float s=scalp(q,${F(line)});float w=n3(vec3(q.x*1.4,q.y*.35,q.z*1.4));float d=ell(q-vec3(0,3.4,-1.4),vec3(7.4,8.8,9.6))-1.4;d+=(1.-s)*2.6;
   float f=cap(q,vec3(0,1,-6),vec3(0,-14,-8),7.,5.5);d=sm(d,f,2.);return d-.9*(w-.5);}`,
  none: () => `float hair(vec3 q){return 99.;}`,
};

function handGLSL(name, wr, dir, n, side, curl, spread, sc = 1, mirror = 1) {
  // dir: towards fingertips, n: palm normal, side: towards thumb
  dir = nor(dir); n = nor(sub(n, dir.map(v => v * (n[0] * dir[0] + n[1] * dir[1] + n[2] * dir[2])))); side = crs(dir, n).map(v => v * mirror);
  const at = (a, b, c) => add(add(add(wr, dir, a * sc), side, b * sc), n, c * sc);
  let s = `float ${name}(vec3 p){float d=1e3;vec3 q=p-${V(at(4.6, 0, 0))};q=vec3(dot(q,${V(dir)}),dot(q,${V(side)}),dot(q,${V(n)}));d=ell(q,vec3(5.4,4.1,1.9)*${F(sc)});d=sm(d,cap(p,${V(wr)},${V(at(4.6,0,0))},${F(2.7*sc)},${F(2.6*sc)}),2.);\n`;
  [[2.9, 6.6, 1.0], [1.0, 7.5, 1.05], [-.95, 7.1, 1.0], [-2.7, 5.6, .88]].forEach(([o, l, r], i) => {
    const sp = o * spread, cu = curl[i] ?? curl[0], a = at(8.2, o, 0), c1 = Math.cos(cu * .8), s1 = Math.sin(cu * .8), c2 = Math.cos(cu * 1.9), s2 = Math.sin(cu * 1.9);
    const m = at(8.2 + l * .5 * c1, o + sp * .25, l * .5 * s1), e = add(add(add(m, dir, l * .5 * c2 * sc), side, sp * .2 * sc), n, l * .5 * s2 * sc);
    s += `d=sm(d,cap(p,${V(a)},${V(m)},${F(r * sc)},${F(r * .92 * sc)}),.7);d=sm(d,cap(p,${V(m)},${V(e)},${F(r * .92 * sc)},${F(r * .72 * sc)}),.25);\n`;
  });
  const t0 = at(2.2, 2.6, .4), t1 = at(5.2, 5.4, 1.6), t2 = at(8.0, 6.3 - (curl[0] || 0) * 1.5, 2.2 + (curl[0] || 0) * 1.8);
  s += `d=sm(d,cap(p,${V(t0)},${V(t1)},${F(1.7 * sc)},${F(1.2 * sc)}),1.2);d=sm(d,cap(p,${V(t1)},${V(t2)},${F(1.15 * sc)},${F(.85 * sc)}),.3);return d;}\n`;
  return s;
}

/* spec: x,y neck-base position (taxi units), sc units/cm, head{yaw,pitch,roll,off}, body yaw/lean, skin, hair, hairCol, cloth (GLSL -> vec3 from b,p),
   arms[], extra map/material snippets, only:'arm' to render a single arm */
function person(o) {
  const by = o.body?.yaw ?? 70, lean = o.body?.lean ?? 0, h = Object.assign({ yaw: 70, pitch: 0, roll: 0, off: [0, 13.5, 0] }, o.head);
  const off = h.world ? h.off : yawed(by, h.off), wd = o.body?.width ?? 1;
  const lines = [], defs = [];
  const arms = (o.arms || []).filter(a => o.only ? a.name === o.only : !(o.skip || []).includes(a.name));
  arms.forEach((a, i) => {
    const W = v => a.world ? v : yawed(by, v), sh = W(a.sh), el = W(a.el), wr = W(a.wr), sl = a.sleeve ?? 1; // sleeve 0..1 upper arm, 1..2 forearm
    const k = a.k || 1, up = sl >= 1 ? el : add(sh, sub(el, sh), sl), dn = sl > 1 ? add(el, sub(wr, el), sl - 1) : null;
    lines.push(`{float s=sm(cap(p,${V(sh)},${V(el)},${F(5 * k)},${F(4.1 * k)}),cap(p,${V(el)},${V(add(el, sub(wr, el), .97))},${F(4.1 * k)},${F(2.75 * k)}),1.2);r=mn(r,vec2(s,1.));}`);
    const ax = nor(sub(wr, sh));
    lines.push(`{float ek=1e3;ek=length(p-${V(el)});float c=cap(p,${V(sh)},${V(up)},${F((a.r0 || 7.1) * k)},${F((sl < 1 ? 6.7 : 6) * k)});${dn ? `c=sm(c,cap(p,${V(el)},${V(dn)},${F(5.9 * k)},${F(4.3 * k)}),2.);` : ''}` +
      `${sl < 1 ? `c=max(c,dot(p-${V(up)},${V(nor(sub(el, sh)))}));` : dn && sl < 1.95 ? `c=max(c,dot(p-${V(dn)},${V(nor(sub(wr, el)))})-1.);` : ''}float cr=.5+.5*sin(dot(p,${V(ax)})*1.45+5.*n3(p*.13)+1.4*n3(p*.4));c-=(1.1*exp(-ek*ek/95.)+.28)*cr*cr*cr${o.map0 ? '' : '*.7'};cl=${o.only || i > 90 ? 'min' : 'sm'}(cl,c${o.only ? '' : ',3.'});}`);
    if (a.hand !== false) { defs.push(handGLSL('hand' + i, wr, W(a.dir || sub(wr, el)), W(a.n || [0, 0, 1]), 0, a.curl || [.5], a.spread ?? .3, (a.hk || 1) * k, a.mirror || 1)); lines.push(`r=mn(r,vec2(hand${i}(p),1.));`); }
  });
  const map = HEAD + (HAIR[o.hair?.[0] || 'crop'])(...(o.hair || ['crop', .8, 6.4]).slice(1)) + defs.join('') + `
const vec3 HP=${V(add(off, [0, 0, 0]))};
vec3 toHead(vec3 p){vec3 q=p-HP;q.xy*=rot(${F(-h.roll * D)});q.xz*=rot(${F(-h.yaw * D)});q.yz*=rot(${F(-h.pitch * D)});return q;}
vec3 toBody(vec3 p){vec3 q=p;q.xy*=rot(${F(-lean * D)});q.xz*=rot(${F(-by * D)});return q;}
vec2 mn(vec2 a,vec2 b){return a.x<b.x?a:b;}
float folds(vec3 p){vec3 w=p+4.*vec3(n3(p*.09),n3(p*.09+9.),0);float a=n3(vec3(w.x*.30+w.y*.12,w.y*.10-w.x*.03,w.z*.24));float b=n3(vec3(w.x*.16-w.y*.34,w.y*.12+w.x*.10,w.z*.2)+4.);float c=n3(vec3(w.x*.5+w.y*.3,w.y*.45-w.x*.2,w.z*.4)+8.);return a*1.6+b*1.1+c*.45;}
vec2 map(vec3 p){
 vec2 r=vec2(1e3,0);float cl=1e3;
 ${o.only ? '' : `
 vec3 q=toHead(p);float rough=length(q)-13.5;
 if(rough>3.){r=vec2(rough-1.5,1.);}else{
  r=vec2(headSkin(q,${F(o.smile || 0)},${F(o.fem || 0)}),1.);r=mn(r,vec2(eyes(q),4.));r=mn(r,vec2(hair(q),2.));}
 r.x=min(r.x,1e3);
 {float nk=cap(p,HP+${V(yawed(h.yaw, [0, -6, -2.5]))},vec3(0,-3,0),${F(o.fem ? 4.6 : 5.4)},${F(o.fem ? 5.2 : 6.2)});if(nk<r.x)r=vec2(nk,1.);}
 vec3 b=toBody(p);
 cl=ell(b-vec3(0,-24,-1),vec3(${F(17.5 * wd)},25.,${F(11.5 * (o.body?.deep || 1))}));
 cl=sm(cl,cap(b,vec3(${F(-13 * wd)},-8.,-1.),vec3(${F(13 * wd)},-8.,-1.),6.3,6.3),5.);
 cl=sm(cl,cap(b,vec3(0,-3.5,-2),vec3(0,-8,-1),6.6,8.),4.);
 cl=sm(cl,ell(b-vec3(0,-46,-1),vec3(${F(15 * wd)},17.,11.)),6.);
 `}
 ${lines.join('\n ')}
 ${o.map0 && !o.only ? 'cl=sx(cl,-(b.y+53.),1.5);' : ''}
 if(cl<3.)cl-=folds(p)*${F(o.fold ?? 1)};
 r=mn(r,vec2(cl*.85,3.));
 ${o.only ? '' : (o.map || '')}
 return r;}`;
  const sk = o.skin || [.46, .315, .235];
  const col = `
void mat(float m,vec3 p,vec3 n,inout vec3 alb,inout float g,inout float sss){
 vec3 q=toHead(p),b=toBody(p);vec3 skin=${V(sk)};
 if(m<1.5){
  alb=skin*(.93+.16*f3(p*.5));g=.13;sss=1.;
  ${o.only ? '' : `if(length(q)<14.){vec3 s=vec3(abs(q.x),q.yz);
   float my=-6.35+${F(o.smile || 0)}*.10*s.x*s.x;
   alb=mix(alb,skin*vec3(1.10,.98,.94),.6*smoothstep(3.2,.5,length(s-vec3(4.,-2.4,7.5))));
   alb*=mix(1.,.72,smoothstep(2.6,1.2,length((s-vec3(3.05,.7,8.))/vec3(1.2,.8,1.)))*.8);
   if(q.z>4.){float lp=length(vec2(q.x/(2.6+${F((o.smile || 0) * .7)}),(q.y-my+.12)/1.35));alb=mix(alb,skin*${o.fem ? 'vec3(1.0,.70,.68)' : 'vec3(.90,.76,.73)'},smoothstep(1.05,.8,lp));
    ${o.smile > .5 ? `float t=length(vec2(q.x/2.5,(q.y-my)/.42));if(t<1.&&q.z<9.4)alb=mix(alb,vec3(.93,.89,.82),smoothstep(1.,.8,t));` : ''}
    float by=2.75+.10*s.x-.09*pow(max(s.x-2.6,0.),2.)*2.;float br=smoothstep(${o.fem ? '.5,.2' : '.75,.35'},abs(q.y-by))*smoothstep(.7,1.4,s.x)*smoothstep(5.9,4.8,s.x);alb=mix(alb,vec3(.07,.05,.045),br*.88);
    float ld=smoothstep(.42,.1,abs(q.y-(1.18-.30*pow(abs(s.x-3.05)/1.6,2.))))*smoothstep(1.95,1.5,abs(s.x-3.05));alb=mix(alb,vec3(.05,.035,.03),ld*.85);
   }
   ${o.beard ? `{float bd=smoothstep(-3.6,-5.2,q.y)*(1.-smoothstep(1.35,1.05,length(vec2(q.x/2.9,(q.y+6.4)/1.6))))*smoothstep(-1.,1.5,q.z);
     float mu=smoothstep(.75,.3,abs(q.y+4.85+.06*q.x*q.x))*smoothstep(3.,2.,s.x)*step(6.,q.z);bd=max(bd*smoothstep(-13.,-10.,q.y),mu);alb=mix(alb,${V(o.beardCol || [.06, .05, .045])},clamp(bd*(.6+.6*n3(q*3.)),0.,1.)*${F(o.beard)});g*=1.-bd*.6;}` : ''}
   {float hl=smoothstep(.9,0.,hair(q));alb=mix(alb,${V(o.hairCol || [.06, .05, .045])},hl*.55);}
   ${o.face || ''}}`}
 }else if(m<2.5){float st=n3(q*vec3(3.4));alb=${V(o.hairCol || [.075, .062, .055])}*(.6+.9*st);g=.10;}
 else if(m<3.5){alb=vec3(.5);g=.02;${o.only && o.armCloth || o.cloth || ''}
  alb=mix(vec3(dot(alb,vec3(.3,.5,.2))),alb,.82)*(.86+.2*f3(p*.35)+.08*n3(p*2.6));}
 else if(m<4.5){vec3 e=vec3(abs(q.x)-3.05,q.y-.45,q.z-6.95);float lx=q.x>0.?q.x-3.05:q.x+3.05;float rr=length(vec2(lx-${F(o.gaze?.[0] || 0)},e.y-${F(o.gaze?.[1] || -.05)}));alb=mix(vec3(.05,.03,.025),vec3(.80,.76,.70),smoothstep(.62,.78,rr));alb*=mix(.55,1.,smoothstep(.75,.1,e.y));g=.55;}
 ${o.mat || ''}
}`;
  const t = o.tile || [-46, -40, 92, 104]; // relative in taxi units
  return { map, col, x: o.x + t[0], y: o.y + t[1], w: t[2], h: t[3], ox: o.x, oy: o.y, sc: o.sc || 1.14, inside: o.inside ?? 1, expo: o.expo || 1 };
}
