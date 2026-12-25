// shape OUT SEED COVER HALF VOXEL : a field of fair-weather clouds as raw floats, x fastest, for clouds.py.
// Units are kilometres. The base lies at z = 0. g++ -O3 -march=native -std=c++20 -pthread shape.cpp -o shape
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
static float value(V p,int k) {
    int x=floor(p.x),y=floor(p.y),z=floor(p.z); float u=p.x-x,v=p.y-y,w=p.z-z; auto e=[](float t){return t*t*t*(t*(6*t-15)+10);}; u=e(u);v=e(v);w=e(w);
    float s=0; for(int i=0;i<8;++i) s+=cell(x+(i&1),y+(i>>1&1),z+(i>>2),k)*((i&1)?u:1-u)*((i>>1&1)?v:1-v)*((i>>2)?w:1-w); return s;
}
static float fbm(V p,int octaves,int k,float rough=.5f) {float s=0,a=1,t=0;for(int i=0;i<octaves;++i){s+=a*value(p,k+i);t+=a;a*=rough;p={p.x*2.03f+11.7f,p.y*2.03f+3.1f,p.z*2.03f+7.9f};}return s/t;}
// 1 at the middle of a round head, 0 in the valley between two of them.
static float head(V p,int k) {
    int x=floor(p.x),y=floor(p.y),z=floor(p.z); float best=9;
    for(int c=-1;c<2;++c)for(int b=-1;b<2;++b)for(int a=-1;a<2;++a) {
        float dx=x+a+cell(x+a,y+b,z+c,k)-p.x,dy=y+b+cell(x+a,y+b,z+c,k+1)-p.y,dz=z+c+cell(x+a,y+b,z+c,k+2)-p.z; best=min(best,dx*dx+dy*dy+dz*dz);
    }
    return max(0.f,1-sqrt(best)*1.05f);
}
int main(int n,char** a) {
    float SIZE=n>6 ? atof(a[6]) : -1.f; int seed=atoi(a[2]); float cover=atof(a[3]),HALF=atof(a[4]),V0=atof(a[5]),TALL=1.9f; int m=lround(2*HALF/V0),h=lround(TALL/V0);
    uint32_t s=mix(seed*7919+13); auto rnd=[&]{s=mix(s+0x9e3779b9U);return s*(1.f/4294967296.f);}; auto gauss=[&]{return sqrt(-2*log(max(1e-6f,rnd())))*cos(6.2831853f*rnd());};
    struct Puff{float x,y,z,r;}; vector<Puff> puffs; float area=0,want=cover*4*HALF*HALF;
    while(area<want) {
        float big=clamp<float>(exp(SIZE+.62f*gauss()),.07f,1.0f),x=(2*rnd()-1)*HALF,y=(2*rnd()-1)*HALF;
        if(sin(x*.55f+.35f*y+1.3f*sin(y*.21f))+.7f*gauss()<-.1f)continue;
        float longer=1+.9f*rnd(),turn=.55f+.8f*(rnd()-.5f); int k=16+120*big;
        // A few towers stand higher than the rest.
        float tx[4],ty[4]; for(int i=0;i<4;++i){tx[i]=.55f*gauss();ty[i]=.4f*gauss();}
        for(int i=0;i<k;++i) {
            float q=sqrt(rnd()),w=6.2831853f*rnd(),u=q*cos(w)*longer,v=q*sin(w),tower=0; for(int t=0;t<4;++t)tower=max(tower,float(exp(-3.2f*((u-tx[t])*(u-tx[t])+(v-ty[t])*(v-ty[t])))));
            float rise=pow(rnd(),.8f)*(.25f+.95f*tower)*(1-.6f*q*q),r=max(.055f,big*(.22f+.26f*rnd()))*(1-.35f*rise);
            puffs.push_back({x+big*(u*cos(turn)-v*sin(turn)),y+big*(u*sin(turn)+v*cos(turn)),big*.95f*rise+r*.35f,r});
        }
        area+=3.1416f*big*big*longer*.75f;
    }
    vector<float> g(size_t(m)*m*h); unsigned T=max(1u,thread::hardware_concurrency()); vector<thread> team;
    // Every puff belongs to the columns that it covers. Threads share the columns out by rows.
    vector<vector<int>> rows(m); for(int i=0;i<int(puffs.size());++i){auto&p=puffs[i];float r=p.r*1.75f;for(int y=max(0,int((p.y-r+HALF)/V0));y<=min(m-1,int((p.y+r+HALF)/V0));++y)rows[y].push_back(i);}
    for(unsigned t=0;t<T;++t)team.emplace_back([&,t]{
        for(int y=t;y<m;y+=T) { vector<float> sum(size_t(m)*h,0.f); float fy=y*V0-HALF;
            for(int i:rows[y]) {auto&p=puffs[i];float r=p.r*1.75f,dy=fy-p.y;
                for(int z=max(0,int((p.z-r)/V0));z<=min(h-1,int((p.z+r)/V0));++z)for(int x=max(0,int((p.x-r+HALF)/V0));x<=min(m-1,int((p.x+r+HALF)/V0));++x){
                    float dx=x*V0-HALF-p.x,dz=z*V0-p.z,d=(dx*dx+dy*dy+dz*dz)/(r*r);if(d<1){float&f=sum[size_t(z)*m+x];float b=(1-d)*(1-d);f+=b*b*1.1f;}}
            }
            for(int z=0;z<h;++z)for(int x=0;x<m;++x) { float f=sum[size_t(z)*m+x]; if(f<=.02f)continue;
                V p{x*V0,y*V0,z*V0}; float wx=fbm({p.x*2.1f,p.y*2.1f,p.z*2.1f},3,seed+100)-.5f,wy=fbm({p.x*2.1f,p.y*2.1f,p.z*2.1f},3,seed+200)-.5f; float sx=fbm({p.x*9.7f,p.y*9.7f,p.z*9.7f},4,seed+600,.6f)-.5f,sy=fbm({p.x*9.7f,p.y*9.7f,p.z*9.7f},4,seed+700,.6f)-.5f,sz=fbm({p.x*9.7f,p.y*9.7f,p.z*9.7f},4,seed+800,.6f)-.5f;
                V q{p.x+.22f*wx+.085f*sx,p.y+.22f*wy+.085f*sy,p.z+.15f*wx+.06f*sz};
                auto at=[&](float k){return V{q.x*k,q.y*k,q.z*k};};
                float billow=.50f*head(at(3.1f),seed+300)+.27f*head(at(7.3f),seed+310)+.15f*head(at(17.f),seed+320)+.08f*head(at(39.f),seed+330);
                float up=clamp(p.z/.45f,0.f,1.f),fray=fbm(at(23.f),5,seed+400,.6f);
                // Firm heads above, torn wisps below, a level base where the air begins to condense.
                float thin=1-min(f,1.f),bite=.60f-1.02f*billow+(fray-.5f)*(.95f-.30f*up+.9f*thin)+(fbm(at(61.f),4,seed+450,.65f)-.5f)*(.30f+.45f*thin);
                float e=min(f,1.25f)-bite*.95f-.10f; float lean=.030f+.030f*fbm({p.x*1.3f,p.y*1.3f,0},3,seed+500);
                float d=clamp(e*(.85f+1.5f*up),0.f,1.f)*clamp((p.z-lean*.6f)/.05f,0.f,1.f);
                g[(size_t(z)*m+y)*m+x]=d;
            }
        }
    });
    for(auto&t:team)t.join();
    FILE* o=fopen(a[1],"wb"); int32_t head_[4]={m,m,h,0}; float v[4]={V0,HALF,0,0}; fwrite(head_,4,4,o);fwrite(v,4,4,o);fwrite(g.data(),4,g.size(),o);fclose(o);
    size_t filled=0;for(float f:g)filled+=f>.02f; printf("shape %d x %d x %d, %zu puffs, %.1f%% filled\n",m,m,h,puffs.size(),100.*filled/g.size());
}
