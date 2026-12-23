// Periodic close undercoat. The long silhouette hairs are separate geometry.
// Local space is 16 by 24 mm, with 64 texels per millimetre before filtering.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdint>
#include <vector>
using namespace std;
constexpr int W=1024,H=1536;
constexpr float tau=6.283185307f;
struct Fibre { float tone=.37f, slope=.5f, warm=.52f; };
float randUnit() {
    static uint32_t seed=976721;
    seed=seed*1664525u+1013904223u;
    return float(seed>>8)/16777216.f;
}
float unit(float t) {return clamp(t,0.f,1.f);}
int main(int argc,char** argv) {
    if(argc!=2)return 1;
    vector<Fibre> coat(W*H);
    for(int k=0;k<14800;k++) {
        float x0=randUnit()*W,y0=randUnit()*H;
        float bend=sin(tau*(x0/W*4+y0/H*2))*.065f+.105f*(randUnit()-.5f);
        float sweep=(randUnit()-.5f)*.095f;
        float warm=randUnit();
        float tone=.24f+.30f*randUnit()+.14f*warm+.09f*randUnit()-.13f*(randUnit()<.13f);
        float radius=1.4f+1.6f*randUnit();
        float len=125.f+randUnit()*273.f;
        if(k>13300){len*=1.36f;tone+=.08f;radius*=.7f;}
        for(int j=0;j<len;j++){
            float t=j/len;
            float x=x0+(bend+sweep*t)*j;
            int y=(int(y0)+j)%H;
            float r=radius*(1-.84f*t*t);
            for(int u=int(floor(x))-5;u<=int(floor(x))+5;u++) {
                float d=u-x;
                float edge=unit(r+.5f-fabs(d));
                float v=clamp(d/r,-1.f,1.f);
                float fade=unit(t*7.f);
                float value=tone*(.65f+.48f*t+.11f*(1-v*v));
                auto& f=coat[y*W+((u+W)%W)];
                float occlusion=.156f*unit(r+1.3f-fabs(d-.8f))*fade;
                f.tone*=1-occlusion;
                f.tone+=edge*fade*(value-f.tone);
                f.slope+=edge*fade*(.5f+.44f*v-f.slope);
                f.warm+=edge*fade*(warm-f.warm);
            }
        }
    }
    FILE* fp=fopen(argv[1],"wb");
    if(!fp)return 1;
    vector<uint8_t> rgb(W*H*3);
    auto byte=[](float x){return uint8_t(255*unit(x)+.5f);};
    for(size_t i=0;i<coat.size();i++) {
        rgb[i*3]=byte(coat[i].tone);
        rgb[i*3+1]=byte(coat[i].slope);
        rgb[i*3+2]=byte(coat[i].warm);
    }
    if(fwrite(rgb.data(),1,rgb.size(),fp)!=rgb.size())return 1;
    return fclose(fp);
}
