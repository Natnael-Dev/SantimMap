// The people on board. Everyone is invented.
const DRAPE = (rx, ry, rz, hole, hy, col) => ({
  map: `{float s=ell(q-vec3(0,3.,-1.8),vec3(${F(rx)},${F(ry)},${F(rz)}));s=sm(s,cap(p,HP+vec3(0,-1,-3),vec3(0,-20,-1),6.5,19.),6.);
   float fo=n3(vec3(p.x*.35+p.y*.12,p.y*.13,p.z*.3))*1.7+n3(p*vec3(.6,.3,.5)+3.)*.7;
   s-=fo*smoothstep(6.,-8.,q.y)*1.1+.2;s=sm(s,cap(p,vec3(-9.,-16.,2.),vec3(9.,-34.,4.),15.5,18.)-fo,5.);
   float ho=ell(q-vec3(0,${F(hy)},11.5),vec3(${hole.map(F).join(',')}));s=sx(s,-ho,1.2);r=mn(r,vec2(s*.8,8.));}`,
  mat: `else if(m>7.5&&m<8.5){float ho=ell(q-vec3(0,${F(hy)},11.5),vec3(${hole.map(F).join(',')}));g=.03;${col}alb*=.93+.12*n3(p*3.);}`,
});
const NETELA = DRAPE(8.9, 10., 10.8, [7.8, 12.4, 10.8], -1.4, `alb=vec3(.93,.91,.86);float e=ho+.8*n3(p*.4);if(e>.8&&e<1.9)alb=mix(vec3(.24,.38,.28),vec3(.62,.48,.22),step(1.3,e));`);
const HIJAB = DRAPE(8.3, 9.6, 10., [5.9, 8.6, 9.], -1.2, `alb=mix(vec3(.10,.42,.44),vec3(.14,.50,.50),n3(p*.4));`);

