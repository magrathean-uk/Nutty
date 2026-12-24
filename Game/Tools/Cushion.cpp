// A closed tile of moss from above, 0.236 m wide: thousands of shoots, each a small star of
// leaves about a raised tip. Slopes, height and tint go out in one picture.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>
using namespace std;
constexpr int N=2048;
constexpr float mm=235.6f/N;
static uint32_t seed=0x51f3a7c1;
static float next(){seed=seed*1664525u+1013904223u;return float(seed>>8)/16777216.f;}
int main(int argc,char** argv){
    if(argc!=2)return 1;
    vector<float> h(N*N,0.f),tint(N*N,.2f);
    auto put=[&](float x,float y,float z,float r,float t){
        int k=int(ceilf(r));
        for(int v=-k;v<=k;v++)for(int u=-k;u<=k;u++){
            float d=(u*u+v*v)/(r*r);if(d>1)continue;
            int i=((int(floorf(y))+v)&(N-1))*N+((int(floorf(x))+u)&(N-1));
            float top=z-.35f*d;
            if(top>h[i]){h[i]=top;tint[i]=t;}
        }
    };
    // Cushions: the shoots stand highest in the middle of each clump.
    auto clump=[](float x,float y){
        const float k=6.2831853f/N;
        return .5f+.17f*sinf(k*(3*x+2*y)+2*sinf(k*2*y))+.16f*sinf(k*(5*y-4*x)+1.7f*sinf(k*3*x))+.13f*sinf(k*(9*x+7*y)+1.f+2*sinf(k*5*y));
    };
    for(int n=0;n<64000;n++){
        float x=next()*N,y=next()*N,base=2.6f*clump(x,y)+1.5f*next(),turn=next()*6.2832f;
        float size=(1.0f+.9f*next())/mm,own=.35f+.5f*next();
        float leanX=(next()-.5f)*.7f,leanY=(next()-.3f)*.7f;
        for(int ring=0;ring<3;ring++){
            int leaves=5+ring;float reach=size*(.38f+.31f*ring);
            for(int j=0;j<leaves;j++){
                float a=turn+ring*2.4f+6.2832f*(j+.4f*next())/leaves,bend=(next()-.5f)*.8f;
                for(float t=0;t<=1;t+=.6f/reach){
                    float b=a+bend*t,r=reach*t;
                    float z=base+.9f-.42f*ring+.35f*sinf(t*2.6f)-.75f*t*t;
                    put(x+cosf(b)*r+leanX*size*(1-t),y+sinf(b)*r+leanY*size*(1-t),z,(1.9f-1.2f*t)*(ring?1.f:.85f),own+.18f*(1-ring*.5f)+.12f*t);
                }
            }
        }
    }
    vector<uint8_t> o(N*N*4);
    auto byte=[](float x){return uint8_t(255*clamp(x,0.f,1.f)+.5f);};
    float top=*max_element(h.begin(),h.end());
    for(int y=0;y<N;y++)for(int x=0;x<N;x++){
        auto at=[&](int u,int v){return h[((y+v)&(N-1))*N+((x+u)&(N-1))];};
        float sx=(at(1,0)-at(-1,0))/(2*mm)*.45f,sy=(at(0,1)-at(0,-1))/(2*mm)*.45f,l=1/sqrtf(1+sx*sx+sy*sy);
        int i=y*N+x;
        o[4*i]=byte(.5f-.5f*sx*l);o[4*i+1]=byte(.5f-.5f*sy*l);o[4*i+2]=byte(h[i]/top);o[4*i+3]=byte(tint[i]);
    }
    printf("tallest %.2f mm\n",top);
    auto f=fopen(argv[1],"wb");
    return !f||fwrite(o.data(),1,o.size(),f)!=o.size()||fclose(f);
}
