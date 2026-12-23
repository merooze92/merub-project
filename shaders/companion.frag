#include <flutter/runtime_effect.glsl>
precision highp float;

uniform vec2 size;
uniform float style;
uniform float breath;
uniform float tilt;
uniform float yaw;
uniform vec2 gaze;
uniform float blink;
uniform float wave;
uniform float wrist;
uniform float joy;
uniform float surprise;
uniform float wink;
uniform float hop;
uniform float pixelRatio;
uniform float scene;
uniform float phase;
uniform float pose;
uniform float wheel;
out vec4 fragColor;

const vec3 skin = vec3(1.,.713,.518);
const vec3 hair = vec3(.225,.115,.123);
const vec3 ink = vec3(.135,.057,.08);
const vec3 milk = vec3(.98,1.,1.);
const vec3 mint = vec3(.12,.86,.76);
const vec3 gold = vec3(1.,.68,.17);

mat2 rot(float a) {
  return mat2(cos(a),sin(a),-sin(a),cos(a));
}

// Orthographic camera. Each joint has its own local ray and normal basis.
// Find the front intersection in scaled unit-sphere space.
float hit(vec3 origin, vec3 dir, vec3 radii) {
  vec3 o=origin/radii, d=dir/radii;
  float a=dot(d,d), b=dot(d,o), c=dot(o,o)-1.;
  float h=b*b-a*c;
  return h<0. ? -1000. : (sqrt(max(h,0.))-b)/a;
}

vec3 light(vec3 albedo, vec3 n, float sheen) {
  vec3 key=normalize(vec3(-.55,.8,.8));
  float diffuse=max(0.,dot(n,key));
  float rim=pow(max(0.,1.-n.z),2.);
  float spec=pow(max(0.,dot(n,normalize(key+vec3(0.,0.,1.)))),26.);
  return albedo*(vec3(.64,.57,.62)+.59*diffuse)
    +vec3(.23,.48,.52)*rim+vec3(1.,.91,.82)*spec*sheen;
}

void part(inout vec4 front, vec3 o, vec3 d, mat3 basis, vec3 center, vec3 r,
          vec3 color, float angle, float gloss) {
  mat2 spin=rot(-angle);
  vec3 p=o-center;
  p.xy=spin*p.xy;
  vec3 ray=vec3(spin*d.xy,d.z);
  float z=hit(p,ray,r);
  if(z>front.w){
    vec3 n=normalize((p+ray*z)/(r*r));
    n.xy=rot(angle)*n.xy;
    front=vec4(light(color,basis*n,gloss),z);
  }
}

float disk(vec2 uv, vec2 r) {
  return 1.-smoothstep(.90,1.06,length(uv/r));
}

vec3 face(vec3 p,vec3 n) {
  float side=p.x<0.?-1.:1.;
  vec2 eye=vec2(abs(p.x)-10.,p.y+2.4);
  vec3 c=light(skin,n,.084);
  c=mix(c,vec3(.98,.33,.36),.39*exp(-dot((eye-vec2(3.,-6.))/vec2(5.,3.3),(eye-vec2(3.,-6.))/vec2(5.,3.3))));
  c*=1.-.18*disk(eye-vec2(0.,1.),vec2(6.,7.5));
  float lid=max(blink,side>0.?wink:0.);
  float h=5.6*(1.-lid)+.18+surprise;
  vec2 iris=eye-vec2(gaze.x*side,gaze.y);
  float openEye=disk(eye,vec2(4.65,h));
  vec3 pupil=mix(vec3(.27,.105,.045),vec3(.54,.26,.1),smoothstep(-1.,4.,-iris.y));
  pupil=mix(pupil,ink,disk(iris,vec2(3.15,4.15)));
  pupil=mix(pupil,milk,disk(iris-vec2(-1.25*side,2.15),vec2(1.3,1.45)));
  pupil=mix(pupil,milk,disk(iris-vec2(1.6*side,-1.8),vec2(.56)));
  vec3 sclera=mix(milk,pupil,disk(iris,vec2(3.85,5.04)));
  c=mix(c,ink,disk(eye-vec2(0.,.42),vec2(5.,h+.48)));
  c=mix(c,sclera,openEye*(1.-smoothstep(.7,.95,lid)));
  vec2 brow=eye-vec2(0.,8.8+surprise*2.+joy);
  brow.y+=.052*brow.x*brow.x+.07*brow.x;
  c=mix(c,hair,disk(brow,vec2(4.7,1.13)));
  vec2 m=vec2(p.x,p.y+11.-.065*p.x*p.x*(1.-surprise));
  float width=5.4+joy*1.6-2.3*surprise;
  float height=1.35+joy*2.+surprise*2.3;
  vec3 smile=mix(vec3(.27,.04,.06),vec3(1.,.37,.48),disk(m+vec2(0.,height),vec2(width*.79,height*.81)));
  smile=mix(smile,milk,joy*smoothstep(.2,1.1,m.y));
  return mix(c,smile,disk(m,vec2(width,height)));
}

