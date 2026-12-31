// Shared GLSL (noise, distance fields, lights, tone curve) + WebGL helpers.
const GL_COMMON = `
precision highp float;
uniform float dusk;
float h1(float n){return fract(sin(n)*43758.5453);}
float h2(vec2 p){p=fract(p*vec2(.1031,.1030));p+=dot(p,p.yx+33.33);return fract((p.x+p.y)*p.y*7.13);}
float h3(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+1.),f.x),f.y);}
float n3(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
            mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+1.),f.x),f.y),f.z);}
float f2(vec2 p){return n2(p)*.5+n2(p*2.03+7.)*.25+n2(p*4.1+3.)*.15+n2(p*8.3)*.1;}
float f3(vec3 p){return n3(p)*.55+n3(p*2.1+5.)*.28+n3(p*4.3)*.17;}
vec3 lin(vec3 c){return pow(c,vec3(2.2));}
vec3 tone(vec3 x){x*=mix(1.0,1.0,dusk);x=clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);return pow(x,vec3(1./2.2));}
`;
const GL_SDF = `
float sm(float a,float b,float k){float h=max(k-abs(a-b),0.)/k;return min(a,b)-h*h*k*.25;}
float sx(float a,float b,float k){return -sm(-a,-b,k);}
float ell(vec3 p,vec3 r){float a=length(p/r),b=length(p/(r*r));return a*(a-1.)/max(b,1e-4);}
float cap(vec3 p,vec3 a,vec3 b,float ra,float rb){vec3 q=p-a,e=b-a;float h=clamp(dot(q,e)/dot(e,e),0.,1.);return length(q-e*h)-mix(ra,rb,h);}
float box(vec3 p,vec3 b,float r){vec3 q=abs(p)-b+r;return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.)-r;}
mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,s,-s,c);}
`;
const VS = `attribute vec2 a;varying vec2 uv;void main(){uv=a*.5+.5;gl_Position=vec4(a,0,1);}`;

function glRun(fsrc, w, h, uniforms = {}, textures = {}) {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  const gl = c.getContext('webgl', { premultipliedAlpha: true, alpha: true, preserveDrawingBuffer: true, antialias: false });
  const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o);
    if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) { const l = gl.getShaderInfoLog(o); const n = +(/0:(\d+)/.exec(l) || [])[1];
      throw new Error(l + '\n' + s.split('\n').slice(Math.max(0, n - 3), n + 2).join('\n')); } return o; };
  const p = gl.createProgram(); gl.attachShader(p, sh(gl.VERTEX_SHADER, VS)); gl.attachShader(p, sh(gl.FRAGMENT_SHADER, fsrc)); gl.linkProgram(p);
  if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
  gl.useProgram(p);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0); gl.bindAttribLocation(p, 0, 'a'); gl.vertexAttribPointer(gl.getAttribLocation(p, 'a'), 2, gl.FLOAT, false, 0, 0);
  for (const [k, v] of Object.entries(uniforms)) { const l = gl.getUniformLocation(p, k); if (l) Array.isArray(v) ? gl['uniform' + v.length + 'f'](l, ...v) : gl.uniform1f(l, v); }
  let i = 0;
  for (const [k, cv] of Object.entries(textures)) { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, cv);
    for (const q of [[gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR]]) gl.texParameteri(gl.TEXTURE_2D, ...q);
    gl.uniform1i(gl.getUniformLocation(p, k), i++); }
  gl.viewport(0, 0, w, h); gl.drawArrays(gl.TRIANGLES, 0, 3);
  const out = document.createElement('canvas'); out.width = w; out.height = h; out.getContext('2d').drawImage(c, 0, 0);
  gl.getExtension('WEBGL_lose_context').loseContext();
  return out;
}

