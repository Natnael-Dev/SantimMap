// Roof load. Coordinates are taxi units, origin at (120,159), y up.
const CARGO = {
  x: 44, y: 92, w: 160, h: 72, ox: 120, oy: 159, sc: 1, inside: 0,
  map: `
vec2 mn(vec2 a,vec2 b){return a.x<b.x?a:b;}
float sack(vec3 p,vec3 c,vec3 r,float s){vec3 q=p-c;vec3 k=q/r;float d=(pow(pow(abs(k.x),3.2)+pow(length(k.yz),3.2),1./3.2)-1.)*min(r.y,r.z);float w=f3(q*.13+s)*3.2+(1.-abs(n3(q*vec3(.22,.12,.2)+s)-.5)*2.)*1.6;return (d-w+2.)*.75;}
float spir(vec2 q){return length(q);}
vec2 map(vec3 p){
 vec2 r=vec2(sack(p,vec3(-44,13.5,0),vec3(27,14.5,17),1.),1.);
 r=mn(r,vec2(sack(p,vec3(-40,38.5,-2),vec3(24,13.,15),5.),2.));
 // mattress roll, end on
 {vec3 q=p-vec3(5,21,2);float a=atan(q.y,q.x),l=length(q.xy*vec2(.97,1.04))+1.3*(n2(q.xy*.13+3.)-.5);float e=l-20.5-.8*n2(vec2(a*2.,1.))-.5*sin(a*3.);
  float sp=abs(fract((l*1.+a*5./6.2832*1.)/5.)-.5)*2.;float zz=abs(q.z)-20.+3.2*smoothstep(.35,.0,1.-sp)-.8*sp*0.+.12*l;
  float d=length(max(vec2(e+3.,zz+3.),0.))-3.+min(max(e+3.,zz+3.),0.);r=mn(r,vec2(d*.6,3.));}
 // jerrycan
 {vec3 q=p-vec3(42,17,3);q.xy*=rot(-.05);float d=box(q,vec3(13.5,15.5,9.),3.4);
  d=max(d,-box(q-vec3(1.,13.,0),vec3(6.4,3.4,20.),1.6));
  float rb=min(abs(dot(q.xy,vec2(.66,.75))),abs(dot(q.xy,vec2(-.66,.75))));d-=.8*smoothstep(1.6,.5,rb)*step(length(q.xy/vec2(11.,12.)),1.);
  d=min(d,cap(q,vec3(-6.5,16,0),vec3(8.,16.6,0),1.9,1.9));d=min(d,max(length(q.xz-vec2(-10.,0))-3.2,abs(q.y-17.)-2.6)-.2);
  r=mn(r,vec2(d*.8,q.y>14.6&&q.x<-6.6?5.:4.));}
 // small blanket bundle in front, tucked behind the can
 r=mn(r,vec2(sack(p,vec3(67,11,-4),vec3(15,11.,12),9.),6.));
 // ropes
 {float d=1e3;float a=sack(p,vec3(-44,13.5,0),vec3(27,14.5,17),1.),b=sack(p,vec3(-40,38.5,-2),vec3(24,13.,15),5.);float s=min(a,b);
  float pl=min(abs(p.x+55.+p.y*.12),abs(p.x+31.-p.y*.10));d=length(vec2(max(s,-1.),pl))-.95;
  vec3 q=p-vec3(5,21,2);d=min(d,length(vec2(length(q.xy)-21.6,q.z-16.))-.9);d=min(d,length(vec2(abs(q.y-q.x*.15)-.0,q.z-19.4+.13*abs(q.x)))-.75+step(23.,length(q.xy))*9.);
  r=mn(r,vec2(d*.8,7.));}
 return r;}`,
  col: `void mat(float m,vec3 p,vec3 n,inout vec3 alb,inout float g,inout float sss){
 if(m<1.5){float w=p.x+p.y*.3;alb=vec3(.80,.79,.73);float s=fract(w*.075);if(s<.22)alb=vec3(.20,.42,.60);else if(s>.42&&s<.5)alb=vec3(.70,.28,.24);alb*=.90+.10*step(.5,fract(p.x*1.1))+.05*step(.5,fract(p.y*1.1));g=.12;}
 else if(m<2.5){alb=vec3(.62,.53,.38);alb*=.82+.14*n2(p.xy*vec2(1.8,.5))+.12*n2(p.xy*vec2(.5,2.));}
 else if(m<3.5){vec3 q=p-vec3(5,21,2);float a=atan(q.y,q.x),l=length(q.xy*vec2(.97,1.04))+1.3*(n2(q.xy*.13+3.)-.5);float sp=abs(fract((l+a*5./6.2832)/5.)-.5)*2.;
  alb=mix(vec3(.74,.66,.47),vec3(.40,.25,.17),smoothstep(.74,.90,sp));if(l>18.5){float f=n2(vec2(a*9.,q.z*.4));alb=mix(vec3(.42,.20,.22),vec3(.74,.66,.55),smoothstep(.6,.68,f));}alb*=.88+.2*n2(q.xy*.8);}
 else if(m<4.5){alb=vec3(.78,.58,.10)*(.86+.18*f2(p.xy*.2));alb=mix(alb,vec3(.52,.43,.30),.5*smoothstep(12.,2.,p.y)*n2(p.xy*.5));g=.28;}
 else if(m<5.5){alb=vec3(.62,.12,.10);g=.3;}
 else if(m<6.5){float c=step(.5,fract(p.x*.16+p.y*.05)),d=step(.5,fract(p.y*.17));alb=mix(mix(vec3(.20,.30,.26),vec3(.44,.20,.20),c),vec3(.62,.56,.44),d*.5);}
 else {alb=vec3(.14,.26,.48)*(.7+.5*step(.5,fract((p.x+p.y+p.z)*.55)));}
 alb*=.93+.12*n3(p*1.7);}`,
};
