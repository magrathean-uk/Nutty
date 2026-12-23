#include "companions.hpp"
#include <chrono>
#include <exception>
#ifdef __CUDACC__
static void gpu(cudaError_t e){if(e!=cudaSuccess)throw std::runtime_error(cudaGetErrorString(e));}
__global__ void bake(Batch p,const Field* input,Out* result,int start,int count) {
 int i=int(threadIdx.x+blockIdx.x*blockDim.x);
 if(i<count)result[i]=evaluate(p,input,((i%p.n)+.5f)/p.n,((i/p.n)+start+.5f)/p.n);
}
#endif
struct Engine{
 const Field* source=nullptr;
 vector<Out> strip;
#ifdef __CUDACC__
 Field* input=nullptr;Out* output=nullptr;
#endif
 explicit Engine(const Source& raw,int size):source(raw.data.data()),strip(size*128){
#ifdef __CUDACC__
  cudaDeviceProp prop{};gpu(cudaGetDeviceProperties(&prop,0));
  std::cout<<"CUDA "<<prop.name<<std::endl;
  if(!raw.data.empty()){
   gpu(cudaMalloc(reinterpret_cast<void**>(&input),raw.data.size()*sizeof(Field)));
   gpu(cudaMemcpy(input,source,raw.data.size()*sizeof(Field),cudaMemcpyHostToDevice));
  }
  gpu(cudaMalloc(reinterpret_cast<void**>(&output),strip.size()*sizeof(Out)));
#endif
 }
 ~Engine(){
#ifdef __CUDACC__
  if(input)cudaFree(input);if(output)cudaFree(output);
#endif
 }
 void compute(Batch p,int y) {
  int count=int(strip.size());
#ifdef __CUDACC__
  bake<<<(count+255)/256,256>>>(p,input,output,y,count);
  gpu(cudaGetLastError());gpu(cudaMemcpy(strip.data(),output,strip.size()*sizeof(Out),cudaMemcpyDeviceToHost));
#else
#pragma omp parallel for schedule(static)
  for(int i=0;i<count;i++)
   strip[i]=evaluate(p,source,((i%p.n)+.5f)/p.n,((i/p.n)+y+.5f)/p.n);
#endif
  // Validate a strip against the host implementation before it goes to disk.
  for(int i=17;i<count;i+=4093){
   Out a=strip[i],b=evaluate(p,source,((i%p.n)+.5f)/p.n,((i/p.n)+y+.5f)/p.n);
   demand(std::abs(int(a.a)-b.a)<=3,"sample coverage");
   if(a.a>32&&b.a>32){
    int diff=std::max({std::abs(int(a.r)-b.r),std::abs(int(a.g)-b.g),std::abs(int(a.b)-b.b),
                     std::abs(int(a.p)-b.p),std::abs(int(a.q)-b.q),std::abs(int(a.z)-b.z)});
    demand(diff<=4 && std::abs(int(a.h)-b.h)<384,"sample values");
   }
  }
 }
};
static void encode(Engine& e,Batch p,const string& path) {
 int n=p.n;
 Plate colour(n,n,4),height(n,n,1,16),data(n,n,3);
 for(int y=0;y<n;y+=128){
  e.compute(p,y);
#pragma omp parallel for schedule(static)
  for(int i=0;i<int(e.strip.size());i++){
   auto v=e.strip[i];size_t l=size_t(y)*n+i;
   colour.v[4*l]=v.r;colour.v[4*l+1]=v.g;colour.v[4*l+2]=v.b;colour.v[4*l+3]=v.a;
   data.v[3*l]=v.p;data.v[3*l+1]=v.q;data.v[3*l+2]=v.z;
   height.put(l,v.h);
  }
 }
 int m=std::min(n,1024),k=n/m;
 Plate proxy(m,m,4);
#pragma omp parallel for schedule(static)
 for(int y=0;y<m;y++)for(int x=0;x<m;x++){
  int a=0,r=0,g=0,b=0;
  for(int j=0;j<k;j++)for(int i=0;i<k;i++){
   const auto* c=colour.v.data()+4*((y*k+j)*n+x*k+i);
   a+=c[3];r+=c[0]*c[3];g+=c[1]*c[3];b+=c[2]*c[3];
  }
  int id=(y*m+x)*4;
  proxy.v[id]=a?u8((r+a/2)/a):0;proxy.v[id+1]=a?u8((g+a/2)/a):0;
  proxy.v[id+2]=a?u8((b+a/2)/a):0;proxy.v[id+3]=u8((a+k*k/2)/(k*k));
 }
 int tiles=p.family==Leaf?8:1;
 auto metrics=stream(path+"/stats.csv");
 metrics<<"group,covered,texels,mean_red,mean_green,mean_blue,min_scalar,max_scalar,mean_scalar,shape_signature\n";
 for(int j=0;j<tiles;j++){
  int area=0,lo=65535,hi=0;
  uint64_t rgb[3]={},sum=0,signature=0;
  int w=tiles==1?n:n/4,h=tiles==1?n:n/2;
  int x0=(j%4)*w,y0=(j/4)*h;
  int bins[64]={};
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){
   int i=(y+y0)*n+x+x0;
   if(colour.v[4*i+3]<96)continue;
   if(tiles==8)demand(x>0&&x<w-1&&y>0&&y<h-1,"leaf clipped at tile edge");
   int z=height.scalar(i);area++;sum+=z;lo=std::min(lo,z);hi=std::max(hi,z);
   for(int c=0;c<3;c++)rgb[c]+=colour.v[4*i+c];
   bins[(y*8/h)*8+(x*8/w)]++;
  }
  for(int b=0;b<64;b++)if(bins[b]>w*h/128)signature|=uint64_t(1)<<b;
  demand(hi>lo+20&&area>h*w/12,"empty or constant material");
  if(p.family==Leaf)demand(area<h*w*3/4,"opacity");
  else demand(area==h*w,"unexpected cutout");
  metrics<<j<<","<<area<<","<<w*h<<","<<double(rgb[0])/area<<","<<double(rgb[1])/area<<","<<double(rgb[2])/area<<","<<lo<<","<<hi<<","<<double(sum)/area<<","<<signature<<"\n";
 }
 metrics.close();
 auto cfg=stream(path+"/recipe.csv");
 cfg<<"variant,seed,size,group,pattern\n"<<p.id<<","<<p.seed<<","<<p.n<<","<<(p.family==Fur?p.id/8:p.family==Branch?p.id/24:p.id/6)<<","<<(p.family==Fur?p.id%8:p.family==Branch?p.id%24:p.id%6)<<"\n";cfg.close();
 if(p.family==Fur)furGuides(p,path);
 if(p.family==Leaf)leafGuides(p,path);
 std::array<std::exception_ptr,4> errors{};
