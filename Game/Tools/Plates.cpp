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
    F lowRise=blur(rise,14),lowLight=blur(light,120),lowOwn=blur(own,120),fine=blur(light,7),near=blur(own,3),blot=blur(light,26);
    double e=0;for(size_t i=0;i<n;i++){float d=rise[i]-lowRise[i];e+=d*d;}
    float grain=1/float(sqrt(e/n)+1e-6);
    // Height in millimetres: plates, their crust and the grain that the light of the scan shows.
    // The sun runs almost along the trunk, so a crust any higher breaks into lit and dark spots.
    F h(n);
    for(size_t i=0;i<n;i++){
        float top=step(.25f,.65f,form[i]);
        float crust=clamp((rise[i]-lowRise[i])*grain,-2.5f,2.5f);
        float fibre=clamp((light[i]-fine[i])/(fine[i]+.03f),-.8f,.8f);
        h[i]=deep*form[i]+crust*(.06f+.12f*top)+fibre*(.08f+.16f*top)
             +.55f*clamp((own[i]-near[i])/(near[i]+.03f),-.8f,.8f);
    }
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
        float r=face[0][i],g=face[1][i],v=face[2][i],lum=light[i];
        float green=step(.02f,.30f,(g-max(r*.94f,v))/(lum+.004f)-(lum>.2f?.2f:0));
        float dry=lum*(1+.6f*green);
        r+=(dry*1.17f-r)*green*.92f;g+=(dry*.97f-g)*green*.92f;v+=(dry*.76f-v)*green*.92f;
        // Oak goes grey in the weather. The red of the scan stays only as a hint.
        float grey=.42f;
        r+=(lum*1.10f-r)*grey;g+=(lum*.99f-g)*grey;v+=(lum*.84f-v)*grey;
        float even=powf(.115f/(lowLight[i]+.004f),.62f);
        float crumb=clamp(own[i]/(lowOwn[i]+.002f),.25f,2.3f);
        float red=step(1.45f,2.6f,plate[0][i]/(plate[1][i]+.004f));
        // Blotches a thumb's breadth across look like camouflage once the sun is on them. Take half
        // of them out and give the grain more instead.
        float k=even*(.35f+.65f*crumb)*powf((lowLight[i]+.01f)/(blot[i]+.01f),.6f)
               *powf((lum+.02f)/(fine[i]+.02f),.35f);
        float t=sat(h[i]/deep),low=1-step(.18f,.62f,t);
        r*=k*(1-.30f*low);g*=k*(1-.40f*low);v*=k*(1-.50f*low);
        r+=(plate[0][i]*.9f-r)*red*.7f;g+=(plate[1][i]*.8f-g)*red*.7f;v+=(plate[2][i]*.8f-v)*red*.7f;
        mean[0]+=r;mean[1]+=g;mean[2]+=v;
        one[4*i]=byte(enc(r));one[4*i+1]=byte(enc(g));one[4*i+2]=byte(enc(v));
        // Where a crust of lichen is likely to sit, from the pale marks of the scan.
        one[4*i+3]=byte(.5f+.5f*clamp((lum-lowLight[i]*.95f)/(lowLight[i]+.03f),-1.f,1.f));
    }
    printf("mean colour %.4f %.4f %.4f\n",mean[0]/n,mean[1]/n,mean[2]/n);
    need(fwrite(one.data(),1,n*4,colour)==n*4&&fwrite(two.data(),1,n*4,shape)==n*4,"short write");
    fclose(colour);fclose(shape);
}
