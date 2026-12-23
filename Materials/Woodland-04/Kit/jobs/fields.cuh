#pragma once
#include "plates.hpp"
#ifdef __CUDACC__
#include <cuda_runtime.h>
#define HD __host__ __device__
#else
#define HD
#endif
constexpr float Tau=6.283185307179586f;
enum Family {Fur=0,Branch=1,Leaf=2};
struct Out {u8 r,g,b,a;u16 h;u8 p,q,z;};
struct Blade {
 int donor;
 float width,height,arch,lobe,wave,tone,dry,twist,flex;
};
struct Batch {
 int family,id,n,sh;
 u32 seed;
 Box boxes[8];
 Blade blades[8];
};
HD inline float bounded(float a,float b,float c){return fminf(c,fmaxf(a,b));}
HD inline float unit(float a){return bounded(a,0,1);}
HD inline float mixf(float a,float b,float t){return a+(b-a)*t;}
HD inline u8 bytef(float a){return u8(bounded(a,0,255)+.5f);}
HD inline u16 wordf(float a){return u16(bounded(a,0,65535)+.5f);}
HD inline float ease(float t){t=unit(t);return t*t*(3-2*t);}
HD inline float frac(float t){return t-floorf(t);}
HD inline float sq(float a){return a*a;}
HD inline float periodic(float a){return a-floorf(a+.5f);}
HD inline u32 hash32(u32 v) {
 v^=v>>16;v*=0x7feb352du;v^=v>>15;v*=0x846ca68bu;v^=v>>16;return v;
}
HD inline float rng(u32 seed,u32 n){return float(hash32(seed+0x9e3779b9u*n)>>8)*(1.f/16777216.f);}
HD inline float node(int x,int y,int period,u32 seed){
 u32 u=u32((x%period+period)%period);
 return rng(seed,u+0x9e3779b1u*u32(y)) * 2.f-1.f;
}
HD inline float noise(float u,float v,int nx,int ny,u32 seed) {
 float x=u*nx,y=v*ny;int a=int(floorf(x)),b=int(floorf(y));float f=ease(x-a),g=ease(y-b);
 return mixf(mixf(node(a,b,nx,seed),node(a+1,b,nx,seed),f),
             mixf(node(a,b+1,nx,seed),node(a+1,b+1,nx,seed),f),g);
}
inline Batch parameters(int family,int id,int n,const Source& src) {
 Batch b{};b.family=family;b.id=id;b.n=n;b.sh=src.h;
 b.seed=hash32(0x73470231u+u32(family)*82919u+u32(id)*1801u);
 if(family==Leaf){
  bool old=id>=6;int cells=old?8:6;
  for(int i=0;i<cells;i++)b.boxes[i]=src.boxes[i];
  for(int j=0;j<8;j++){
   auto& l=b.blades[j];l.donor=(j+5*id)%cells;Box box=src.boxes[l.donor];
   float natural=old?float(box.h)/box.w:float(box.w)/box.h;
   u32 s=hash32(b.seed+u32(j));int s0=(id+j*2)%6;
   float aspect=natural*(.78f+.075f*s0+.06f*rng(s,2));
   l.height=fminf(.86f,.746f/(2.f*aspect))*(.93f+.07f*rng(s,3));
   l.width=l.height*(2*aspect);
   l.arch=(rng(s,4)-.5f)*.154f;
   l.lobe=.012f+.039f*rng(s,5);
   l.wave=Tau*rng(s,6);
   l.tone=.87f+.20f*rng(s,7);
   l.dry=old?.57f+.42f*rng(s,8):.015f+.34f*rng(s,8);
   l.twist=(rng(s,9)-.5f)*1.05f;
   l.flex=.18f+.73f*rng(s,10);
  }
 }
 return b;
}
struct Texel {float r,g,b,a,h,t;};
HD inline Texel fetch(const Field* map,float x,float y,int rows,int cell){
 int ix=int(floorf(x)),iy=int(floorf(y));float u=x-ix,v=y-iy;
 Texel d{};
 for(int i=0;i<4;i++){
  int a=(ix+(i&1))&8191,b=(iy+(i>>1))&(rows-1);
  Field p=map[b*8192+a];
  if(cell>0&&p.tag!=cell)continue;
  float weight=((i&1)?u:1.f-u)*((i&2)?v:1.f-v)*(p.a*(1.f/255.f));
  d.r+=weight*p.r;d.g+=weight*p.g;d.b+=weight*p.b;
  d.a+=weight;d.h+=weight*p.h;d.t+=weight*p.rough;
 }
 if(d.a>.00001f){
  float inv=1.f/d.a;d.r*=inv;d.g*=inv;d.b*=inv;d.h*=inv;d.t*=inv;
 }
 return d;
}
HD inline Out leafPixel(const Batch& p,const Field* map,float u,float v) {
 int x=int(u*4),y=int(v*2),j=4*y+x;const Blade& l=p.blades[j];const Box& b=p.boxes[l.donor];
 float t=(v*2-y-.5f)/l.height+.5f;
 if(t<-.003f||t>1.003f)return {};
 float a=unit(t), env=4*a*(1-a);
 float turn=l.arch*env+.016f*env*sinf(Tau*a+l.wave);
 float width=l.width*(1+env*l.lobe*sinf(3*Tau*a+l.wave));
 float s=(u*4-x-.5f-turn)/width+.5f;
 if(s<-.003f||s>1.003f)return {};
 float lift=l.twist*.04f*env*(s-.5f);
 float wave=.008f*env*sinf(Tau*(3*s+t)+l.wave);
 float z=t+lift+wave;
 bool old=p.id>=6;
 float sx=b.x+(b.w-1)*(old?z:s),sy=b.y+(b.h-1)*(old?1-s:z);
 Texel m=fetch(map,sx,sy,p.sh,l.donor+1);
 if(m.a<.5f/255.f)return {};
 float mottling=noise(s,t,12,18,p.seed+u32(j));
 float tint=l.dry*(.55f+.45f*ease(mottling+.48f));
 float red=m.r*l.tone*(1.f+(old?.047f:.29f)*tint);
 float green=m.g*l.tone*(1.f-.11f*tint);
 float blue=m.b*l.tone*(1.f-.15f*tint);
 float flex=(1.f-a)*(.55f+.45f*l.flex);
 float thin=unit(.82f-.44f*m.h/65535.f-.15f*tint+.05f*mottling);
 return {bytef(red),bytef(green),bytef(blue),bytef(m.a*255),wordf(m.h),
         bytef(m.t+11*tint),bytef(flex*255),bytef(thin*255)};
}
HD inline Out barkPixel(const Batch& p,const Field* map,float u,float v) {
 // Circular U. Only the first axis wraps. Each branch has an independent axial window.
 u32 s=p.seed;
 float centre=.39f+.22f*rng(s,1);
 float knotY=.28f+.38f*rng(s,2);
 float a=periodic(u-centre),b=v-knotY;
 float weight=expf(-sq(a/.159f)-sq(b/.212f));
 float ridge=weight*sinf(28.f*sqrtf(a*a+b*b+.00001f));
 float drift=.014f*noise(u,v,5,4,s+1)+.005f*noise(u,v,13,7,s+2);
 float srcU=u+rng(s,3)+.69f*a*weight+drift;
 float srcV=.055f+.37f*rng(s,4)+.49f*v+.014f*ridge+.008f*noise(u,v,9,8,s+3);
 Texel m=fetch(map,srcU*8192.f-.5f,srcV*16384.f-.5f,p.sh,0);
 float n=noise(u,v,7,8,s+4)+.42f*noise(u,v,27,31,s+5)+.19f*noise(u,v,169,152,s+6);
 float micro=noise(u,v,674,725,s+9);
 float cavity=bounded((32440.f-m.h)/11500.f,-1,1);
 float threshold=.70f-.10f*float(p.id/24);
 float moss=ease((n+.28f*cavity+.10f*micro-threshold)*3.6f);
 float lichen=(1-moss)*ease((noise(u,v,21,30,s+7)+.25f*micro-.68f)*5);
 float tone=.93f+.12f*rng(s,12);
 float r=mixf(mixf(m.r*tone,57.f+15*micro,moss*.78f),156.f+20*micro,lichen*.6f);
 float g=mixf(mixf(m.g*tone,73.f+21*micro,moss*.78f),153.f+18*micro,lichen*.6f);
 float bl=mixf(mixf(m.b*tone,28.f+11*micro,moss*.78f),126.f+14*micro,lichen*.6f);
 float height=m.h+ridge*2100.f+moss*(2640.f+640*micro)+lichen*710.f;
 return {bytef(r),bytef(g),bytef(bl),255,wordf(height),bytef(m.t+18*moss+6*lichen),
         bytef(255*moss),bytef(255*lichen)};
}
struct Groom {float length,side,stiff,rough,fibre,tuft;};
HD inline Groom groom(const Batch& b,float u,float v){
 // The whole wrist chart runs round U and from digits to elbow down V.
 u32 seed=b.seed;int shape=b.id%8;
 float macros=noise(u,v,7,5,seed+1);
 float pitch=.011f+.003f*shape;
 float area=.17f+.35f*rng(seed,11);
 float r=periodic(u-area);
 float whorl=expf(-sq(r/.13f)-sq((v-.35f)/.21f));
 float direction=Tau*(u*2+v*.39f+rng(seed,1));
 float drift=pitch*sinf(direction)+.015f*macros+.48f*r*whorl;
 float k=u+drift;
 float tuft=noise(k,v,50+shape*5,14,seed+3);
 float s=.19f*macros+.08f*tuft+.31f*whorl+.15f*cosf(direction);
 float fibre=.58f*noise(k,v,1077,36,seed+6)+.31f*noise(k,v,2294,55,seed+7)+.11f*noise(k,v,3401,148,seed+8);
 float length=(2340.f+4180.f*ease(v*1.9f))* (.84f+.057f*shape)*(.98f+.19f*tuft+.059f*macros);
 float stiffness=unit(.86f-.56f*ease(v*1.8f)+.135f*tuft+.09f*macros);
 return {length,bounded(s,-.8f,.8f),stiffness,unit(.60f+.08f*tuft-.05f*fibre),fibre,tuft};
}
HD inline Out furPixel(const Batch& b,float u,float v){
 Groom g=groom(b,u,v);
 int palette=b.id/8;
 float blend=float(palette)/5.f;
 float value=(.52f+.48f*ease(v*3.f))*(1+g.fibre*.52f+.096f*g.tuft+.09f*noise(u,v,12,8,b.seed+9));
 float guard=ease((g.fibre-.46f)*6.f);
 float cream=ease((fabsf(periodic(u-.47f))-.34f)*11.f)*.34f;
 float root=mixf(116.f,175.f,blend);
 float red=mixf(root*value,204.f,cream)+13.f*guard;
 float green=mixf((47.f+49.f*blend)*value,166.f,cream)+23.f*guard;
 float blue=mixf((25.f+21.f*blend)*value,128.f,cream)+18.f*guard;
 return {bytef(red),bytef(green),bytef(blue),255,wordf(g.length),
         bytef(127.5f+127.5f*g.side),bytef(g.stiff*255),bytef(g.rough*255)};
}
HD inline Out evaluate(const Batch& p,const Field* map,float u,float v) {
 if(p.family==Fur)return furPixel(p,u,v);
 if(p.family==Leaf)return leafPixel(p,map,u,v);
 return barkPixel(p,map,u,v);
}
