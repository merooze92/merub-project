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

vec4 renderCompanion(vec2 uv){
  vec3 o=vec3((uv.x-.5)*114.,(1.-uv.y)*114.-hop,0.);
  vec3 d=vec3(0.,0.,1.);
  mat3 id=mat3(1.);
  vec4 front=vec4(0.,0.,0.,-900.);
  bool girl=style>1.5;
  bool boy=style>.5&&!girl;
  vec3 coat=girl?vec3(.67,.50,.96):boy?vec3(.06,.51,.62):vec3(.08,.72,.60);
  vec3 trim=girl?vec3(1.,.58,.66):mint;
  vec3 denim=vec3(.115,.18,.29);
  for(int i=0;i<2;i++){
    float s=i==0?-1.:1.;
    part(front,o,d,id,vec3(s*7.,17.,0.),vec3(6.4,12.,7.),denim,s*.07,.035);
    part(front,o,d,id,vec3(s*8.,8.,3.),vec3(7.7,4.9,10.),milk,s*.1,.1);
    part(front,o,d,id,vec3(s*8.,10.,9.),vec3(6.,2.25,5.),trim,s*.1,.08);
  }
  o.y-=breath;
  part(front,o,d,id,vec3(0.,36.,0.),vec3(16.,18.,12.),coat,0.,.06);
  part(front,o,d,id,vec3(0.,26.,0.),vec3(15.,4.,11.),coat*.83,0.,.08);
  part(front,o,d,id,vec3(0.,47.,0.),vec3(18.,7.,13.),trim*.8,0.,.05);
  part(front,o,d,id,vec3(0.,39.,11.),vec3(1.,9.,1.),milk,0.,.04);
  part(front,o,d,id,vec3(-7.,36.,10.),vec3(3.3,3.3,1.3),gold,0.,.16);
  for(int i=0;i<2;i++){
    float s=i==0?-1.:1.;
    float a=i==0?.18:.24+1.84*wave;
    vec2 u=vec2(s*sin(a),-cos(a));
    vec2 shoulder=vec2(s*14.,43.);
    vec2 elbow=shoulder+u*13.;
    float b=i==0?-.18:.12+wave*(2.09+wrist);
    vec2 v=vec2(s*sin(b),-cos(b));
    vec2 hand=elbow+v*13.;
    part(front,o,d,id,vec3(shoulder+6.*u,1.),vec3(5.7,10.,6.),coat,s*a,.07);
    part(front,o,d,id,vec3(elbow+5.*v,4.),vec3(5.,9.,5.),coat,s*b,.07);
    part(front,o,d,id,vec3(hand-3.*v,5.),vec3(5.1,3.,5.),trim,s*b,.1);
    part(front,o,d,id,vec3(hand+2.*v,7.),vec3(5.,6.4,5.),skin,s*b,.12);
    part(front,o,d,id,vec3(hand+vec2(-s*3.7,1.),10.),vec3(2.4,3.,2.7),skin,-s*.65,.1);
    if(i==1 && wave>.15){
      for(int j=0;j<3;j++){
        float offset=float(j)-1.;
        vec2 finger=hand+v*(7.-abs(offset)*.8)+vec2(v.y,-v.x)*offset*2.7;
        part(front,o,d,id,vec3(finger,7.),vec3(1.66,3.,2.),skin,b+.16*offset,.06);
      }
    }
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
  vec2 floorPos=vec2(o.x/19.,(o.y+hop-4.)/3.);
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
