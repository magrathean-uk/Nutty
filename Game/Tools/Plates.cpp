// The dense set of bark that lies over the broad chart near the eye. Two scans of oak share
// the work. Bark012 has the deep furrows and the broken plates. The Jolcham oak, which the rest
// of the trunk is made of, gives their faces colour, grain and lichen at 4.3 pixels per mm.
// One tile is 0.9425 m square, so that two close round the trunk.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <thread>
#include <vector>
using namespace std;
using F=vector<float>;
constexpr int N=4096, H=2048, band=640, first=1500;
constexpr float mm=942.5f/N, deep=15.f;
static void need(bool ok,const char* what){if(!ok){fprintf(stderr,"Plates: %s\n",what);exit(1);}}
static vector<uint16_t> load(string f,size_t n){
    vector<uint16_t> d(n);auto p=fopen(f.c_str(),"rb");need(p,f.c_str());
    need(fread(d.data(),2,n,p)==n,"short file");fclose(p);return d;
}
template<class T> static void rows(T work){
    vector<thread> t;constexpr int k=4;
    for(int i=0;i<k;i++)t.emplace_back([=]{for(int y=N*i/k;y<N*(i+1)/k;y++)work(y);});
    for(auto& x:t)x.join();
}
static float sat(float x){return clamp(x,0.f,1.f);}
static float step(float a,float b,float x){x=sat((x-a)/(b-a));return x*x*(3-2*x);}
static float lin(float u){return u<=.04045f?u/12.92f:powf((u+.055f)/1.055f,2.4f);}
static float enc(float u){u=sat(u);return u<=.0031308f?12.92f*u:1.055f*powf(u,1/2.4f)-.055f;}
// Three box passes on a closed tile, near enough to a Gaussian. Radius in pixels.
static F blur(F a,int r){
    F b(a.size());const float share=1.f/(2*r+1);
    for(int pass=0;pass<6;pass++){
        const F& s=a;F& d=b;
        rows([&,r](int y){
            const float* in=&s[size_t(y)*N];double sum=0;
            for(int x=-r;x<=r;x++)sum+=in[x&(N-1)];
            for(int x=0;x<N;x++){
                d[size_t(x)*N+y]=float(sum)*share;
                sum+=in[(x+r+1)&(N-1)]-in[(x-r)&(N-1)];
            }
        });
        swap(a,b);
    }
    return a;
}
static float cubic(float a,float b,float c,float d,float t){
    return b+.5f*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a)));
}
static uint32_t mix(uint32_t x){x^=x>>16;x*=0x7feb352du;x^=x>>15;x*=0x846ca68bu;return x^(x>>16);}
static float chance(int x,int y,uint32_t salt){return float(mix(uint32_t(x)*73856093u^uint32_t(y)*19349663u^salt*83492791u)>>8)/16777216.f;}
static int wrap(int i,int n){return (i%n+n)%n;}
// Smooth noise that closes on the tile.
static float cloud(float x,float y,int n,uint32_t salt,int layers){
    float s=0,a=.5f,w=0;
    for(int k=0;k<layers;k++,n*=2){
        float u=x*n,v=y*n;int i=int(floorf(u)),j=int(floorf(v));u-=i;v-=j;
        u=u*u*(3-2*u);v=v*v*(3-2*v);
        auto at=[&](int p,int q){return chance(wrap(i+p,n),wrap(j+q,n),salt+k);};
        s+=a*((at(0,0)*(1-u)+at(1,0)*u)*(1-v)+(at(0,1)*(1-u)+at(1,1)*u)*v);w+=a;a*=.55f;
    }
    return s/w;
}
// The scale of bark that a point lies on: millimetres to its edge, its number, and where its
// middle lies.
struct Scale{float edge,own,dx,dy;};
static Scale scaleAt(float x,float y,int nx,int ny,uint32_t salt){
    x*=nx;y*=ny;int i=int(floorf(x)),j=int(floorf(y));
    const float wx=942.5f/nx,wy=942.5f/ny;
    float best=1e9f,ax=0,ay=0;int bi=0,bj=0;
    auto to=[&](int u,int v,float& dx,float& dy){
        int p=wrap(i+u,nx),q=wrap(j+v,ny);
        dx=(i+u+chance(p,q,salt)-x)*wx;dy=(j+v+chance(p,q,salt+1)-y)*wy;
    };
    for(int v=-1;v<2;v++)for(int u=-1;u<2;u++){
        float dx,dy;to(u,v,dx,dy);float d=dx*dx+dy*dy;
        if(d<best){best=d;ax=dx;ay=dy;bi=wrap(i+u,nx);bj=wrap(j+v,ny);}
    }
    float edge=99;
    for(int v=-2;v<3;v++)for(int u=-2;u<3;u++){
        float dx,dy;to(u,v,dx,dy);
        float ex=dx-ax,ey=dy-ay,l=ex*ex+ey*ey;if(l<1e-3f)continue;
        edge=min(edge,(.5f*(dx+ax)*ex+.5f*(dy+ay)*ey)/sqrtf(l));
    }
    return {edge,chance(bi,bj,salt+2),ax,ay};
}
int main(int argc,char** argv){
    need(argc==3,"give the folder of raw sources and the target");
    string in=string(argv[1])+"/",out=string(argv[2])+"/";
    const size_t n=size_t(N)*N;
    // The scan of the Jolcham oak closes across. Close it along the trunk with a soft overlap.
    auto closed=[&](string f,int c){
        auto raw=load(in+f,size_t(N)*(N+band)*c);
        vector<F> v(c,F(n));
        rows([&](int y){for(int x=0;x<N;x++)for(int k=0;k<c;k++){
            float a=raw[(size_t(y)*N+x)*c+k]/65535.f;
            if(y<band){
                float w=step(.25f,.75f,(y+.5f)/band+.1f*sinf(x*6.2831853f*9/N)+.07f*sinf(x*6.2831853f*31/N));
                a=a*w+raw[(size_t(y+N)*N+x)*c+k]/65535.f*(1-w);
            }
            v[k][size_t(y)*N+x]=a;
        }});
        return v;
    };
    // The plates at 2K, brought up smoothly on a closed tile.
    auto wide=[&](string f,int c){
        auto raw=load(in+f,size_t(H)*H*c);
        vector<F> v(c,F(n));
        rows([&](int y){
            float fy=(y+.5f)*.5f-.5f;int j=int(floorf(fy));fy-=j;
            for(int x=0;x<N;x++){
                float fx=(x+.5f)*.5f-.5f;int i=int(floorf(fx));fx-=i;
                for(int k=0;k<c;k++){
                    float q[4];
                    for(int u=-1;u<3;u++){
                        auto at=[&](int w){return raw[(size_t((j+u)&(H-1))*H+((i+w)&(H-1)))*c+k]/65535.f;};
                        q[u+1]=cubic(at(-1),at(0),at(1),at(2),fx);
                    }
                    v[k][size_t(y)*N+x]=cubic(q[0],q[1],q[2],q[3],fy);
                }
            }
        });
        return v;
    };
    F form=wide("plate-disp.gray",1)[0];
    {   // Use the whole range, whatever the scan left unused.
        F s;for(size_t i=0;i<n;i+=97)s.push_back(form[i]);
        sort(s.begin(),s.end());float lo=s[s.size()/200],hi=s[s.size()*199/200];
        for(auto& x:form)x=(x-lo)/(hi-lo);
        printf("plates %.3f to %.3f, middle %.3f\n",lo,hi,(s[s.size()/2]-lo)/(hi-lo));
    }
    F rise=closed("face-disp.gray",1)[0];
    auto face=closed("face-diff.rgb",3), plate=wide("plate-diff.rgb",3);
    F light(n),own(n);
    for(size_t i=0;i<n;i++){
        for(auto& c:face)c[i]=lin(sat(c[i]));
        for(auto& c:plate)c[i]=lin(sat(c[i]));
        light[i]=.24f*face[0][i]+.65f*face[1][i]+.11f*face[2][i];
        own[i]=.24f*plate[0][i]+.65f*plate[1][i]+.11f*plate[2][i];
    }
    F lowRise=blur(rise,14),lowLight=blur(light,120),lowOwn=blur(own,120),fine=blur(light,7),near=blur(own,3);
    double e=0;for(size_t i=0;i<n;i++){float d=rise[i]-lowRise[i];e+=d*d;}
    float grain=1/float(sqrt(e/n)+1e-6);
    // Height in millimetres: plates, their crust and the grain that the light of the scan shows.
    // The sun runs almost along the trunk, so a crust any higher breaks into lit and dark spots.
    F h(n),split(n),shed(n);
    rows([&](int row){for(int col=0;col<N;col++){
        size_t i=size_t(row)*N+col;
        float x=(col+.5f)/N,y=(row+.5f)/N;
        float top=step(.25f,.65f,form[i]);
        float crust=clamp((rise[i]-lowRise[i])*grain,-2.5f,2.5f);
        // The plates of old oak are broken across and shed thin scales. The scan is too smooth
        // for that, so the breaks are put in here. Their edges wander, and many end half way.
        float wx=x+.0075f*2*(cloud(x,y,60,3,4)-.5f),wy=y+.0075f*2*(cloud(x,y,60,13,4)-.5f);
        Scale big=scaleAt(wx,wy,34,17,21),small=scaleAt(wx,wy,92,58,31);
        float there=step(.40f,.60f,cloud(x,y,26,41,3)),worn=step(.38f,.62f,cloud(x,y,21,51,3));
        float wide=.5f+1.3f*cloud(x,y,120,61,2);
        float crack=there*(1-step(.25f*wide,wide,big.edge));
        float chip=worn*(1-step(.1f*wide,.55f*wide,small.edge));
        float lift=1.5f*(big.own-.5f)+.02f*(big.dy*(big.own-.3f)+big.dx*(.6f-big.own));
        lift+=worn*(1.25f*(small.own-.5f)+.03f*small.dy);
        split[i]=top*max(crack,.55f*chip);shed[i]=top*(.5f*(big.own-.5f)+worn*(small.own-.5f));
        h[i]=deep*form[i]+crust*(.06f+.12f*top)+top*(lift-2.4f*crack-.7f*chip)
             +top*.9f*(cloud(x,y,150,71,4)-.5f)
             +.40f*clamp((own[i]-near[i])/(near[i]+.03f),-.8f,.8f);
    }});
    // The hue comes from a finger's breadth round a point. Any finer it is the noise of the camera.
    vector<F> tint;for(auto& c:face)tint.push_back(blur(c,16));
    F hue=blur(light,16);for(auto& x:hue)x+=.0005f;
    F a=blur(h,3),b=blur(h,11),c=blur(h,32);
    auto name=[&](const char* f){auto p=fopen((out+f).c_str(),"wb");need(p,f);return p;};
    auto colour=name("Plates.rgba"),shape=name("Form.rgba");
    vector<uint8_t> one(n*4),two(n*4);
    auto byte=[](float x){return uint8_t(255*sat(x)+.5f);};
    double mean[3]={0,0,0};
    for(size_t i=0;i<n;i++){
        int x=int(i%N),y=int(i/N);
        auto at=[&](int u,int v){return h[size_t((y+v)&(N-1))*N+((x+u)&(N-1))];};
        // Slopes along both axes of the picture, so that a chart may run either way.
        float sx=(2*(at(1,0)-at(-1,0))+at(1,1)-at(-1,1)+at(1,-1)-at(-1,-1))/(8*mm);
        float sy=(2*(at(0,1)-at(0,-1))+at(1,1)-at(1,-1)+at(-1,1)-at(-1,-1))/(8*mm);
        float l=1/sqrtf(1+sx*sx+sy*sy);
        float open=exp(-.42f*max(0.f,a[i]-h[i])-.24f*max(0.f,b[i]-h[i])-.13f*max(0.f,c[i]-h[i]));
        two[4*i]=byte(.5f-.5f*sx*l);two[4*i+1]=byte(.5f-.5f*sy*l);
        two[4*i+2]=byte(h[i]/deep);two[4*i+3]=byte(open);
        // Algae and moss in the scans are taken back to bark. The game grows its own.
        float lum=light[i],r=tint[0][i]*lum/hue[i],g=tint[1][i]*lum/hue[i],v=tint[2][i]*lum/hue[i];
        float green=step(.02f,.30f,(g-max(r*.94f,v))/(lum+.004f)-(lum>.2f?.2f:0));
        float dry=lum*(1+.6f*green);
        r+=(dry*1.17f-r)*green*.92f;g+=(dry*.97f-g)*green*.92f;v+=(dry*.76f-v)*green*.92f;
        // Oak goes grey in the weather. The red of the scan stays only as a hint.
        float grey=.78f;
        r+=(lum*1.10f-r)*grey;g+=(lum*.99f-g)*grey;v+=(lum*.84f-v)*grey;
                float crumb=clamp(own[i]/(lowOwn[i]+.002f),.25f,2.3f);
        float red=step(1.45f,2.6f,plate[0][i]/(plate[1][i]+.004f));
        // Marks of lichen and algae as broad as a finger look like camouflage once the trunk is seen
        // along its length, for they do not follow the plates. Only the faintest trace of them stays.
        float k=.115f/(lum+.004f)*powf((lowLight[i]+.03f)/.13f,.30f)*powf((fine[i]+.05f)/(lowLight[i]+.05f),.34f)
               *powf((lum+.03f)/(fine[i]+.03f),.55f)*(.45f+.55f*crumb)*(1+.42f*shed[i])*(1-.55f*split[i]);
        float t=sat(h[i]/deep),low=1-step(.18f,.62f,t);
        r*=k*(1-.24f*low);g*=k*(1-.33f*low);v*=k*(1-.42f*low);
        r+=(plate[0][i]*.9f-r)*red*.22f;g+=(plate[1][i]*.8f-g)*red*.22f;v+=(plate[2][i]*.8f-v)*red*.22f;
        mean[0]+=r;mean[1]+=g;mean[2]+=v;
        one[4*i]=byte(enc(r));one[4*i+1]=byte(enc(g));one[4*i+2]=byte(enc(v));
        // Where a crust of lichen is likely to sit, from the pale marks of the scan.
        one[4*i+3]=byte(.5f+.5f*clamp((lum-lowLight[i]*.95f)/(lowLight[i]+.03f),-1.f,1.f));
    }
    printf("mean colour %.4f %.4f %.4f\n",mean[0]/n,mean[1]/n,mean[2]/n);
    need(fwrite(one.data(),1,n*4,colour)==n*4&&fwrite(two.data(),1,n*4,shape)==n*4,"short write");
    fclose(colour);fclose(shape);
}