// Orthographic ray-marched tile. `map` = GLSL "vec2 map(vec3 p)" (dist, material); `col` = GLSL "void mat(float m,vec3 p,vec3 n,inout vec3 alb,inout float gl,inout float sss)".
function sdfTile({ map, col, x, y, w, h, ox, oy, sc, inside = 0, depth = 70, dusk = 0, bump = '' , expo = 1}, S) {
  const fs = GL_COMMON + GL_SDF + `
uniform vec4 tile;uniform vec4 org;uniform float inside,depth,expo;varying vec2 uv;
${map}
${col}
vec3 nrm(vec3 p){vec2 e=vec2(.12,-.12);return normalize(e.xyy*map(p+e.xyy).x+e.yyx*map(p+e.yyx).x+e.yxy*map(p+e.yxy).x+e.xxx*map(p+e.xxx).x);}
float shad(vec3 p,vec3 l){float r=1.,t=1.2;for(int i=0;i<26;i++){float d=map(p+l*t).x;r=min(r,.5+.5*d/(.09*t));if(r<0.)break;t+=clamp(d,.5,5.);if(t>55.)break;}r=clamp(r,0.,1.);return r*r*(3.-2.*r);}
float ao(vec3 p,vec3 n){float o=0.,s=1.;for(int i=1;i<6;i++){float h=float(i*i)*.42;o+=(h-map(p+n*h).x)*s/h*.42;s*=.72;}return clamp(1.-o*.62,0.,1.);}
void main(){
 vec2 u=vec2(tile.x+uv.x*tile.z, tile.y+(1.-uv.y)*tile.w); // taxi units
 vec3 p=vec3((u.x-org.x)/org.z,-(u.y-org.y)/org.z,depth);
 float t=0.;vec2 r;float hit=0.;
 for(int i=0;i<150;i++){r=map(p);if(r.x<.03){hit=1.;break;}p.z-=max(r.x*.72,.02);if(p.z<-depth)break;}
 if(hit<.5){gl_FragColor=vec4(0);return;}
 vec3 n=nrm(p);vec3 alb=vec3(.5);float g=.1,sss=0.;mat(r.y,p,n,alb,g,sss);n=normalize(n);alb=lin(alb);
 vec3 v=vec3(0,0,1);float a=ao(p,n);vec3 c;
 vec3 L=normalize(vec3(.42,.72,.62));
 if(inside<.5){
  float sh=shad(p+n*.3,L);float nl=dot(n,L);
  vec3 d3=sss>0.?clamp((vec3(nl)+vec3(.30,.19,.15)*sss)/(1.+vec3(.30,.19,.15)*sss),0.,1.):vec3(max(nl,0.));
  vec3 sun=mix(vec3(2.25,2.08,1.82),vec3(.10,.08,.12),dusk);
  vec3 sky=mix(vec3(.50,.60,.76),vec3(.10,.135,.25),dusk);
  vec3 gnd=mix(vec3(.34,.30,.26),vec3(.05,.045,.06),dusk);
  vec3 amb=mix(gnd,sky,.5+.5*n.y)*(.35+.65*a);
  c=alb*(sun*d3*mix(vec3(sh),vec3(1),vec3(.10,.03,.02)*sss)+amb);
  vec3 hv=normalize(L+v);float nh=max(dot(n,hv),0.);
  c+=sun*g*pow(nh,mix(14.,60.,g))*sh*max(nl,0.);
  float f=pow(1.-max(n.z,0.),3.);c+=sky*f*(.05+.3*g)*a*(.5+.5*n.y);
  c+=dusk*alb*vec3(1.,.55,.22)*1.5*max(dot(n,normalize(vec3(-.35,.25,-.55))),0.)*a; c+=dusk*alb*vec3(.55,.37,.25)*(.12+pow(max(dot(n,normalize(vec3(.55,.25,.8))),0.),1.5))*a;
 }else{
  vec3 K=normalize(vec3(.25,.42,.86));float nl=dot(n,K);
  vec3 d3=clamp((vec3(nl)+vec3(.28,.18,.14)*sss)/(1.+vec3(.28,.18,.14)*sss),0.,1.);
  float top=smoothstep(30.,-8.,-p.y*0.+abs(0.)); 
  vec3 day=alb*(vec3(1.02,1.02,1.0)*d3*(.45+.55*shad(p+n*.3,K))+vec3(.17,.19,.22)*(.6+.4*n.y)*a);
  day+=vec3(.95,1.,1.05)*g*pow(max(dot(n,normalize(K+v)),0.),22.)*.5;
  float rim=pow(1.-max(n.z,0.),2.2);day+=(alb*.9+.05)*vec3(.95,1.05,1.15)*rim*.95*a*smoothstep(-.4,.5,n.y+abs(n.x)*.6);
  vec3 W=normalize(vec3(.15,.86,.42));
  vec3 nt=alb*(vec3(2.5,1.42,.62)*max(dot(n,W)*.8+.2,0.)*(.3+.7*a)*(.4+.6*shad(p+n*.3,W))+vec3(.30,.17,.09)*a);
  nt+=vec3(1.6,.9,.4)*g*pow(max(dot(n,normalize(W+v)),0.),18.)*.5;
  c=mix(day,nt,dusk);
 }
 gl_FragColor=vec4(tone(c*expo),1);
}`;
  return glRun(fs, Math.round(w * S), Math.round(h * S), { tile: [x, y, w, h], org: [ox, oy, sc, 0], inside, depth, dusk, expo });
}
