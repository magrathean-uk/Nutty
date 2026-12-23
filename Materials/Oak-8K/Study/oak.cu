#include "pbr.hpp"
#include <cuda_runtime.h>
#include <random>
#include <memory>
#include <chrono>
#define CK(x) do{auto err=(x);if(err!=cudaSuccess){fprintf(stderr,"CUDA line %d: %s\n",__LINE__,cudaGetErrorString(err));exit(2);}}while(0)
constexpr int S=4096,W=8192,H=8192,NC=6,NR=9,NT=NC*NR,ROLL=16,TRIES=384,WX=208,WY=208,CAP=384;
constexpr int STRIDE=2*WX;
struct Tile {int x,y;};
struct P {U p[9];};
__host__ __device__ int xmin(int c){return (c*W+NC/2)/NC;}
__host__ __device__ int ymin(int i){return i==0?-CAP:CAP+(i-1)%4*1856;}
__host__ __device__ int ht(int i){return i==0?CAP*2:1856;}
__host__ __device__ int up(int i){return i==1||i==5?0:i-1;}
__host__ __device__ int down(int i){return i==4||i==8?0:i+1;}
__device__ inline P at(const P* s,Tile o,int x,int y){
 return s[((o.y+y)&8191)*S+((o.x+x)&4095)];
}
__device__ inline float errorP(P a,P b){
 float v=0;
 #pragma unroll
 for(int k=0;k<9;k++){
  float d=fabsf(float(a.p[k])-b.p[k])*(1.f/65535.f);
  v+= d*(k<3?1.f:(k<6?.47f:(k==6?8.f:(k==7?.6f:1.3f))));
 }
 return v;
}
__global__ void measure(const P* src, const Tile* grid, const Tile* trials, float* scores,int id){
 int t=blockIdx.x,i=threadIdx.x,r=id/NC,c=id%NC;
 Tile a=trials[t];int span=xmin(c+1)-xmin(c),h=ht(r);
 int edge=i%4,along=i/4;
 int next=edge==0?r*NC+(c+NC-1)%NC:edge==1?r*NC+(c+1)%NC:
       edge==2?(r?up(r):(along%2?4:8))*NC+c:(r?down(r):(along%2?1:5))*NC+c;
 int x=edge==0?xmin(c):edge==1?xmin(c+1):xmin(c)+(along*span+span/2)/64;
 int y=edge==2?ymin(r):edge==3?ymin(r)+h:ymin(r)+(along*h+h/2)/64;
 float best=1e6f,mean=0;
 for(int z=-3;z<=3;z++){
  int X=x+(edge<2?z*56:0),Y=y+(edge>=2?z*56:0);
  float e=errorP(at(src,a,X,Y),at(src,grid[next],X,Y)); best=fminf(best,e);mean+=e;
 }
 __shared__ float part[256];
 part[i]=best+.30f*mean/7.f;__syncthreads();
 for(int k=128;k;k/=2){if(i<k)part[i]+=part[i+k];__syncthreads();}
 if(i==0){
  float score=part[0]/256.f;
  for(int j=0;j<NT;j++)if(j!=id){
    int rr=j/NC,cc=j%NC;
    float dx=abs(xmin(c)+a.x-(xmin(cc)+grid[j].x)),dy=abs(ymin(r)+a.y-(ymin(rr)+grid[j].y));
    if(dx<820.f && dy<1170.f) score+=.16f*(1.f-dx/820.f)*(1.f-dy/1170.f);
    int udx=(a.x-grid[j].x)&4095,udy=(a.y-grid[j].y)&8191;
    if((udx<192||udx>3904)&&(udy<384||udy>7808))score+=.08f;
  }
  scores[t]=score;
 }
}
__device__ inline int under(int x){
 return min(NC-1,(x*NC+NC/2)/W);
}
__device__ inline int cyclic(int x){return x&8191;}
__device__ inline float fade(int d){
 float u=fminf(1.f,fmaxf(0.f,.5f+(d+.5f)/16.f));return u*u*(3.f-2.f*u);
}
__device__ inline int choose(const int* xcut,int row,int x,int y,int &second,float &f){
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
__device__ inline P xpart(const P* s,const Tile* g,const int* xc,int r,int x,int y){
 int b;float f;int a=choose(xc,r,x,y,b,f);P p=at(s,g[a],x,y);
 if(b<0)return p;
 P q=at(s,g[b],x,y);
 #pragma unroll
 for(int k=0;k<9;k++)p.p[k]=U(.5f+(1.f-f)*p.p[k]+f*q.p[k]);
 return p;
}
__global__ void edges(const P* src,const Tile* g,const int* xc,float* costs,int row,int col,int y0,int y1,int ybase){
 int pos=blockIdx.x*blockDim.x+threadIdx.x;
 if(pos>=(y1-y0)*STRIDE)return;
 int j=pos/STRIDE+y0,d=pos%STRIDE-WX;
 float val=0;
 for(int l=-2;l<=2;l+=2){
  int x,y;P p,q;
  if(col>=0){
   x=cyclic(xmin(col)+d+l);y=cyclic(j);
   p=at(src,g[row*NC+(col+NC-1)%NC],x,y);q=at(src,g[row*NC+col],x,y);
  }else{
   y=cyclic(ybase+d+l);x=cyclic(j);
   p=xpart(src,g,xc,row,x,y);q=xpart(src,g,xc,-col-1,x,y);
  }
  val+=errorP(p,q);
 }
 costs[pos]=val/3.f+.046f*float(d*d)/float(WX*WX);
}
__global__ void bake(const P* src,const Tile* g,const int* xc,const int* yc,U* out,int variant){
 int idx=blockDim.x*blockIdx.x+threadIdx.x;if(idx>=W*H)return;
 int x=idx%W,y=idx/W,rr=variant*4;
 int i=y<CAP?0:y>=H-CAP?5:1+(y-CAP)/1856;
 int r=i==0||i==5?0:i+rr;
 P p=xpart(src,g,xc,r,x,y);
 int k=(y-CAP+928)/1856;k=max(0,min(4,k));int dy=y-(CAP+k*1856);
 if(abs(dy)<WY+12){
   int a=k==0?0:rr+k,b=k==4?0:rr+k+1;
   float t=fade(dy-yc[k*W+x]);
   if(t==0)p=xpart(src,g,xc,a,x,y);
   else if(t==1)p=xpart(src,g,xc,b,x,y);
   else{
    P u=xpart(src,g,xc,a,x,y),v=xpart(src,g,xc,b,x,y);
    for(int j=0;j<9;j++)p.p[j]=U(.5f+u.p[j]*(1.f-t)+v.p[j]*t);
   }
 }
 float sx=p.p[3]-32767.5f,sy=p.p[4]-32767.5f,sz=p.p[5]-32767.5f;
 float q=32767.5f*rsqrtf(fmaxf(.001f,sx*sx+sy*sy+sz*sz));
 const int N=W*H;
 for(int k2=0;k2<3;k2++){
   out[3*idx+k2]=p.p[k2];
   out[3*N+3*idx+k2]=U(fminf(65535.f,fmaxf(0.f,32768.f+(p.p[3+k2]-32767.5f)*q)));
   out[(6+k2)*N+idx]=p.p[6+k2];
 }
}

vector<int> pathcut(const vector<float>& price,int rows,bool ring){
 vector<int8_t> step(rows*STRIDE);
 vector<float> prev(STRIDE),next(STRIDE);
 vector<int> path(rows);
 for(int i=0;i<rows;i++){
  for(int t=0;t<STRIDE;t++){
   int j=t;
   if(t>0&&prev[t-1]+.008f<prev[j])j=t-1;
   if(t+1<STRIDE&&prev[t+1]+.008f<prev[j]+(j!=t?.008f:0.f))j=t+1;
   step[i*STRIDE+t]=(int8_t)(j-t);
   next[t]=price[i*STRIDE+t]+prev[j]+(j!=t?.008f:0.f);
   if(ring&&(i==0||i==rows-1)&&t!=WX)next[t]=1e9f;
  }
  prev.swap(next);
 }
 int sel=min_element(prev.begin(),prev.end())-prev.begin();
 for(int i=rows-1;i>=0;--i){path[i]=sel-WX;sel+=step[i*STRIDE+sel];}
 require(!ring ||(path[0]==0&&path.back()==0),"end mismatch");return path;
}
template<class T>T* gpu(size_t n){T* p=nullptr;CK(cudaMalloc(&p,n*sizeof(T)));return p;}
int main(){
 setvbuf(stdout,nullptr,_IOLBF,0);cudaDeviceProp props;CK(cudaGetDeviceProperties(&props,0));printf("GPU %s\n",props.name);
 vector<P> in(S*H);
 for(int c=0;c<5;c++){
  int n=c<2?3:1,o=c<2?3*c:4+c;
  auto img=load16(string("source/jolcham_oak_bark_01_")+names[c]+"_4k.png",S,H,n);
  #pragma omp parallel for
  for(int j=0;j<S*H;j++)for(int k=0;k<n;k++)in[j].p[o+k]=img[j*n+k];
 }
 auto src=gpu<P>(S*H); CK(cudaMemcpy(src,in.data(),in.size()*sizeof(P),cudaMemcpyHostToDevice));
 auto dg=gpu<Tile>(NT),tr=gpu<Tile>(TRIES);auto score=gpu<float>(TRIES);
 mt19937 gen(17291222);array<Tile,NT> layout,winner;
 vector<Tile> tries(TRIES);vector<float> val(TRIES);
 float best=1e9f; int pick=-1;
 auto chooseT=[&](int j){
  int r=j/NC,c=j%NC;
  return Tile{WX+24+int(gen()%(S-2*WX-48-(xmin(c+1)-xmin(c))))-xmin(c),
    WY+24+int(gen()%(H-2*WY-48-ht(r)))-ymin(r)};
 };
 for(int test=0;test<ROLL;test++){
  for(int i=0;i<NT;i++)layout[i]=chooseT(i);
  float total=0;
  for(int pass=0;pass<4;pass++){
   total=0;
   for(int j=0;j<NT;j++){
    int i=pass%2 ? NT-1-j:j;
    for(auto& t:tries)t=chooseT(i);
    tries[0]=layout[i];
    CK(cudaMemcpy(dg,layout.data(),NT*sizeof(Tile),cudaMemcpyHostToDevice));
    CK(cudaMemcpy(tr,tries.data(),TRIES*sizeof(Tile),cudaMemcpyHostToDevice));
    measure<<<TRIES,256>>>(src,dg,tr,score,i);
    CK(cudaMemcpy(val.data(),score,TRIES*sizeof(float),cudaMemcpyDeviceToHost));
    int b=min_element(val.begin(),val.end())-val.begin();layout[i]=tries[b];total+=val[b];
   }
  }
  CK(cudaMemcpy(dg,layout.data(),NT*sizeof(Tile),cudaMemcpyHostToDevice));
  CK(cudaMemcpy(tr,layout.data(),NT*sizeof(Tile),cudaMemcpyHostToDevice));
  total=0;
  for(int i=0;i<NT;i++){
   measure<<<1,256>>>(src,dg,tr+i,score,i); float v=0;
   CK(cudaMemcpy(&v,score,sizeof(float),cudaMemcpyDeviceToHost)); total+=v;
  }
  printf("trial %02d cost %.7f\n",test,total/NT);
  if(total<best){best=total;winner=layout;pick=test;}
 }
 printf("selected %d mean cost %.7f\n",pick,best/NT);
 CK(cudaMemcpy(dg,winner.data(),NT*sizeof(Tile),cudaMemcpyHostToDevice));
 auto xc=gpu<int>(NT*H),yc=gpu<int>(5*W);auto dCost=gpu<float>(W*STRIDE);
 vector<int> xv(NT*H),yv(5*W);vector<float> prices(W*STRIDE);
 auto cut=[&](int r,int c,int j0,int j1,int start){
  int n=j1-j0;
  edges<<<(n*STRIDE+255)/256,256>>>(src,dg,xc,dCost,r,c,j0,j1,start);
  CK(cudaMemcpy(prices.data(),dCost,n*STRIDE*sizeof(float),cudaMemcpyDeviceToHost));
  return pathcut(prices,n,c<0);
 };
 for(int i=0;i<NT;i++){
  int r=i/NC,start=ymin(r)-WY-20,stop=ymin(r)+ht(r)+WY+20;
  auto p=cut(r,i%NC,start,stop,0);
  for(int y=start;y<stop;y++)xv[i*H+(y&8191)]=p[y-start];
 }
 CK(cudaMemcpy(xc,xv.data(),xv.size()*sizeof(int),cudaMemcpyHostToDevice));
 auto out=gpu<U>(size_t(W)*H*9);vector<U> buf(size_t(W)*H*9);
 FILE* cfg=fopen("layout.bin","wb");require(cfg,"layout");fwrite(winner.data(),sizeof(Tile),NT,cfg);fwrite(xv.data(),sizeof(int),xv.size(),cfg);
 for(int variant=0;variant<2;variant++){
  for(int k=0;k<5;k++){
   int a=k==0?0:variant*4+k,b=k==4?0:variant*4+k+1;
   auto p=cut(a,-b-1,0,W,CAP+k*1856);copy(p.begin(),p.end(),yv.begin()+k*W);
  }
  fwrite(yv.data(),sizeof(int),yv.size(),cfg);
  CK(cudaMemcpy(yc,yv.data(),yv.size()*sizeof(int),cudaMemcpyHostToDevice));
  bake<<<W*H/256,256>>>(src,dg,xc,yc,out,variant);
  CK(cudaMemcpy(buf.data(),out,buf.size()*sizeof(U),cudaMemcpyDeviceToHost));
  printf("synthesised %c 8192x8192\n",'A'+variant);
  #pragma omp parallel for schedule(dynamic)
  for(int c=0;c<5;c++){
   string path=string("out/Oak-")+char('A'+variant)+"-"+names[c]+"-8K.png";
   int idx=c<2?3*c:4+c;
   save16(path,buf.data()+idx*W*H,W,H,c<2?3:1,c==0);
   printf("wrote %s\n",path.c_str());
  }
 }
 require(!fclose(cfg),"layout close");CK(cudaDeviceSynchronize());puts("complete");
}

