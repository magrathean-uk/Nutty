#include "pbr.hpp"
#include <dispatch/dispatch.h>
constexpr int S=4096,W=8192,H=8192,NC=6,NR=9,NT=54,ROLL=16,TRIES=384,WX=208,WY=208,CAP=384;
constexpr int STRIDE=2*WX;
struct Tile {int x,y;};
struct P {U p[9];};
int xmin(int c){return (c*W+NC/2)/NC;}
int ymin(int i){return i==0?-CAP:CAP+(i-1)%4*1856;}
int ht(int i){return i==0?CAP*2:1856;}
int up(int i){return i==1||i==5?0:i-1;}
int down(int i){return i==4||i==8?0:i+1;}
inline P at(const P* s,Tile o,int x,int y){
 return s[((o.y+y)&8191)*S+((o.x+x)&4095)];
}
inline int under(int x){
 return min(NC-1,(x*NC+NC/2)/W);
}
inline int cyclic(int x){return x&8191;}
inline float fade(int d){
 float u=fminf(1.f,fmaxf(0.f,.5f+(d+.5f)/16.f));return u*u*(3.f-2.f*u);
}
inline int choose(const int* xcut,int row,int x,int y,int &second,float &f){
 int c=under(x);int l=xmin(c),rt=xmin(c+1);f=0;second=-1;
 if(x-l<WX+12 || rt-x<=WX+12){
  bool nearLeft=x-l<rt-x;
  int boundary=nearLeft?c:(c+1)%NC;
  int off=xcut[(row*NC+boundary)*H+y];int d=x-(nearLeft?l:rt)-off;
  int left=row*NC+(boundary+NC-1)%NC,right=row*NC+boundary;
  if(d<=-9)return left;
  if(d>=8)return right;
  second=right;f=fade(d);return left;
 }
 return row*NC+c;
}
inline P xpart(const P* s,const Tile* g,const int* xc,int r,int x,int y){
 int b;float f;int a=choose(xc,r,x,y,b,f);P p=at(s,g[a],x,y);
 if(b<0)return p;
 P q=at(s,g[b],x,y);
 #pragma unroll
 for(int k=0;k<9;k++)p.p[k]=U(.5f+(1.f-f)*p.p[k]+f*q.p[k]);
 return p;
}

int main(){
 setvbuf(stdout,nullptr,_IOLBF,0);
 vector<P> data(S*H);
 for(int c=0;c<5;c++){
  int n=c<2?3:1,o=c<2?3*c:4+c;
  auto img=load16(string("Assets/Oak/jolcham_oak_bark_01_")+names[c]+"_4k.png",S,H,n);
  for(int j=0;j<S*H;j++)for(int k=0;k<n;k++)data[j].p[o+k]=img[j*n+k];
 }
 array<Tile,NT> layout;
 vector<int> xv(NT*H),yv(5*W);
 FILE* cfg=fopen("incoming/layout.bin","rb");require(cfg,"layout");require(fread(layout.data(),sizeof(Tile),NT,cfg)==NT,"placements");require(fread(xv.data(),sizeof(int),xv.size(),cfg)==xv.size(),"xcut");
 auto src=data.data(); auto g=layout.data();auto xc=xv.data();auto yc=yv.data();
 vector<U> buf(size_t(W)*H*9);
 auto out=buf.data();
 for(int variant=0;variant<2;variant++){
  require(fread(yc,sizeof(int),yv.size(),cfg)==yv.size(),"ycut");
  for(int k=0;k<5;k++)for(int u=0;u<W;u++){
    require(abs(yc[k*W+u])<=WY && abs(yc[k*W+u]-yc[k*W+((u+1)%W)])<=1,"path");
  }
  dispatch_apply(128,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t batch){
   for(int y=batch*64;y<(batch+1)*64;y++)for(int x=0;x<W;x++){
    int idx=y*W+x;
    int k=clamp((y-CAP+928)/1856,0,4);
    int lower=k==4?0:variant*4+k+1;
    int upper=k==0?0:variant*4+k;
    int signedDistance=y-(CAP+1856*k+yc[k*W+x]);
    P p;
    if(signedDistance < -8)p=xpart(src,g,xc,upper,x,y);
    else if(signedDistance >= 8)p=xpart(src,g,xc,lower,x,y);
    else{
     float f=fade(signedDistance);
     P a=xpart(src,g,xc,upper,x,y);
     P b=xpart(src,g,xc,lower,x,y);
     for(int j=0;j<9;j++)p.p[j]=U(.5f+float(a.p[j])*(1.f-f)+float(b.p[j])*f);
    }
    float sx=p.p[3]-32767.5f,sy=p.p[4]-32767.5f,sz=p.p[5]-32767.5f;
 float q=32767.5f*1.f/sqrtf(fmaxf(.001f,sx*sx+sy*sy+sz*sz));
 const int N=W*H;
 for(int k2=0;k2<3;k2++){
   out[3*idx+k2]=p.p[k2];
   out[3*N+3*idx+k2]=U(fminf(65535.f,fmaxf(0.f,32768.f+(p.p[3+k2]-32767.5f)*q)));
   out[(6+k2)*N+idx]=p.p[6+k2];
 }
   }
  });
  printf("composited %c\n",'A'+variant);
  dispatch_apply(5,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t c){
    string path=string("joined/Oak-")+char('A'+variant)+"-"+names[c]+"-8K.png";
    int idx=c<2?3*c:4+c;
    save16(path,out+idx*W*H,W,H,c<2?3:1,c==0);
    printf("%s\n",path.c_str());
  });
 }
 require(fgetc(cfg)==EOF,"end");fclose(cfg);
}