// Bevelled solids for the leather wallet, cash and enamel car body.
void bevel(inout vec4 front, vec3 o, vec3 center, vec2 halfSize, float radius, vec3 color){
  vec2 p=o.xy-center.xy;
  vec2 edge=sign(p)*max(abs(p)-halfSize+radius,vec2(0.));
  float h=radius*radius-dot(edge,edge);
  if(h>0. && center.z+sqrt(h)>front.w){
    front=vec4(light(color,normalize(vec3(edge,sqrt(h))),.21),center.z+sqrt(h));
  }
}

void roadster(inout vec4 front,vec3 o){
  vec3 enamel=vec3(.98,.29,.18);
  vec3 tire=vec3(.09,.12,.19);
  vec3 d=vec3(0.,0.,1.);
  mat3 id=mat3(1.);
  part(front,o,d,id,vec3(24.,47.,18.),vec3(2.,14.,2.),tire,.6,.12);
  part(front,o,d,id,vec3(17.,55.,19.),vec3(3.,10.,3.),tire,.85,.13);
  part(front,o,d,id,vec3(5.,48.,14.),vec3(9.,4.,5.),vec3(.12,.53,.72),.38,.08);
  part(front,o,d,id,vec3(12.,52.,22.),vec3(5.,5.,5.),skin,0.,.12);
  part(front,o,d,id,vec3(34.,49.,21.),vec3(4.,13.,3.),vec3(.56,.93,1.),.42,.6);
  bevel(front,o,vec3(0.,31.,24.),vec2(51.,15.),10.,enamel);
  bevel(front,o,vec3(0.,23.,33.),vec2(52.,3.),2.,mint);
  part(front,o,d,id,vec3(46.,36.,35.),vec3(5.,5.,3.),vec3(1.,.96,.64),0.,.4);
  part(front,o,d,id,vec3(-3.,39.,35.),vec3(5.,1.6,2.),milk,0.,.22);
  for(int i=0;i<2;i++){
    vec2 hub=vec2(i==0?-31.:31.,17.);
    part(front,o,d,id,vec3(hub,34.),vec3(13.,13.,6.),tire,0.,.15);
    part(front,o,d,id,vec3(hub,39.),vec3(8.,8.,3.),milk,0.,.14);
    for(int j=0;j<3;j++){
      vec2 lug=hub+rot(-wheel+float(j)*2.094)*vec2(5.,0.);
      part(front,o,d,id,vec3(lug,42.),vec3(1.9),tire,0.,.1);
    }
    part(front,o,d,id,vec3(hub,42.),vec3(3.1),gold,0.,.25);
  }
}

