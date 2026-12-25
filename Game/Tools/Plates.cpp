// The dense set of bark that lies over the broad chart near the eye. Two scans of oak share
// the work. Bark012 has the deep furrows and the broken plates. The Jolcham oak, which the rest
// of the trunk is made of, gives their faces colour, grain and lichen at 4.3 pixels per mm.
// One tile is 0.9425 m square, so that two close round the trunk.
#include <algorithm>
#include <array>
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
static float cloud(float x,float y,int n,uint32_t salt,int layers,int m=0){
    float s=0,a=.5f,w=0;if(!m)m=n;
    for(int k=0;k<layers;k++,n*=2,m*=2){
        float u=x*n,v=y*m;int i=int(floorf(u)),j=int(floorf(v));u-=i;v-=j;
        u=u*u*(3-2*u);v=v*v*(3-2*v);
        auto at=[&](int p,int q){return chance(wrap(i+p,n),wrap(j+q,m),salt+k);};
        s+=a*((at(0,0)*(1-u)+at(1,0)*u)*(1-v)+(at(0,1)*(1-u)+at(1,1)*u)*v);w+=a;a*=.55f;
    }
    return s/w;
}
// The block of bark that a point lies on: millimetres to its edge, how squarely that
// edge lies across the trunk, two numbers of its own, and where its middle lies.
struct Scale{float edge,own,dx,dy,tint,along;};
struct Block{float own,tint;};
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
    float edge=99,along=0;
    for(int v=-2;v<3;v++)for(int u=-2;u<3;u++){
        float dx,dy;to(u,v,dx,dy);
        float ex=dx-ax,ey=dy-ay,l=ex*ex+ey*ey;if(l<1e-3f)continue;
        float d=(.5f*(dx+ax)*ex+.5f*(dy+ay)*ey)/sqrtf(l);
        if(d<edge){edge=d;along=fabsf(ey)/sqrtf(l);}
    }
    return {edge,chance(bi,bj,salt+2),ax,ay,chance(bi,bj,salt+3),along};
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
    // Height in millimetres. The wall between a furrow and a plate stands steep, and its edge is torn.
    F h(n),step1(n),crack(n);vector<Block> of(n);
    rows([&](int row){for(int col=0;col<N;col++){
        size_t i=size_t(row)*N+col;
        float x=(col+.5f)/N,y=(row+.5f)/N;
        float crust=clamp((rise[i]-lowRise[i])*grain,-2.5f,2.5f);
        float e=form[i]+.10f*(cloud(x,y,70,71,4)-.5f)+.012f*crust;
        float plate=step(.33f,.60f,e);
        // Old plates break across into blocks a thumb long. Each lifts at its lower end and lies
        // over the next one, so from below its thickness is seen.
        float wx=x+.016f*(cloud(x,y,40,3,5)-.5f),wy=y+.022f*(cloud(x,y,34,13,5)-.5f);
        Scale b=scaleAt(wx,wy,19,15,21);
        float there=step(.42f,.56f,cloud(x,y,13,41,2)),wide=step(.30f,.72f,cloud(x,y,44,61,3));
        // Only what runs across is a break. Along the trunk the furrows part the plates already.
        float gap=.25f+2.6f*wide*wide;
        float split=there*step(.45f,.80f,b.along)*(.25f+.75f*wide)*(1-step(.15f*gap,gap,b.edge));
        float lift=there*clamp(-.055f*b.dy,-1.9f,1.9f)+1.9f*(b.own-.5f);
        crack[i]=plate*split;step1[i]=plate*there*step(8,26,-b.dy);
        of[i]={b.own,b.tint};
        h[i]=deep*(.52f*plate+.33f*form[i])+plate*(lift-1.8f*split)+crust*(.05f+.05f*plate)
             +.20f*clamp((own[i]-near[i])/(near[i]+.03f),-.8f,.8f);
    }});
    {F s,t;for(size_t i=0;i<n;i+=97){s.push_back(h[i]/deep);t.push_back(form[i]);}
     sort(s.begin(),s.end());sort(t.begin(),t.end());
     for(int k:{2,10,25,50,75,90,98})printf("%d%%: scan %.2f, height %.2f\n",k,t[t.size()*k/100],s[s.size()*k/100]);}
    // The hue comes from a thumb's length round a point. Any finer it is the noise of the camera, and
    // the compressor makes pink and green squares of it.
    vector<F> tint;for(auto& c:face)tint.push_back(blur(c,40));
    F hue=blur(light,40);for(auto& x:hue)x+=.0005f;
    F a=blur(h,3),b=blur(h,11),c=blur(h,32);
    auto name=[&](const char* f){auto p=fopen((out+f).c_str(),"wb");need(p,f);return p;};
    auto colour=name("Plates.rgba"),shape=name("Form.rgba");
    vector<uint8_t> one(n*4),two(n*4);
    auto byte=[](float x){return uint8_t(255*sat(x)+.5f);};
    vector<array<double,3>> mean(N);
    rows([&](int y){for(int x=0;x<N;x++){
        size_t i=size_t(y)*N+x;
        auto at=[&](int u,int v){return h[size_t((y+v)&(N-1))*N+((x+u)&(N-1))];};
        // Slopes along both axes of the picture, so that a chart may run either way.
        float sx=(2*(at(1,0)-at(-1,0))+at(1,1)-at(-1,1)+at(1,-1)-at(-1,-1))/(8*mm);
        float sy=(2*(at(0,1)-at(0,-1))+at(1,1)-at(1,-1)+at(-1,1)-at(-1,-1))/(8*mm);
        float l=1/sqrtf(1+sx*sx+sy*sy);
        // Shade of the crust alone is left out: it would only be noise for the compressor.
        float open=min(1.f,1.10f*exp(-.42f*max(0.f,a[i]-h[i])-.24f*max(0.f,b[i]-h[i])-.13f*max(0.f,c[i]-h[i])));
        two[4*i]=byte(.5f-.5f*sx*l);two[4*i+1]=byte(.5f-.5f*sy*l);
        two[4*i+2]=byte(h[i]/deep);two[4*i+3]=byte(open);
        // Algae and moss in the scans are taken back to bark. The game grows its own.
        float lum=light[i],r=tint[0][i]*lum/hue[i],g=tint[1][i]*lum/hue[i],v=tint[2][i]*lum/hue[i];
        float green=step(.02f,.30f,(g-max(r*.94f,v))/(lum+.004f)-(lum>.2f?.2f:0));
        float dry=lum*(1+.6f*green);
        r+=(dry*1.17f-r)*green*.92f;g+=(dry*.97f-g)*green*.92f;v+=(dry*.76f-v)*green*.92f;
        // Oak goes grey in the weather. Some of the hue of the scan stays.
        float grey=.66f;
        r+=(lum*1.07f-r)*grey;g+=(lum*1.f-g)*grey;v+=(lum*.93f-v)*grey;
        float crumb=clamp(own[i]/(lowOwn[i]+.002f),.25f,2.3f);
        float red=step(1.45f,2.6f,plate[0][i]/(plate[1][i]+.004f));
        float t=sat(h[i]/deep),low=1-step(.16f,.60f,t),top=step(.50f,.68f,t);
        // The broad marks of the scan are held back, for they do not follow the plates.
        float k=.115f/(lum+.004f)*powf((lowLight[i]+.03f)/.13f,.36f)*powf((fine[i]+.05f)/(lowLight[i]+.05f),.55f)
               *powf((lum+.03f)/(fine[i]+.03f),.66f)*(.52f+.48f*crumb)*(1-.42f*crack[i])*(1+.46f*(of[i].own-.5f));
        r*=k;g*=k;v*=k;
        // One block has weathered to silver, its neighbour is still brown.
        float pale=.24f*r+.65f*g+.11f*v,brown=step(.50f,.90f,of[i].tint)*.60f;
        r+=(pale*1.26f-r)*brown;g+=(pale*.95f-g)*brown;v+=(pale*.68f-v)*brown;
        // Fresh wood is reddish: down in the furrows, and where the end of a block broke off.
        float fresh=max(low,.55f*step1[i]*step(.45f,.7f,cloud(x/float(N),y/float(N),90,97,3)));
        r+=(pale*1.42f-r)*fresh*.75f;g+=(pale*.90f-g)*fresh*.75f;v+=(pale*.58f-v)*fresh*.75f;
        float deepen=1-.52f*low;r*=deepen;g*=deepen;v*=deepen;
        r+=(plate[0][i]*.9f-r)*red*.30f;g+=(plate[1][i]*.8f-g)*red*.30f;v+=(plate[2][i]*.8f-v)*red*.30f;
        float px=x/float(N),py=y/float(N),mark=clamp((lum-fine[i])/(fine[i]+.03f),-1.f,1.f);
        // Water has run down here for years and left the bark dark.
        float damp=step(.56f,.72f,cloud(px,py,15,113,3,2))*.42f;
        r*=1-damp;g*=1-.96f*damp;v*=1-.92f*damp;
        // Crusts of lichen, pale grey-green and blue-grey, on the open faces. The rim is as uneven as
        // the crust under it.
        auto crusts=[&](int cells,uint32_t salt,float from,float R,float G,float B,float much){
            float c=cloud(px,py,cells,salt,5)+.075f*mark+.05f*(cloud(px,py,190,salt+9,2)-.5f);
            float w=step(from,from+.075f,c)*top*much*(1-crack[i]),b=.72f+.75f*(cloud(px,py,150,salt+17,3)-.5f)+.42f*mark;
            r+=(R*b-r)*w;g+=(G*b-g)*w;v+=(B*b-v)*w;
        };
        crusts(13,131,.600f,.192f,.205f,.166f,.62f);
        crusts(17,151,.645f,.164f,.173f,.163f,.60f);
        mean[y][0]+=r;mean[y][1]+=g;mean[y][2]+=v;
        one[4*i]=byte(enc(r));one[4*i+1]=byte(enc(g));one[4*i+2]=byte(enc(v));
        // Where a crust of lichen is likely to sit, from the pale marks of the scan.
        one[4*i+3]=byte(.5f+.5f*clamp((lum-lowLight[i]*.95f)/(lowLight[i]+.03f),-1.f,1.f));
    }});
    for(int y=1;y<N;y++)for(int k=0;k<3;k++)mean[0][k]+=mean[y][k];
    printf("mean colour %.4f %.4f %.4f\n",mean[0][0]/n,mean[0][1]/n,mean[0][2]/n);
    need(fwrite(one.data(),1,n*4,colour)==n*4&&fwrite(two.data(),1,n*4,shape)==n*4,"short write");
    fclose(colour);fclose(shape);
}