#pragma omp parallel for num_threads(4)
 for(int i=0;i<4;i++)try {
  const Plate& plate=i==0?colour:i==1?height:i==2?data:proxy;
  string filename=path+(i==0?"/colour.png":i==1?(p.family==Fur?"/length-um.png":"/height.png"):i==2?"/traits.png":"/inspect.png");
  plate.save(filename);
  Plate recovered=Plate::read(filename);
  demand(plate.w==recovered.w&&plate.h==recovered.h&&plate.ch==recovered.ch&&
         plate.bits==recovered.bits&&plate.v==recovered.v,"lossless round trip "+filename);
 }catch(...){errors[i]=std::current_exception();}
 for(auto ex:errors)if(ex)std::rethrow_exception(ex);
}
int main(int argc,char** argv){
 try{
  demand(argc==7,"bake FAMILY FIRST COUNT EDGE INPUTS OUTPUT");
  string family=argv[1];int f=family=="fur"?Fur:family=="branch"?Branch:family=="leaf"?Leaf:-1;
  int first=std::stoi(argv[2]),count=std::stoi(argv[3]),size=std::stoi(argv[4]);
  demand(f>=0&&first>=0&&count>0&&count<=72&&first<72&&first+count<=(f==Fur?48:f==Branch?72:12),"range");
  demand(size==512||size==1024||size==2048||size==8192,"resolution");
  string inputs=argv[5],directory=argv[6];
  for(int start=first;start<first+count;){
   Source src;
   if(f==Branch)src.load(inputs+"/oak",false);
   if(f==Leaf){bool old=start>=6;src.load(inputs+(old?"/leaf-012":"/leaf-016"),true);src.label(old);}
   Engine engine(src,size);
   int stop=(f==Leaf&&start<6)?std::min(6,first+count):first+count;
   for(int id=start;id<stop;id++){
    auto begin=std::chrono::steady_clock::now();
    string name=family+"-"+number(id),path=directory+"/"+name;folder(path);
    encode(engine,parameters(f,id,size,src),path);
    std::cout<<"PASS "<<name<<" "<<size<<" "<<std::chrono::duration<double>(std::chrono::steady_clock::now()-begin).count()<<" s"<<std::endl;
   }
   start=stop;
  }
  return 0;
 }catch(const std::exception& e){std::cerr<<"FAILED "<<e.what()<<"\n";return 2;}
}