const CAST = {
  elder: { x: 90, y: 226, sc: 1.1, head: { yaw: 58, pitch: 4 }, body: { yaw: 65, width: .9 }, skin: [.47, .32, .235], fem: 1, smile: .35, hair: ['crop', .9, 5.0], hairCol: [.52, .51, .50], ...NETELA, cloth: 'alb=vec3(.90,.88,.83);',
    face: 'alb*=1.-.22*smoothstep(.35,.1,abs(abs(q.y-5.)-.9))*step(4.,q.z);alb*=1.-.20*smoothstep(1.2,.4,length(s-vec3(3.2,-1.4,8.)));alb*=1.-.28*smoothstep(.5,.2,abs(q.y+4.2-.9*(s.x-2.8)))*smoothstep(2.4,3.,s.x)*smoothstep(4.4,3.8,s.x);' },
  student: { x: 127, y: 228, sc: 1.08, head: { yaw: 68, pitch: 12, roll: -3 }, body: { yaw: 60, width: .85 }, skin: [.50, .35, .26], fem: 1, smile: .15, hair: ['braids', 0, 7.4],
    cloth: 'alb=vec3(.38,.13,.16);if(b.z>0.&&b.y>-15.+abs(b.x)*1.1)alb=vec3(.88,.88,.86);if(abs(abs(b.x)-11.)<2.3)alb=vec3(.13,.17,.27);' },
  phone: { x: 187, y: 223, sc: 1.14, head: { yaw: 80, roll: 5, pitch: -2 }, body: { yaw: 72 }, skin: [.41, .275, .20], smile: .6, beard: .85, hair: ['crop', .8, 6.6],
    arms: [{ name: 'a', sh: [-15, -9, 0], el: [-21, -29, 14], wr: [-14.5, -3.5, 12], n: [.8, 0, -.6], dir: [.2, 1, -.5], curl: [.6, .7, .8, .9], sleeve: 1.92 }],
    map: `{vec3 k=q-vec3(-9.4,-2.5,2.6);k.yz*=rot(-.35);float c=box(k,vec3(.5,6.6,3.2),.5);r=mn(r,vec2(c,9.));}`, mat: 'else if(m<9.5){alb=vec3(.05,.055,.07);g=.8;}',
    cloth: 'alb=vec3(.30,.32,.36);if(b.z>0.&&abs(b.x)<4.6-(-b.y-5.)*.08)alb=vec3(.86,.87,.90);' },
  lad: { x: 262, y: 226, sc: 1.12, head: { yaw: 50, pitch: 3 }, body: { yaw: 60, width: .95 }, skin: [.45, .31, .225], smile: .2, hair: ['afro', 1.7, 7.2], cloth: 'alb=mix(vec3(.80,.81,.80),vec3(.16,.36,.27),step(.5,fract(b.y*.115)));' },
  hijab: { x: 306, y: 226, sc: 1.1, head: { yaw: 74 }, body: { yaw: 70, width: .9 }, skin: [.49, .34, .25], fem: 1, smile: .5, hair: ['none'], ...HIJAB, cloth: 'alb=vec3(.11,.43,.44);' },
  uncle: { x: 350, y: 228, sc: 1.12, head: { yaw: 62, pitch: 4 }, body: { yaw: 70 }, skin: [.42, .285, .21], smile: .1, beard: .75, beardCol: [.62, .60, .58], hair: ['crop', .5, 6.2], hairCol: [.36, .35, .34],
    map: `{float c=ell(q-vec3(0,8.2,-.6),vec3(8.9,4.6,10.6));c=max(c,-(q.y-6.6));float k=ell(q-vec3(0,6.9,8.),vec3(6.2,1.,5.6));r=mn(r,vec2(min(c,k),8.));}
     {float l=sm(cap(p,vec3(4,-52,8),vec3(44,-50,10),8.5,7.),cap(p,vec3(44,-50,10),vec3(47,-92,12),7.,5.),3.);r=mn(r,vec2(l-folds(p)*.8,6.));}`,
    mat: 'else if(m>7.){alb=vec3(.36,.30,.24)*(.8+.3*n3(p*2.));}else{alb=vec3(.20,.20,.22);g=.02;}', arms: [{ name: 'a', sh: [-15, -10, 0], el: [-19, -36, 4], wr: [-12, -44, 28], n: [0, -1, 0], curl: [.5], sleeve: 1.9 }],
    cloth: 'alb=vec3(.33,.27,.22);if(b.z>0.&&abs(b.x)<3.8)alb=vec3(.72,.74,.78);', tile: [-46, -40, 110, 160] },
  front: { x: 463, y: 226, sc: 1.12, head: { yaw: 42, pitch: 2, roll: -4 }, body: { yaw: 55, width: .88 }, skin: [.52, .37, .27], fem: 1, smile: .9, hair: ['afro', 3.3, 7.6], hairCol: [.10, .07, .055], cloth: 'alb=vec3(.70,.32,.28);if(b.z>0.&&length(b.xy-vec2(0,-3))<8.)alb=skin;', expo: 1.12,
    arms: [{ name: 'a', sh: [-14, -10, 0], el: [-18, -36, 6], wr: [-6, -40, 28], sleeve: .8, n: [0, -1, 0] }] },
  driver: { x: 507, y: 224, sc: 1.12, head: { yaw: 82, pitch: 1 }, body: { yaw: 78, lean: -5 }, skin: [.42, .285, .205], smile: .3, beard: .7, hair: ['crop', .6, 6.2], cloth: 'alb=vec3(.52,.63,.74);if(b.z>0.&&abs(b.x)<3.4&&b.y>-12.)alb=vec3(.30,.38,.48);', expo: 1.05,
    arms: [{ name: 'a', sh: [-15, -9, 0], el: [-19, -31, 15], wr: [-13, -20, 37], n: [1, -.2, 0], dir: [.2, .55, 1], curl: [1.0], sleeve: 1.88 }, { name: 'b', sh: [14, -9, 0], el: [18, -26, 16], wr: [12, -10, 36], n: [-1, 0, 0], dir: [-.2, .6, 1], curl: [1.], sleeve: 1.88 }],
    map: `{vec3 w=p-vec3(43,-17,0);w.xy*=rot(.42);w=vec3(w.x,w.y,w.z);float t=length(vec2(length(w.yz)-17.5,w.x))-1.15;r=mn(r,vec2(t,9.));r=mn(r,vec2(cap(p,vec3(43,-17,0),vec3(58,-44,0),2.,3.),9.));}`, mat: 'else if(m>8.){alb=vec3(.07,.07,.075);g=.3;}', tile: [-46, -40, 112, 104] },
};

