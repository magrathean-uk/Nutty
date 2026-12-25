// cirrus OUT SEED : high thin clouds of ice as raw floats for clouds.py. Kilometres. g++ -O3 -march=native -std=c++20 -pthread
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <thread>
#include <vector>
using namespace std;
struct V {float x,y,z;};
static uint32_t mix(uint32_t h) {h^=h>>16;h*=0x7feb352dU;h^=h>>15;h*=0x846ca68bU;h^=h>>16;return h;}
static float cell(int x,int y,int z,int k) {return mix(uint32_t(x)*73856093U^uint32_t(y)*19349663U^uint32_t(z)*83492791U^uint32_t(k)*2654435761U)*(1.f/4294967296.f);}
static float value(V p,int k) {int x=floor(p.x),y=floor(p.y),z=floor(p.z);float u=p.x-x,v=p.y-y,w=p.z-z;auto e=[](float t){return t*t*t*(t*(6*t-15)+10);};u=e(u);v=e(v);w=e(w);float s=0;for(int i=0;i<8;++i)s+=cell(x+(i&1),y+(i>>1&1),z+(i>>2),k)*((i&1)?u:1-u)*((i>>1&1)?v:1-v)*((i>>2)?w:1-w);return s;}
static float fbm(V p,int n,int k,float r=.5f){float s=0,a=1,t=0;for(int i=0;i<n;++i){s+=a*value(p,k+i);t+=a;a*=r;p={p.x*2.03f+11.7f,p.y*2.03f+3.1f,p.z*2.03f+7.9f};}return s/t;}
int main(int,char** a) {
    int seed=atoi(a[2]); const float HALF=34,VX=.034f,TALL=.70f; int m=lround(2*HALF/VX),h=lround(TALL/VX); vector<float> g(size_t(m)*m*h); unsigned T=thread::hardware_concurrency(); vector<thread> team;
    for(unsigned t=0;t<T;++t)team.emplace_back([&,t]{for(int y=t;y<m;y+=T)for(int x=0;x<m;++x){
        float X=x*VX-HALF,Y=y*VX-HALF; const float c=.82f,s=.57f; float u=X*c+Y*s,v=-X*s+Y*c;
        // The wind up there draws them out into fibres, combed in one way and curled at the ends.
        float wu=fbm({u*.055f,v*.055f,1},4,seed)-.5f,wv=fbm({u*.055f,v*.055f,2},4,seed+20)-.5f; u+=6.5f*wu;v+=6.5f*wv;
        float broad=fbm({u*.045f,v*.075f,3},4,seed+40),bank=clamp((broad-.47f)*5.5f,0.f,1.f);
        if(bank<=0)continue;
        float comb=fbm({u*.16f,v*1.7f,4},6,seed+60,.58f),thread=fbm({u*.42f,v*5.6f,5},5,seed+80,.6f),hook=fbm({u*.5f,v*.9f,6},4,seed+100);
        float d=clamp((comb*.62f+thread*.38f-.40f)*3.4f,0.f,1.f); d=d*d*bank*(.45f+.9f*hook);
        float lift=.12f+.40f*fbm({u*.09f,v*.09f,7},3,seed+120);
        for(int z=0;z<h;++z){float q=(z*VX-lift)/(.05f+.10f*hook);g[(size_t(z)*m+y)*m+x]=d*exp(-q*q);}
    }});
    for(auto&t:team)t.join(); FILE* o=fopen(a[1],"wb");int32_t n[4]={m,m,h,0};float v[4]={VX,HALF,0,0};fwrite(n,4,4,o);fwrite(v,4,4,o);fwrite(g.data(),4,g.size(),o);fclose(o);printf("cirrus %d %d %d\n",m,m,h);
}
