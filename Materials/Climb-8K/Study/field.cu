#include <cuda_runtime.h>
#include "material.hpp"
#include <random>
#define CK(x) do{auto err=(x);if(err!=cudaSuccess){fprintf(stderr,"CUDA line %d %s\n",__LINE__,cudaGetErrorString(err));exit(2);}}while(0)
template<class T>T* gpu(size_t n){T* p=nullptr;CK(cudaMalloc(&p,n*sizeof(T)));return p;}
__device__ inline unsigned scramble(unsigned x){
 x^=x>>16;x*=0x7feb352dU;x^=x>>15;x*=0x846ca68bU;x^=x>>16;return x;
}
__device__ inline float rnd(int x,int y,int k){
 return (scramble((unsigned)x*0x34567891u ^ (unsigned)y*0x6743153du ^ (unsigned)k*0x428a2f98u)&0xffffffu)*(2.f/16777216.f)-1.f;
}
__device__ inline float smooth(float x){x=fminf(1.f,fmaxf(0.f,x));return x*x*(3.f-2.f*x);}
__device__ inline float lerp2(float a,float b,float t){return a+(b-a)*t;}
__device__ inline float noise(float x,float y,int freq,float sy,int k){
 x*=freq*(1.f/W);y/=sy;
 int i=int(floorf(x)),j=int(floorf(y)),l=i&(freq-1),r=(i+1)&(freq-1);
 float s=smooth(x-i),t=smooth(y-j);
 return lerp2(lerp2(rnd(l,j,k),rnd(r,j,k),s),lerp2(rnd(l,j+1,k),rnd(r,j+1,k),s),t);
}
__global__ void plan(CP* z,const Site* sites,const Pixel* p,int origin){
 int i=blockDim.x*blockIdx.x+threadIdx.x;if(i>=N+2*W)return;
 int x=i%W,y=i/W+origin-1;
 float f=x+77.f*noise(x,y,16,760,68)+23*noise(x,y,128,90,87)+5*noise(x,y,512,24,88);
 float h=y+120.f*noise(x,y,16,610,37)+39*noise(x,y,64,172,75)+8*noise(x,y,512,27,16);
 int col=int(floorf(f/StepX)),row=int(floorf(h/StepY));
 float v0=999.f,v1=999.f;int a=0,b=0;
 for(int r=row-1;r<=row+1;r++)for(int c=col-1;c<=col+1;c++){
  int cc=c&(Cols-1);
  int id=(r-MinRow)*Cols+cc;
  float dx=f/StepX-(c+.5f+.31f*rnd(cc,r,90)),dy=h/StepY-(r+.5f+.32f*rnd(cc,r,98));
  float cost=dx*dx+dy*dy;
  if(cost<v0){v1=v0;b=a;v0=cost;a=id;}else if(cost<v1){v1=cost;b=id;}
 }
 float weight=.5f*smooth(1.f-(sqrtf(v1)-sqrtf(v0))/.115f);
 int wt=int(weight*256.f+.5f);
 Site A=sites[a],B=sites[b];
 int height=interpolate(p[ix(x+A.u,y+A.v)].ch[6],p[ix(x+B.u,y+B.v)].ch[6],wt);
 float hollow=fmaxf(-1.f,fminf(1.f,(32440-height)/12400.f));
 float dx=x+150.f*noise(x,y,8,1740,47)+27.f*noise(x,y,128,125,57);
 float dy=y+223.f*noise(x,y,8,1210,94)+39.f*noise(x,y,128,83,51);
 float large=noise(dx,dy,4,2490,11);
 float small=noise(dx,dy,512,23,71);
 float fine=noise(x,y,2048,5,20);
 float moss=.38f*large+.31f*noise(dx,dy,16,920,12)+.25f*noise(dx,dy,32,468,15)
     +.17f*noise(dx,dy,128,103,8)+.107f*small+.060f*fine+.079f*hollow;
 float threshold=.40f-.158f*(float(y)/(D*W));
 float growth=smooth((moss-threshold+.084f)/.155f);
 float fleck=.22f*noise(dx,dy,8,1370,3)+.34f*noise(dx,dy,64,143,49)+.226f*noise(dx,dy,128,82,69)
      +.18f*noise(dx,dy,256,34,101)+.119f*small-.095f*fine-.07f*hollow;
 float lichen=smooth((fleck-.29f)/.152f);
 int mat=growth>.002f?int(127.f*growth+.5f):-int(127.f*lichen+.5f);
 z[i]=CP{U(a),U(wt?b:a),U((wt<<8)+(128+mat))};
}
__global__ void compose(const CP* z,const Site* s,const Pixel* p,int y0,U* out){
 int i=blockDim.x*blockIdx.x+threadIdx.x;
 if(i<N)project(z,s,p,i%W,y0+i/W,i,out);
}
int main(){
 setvbuf(stdout,nullptr,_IOLBF,0);
 cudaDeviceProp props;CK(cudaGetDeviceProperties(&props,0));printf("GPU %s\n",props.name);
 auto scan=readOak("../nutty-oak-01/source");
 vector<Site> sites(Tiles);
 mt19937 gen(39261222);
 for(int id=0;id<Tiles;id++){
  int x0=(id%Cols)*StepX+StepX/2,y0=(id/Cols+MinRow)*StepY+StepY/2;
  int dry=-1000000,green=-1000000,pale=-1000000;
  Site s{};
  for(int pass=0;pass<54;pass++){
   int x=300+gen()%(S-600),y=545+gen()%(W-1090);
   int ds=0,gs=0,ls=0;
   for(int q=-240;q<=240;q+=32)for(int j=-134;j<=134;j+=24){
    auto p=scan[ix(x+j,y+q)];
    int red=p.ch[0]/256,g=p.ch[1]/256,b=p.ch[2]/256,v=(3*red+6*g+b)/10;
    bool m=(red-g<7 && g-b>8 && v<89) || (v<52 && red-g<8);
    bool l=(v>105 && red-b<24) || (v>=137);
    ds+=m?-5:l?-3:1;gs+=(m?4:0)-(v>104?2:0);ls+=l?4:m?-2:0;
   }
   if(ds>dry){dry=ds;s.u=x-x0;s.v=y-y0;}
   if(gs>green){green=gs;s.m=x-x0;s.n=y-y0;}
   if(ls>pale){pale=ls;s.l=x-x0;s.o=y-y0;}
  }
  sites[id]=s;
 }
 auto file=fopen("fields/sites.bin","wb");require(file && fwrite(sites.data(),sizeof(Site),Tiles,file)==Tiles&&fclose(file)==0,"site write");
 auto p=gpu<Pixel>(S*W);auto s=gpu<Site>(Tiles);auto z=gpu<CP>(N+W*2);auto out=gpu<U>(size_t(N)*9);
 CK(cudaMemcpy(p,scan.data(),S*W*sizeof(Pixel),cudaMemcpyHostToDevice));CK(cudaMemcpy(s,sites.data(),Tiles*sizeof(Site),cudaMemcpyHostToDevice));
 vector<CP> ctrl(N+2*W);vector<U> pixels(size_t(N)*9);
 for(int sector=0;sector<D;sector++){
  int y0=(D-1-sector)*W;
  plan<<<(N+W*2)/256,256>>>(z,s,p,y0);
  CK(cudaMemcpy(ctrl.data(),z,ctrl.size()*sizeof(CP),cudaMemcpyDeviceToHost));
  compose<<<N/256,256>>>(z,s,p,y0,out);
  CK(cudaMemcpy(pixels.data(),out,pixels.size()*sizeof(U),cudaMemcpyDeviceToHost));
  long long green=0,pale=0;
  for(int i=W;i<W+N;i++){int v=mask(ctrl[i].z);green+=v>63;pale+=v< -63;}
  printf("section %02d 8192x8192 moss %.3f%% lichen %.3f%%\n",sector+1,100.*green/N,100.*pale/N);
  string name=tag(sector);
  #pragma omp parallel sections
  {
   #pragma omp section
   {
    save16("fields/"+name+".png",(U*)ctrl.data(),W,W+2,3,false);
   }
   #pragma omp section
   {
    string cmd="sha256sum | sed 's/  -$/  "+name+".raw/' >> fields/bakes.sha256";
    FILE* fp=popen(cmd.c_str(),"w");require(fp&&fwrite(pixels.data(),sizeof(U),pixels.size(),fp)==pixels.size() && pclose(fp)==0,"raw digest");
   }
  }
 }
 CK(cudaDeviceSynchronize());puts("completed 9 sets");
}