const WEYALA = {
  x: 394, y: 213, sc: 1.045, inside: 0, expo: .95, fold: .8, map0: 1, armCloth: 'alb=mix(vec3(.74,.57,.27),vec3(.62,.43,.18),.5*f3(p*.12));', head: { world: 1, off: [3, 13.5, 6], yaw: 38, pitch: 2, roll: -7 }, body: { yaw: 22, lean: -7, width: .9, deep: .95 }, skin: [.45, .315, .24], smile: 1, beard: .4, hair: ['crop', 1.1, 6.6],
  arms: [
    { name: 'grip', world: 1, sh: [-14, -9, 3], el: [-33, 9, 9], wr: [-29, 32, 3], dir: [.12, 1, -.1], n: [0, .1, -1], curl: [1.15, 1.2, 1.2, 1.3], sleeve: 1.3, mirror: 1 },
    { name: 'wave', world: 1, sh: [16, -10, 4], el: [33, -28, 14], wr: [55, -24, 27], dir: [.86, .52, .2], n: [-.45, .55, .75], curl: [.25, .2, .28, .4], spread: .5, sleeve: 1.3, mirror: -1, hk: 1.05 }],
  cloth: `float op0=4.2+max(0.,-b.y-8.)*.10;alb=vec3(.74,.57,.27);alb=mix(alb,vec3(.62,.43,.18),.5*f3(p*.12));if(abs(abs(b.x)-op0-1.8)<.18&&b.z>0.)alb*=.75;
   float op=4.2+max(0.,-b.y-8.)*.10+.8*n3(b*.2);if(b.z>0.&&abs(b.x)<op&&length(p.xy-vec2(24.,-20.))>8.)alb=abs(b.x)>op-.8?vec3(.45,.28,.08):vec3(.90,.89,.86);`,
  map: `{float l=sm(cap(p,vec3(-7,-55,-3),vec3(-12,-84,21),8.8,6.9),cap(p,vec3(-12,-84,21),vec3(-15,-109,-2),6.7,4.7),3.);
    l=min(l,sm(cap(p,vec3(9,-55,-3),vec3(17,-82,22),8.8,6.9),cap(p,vec3(17,-82,22),vec3(11,-109,-3),6.7,4.7),3.));l=sm(l,ell(p-vec3(1,-54,-2),vec3(15.,9.,10.5)),4.);
    {float kn=min(length(p-vec3(-12,-84,18)),length(p-vec3(17,-82,19)));float an=min(length(p-vec3(-15,-107,0)),length(p-vec3(11,-107,0)));float hp=length(p-vec3(1,-58,2));float cr=.5+.5*sin(p.y*1.15+abs(p.x)*.35+5.*n3(p*.14)+1.5*n3(p*.45));l-=folds(p*vec3(1.1,.8,1.1))*.35+cr*cr*cr*(.9*exp(-kn*kn/90.)+1.2*exp(-an*an/60.)+.8*exp(-hp*hp/90.)+.15);}r=mn(r,vec2(l*.85,6.));
    float s=ell(p-vec3(-17.5,-113.5,8.),vec3(5.9,5.2,13.5));s=min(s,ell(p-vec3(12.5,-113.5,8.),vec3(5.9,5.2,13.5)));s=max(s,-(p.y+117.5));r=mn(r,vec2(s,7.));
    
    vec3 z=b-vec3(0,-49,-.5);z.y+=z.x*.12;float be=max(ell(vec3(z.x,0,z.z),vec3(15.8,9,12.4)),abs(z.y)-1.5);r=mn(r,vec2(be,10.));
    float bg=box(b-vec3(3.,-50,14.),vec3(7.5,4.6,2.6),2.)-.4*n3(p*.5);r=mn(r,vec2(bg,10.));}`,
  mat: `else if(m<6.5){alb=mix(vec3(.34,.32,.29),vec3(.56,.53,.47),clamp(.15+.55*smoothstep(4.,28.,p.z)*n3(p*.3)+.2*f3(p*.6),0.,1.));alb*=.88+.2*n3(vec3(p.x*4.,p.y*1.2,p.z));}
   else if(m<7.5){alb=p.y<-115.6?vec3(.72,.70,.66):vec3(.13,.12,.13);g=.15;if(p.z>9.&&abs(fract(p.z*.45)-.5)<.16&&p.y>-113.)alb=vec3(.7);}
   else if(m<9.5){alb=vec3(.52,.60,.44);}
   else{alb=vec3(.085,.075,.075);g=.22;if(abs(b.y+48.3)<.35)alb=vec3(.45,.43,.4);}`,
  tile: [-52, -52, 152, 180],
};
