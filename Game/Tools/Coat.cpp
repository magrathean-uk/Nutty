// The short coat of the squirrel's arms, in two pictures of the same hair.
// `coat` repeats: 16 by 24 mm, 64 texels to a millimetre, hair running down the picture.
//   red how much light gets down to it, green which way its round side faces, blue a number of its
//   own, alpha how far from root to tip.
// `locks` holds eight small tufts side by side, root at the top, each about 0.8 mm wide.
//   The first three as above, alpha how much of the texel is hair.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>
using namespace std;
constexpr int W=1024,H=1536,LW=1024,LH=512,LOCKS=8;
constexpr float tau=6.283185307f;
static uint32_t seed=976721;
float any() {
    seed=seed*1664525u+1013904223u;
    return float(seed>>8)/16777216.f;
}
float unit(float t) {return clamp(t,0.f,1.f);}
float ease(float a,float b,float v) {float t=unit((v-a)/(b-a));return t*t*(3-2*t);}
uint8_t whole(float x) {return uint8_t(255*unit(x)+.5f);}
bool save(const char* name,const vector<uint8_t>& all) {
    FILE* f=fopen(name,"wb");
    if(!f)return false;
    bool done=fwrite(all.data(),1,all.size(),f)==all.size();
    return fclose(f)==0 && done;
}
struct Texel { float high=0, slope=.5f, own=.5f, t=.2f; };

vector<uint8_t> coat() {
    vector<Texel> all(W*H);
    // Tufts about 0.7 mm across: hairs lean to the middle of theirs, most at the tip.
    constexpr int cw=22,ch=16;
    vector<float> cx(cw*ch),cy(cw*ch),lift(cw*ch);
    for(int i=0;i<cw*ch;i++) {cx[i]=.15f+.7f*any();cy[i]=.15f+.7f*any();lift[i]=any();}
    for(int k=0;k<21000;k++) {
        float x0=any()*W,y0=any()*H,own=any();
        float broad=sin(tau*(x0/W+y0/H*2)+1.3f)*.10f+sin(tau*(x0/W*3-y0/H*2))*.07f;
        float lean=broad+.16f*(any()-.5f), sweep=(any()-.5f)*.16f;
        bool guard=k>19600;
        float len=(guard ? 230.f : 110.f)+any()*(guard ? 130.f : 120.f), radius=guard ? 1.7f+.8f*any() : 1.5f+1.2f*any();
        // Where the tip would come to lie, and the tuft nearest to it.
        float ex=x0+(lean+sweep)*len, ey=y0+len, best=1e9f, pull=0, up=.5f;
        float gx=ex/W*cw, gy=ey/H*ch;
        for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++) {
            int a=int(floor(gx))+i,b=int(floor(gy))+j,c=((a%cw)+cw)%cw+cw*(((b%ch)+ch)%ch);
            float dx=(a+cx[c]-gx)*W/cw,dy=(b+cy[c]-gy)*H/ch,d=dx*dx+dy*dy*.3f;
            if(d<best) {best=d;pull=dx;up=lift[c];}
        }
        pull*=.42f;
        float base=any()*.34f+up*.16f+(guard ? .12f : 0.f);
        for(int j=0;j<len;j++) {
            float t=j/len, x=x0+(lean+sweep*t)*j+pull*t*t;
            int y=(int(y0)+j)%H;
            float r=radius*(1-.86f*t*t)*(.7f+.3f*unit(t*5));
            for(int u=int(floor(x-r-1));u<=int(ceil(x+r+1));u++) {
                float d=u-x, edge=unit(r+.5f-fabs(d));
                if(edge<=0)continue;
                float v=clamp(d/max(r,.3f),-1.f,1.f), high=base+.55f*t-.10f*v*v;
                auto& f=all[y*W+((u%W)+W)%W];
                if(high<=f.high)continue;
                f.high+=edge*(high-f.high);
                f.slope+=edge*(.5f+.46f*v-f.slope);
                f.own+=edge*(own-f.own);
                f.t+=edge*(t-f.t);
            }
        }
    }
    // A hair well below its neighbours stands in their shade.
    vector<float> mean(W*H),row(W*H);
    constexpr int reach=9;
    for(int y=0;y<H;y++)for(int x=0;x<W;x++) {
        float s=0;
        for(int k=-reach;k<=reach;k++)s+=all[y*W+((x+k+W)%W)].high;
        row[y*W+x]=s/(2*reach+1);
    }
    for(int y=0;y<H;y++)for(int x=0;x<W;x++) {
        float s=0;
        for(int k=-reach;k<=reach;k++)s+=row[((y+k+H)%H)*W+x];
        mean[y*W+x]=s/(2*reach+1);
    }
    vector<uint8_t> out(W*H*4);
    for(int i=0;i<W*H;i++) {
        out[i*4]=whole(.60f+1.55f*(all[i].high-mean[i])+.35f*(mean[i]-.62f));
        out[i*4+1]=whole(all[i].slope);
        out[i*4+2]=whole(all[i].own);
        out[i*4+3]=whole(all[i].t);
    }
    return out;
}

vector<uint8_t> locks() {
    struct Own { float tone=.62f, slope=.5f, own=.5f, cover=0; };
    vector<Own> all(LW*LH);
    constexpr int wide=LW/LOCKS;
    for(int l=0;l<LOCKS;l++) {
        // Two or three points to a tuft, and a few hairs that go their own way.
        int points=2+(l%2);
        float aim[3];
        for(int i=0;i<points;i++)aim[i]=wide*(.5f+((i+.5f)/points-.5f)*.72f+(any()-.5f)*.10f);
        constexpr int hairs=17;
        for(int k=0;k<hairs;k++) {
            float x0=wide*(.13f+.74f*(k*7%hairs+any())/hairs), own=any(), end=LH*(.50f+.47f*any()), arch=(any()-.5f)*13;
            float to=x0;
            float best=1e9f;
            for(int i=0;i<points;i++)if(fabs(aim[i]-x0)<best) {best=fabs(aim[i]-x0);to=aim[i];}
            float pull=any()<.2f ? (any()-.5f)*24 : (to-x0)*(.35f+.35f*any()), radius=2.5f+1.5f*any();
            float tone=.52f+.34f*any();
            for(int y=0;y<end;y++) {
                float t=y/end, x=x0+pull*t*t+arch*4*t*(1-t), r=radius*(1-.90f*pow(t,2.6f));
                for(int u=max(3,int(floor(x-r-1)));u<=min(wide-4,int(ceil(x+r+1)));u++) {
                    float d=u-x, edge=unit(r+.5f-fabs(d)), shade=unit(r+3.f-fabs(d))*.10f;
                    auto& f=all[y*LW+l*wide+u];
                    f.tone*=1-shade*(f.cover>0 ? 1.f : 0.f);
                    if(edge<=0)continue;
                    float v=clamp(d/max(r,.3f),-1.f,1.f);
                    f.tone+=edge*(tone*(.80f+.30f*t)-.10f*v*v-f.tone);
                    f.slope+=edge*(.5f+.46f*v-f.slope);
                    f.own+=edge*(own-f.own);
                    f.cover=max(f.cover,edge);
                }
            }
        }
    }
    vector<uint8_t> out(LW*LH*4);
    for(int i=0;i<LW*LH;i++) {
        out[i*4]=whole(all[i].tone);
        out[i*4+1]=whole(all[i].slope);
        out[i*4+2]=whole(all[i].own);
        out[i*4+3]=whole(all[i].cover);
    }
    return out;
}
int main(int argc,char** argv) {
    return argc==3 && save(argv[1],coat()) && save(argv[2],locks()) ? 0 : 1;
}