vec4 renderCompanion(vec2 uv){
  vec3 o=vec3((uv.x-.5)*114.,(1.-uv.y)*114.-hop,0.);
  vec3 d=vec3(0.,0.,1.);
  mat3 id=mat3(1.);
  vec4 front=vec4(0.,0.,0.,-900.);
  bool girl=style>1.5;
  bool boy=style>.5&&!girl;
  vec3 coat=girl?vec3(.67,.50,.96):boy?vec3(.06,.51,.62):vec3(.08,.72,.60);
  vec3 trim=girl?vec3(1.,.58,.66):mint;
  bool fashion=scene==2.;
  bool budget=scene==3.;
  bool search=scene==4.;
  bool travel=scene==5.;
  if(fashion){coat=vec3(.83,.24,.52);trim=vec3(1.,.75,.32);}
  if(budget){coat=vec3(.09,.21,.36);trim=milk;}
  if(search){coat=vec3(.72,.45,.22);trim=vec3(.94,.3,.13);}
  if(travel){coat=vec3(.12,.53,.72);trim=gold;}
  vec3 denim=vec3(.115,.18,.29);
  if(!travel)for(int i=0;i<2;i++){
    float s=i==0?-1.:1.;
    part(front,o,d,id,vec3(s*7.,17.,0.),vec3(6.4,12.,7.),denim,s*.07,.035);
    part(front,o,d,id,vec3(s*8.,8.,3.),vec3(7.7,4.9,10.),milk,s*.1,.1);
    part(front,o,d,id,vec3(s*8.,10.,9.),vec3(6.,2.25,5.),trim,s*.1,.08);
  }
  vec3 world=o;
  if(travel){
    o.xy=(o.xy-vec2(-6.,20.+sin(phase*7.)*.85))/.81;
  }
  o.y-=breath;
  part(front,o,d,id,vec3(0.,36.,0.),vec3(16.,18.,12.),coat,0.,.06);
  part(front,o,d,id,vec3(0.,26.,0.),vec3(15.,4.,11.),coat*.83,0.,.08);
  part(front,o,d,id,vec3(0.,47.,0.),vec3(18.,7.,13.),trim*.8,0.,.05);
  part(front,o,d,id,vec3(0.,39.,11.),vec3(1.,9.,1.),milk,0.,.04);
  part(front,o,d,id,vec3(-7.,36.,10.),vec3(3.3,3.3,1.3),gold,0.,.16);
  if(!travel)for(int i=0;i<2;i++){
    float s=i==0?-1.:1.;
    float a=i==0?.18:.24+1.84*wave;
    if(fashion && i==0)a=.86;
    if(budget && i==1)a=.96;
    if(search && i==1)a=1.36+.18*pose;
    vec2 u=vec2(s*sin(a),-cos(a));
    vec2 shoulder=vec2(s*14.,43.);
    vec2 elbow=shoulder+u*13.;
    float b=i==0?-.18:.12+wave*(2.09+wrist);
    if(fashion && i==0)b=-.9;
    if(budget && i==1)b=2.99;
    if(search && i==1)b=3.05+.35*pose;
    vec2 v=vec2(s*sin(b),-cos(b));
    vec2 hand=elbow+v*13.;
    part(front,o,d,id,vec3(shoulder+6.*u,1.),vec3(5.7,10.,6.),coat,s*a,.07);
    part(front,o,d,id,vec3(elbow+5.*v,4.),vec3(5.,9.,5.),coat,s*b,.07);
    part(front,o,d,id,vec3(hand-3.*v,5.),vec3(5.1,3.,5.),trim,s*b,.1);
    part(front,o,d,id,vec3(hand+2.*v,7.),vec3(5.,6.4,5.),skin,s*b,.12);
    part(front,o,d,id,vec3(hand+vec2(-s*3.7,1.),10.),vec3(2.4,3.,2.7),skin,-s*.65,.1);
    if(i==1 && fashion && pose>.42){
      part(front,o,d,id,vec3(hand+vec2(-1.,6.),11.),vec3(2.6,6.4,2.5),skin,.12,.15);
    }
    if(i==1 && budget){
      vec3 leather=vec3(.60,.25,.11);
      vec3 w=vec3(hand+vec2(-3.,.5),15.);
      bevel(front,o,w+vec3(0.,4.+pose*8.,0.),vec2(13.,4.+pose*5.),2.,leather*.83);
      bevel(front,o,w+vec3(0.,pose*9.,3.),vec2(11.,6.),1.,mint);
      part(front,o,d,id,w+vec3(0.,pose*9.,5.),vec3(3.1,3.1,1.),vec3(.06,.48,.36),0.,.1);
      bevel(front,o,w+vec3(0.,-2.,6.),vec2(13.,7.),2.8,leather);
      bevel(front,o,w+vec3(8.,-2.,9.),vec2(6.,3.),1.8,leather*1.28);
      part(front,o,d,id,w+vec3(5.,-2.,11.),vec3(1.8),gold,0.,.28);
      part(front,o,d,id,w+vec3(-7.,-8.,8.),vec3(4.,2.9,3.),skin,.1,.12);
    }
    if(i==1 && search){
      vec2 lens=hand+vec2(-5.-6.*pose,17.);
      part(front,o,d,id,vec3((lens+hand)*.5,30.),vec3(2.2,11.,2.),hair,.41,.1);
      part(front,o,d,id,vec3(hand,32.),vec3(4.8),skin,0.,.1);
      part(front,o,d,id,vec3(lens,34.),vec3(12.,12.,3.),gold,0.,.4);
      part(front,o,d,id,vec3(lens,37.),vec3(10.,10.,3.),vec3(.18,.67,.78),0.,.48);
      part(front,o,d,id,vec3(lens+vec2(-4.,4.),40.),vec3(1.6,3.4,1.),milk,-.6,.1);
    }
    if(i==1 && wave>.15 && !fashion){
      for(int j=0;j<3;j++){
        float offset=float(j)-1.;
        vec2 finger=hand+v*(7.-abs(offset)*.8)+vec2(v.y,-v.x)*offset*2.7;
        part(front,o,d,id,vec3(finger,7.),vec3(1.66,3.,2.),skin,b+.16*offset,.06);
      }
    }
  }

  if(budget){
    part(front,o,d,id,vec3(0.,39.,12.),vec3(3.,8.,1.7),mint,0.,.12);
    part(front,o,d,id,vec3(0.,45.,14.),vec3(3.3),mint,0.,.12);
  }
  if(fashion){
    part(front,o,d,id,vec3(0.,34.,13.),vec3(2.,20.,1.),denim,.81,.08);
    bevel(front,o,vec3(-12.,27.,14.),vec2(9.,6.5),3.,denim);
    part(front,o,d,id,vec3(-12.,27.,18.),vec3(2.4),gold,0.,.21);
  }
  float cs=cos(yaw),sn=sin(yaw);
  mat3 turn=mat3(cs,0.,-sn, 0.,1.,0., sn,0.,cs);
  mat3 roll=mat3(rot(tilt));
  mat3 basis=roll*turn;
  vec3 q=o-vec3(0.,73.,4.);
  vec3 local=q*basis, ray=d*basis;
  // Ray origin is in the global camera plane, including head depth.
  part(front,local,ray,basis,vec3(0.,4.,-6.),vec3(29.,29.,22.),hair,0.,.18);
  for(int i=0;i<2;i++){
    float s=i==0?-1.:1.;
    if(girl){
      part(front,local,ray,basis,vec3(23.*s,21.,-5.),vec3(10.,11.,11.),hair,.1,.19);
      part(front,local,ray,basis,vec3(25.*s,14.,3.),vec3(6.,3.,6.),trim,s*.42,.2);
    }
    part(front,local,ray,basis,vec3(25.*s,-4.,0.),vec3(5.5,7.,5.),skin,0.,.1);
    if(girl)part(front,local,ray,basis,vec3(27.*s,-10.,4.),vec3(2.3),gold,0.,.4);
  }
  vec3 r=vec3(26.7,25.,23.8);
  float z=hit(local,ray,r);
  if(z>front.w){
    vec3 p=local+z*ray;
    front=vec4(face(p,basis*normalize(p/(r*r))),z);
  }
  part(front,local,ray,basis,vec3(0.,-6.,23.),vec3(2.6,2.3,2.4),skin,0.,.18);
  part(front,local,ray,basis,vec3(-21.,11.,10.),vec3(6.,12.,7.),hair,-.34,.18);
  part(front,local,ray,basis,vec3(21.,11.,10.),vec3(6.,12.,7.),hair,.34,.18);
  part(front,local,ray,basis,vec3(-9.,19.,boy||girl?13.:10.),vec3(17.,8.4,10.),hair,.42,.15);
  part(front,local,ray,basis,vec3(13.,18.,boy||girl?13.:10.),vec3(13.,7.,9.),hair,-.55,.16);
  if(girl){
    part(front,local,ray,basis,vec3(17.,17.,22.),vec3(4.,1.4,1.4),gold,-.6,.4);
    part(front,local,ray,basis,vec3(16.,14.,22.),vec3(3.,1.,1.),trim,-.6,.35);
  }
  if(boy){
    part(front,local,ray,basis,vec3(-3.,26.,6.),vec3(19.,9.,14.),hair,.22,.16);
    part(front,local,ray,basis,vec3(9.,25.,8.),vec3(13.,8.,11.),hair,.45,.16);
  }else if(!girl){
    part(front,local,ray,basis,vec3(0.,22.,1.),vec3(28.,13.,22.),mint,0.,.08);
    part(front,local,ray,basis,vec3(0.,23.,10.),vec3(28.,5.4,16.),coat,0.,.08);
  }
  if(search){
    vec3 tweed=vec3(.71,.42,.19);
    part(front,local,ray,basis,vec3(0.,24.,10.),vec3(27.,11.,22.),tweed,0.,.06);
    part(front,local,ray,basis,vec3(0.,20.,21.),vec3(27.,4.,14.),hair,0.,.06);
    part(front,local,ray,basis,vec3(0.,16.,24.),vec3(33.,4.,14.),tweed,0.,.1);
  }
  if(search && pose>.72){
    vec2 star=world.xy-vec2(40.,80.);
    float reach=(pose-.72)*32.;
    if(abs(star.x)*abs(star.y)<reach*.64 && length(star)<reach)
      front=vec4(vec3(1.,.78,.21),60.);
  }
  if(travel)roadster(front,world);
  vec2 floorPos=vec2(world.x/(travel?46.:19.),(world.y+hop-4.)/3.);
  float shadow=.38*exp(-dot(floorPos,floorPos));
  return front.w> -900.?vec4(front.rgb,1.):vec4(vec3(.01,.095,.12)*shadow,shadow);
}

// Subpixel coverage keeps tiny eyes, fingers and hair edges smooth on desktop.
void main(){
  vec2 pos=FlutterFragCoord().xy;
  vec4 result=vec4(0.);
  for(int i=0;i<4;i++){
    if(pixelRatio>=1.8 && i>0)break;
    vec2 delta=vec2(i==0||i==2?-.25:.25,i<2?-.25:.25);
    if(pixelRatio>=1.8)delta=vec2(0.);
    result+=renderCompanion((pos+delta)/size);
  }
  fragColor=result*(pixelRatio>=1.8?1.:.25);
}
