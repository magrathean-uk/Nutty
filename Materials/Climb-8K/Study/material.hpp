#pragma once
#include "pbr.hpp"
#ifdef __CUDACC__
#define DH __host__ __device__
#else
#define DH
#endif
constexpr int W=8192,S=4096,N=W*W,D=9,Cols=32,StepX=256,StepY=480,MinRow=-4,Rows=164,Tiles=Cols*Rows;
struct Site {int u,v,m,n,l,o;};
struct CP {U a,b,z;};
struct Pixel{U ch[9];};
static_assert(sizeof(CP)==6 && sizeof(Pixel)==18);
DH inline int sat16(int x){return x<0?0:x>65535?65535:x;}
DH inline int interpolate(int a,int b,int t){return (a*(256-t)+b*t+128)>>8;}
DH inline int ix(int x,int y){return ((y&8191)*S)+(x&4095);}
DH inline int mask(U z){return int(z&255)-128;}
DH inline int mixWeight(U z){return z>>8;}
DH inline int norm(int a,int b,int c){return int(sqrt(double(int64_t(a)*a+int64_t(b)*b+int64_t(c)*c))+.5);}
DH inline int grad(U z){int t=mask(z);return t>0?t*31:-t*3;}
DH inline int woodLuminance(Pixel a){return (a.ch[0]*3+a.ch[1]*6+a.ch[2])/10;}
DH inline Pixel pigment(const Pixel *p,Site a,int x,int y,int growth){
 Pixel b=p[ix(a.u+x,a.v+y)];
 int q=woodLuminance(b);
 // Attenuate distinctive green and white marks on dry donors, retaining fine luminance.
 int lum=20000+((q-20000)*8/10);
 int neutral[3]={lum*108/100,lum*98/100,lum*86/100};
 for(int j=0;j<3;j++)b.ch[j]=sat16(interpolate(b.ch[j],neutral[j],135));
 if(!growth)return b;
 bool moss=growth>0;
 Pixel s=moss?p[ix(a.m+x,a.n+y)]:p[ix(a.l+x,a.o+y)];
 int amp=(moss?growth:-growth)*2;
 int val=woodLuminance(s);
 int paint[3];
 if(moss){
  int t=7400+(val-8300)*3/5;
  paint[0]=t*97/100;paint[1]=t*114/100;paint[2]=t*60/100;
 }else{
  int t=32400+(val-27000)*6/10;
  paint[0]=t*100/100;paint[1]=t*103/100;paint[2]=t*93/100;
 }
 for(int j=0;j<3;j++){
  int v=interpolate(s.ch[j],sat16(paint[j]),moss?177:169);
  b.ch[j]=interpolate(b.ch[j],v,amp);
 }
 for(int j=3;j<6;j++)b.ch[j]=interpolate(b.ch[j],s.ch[j],moss?amp*4/5:amp*3/8);
 b.ch[7]=interpolate(b.ch[7],s.ch[7],moss?amp*3/4:amp*3/8);
 b.ch[8]=interpolate(b.ch[8],s.ch[8],amp);
 return b;
}
DH inline void project(const CP* z,const Site* s,const Pixel* p,int x,int y,int i,U* dst){
 CP a=z[i+W];
 int t=mixWeight(a.z),g=mask(a.z);
 Pixel b=pigment(p,s[a.a],x,y,g);
 if(t){
  Pixel c=pigment(p,s[a.b],x,y,g);
  for(int j=0;j<9;j++)b.ch[j]=interpolate(b.ch[j],c.ch[j],t);
 }
 // Growth thickness changes the normal at tuft margins. X points right and Y up.
 int v=i+W,dx=grad(z[x==0?v+W-1:v-1].z)-grad(z[x==W-1?v-W+1:v+1].z);
 int dy=grad(z[v+W].z)-grad(z[v-W].z);
 int nx=int(b.ch[3])-32768+dx*26,ny=int(b.ch[4])-32768+dy*26,nz=int(b.ch[5])-32768;
 int len=norm(nx,ny,nz);if(len<1)len=1;
 int comp[3]={nx,ny,nz};
 for(int j=0;j<3;j++){
  dst[i*3+j]=b.ch[j];
  dst[3*N+i*3+j]=sat16(32768+int(32766LL*comp[j]/len));
 }
 dst[6*N+i]=sat16(b.ch[6]+grad(a.z));
 dst[7*N+i]=b.ch[7];dst[8*N+i]=b.ch[8];
}
vector<Pixel> readOak(string dir){
 vector<Pixel> src(S*W);
 for(int c=0;c<5;c++){
  int n=c<2?3:1,o=c<2?3*c:4+c;
  auto a=load16(dir+"/jolcham_oak_bark_01_"+names[c]+"_4k.png",S,W,n);
  for(int j=0;j<S*W;j++)for(int k=0;k<n;k++)src[j].ch[o+k]=a[j*n+k];
 }
 return src;
}
string tag(int a){return "Oak-0"+to_string(a+1);}

