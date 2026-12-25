// Old oak without its bark: one closed tile, 0.25 m across the grain and 0.5 m along it. Fine straight
// grain, drying cracks that open and taper out, checks across, torn slivers, pin knots and the holes of
// beetles. The slopes go out in the first two channels, then how silver the wood is, then open sky.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <thread>
#include <vector>
using namespace std;
using F=vector<float>;
constexpr int W=2048,H=4096;
constexpr float mm=250.f/W;
static float sat(float x){return clamp(x,0.f,1.f);}
static float ease(float a,float b,float x){x=sat((x-a)/(b-a));return x*x*(3-2*x);}
static uint32_t mix(uint32_t x){x^=x>>16;x*=0x7feb352du;x^=x>>15;x*=0x846ca68bu;return x^(x>>16);}
static float chance(int x,int y,uint32_t salt){return float(mix(uint32_t(x)*73856093u^uint32_t(y)*19349663u^salt*83492791u)>>8)/16777216.f;}
// Smooth noise that closes after `n` cells across and `m` along. x and y run from 0 to 1.
static float noise(float x,float y,int n,int m,uint32_t salt){
    x*=n;y*=m;int i=int(floorf(x)),j=int(floorf(y));float f=x-i,g=y-j;
    f=f*f*(3-2*f);g=g*g*(3-2*g);
    auto at=[&](int u,int v){return chance(((i+u)%n+n)%n,((j+v)%m+m)%m,salt);};
    return (at(0,0)*(1-f)+at(1,0)*f)*(1-g)+(at(0,1)*(1-f)+at(1,1)*f)*g;
}
// Threads: each column of cells starts at a height of its own, so that no row of ends shows.
static float thread_(float x,float y,int n,int m,uint32_t salt){
    x*=n;int i=int(floorf(x));float f=x-i;f=f*f*(3-2*f);
    auto at=[&](int u){
        int c=((i+u)%n+n)%n;float v=y*m+chance(c,7,salt)*m;int j=int(floorf(v));float g=v-j;g=g*g*(3-2*g);
        return chance(c,(j%m+m)%m,salt+1)*(1-g)+chance(c,((j+1)%m+m)%m,salt+1)*g;
    };
    return at(0)*(1-f)+at(1)*f;
}
template<class T> static void rows(T work){
    vector<thread> t;constexpr int k=4;
    for(int i=0;i<k;i++)t.emplace_back([=]{for(int y=H*i/k;y<H*(i+1)/k;y++)work(y);});
    for(auto& x:t)x.join();
}
static uint32_t seed=0x51c7e2b3;
static float next(){seed=seed*1664525u+1013904223u;return float(seed>>8)/16777216.f;}
static size_t cell(int x,int y){return size_t(y&(H-1))*W+(x&(W-1));}
struct Knot{float x,y,r;};
int main(int argc,char** argv){
    if(argc!=2)return 1;
    const size_t n=size_t(W)*H;
    const Knot knots[]={{52,96,4.2f},{171,262,3.1f},{118,418,5.0f},{226,372,2.4f}};
    // How far the grain is pushed aside at a place, in mm.
    auto aside=[&](float x,float y){
        float u=x/250,v=y/500;
        float out=9*(noise(u,v,2,3,1)-.5f)+3*(noise(u,v,5,9,2)-.5f)+.9f*(noise(u,v,20,34,3)-.5f)+.28f*(noise(u,v,70,130,4)-.5f);
        for(auto k:knots){
            float dx=remainderf(x-k.x,250),dy=remainderf(y-k.y,500);
            out-=dx*1.5f*exp(-(dx*dx/(k.r*k.r*5)+dy*dy/(k.r*k.r*22)));
        }
        return out;
    };
    // Depth in mm, brightness, and how deep below the open face a place lies.
    F h(n),c(n),pit(n),step(n);
    // Slivers that broke out: a point at both ends, a sharp edge, and fresher wood on the floor.
    for(int k=0;k<95;k++){
        float x0=next()*250,y0=next()*500,wide=1.2f+7*next()*next(),tall=22+95*next(),deep=.18f+.6f*next();int own=k*13+5;
        for(int j=0;j<int(tall/mm);j++){
            float t=j*mm/tall,shape=powf(sinf(3.14159f*powf(t,.6f+.8f*chance(own,1,9))),.75f);
            float y=y0+j*mm,push=aside(x0,y),v=y/500;
            float l=x0+push-wide*.5f*shape*(1+.5f*(noise(own*.013f,v,31,190,21)-.5f)),r=x0+push+wide*.5f*shape*(1+.5f*(noise(own*.017f,v,31,230,22)-.5f));
            for(int i=int(l/mm);i<=int(r/mm);i++){
                float in=min(i*mm-l,r-i*mm);
                size_t q=cell(i,int(y/mm));step[q]=max(step[q],deep*ease(0,.35f,in)*(.55f+.45f*t));
            }
        }
    }
    rows([&](int py){for(int px=0;px<W;px++){
        size_t i=size_t(py)*W+px;float x=(px+.5f)*mm,y=(py+.5f)*mm,g=(x-aside(x,y))/250,v=y/500,u=x/250;
        // Threads from four millimetres down to a quarter of one.
        float a=thread_(g,v,62,4,31),b=thread_(g,v,155,11,33),d=thread_(g,v,390,29,35),e=thread_(g,v,830,74,37);
        float grit=noise(u,v,330,660,41),dust=noise(u,v,760,1520,42),patch=noise(u,v,6,11,43),old=noise(u,v,11,17,44);
        // Shallow ripples across, where the fibres tore.
        float wave=noise(g,v+.012f*noise(u,v,30,20,46),22,74,45)-.5f;
        float ripple=ease(.52f,.74f,patch)*wave;
        h[i]=.55f*(a-.5f)+.46f*(b-.5f)+.30f*(d-.5f)+.13f*(e-.5f)+.10f*(grit-.5f)+.05f*(dust-.5f)+.55f*ripple-step[i];
        // The crests are bleached, the hollows keep their brown.
        c[i]=.56f+.24f*(a-.5f)+.26f*(b-.5f)+.30f*(d-.5f)+.24f*(e-.5f)+.20f*(grit-.5f)+.16f*(dust-.5f)+.34f*(old-.5f)-.26f*sat(step[i]*1.6f);
        pit[i]=step[i]*.22f;
    }});
    auto cut=[&](int x,int y,float deep,float dark){size_t q=cell(x,y);h[q]=min(h[q],-deep);pit[q]=max(pit[q],dark);};
    // Drying cracks. They follow the grain, jump a fibre now and then, open in the middle and taper out.
    for(int k=0;k<230;k++){
        bool great=k<19;
        float x0=next()*250,y0=next()*500,tall=great?90+190*next():14+70*next()*next(),wide=great?.40f+.85f*next():.10f+.28f*next(),jump=0,aim=0;
        float skew=.35f+.4f*next();
        for(int j=0;j<int(tall/mm);j++){
            if(next()<mm/(great?17.f:11.f))aim+=(next()-.5f)*(great?2.2f:1.1f);
            // It slants over to the next fibre. A step would look sawn.
            jump+=clamp(aim-jump,-.22f*mm,.22f*mm);
            float t=j*mm/tall,y=y0+j*mm,open=t<skew?t/skew:(1-t)/(1-skew);
            float half=wide*powf(open,.7f)*(.65f+.7f*noise(k*.031f,y/500,37,120,51)),mid=x0+aside(x0,y)+jump;
            float rim=half+.22f;
            for(int i=int((mid-rim)/mm)-1;i<=int((mid+rim)/mm)+1;i++){
                float d=fabsf(i*mm-mid),in=1-ease(half*.45f,half+.12f,d);
                if(in>0)cut(i,int(y/mm),in*min(3.2f,half*3.4f)+.1f,in*min(1.f,.45f+half*1.1f));
            }
        }
    }
    // Checks across the grain, short and jagged, in families.
    for(int k=0;k<2600;k++){
        float x0=next()*250,y0=next()*500;
        if(next()>ease(.42f,.72f,noise(x0/250,y0/500,7,12,61)))continue;
        float wide=.8f+4.6f*next()*next(),thick=.05f+.12f*next(),y=y0,lean=(next()-.5f)*.5f;
        for(int j=0;j<int(wide/mm);j++){
            float t=j*mm/wide;y+=lean*mm+(next()-.5f)*.17f;
            float half=thick*sqrtf(max(0.f,1-fabsf(2*t-1)));
            for(int i=int((y-half)/mm)-1;i<=int((y+half)/mm)+1;i++){
                float in=1-ease(half*.4f,half+.13f,fabsf(i*mm-y));
                if(in>0)cut(int(x0/mm)+j,i,.5f*in,.62f*in);
            }
        }
    }
    // Holes of beetles, round and black, with a pale worn rim. Most sit in small groups.
    float gx=0,gy=0;
    for(int k=0;k<40;k++){
        if(k%6==0){gx=next()*250;gy=next()*500;}
        float x=gx+(next()-.5f)*46,y=gy+(next()-.5f)*80,r=next()<.2f?1.3f+.6f*next():.45f+.45f*next(),flat=.8f+.35f*next();
        int e=int(r*1.8f/mm)+2,cx=int(x/mm),cy=int(y/mm);
        for(int v=-e;v<=e;v++)for(int u=-e;u<=e;u++){
            float d=hypotf(u*mm,v*mm*flat)/r;
            float in=1-ease(.78f,1.08f,d);
            if(in>0)cut(cx+u,cy+v,2.6f*in,in);
            c[cell(cx+u,cy+v)]+=.10f*(1-ease(1.1f,1.6f,d));
        }
    }
    // Pin knots: harder and darker than the rest, with rings and a star of cracks.
    for(auto k:knots){
        int e=int(k.r*1.6f/mm),cx=int(k.x/mm),cy=int(k.y/mm);
        for(int v=-e;v<=e;v++)for(int u=-e;u<=e;u++){
            float x=u*mm,y=v*mm*.72f,a=atan2f(y,x),d=hypotf(x,y)/k.r+.10f*sinf(3*a+k.x)+.05f*sinf(7*a);
            float in=1-ease(.86f,1.04f,d);if(in<=0)continue;
            size_t q=cell(cx+u,cy+v);
            float star=(1-ease(.02f,.10f,fabsf(sinf(2.5f*a+k.y))*d))*ease(.95f,.5f,d);
            h[q]=h[q]*(1-in)+in*(.5f*(1-d*d)+.10f*sinf(d*17)-1.2f*star);
            c[q]=c[q]*(1-in)+in*(.26f+.09f*sinf(d*17)+.12f*(noise((cx+u)/float(W),(cy+v)/float(H),330,660,71)-.5f));
            pit[q]=max(pit[q]*(1-in),max(in*star*.8f,.6f*in*(1-ease(.0f,.12f,fabsf(d-.93f)))));
        }
    }
    vector<uint8_t> o(n*4);
    auto byte=[](float x){return uint8_t(255*sat(x)+.5f);};
    rows([&](int y){for(int x=0;x<W;x++){
        auto at=[&](int u,int v){return h[cell(x+u,y+v)];};
        float sx=(2*(at(1,0)-at(-1,0))+at(1,1)-at(-1,1)+at(1,-1)-at(-1,-1))/(8*mm);
        float sy=(2*(at(0,1)-at(0,-1))+at(1,1)-at(1,-1)+at(-1,1)-at(-1,-1))/(8*mm);
        size_t i=size_t(y)*W+x;float l=1/sqrtf(1+sx*sx+sy*sy);
        o[4*i]=byte(.5f-.5f*sx*l);o[4*i+1]=byte(.5f-.5f*sy*l);o[4*i+2]=byte(c[i]);o[4*i+3]=byte(1-pit[i]);
    }});
    auto f=fopen(argv[1],"wb");
    return !f||fwrite(o.data(),1,o.size(),f)!=o.size()||fclose(f);
}
