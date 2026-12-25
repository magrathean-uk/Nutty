// The last hand's width of bark: cracks, scales, crumbs and pores down to a quarter of a
// millimetre, on one closed tile of 0.236 m. The scan gives the crust its own marks. Everything
// broader than a few millimetres is left to the plates, or it would repeat and draw stripes.
// Slopes go out in the first two channels, then brightness and height, both about one half.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <thread>
#include <vector>
using namespace std;
using F=vector<float>;
constexpr int N=4096;
constexpr float mm=235.6f/N;
static float sat(float x){return clamp(x,0.f,1.f);}
static float ease(float a,float b,float x){x=sat((x-a)/(b-a));return x*x*(3-2*x);}
static uint32_t mix(uint32_t x){x^=x>>16;x*=0x7feb352du;x^=x>>15;x*=0x846ca68bu;return x^(x>>16);}
static float chance(int x,int y,uint32_t salt){return float(mix(uint32_t(x)*73856093u^uint32_t(y)*19349663u^salt*83492791u)>>8)/16777216.f;}
template<class T> static void rows(T work){
    vector<thread> t;constexpr int k=4;
    for(int i=0;i<k;i++)t.emplace_back([=]{for(int y=N*i/k;y<N*(i+1)/k;y++)work(y);});
    for(auto& x:t)x.join();
}
// Smooth noise that closes after `n` cells.
static float noise(float x,float y,int n,uint32_t salt){
    x*=n;y*=n;int i=int(floorf(x)),j=int(floorf(y));float f=x-i,g=y-j;
    f=f*f*(3-2*f);g=g*g*(3-2*g);
    auto at=[&](int u,int v){return chance(((i+u)%n+n)%n,((j+v)%n+n)%n,salt);};
    return (at(0,0)*(1-f)+at(1,0)*f)*(1-g)+(at(0,1)*(1-f)+at(1,1)*f)*g;
}
static float cloud(float x,float y,int n,uint32_t salt,int layers){
    float s=0,a=.5f,w=0;for(int k=0;k<layers;k++){s+=a*noise(x,y,n<<k,salt+k);w+=a;a*=.55f;}return s/w;
}
// Broken cells: how far to the nearest edge, in cells, and a number for the cell itself.
struct Cell{float edge,own,dx,dy;};
static Cell cell(float x,float y,int n,uint32_t salt){
    x*=n;y*=n;int i=int(floorf(x)),j=int(floorf(y));
    float best=9,ax=0,ay=0;int bi=0,bj=0;
    for(int v=-1;v<2;v++)for(int u=-1;u<2;u++){
        int p=((i+u)%n+n)%n,q=((j+v)%n+n)%n;
        float dx=i+u+chance(p,q,salt)-x,dy=j+v+chance(p,q,salt+1)-y,d=dx*dx+dy*dy;
        if(d<best){best=d;ax=dx;ay=dy;bi=p;bj=q;}
    }
    float edge=9;
    for(int v=-2;v<3;v++)for(int u=-2;u<3;u++){
        int p=((i+u)%n+n)%n,q=((j+v)%n+n)%n;
        float dx=i+u+chance(p,q,salt)-x,dy=j+v+chance(p,q,salt+1)-y;
        float ex=dx-ax,ey=dy-ay,l=ex*ex+ey*ey;
        if(l<1e-5f)continue;
        edge=min(edge,(.5f*(dx+ax)*ex+.5f*(dy+ay)*ey)/sqrtf(l));
    }
    return {edge,chance(bi,bj,salt+2),ax,ay};
}
static F blur(F a,int r){
    F b(a.size());const float share=1.f/(2*r+1);
    for(int pass=0;pass<4;pass++){
        const F& s=a;F& d=b;
        rows([&,r](int y){
            const float* in=&s[size_t(y)*N];double sum=0;
            for(int x=-r;x<=r;x++)sum+=in[x&(N-1)];
            for(int x=0;x<N;x++){d[size_t(x)*N+y]=float(sum)*share;sum+=in[(x+r+1)&(N-1)]-in[(x-r)&(N-1)];}
        });
        swap(a,b);
    }
    return a;
}
int main(int argc,char** argv){
    if(argc!=3)return 1;
    const size_t n=size_t(N)*N;
    vector<uint8_t> scan(n*4);
    auto in=fopen(argv[1],"rb");if(!in||fread(scan.data(),1,n*4,in)!=n*4)return 1;fclose(in);
    F mark(n),h(n),c(n),sx0(n),sy0(n);
    for(size_t i=0;i<n;i++)mark[i]=scan[4*i+2]/255.f;
    // Only what is smaller than two millimetres, and as strong in a pale patch as in a dark one.
    F low=blur(mark,18),dev(n);
    for(size_t i=0;i<n;i++)dev[i]=fabsf(mark[i]-low[i]);
    dev=blur(dev,40);
    for(size_t i=0;i<n;i++)mark[i]=clamp((mark[i]-low[i])/(dev[i]*1.6f+.012f),-2.f,2.f);
    mark=blur(mark,1);
    // The slopes of the scan, less the broad ones.
    for(size_t i=0;i<n;i++){sx0[i]=scan[4*i]/255.f-.5f;sy0[i]=scan[4*i+1]/255.f-.5f;}
    {F u=blur(sx0,30),v=blur(sy0,30);double e=0;
     for(size_t i=0;i<n;i++){sx0[i]-=u[i];sy0[i]-=v[i];e+=sx0[i]*sx0[i]+sy0[i]*sy0[i];}
     float to=.16f/float(sqrt(e/(2*n))+1e-6);printf("slopes of the scan raised %.2f times\n",to);
     for(size_t i=0;i<n;i++){sx0[i]=clamp(sx0[i]*to,-.6f,.6f);sy0[i]=clamp(sy0[i]*to,-.6f,.6f);}}
    rows([&](int py){for(int px=0;px<N;px++){
        size_t i=size_t(py)*N+px;
        float x=(px+.5f)/N,y=(py+.5f)/N;
        // Bend all edges a little, or the cells look cut with a knife.
        float wx=x+.013f*(cloud(x,y,40,3,5)-.5f)*2,wy=y+.013f*(cloud(x,y,40,11,5)-.5f)*2;
        float rough=cloud(x,y,190,21,4),where=cloud(x,y,14,31,3),other=cloud(x,y,17,41,3);
        // Scales of five millimetres that lift at one side, in places split into smaller ones.
        Cell a=cell(wx,wy,44,51),b=cell(wx,wy,104,61),d=cell(wx,wy,260,71);
        float amountB=ease(.40f,.62f,where),amountD=ease(.45f,.65f,other);
        float va=a.edge*235.6f/44,vb=b.edge*235.6f/104,vd=d.edge*235.6f/260;
        float height=(.20f*(a.own-.5f)+.05f*(a.dx*(chance(int(a.own*9999),1,5)-.5f)+a.dy)*2)*ease(.40f,.60f,cloud(x,y,19,87,2))
                    +amountB*.13f*(b.own-.5f)+amountD*.07f*(d.own-.5f);
        float wide=.10f+.22f*rough;
        float split=ease(.54f,.68f,cloud(x,y,47,81,2))*(1-ease(wide*.3f,wide*1.5f,va));
        float fine=amountB*.6f*ease(.45f,.65f,cloud(x,y,120,83,2))*(1-ease(.05f,.22f,vb))+amountD*.2f*(1-ease(.03f,.16f,vd));
        // The plates have cracks of their own. Here only a trace, or they lie on the bark like pen lines.
        height-=.07f*split+.08f*fine;
        height+=.60f*(rough-.5f)+.095f*mark[i];
        float bright=.20f*mark[i]+.05f*(a.own-.5f)+.06f*amountB*(b.own-.5f)+.30f*(rough-.5f)-.03f*split-.05f*fine;
        h[i]=height;c[i]=bright;
    }});
    // Crumbs and pores, a few to the square millimetre where dust collects.
    uint32_t seed=0x2f61a9d7;auto next=[&]{seed=seed*1664525u+1013904223u;return float(seed>>8)/16777216.f;};
    for(int k=0;k<150000;k++){
        float x=next(),y=next();
        float gather=cloud(x,y,23,91,3);
        bool pore=next()<.10f;
        if(next()>ease(.36f,.62f,pore?1-gather:gather))continue;
        float r=(pore?.13f+.17f*next():.16f+.42f*next()*next())/mm,tall=(pore?-.14f:.42f)*r*mm,own=.24f*(next()-.42f);
        float turn=next()*3.14f,flat=.6f+.4f*next(),cs=cosf(turn),sn=sinf(turn);
        int e=int(ceilf(r*1.5f)),cx=int(x*N),cy=int(y*N);
        for(int v=-e;v<=e;v++)for(int u=-e;u<=e;u++){
            float a=(u*cs+v*sn)/r,b=(v*cs-u*sn)/(r*flat),d=a*a+b*b;if(d>=1)continue;
            size_t i=size_t((cy+v)&(N-1))*N+((cx+u)&(N-1));float w=(1-d)*(1-d)*(1+d);
            h[i]+=tall*w;c[i]+=(pore?-.10f:own)*min(1.f,2*w);
        }
    }
    F wide=blur(h,30);
    vector<uint8_t> o(n*4);
    auto byte=[](float x){return uint8_t(255*sat(x)+.5f);};
    double sum=0,sq=0;for(float v:c){sum+=v;sq+=v*v;}
    float mean=float(sum/n),spread=float(sqrt(sq/n-mean*mean));
    // Both bands always fill the same range. How strong the grain shows is for the shader to say.
    double up=0;for(size_t i=0;i<n;i++){double d=h[i]-wide[i];up+=d*d;}
    float bright=.158f/spread,high=.104f/float(sqrt(up/n));
    printf("brightness raised %.2f times, height %.2f times\n",bright,high);
    rows([&](int y){for(int x=0;x<N;x++){
        auto at=[&](int u,int v){return h[size_t((y+v)&(N-1))*N+((x+u)&(N-1))];};
        float sx=(2*(at(1,0)-at(-1,0))+at(1,1)-at(-1,1)+at(1,-1)-at(-1,-1))/(8*mm);
        float sy=(2*(at(0,1)-at(0,-1))+at(1,1)-at(1,-1)+at(-1,1)-at(-1,-1))/(8*mm);
        size_t i=size_t(y)*N+x;sx=.8f*sx-sx0[i];sy=.8f*sy-sy0[i];float l=1/sqrtf(1+sx*sx+sy*sy);
        o[4*i]=byte(.5f-.5f*sx*l);o[4*i+1]=byte(.5f-.5f*sy*l);
        o[4*i+2]=byte(.5f+bright*(c[i]-mean));o[4*i+3]=byte(.5f+high*(h[i]-wide[i]));
    }});
    auto f=fopen(argv[2],"wb");
    return !f||fwrite(o.data(),1,o.size(),f)!=o.size()||fclose(f);
}
