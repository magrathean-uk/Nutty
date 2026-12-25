// The bark of the silver birch. BirchBark SCAN.rgb SLOPES.rgb OUT : reads one closed piece of the cherry scan and
// writes BirchPaper.rgba, BirchForm.rgba, BirchMarks.rgba and, for the wild cherry on the same form, CherrySkin.rgba.
// There is no free scan of birch. Cherry has the same bark in another colour: papery layers and corky pores drawn out
// across the trunk. Its scan gives where the pores lie, their crumbs and the fine lines of the paper. The colour, the
// long pores and the torn edges of the layers are put on it here.
// Paper: colour, and in the fourth channel how dark a pore is there. Form: slopes, height, open sky, as Form.ktx has them.
// Marks: one round of the trunk and 15 m of it. How far a point lies inside a black crack, the folds round the scar of
// a lost limb, the broad tone of the paper and where algae and lichen sit.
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
constexpr int N=4096, over=640, S=N+over;
constexpr float mm=942.5f/N;
static float sat(float x){return clamp(x,0.f,1.f);}
static float step(float a,float b,float x){x=sat((x-a)/(b-a));return x*x*(3-2*x);}
static float lin(float u){return u<=.04045f?u/12.92f:powf((u+.055f)/1.055f,2.4f);}
static float enc(float u){u=sat(u);return u<=.0031308f?12.92f*u:1.055f*powf(u,1/2.4f)-.055f;}
static uint8_t coded8(float x){return uint8_t(255*sat(x)+.5f);}
template<class T> static void rows(int n,T work){
    vector<thread> t;constexpr int k=6;
    for(int i=0;i<k;i++)t.emplace_back([=]{for(int y=n*i/k;y<n*(i+1)/k;y++)work(y);});
    for(auto& x:t)x.join();
}
static uint32_t mix(uint32_t x){x^=x>>16;x*=0x7feb352du;x^=x>>15;x*=0x846ca68bu;return x^(x>>16);}
static float chance(int x,int y,uint32_t salt){return float(mix(uint32_t(x)*73856093u^uint32_t(y)*19349663u^salt*83492791u)>>8)/16777216.f;}
static int wrap(int i,int n){return (i%n+n)%n;}
// Smooth noise that closes on the tile, `n` across and `m` along.
static float cloud(float x,float y,int n,int m,uint32_t salt,int layers){
    float s=0,a=.5f,w=0;
    for(int k=0;k<layers;k++,n*=2,m*=2){
        float u=x*n,v=y*m;int i=int(floorf(u)),j=int(floorf(v));u-=i;v-=j;
        u=u*u*(3-2*u);v=v*v*(3-2*v);
        auto at=[&](int p,int q){return chance(wrap(i+p,n),wrap(j+q,m),salt+k);};
        s+=a*((at(0,0)*(1-u)+at(1,0)*u)*(1-v)+(at(0,1)*(1-u)+at(1,1)*u)*v);w+=a;a*=.55f;
    }
    return s/w;
}
// Two box passes each way on a closed tile. Radii in pixels.
static F blur(const F& in,int rx,int ry){
    F a=in,b(in.size());
    for(int pass=0;pass<2;pass++){
        const float kx=1.f/(2*rx+1),ky=1.f/(2*ry+1);
        rows(N,[&](int y){const float* p=&a[size_t(y)*N];double s=0;for(int x=-rx;x<=rx;x++)s+=p[x&(N-1)];
            for(int x=0;x<N;x++){b[size_t(y)*N+x]=float(s)*kx;s+=p[(x+rx+1)&(N-1)]-p[(x-rx)&(N-1)];}});
        // Column by column in blocks, so that the memory is read in order.
        rows(N/16,[&](int c){double s[16]={};
            for(int y=-ry;y<=ry;y++)for(int k=0;k<16;k++)s[k]+=b[size_t(y&(N-1))*N+c*16+k];
            for(int y=0;y<N;y++)for(int k=0;k<16;k++){a[size_t(y)*N+c*16+k]=float(s[k])*ky;
                s[k]+=b[size_t((y+ry+1)&(N-1))*N+c*16+k]-b[size_t((y-ry)&(N-1))*N+c*16+k];}});
    }
    return a;
}
static vector<uint8_t> load(const char* f,size_t n){
    vector<uint8_t> d(n);auto p=fopen(f,"rb");if(!p||fread(d.data(),1,n,p)!=n){fprintf(stderr,"BirchBark: %s\n",f);exit(1);}fclose(p);return d;
}
static void save(string f,const vector<uint8_t>& d){auto p=fopen(f.c_str(),"wb");if(!p||fwrite(d.data(),1,d.size(),p)!=d.size())exit(1);fclose(p);}
struct Rng{uint32_t s;float operator()(){s=mix(s+0x9e3779b9u);return float(s>>8)/16777216.f;}float in(float a,float b){return a+(b-a)*(*this)();}};

static void marks(const string& out){
    constexpr int W=1024,H=6144;constexpr float wide=1885,tall=15080;
    struct Mark{float x,y,a,b,lean;int kind;float own;};
    vector<Mark> list;Rng r{77};
    // Cracks open where the trunk once split, more of them in some places than in others.
    for(int i=0;i<84;i++){
        float size=powf(r(),1.8f);
        list.push_back({r()*wide,(i+r())/84*tall,24+80*size*r.in(.6f,1),46+170*size*r.in(.55f,1.1f),r.in(-.22f,.22f),0,r()});
        // A small one or two in its neighbourhood, as they come in rows up the trunk.
        if(r()<.55f){auto m=list.back();list.push_back({m.x+r.in(-50,50),m.y+(r()<.5f?-1:1)*(m.b+r.in(30,130)),m.a*r.in(.25f,.55f),m.b*r.in(.3f,.6f),m.lean,0,r()});}
    }
    for(int i=0;i<13;i++)list.push_back({r()*wide,(i+r())/13*tall,r.in(26,58),r.in(16,34),r.in(-.12f,.12f),1,r()});
    vector<uint8_t> d(size_t(W)*H*4);
    rows(H,[&](int row){for(int col=0;col<W;col++){
        float u=(col+.5f)/W,v=(row+.5f)/H,x=u*wide,y=v*tall;
        float wx=x+26*(cloud(u,v,18,144,5,4)-.5f),wy=y+22*(cloud(u,v,14,112,9,4)-.5f);
        float in=-1,fold=0;
        for(const auto& m:list){
            float dy=wy-m.y;dy-=roundf(dy/tall)*tall;
            if(fabsf(dy)>420)continue;
            float dx=wx-m.x-m.lean*dy;dx-=roundf(dx/wide)*wide;
            if(m.kind==0){
                float d=(1-powf(fabsf(dx)/m.a,.85f)-powf(fabsf(dy)/m.b,1.05f))*m.a;
                // It runs out into a thin seam above and below.
                float seam=3.6f*(1-step(m.b*.9f,m.b*(1.5f+m.own),fabsf(dy)))-fabsf(dx+7*sinf(dy*.043f+m.own*9))-.4f;
                in=max(in,max(d,seam)/80);
            } else {
                // The scar of a limb: a dark lens under a brow whose two ends hang down.
                float e=powf(powf(fabsf(dx)/m.a,1.7f)+powf(fabsf(dy)/m.b,1.7f),1/1.7f);
                float lens=(1-e)*m.b;
                float bow=dy+m.b*1.45f-.011f*dx*dx/m.a*40/m.a*m.b*.55f,reach=m.a*(2.5f+m.own);
                float brow=(.17f*m.a+6)*(1-powf(min(1.f,fabsf(dx)/reach),1.4f))-fabsf(bow);
                if(fabsf(dx)>reach)brow=-80;
                in=max(in,max(lens,brow)/80);
                // Bark that closed over it lies in folds round about.
                float ring=(.5f+.5f*sinf(e*15+2*cloud(u,v,20,160,41,2)))*step(.75f,1.1f,e)*(1-step(1.5f,2.6f,e));
                fold=max(fold,ring);
            }
        }
        float tone=cloud(u,v,3,11,51,5),film=cloud(u,v,4,120,57,3);
        float algae=cloud(u,v,5,30,61,5),spots=cloud(u,v,26,208,67,3);
        size_t i=(size_t(row)*W+col)*4;
        d[i]=coded8(.5f+.5f*clamp(in,-1.f,1.f));
        d[i+1]=coded8(fold);
        d[i+2]=coded8(.5f+1.5f*(.62f*tone+.38f*film-.5f));
        d[i+3]=coded8(.5f+1.5f*(.72f*algae+.28f*spots-.5f));
    }});
    save(out+"BirchMarks.rgba",d);
}

int main(int argc,char** argv){
    if(argc!=4)return 1;
    const string out=string(argv[3])+"/";const size_t n=size_t(N)*N;
    thread broad([&]{marks(out);});
    auto scan=load(argv[1],size_t(S)*S*3),turn=load(argv[2],size_t(S)*S*3);
    // Both sides of the piece run into each other in a soft overlap, so that it closes as a tile.
    vector<F> c(3,F(n)),t(2,F(n));
    rows(N,[&](int y){for(int x=0;x<N;x++){
        float u=(x+.5f)/N,v=(y+.5f)/N;
        float wx=x<over?step(.2f,.8f,(x+.5f)/over+.12f*sinf(v*56.5f)+.06f*sinf(v*201)):1;
        float wy=y<over?step(.2f,.8f,(y+.5f)/over+.12f*sinf(u*62.8f)+.06f*sinf(u*182)):1;
        auto at=[&](const vector<uint8_t>& d,int k){
            auto g=[&](int p,int q){return float(d[(size_t(q)*S+p)*3+k]);};
            float a=g(x,y)*wx+(x<over?g(x+N,y)*(1-wx):0);
            if(y>=over)return a;
            float b=g(x,y+N)*wx+(x<over?g(x+N,y+N)*(1-wx):0);
            return a*wy+b*(1-wy);
        };
        size_t i=size_t(y)*N+x;
        for(int k=0;k<3;k++)c[k][i]=lin(at(scan,k)/255);
        for(int k=0;k<2;k++)t[k][i]=at(turn,k)/127.5f-1;
    }});
    F light(n);for(size_t i=0;i<n;i++)light[i]=.24f*c[0][i]+.65f*c[1][i]+.11f*c[2][i];
    F low=blur(light,60,60),mid=blur(light,3,3);
    // A pore is brighter than the bark round it and more orange, or stands up in crumbs.
    F pore(n);
    for(size_t i=0;i<n;i++){
        float bright=(mid[i]-low[i])/(low[i]+.01f),orange=(c[0][i]-1.25f*c[1][i])/(light[i]+.01f);
        float rough=sqrtf(t[0][i]*t[0][i]+t[1][i]*t[1][i]);
        pore[i]=sat(.9f*step(.10f,.65f,bright)+.8f*step(.12f,.5f,orange)+.7f*step(.12f,.45f,rough));
    }
    // Where whole patches of the scan are torn, there are no pores to be had from it.
    F torn=blur(pore,34,110);
    // Drawn together across the trunk: a row of crumbs is one pore.
    F dash=blur(pore,13,1),thin=blur(pore,30,2);
    F dark(n);
    rows(N,[&](int y){for(int x=0;x<N;x++){size_t i=size_t(y)*N+x;
        float u=(x+.5f)/N,v=(y+.5f)/N;
        // Some stretches of the paper are all but clean.
        float some=step(.36f,.60f,cloud(u,v,4,11,301,3));
        float gate=.53f+.42f*(1-some)+.35f*step(.30f,.50f,torn[i]);
        dark[i]=step(gate,gate+.09f,.40f*dash[i]+.60f*thin[i]+.16f*(pore[i]-.5f));
    }});
    // The long ones: hardly thicker than a line, wavering, thicker in the middle, broken here and there.
    Rng r{4711};
    struct Line{float x,y,half,thick,own;};
    vector<Line> lines;
    for(int i=0;i<440;i++){float l=powf(r(),3.2f);lines.push_back({r()*N,r()*N,(22+420*l)*(.7f+.6f*r()),1.7f+3.6f*powf(r(),2.5f)+2.2f*l,r()});}
    for(int i=0;i<1500;i++)lines.push_back({r()*N,r()*N,r.in(5,26),r.in(1.2f,3.4f),r()});
    for(const auto& l:lines){
        for(int x=-int(l.half);x<=int(l.half);x++){
            float s=x/l.half,u=(l.x+x)/N;
            float body=powf(max(0.f,1-s*s),.55f)*(l.half>60?.45f+1.1f*step(.30f,.62f,cloud(u,l.own,60,8,401,3)):1);
            float cy=l.y+(l.half>40?7:1.5f)*(cloud(u,l.own,14,16,411,3)-.5f)*2;
            float h=l.thick*body;
            for(int q=int(cy-h-3);q<=int(cy+h+3);q++){
                size_t i=size_t(q&(N-1))*N+(int(l.x+x)&(N-1));
                float edge=h-fabsf(q-cy)+1.6f*(pore[i]-.35f)+2.6f*(cloud(u,float(q)/N,1024,2048,7,2)-.5f);
                dark[i]=max(dark[i],sat(.5f+.5f*edge)*(h>.4f));
            }
        }
    }
    F ring=blur(dark,9,7);
    // Layers of paper that have come away. The rim runs along the pores more than across them and is torn.
    F sheet(n);
    rows(N,[&](int y){for(int x=0;x<N;x++){float u=(x+.5f)/N,v=(y+.5f)/N;
        float a=u+.020f*(cloud(u,v,16,40,501,4)-.5f),b=v+.010f*(cloud(u,v,50,30,511,4)-.5f);
        sheet[size_t(y)*N+x]=cloud(a,b,4,17,521,5);}});
    F h(n),bare(n),lip(n);
    rows(N,[&](int y){for(int x=0;x<N;x++){size_t i=size_t(y)*N+x;
        auto at=[&](int a,int b){return sheet[size_t((y+b)&(N-1))*N+((x+a)&(N-1))];};
        float gx=(at(3,0)-at(-3,0))/6,gy=(at(0,3)-at(0,-3))/6,g=max(.00045f,sqrtf(gx*gx+gy*gy));
        float high=0,gone=0,rim=0;
        float u=(x+.5f)/N,v=(y+.5f)/N;
        // Most of a rim lies flat on the layer below and is hardly seen. Only here and there has it sprung open.
        float sprung=step(.50f,.66f,cloud(u,v,15,38,541,4));
        for(int k=0;k<1;k++){
            // Pixels inside the gap. The upper layer lifts a little where it ends.
            float d=(sheet[i]-.62f)/g;
            gone+=step(-1.2f,1.2f,d);
            high-=.34f*step(-1.5f,1.5f,d);
            float up=(1-step(0,26,-d))*(d<0);
            high+=.70f*sprung*up*up;
            rim=(1-step(0,2.5f+7*sprung,d))*(d>0)*(.12f+.88f*sprung)*(gy>0?1:.45f);
            if(d<=0)rim=-(1-step(1,8,-d))*sprung;
        }
        // Slivers no higher than a match, torn off level by level.
        float strip=cloud(u+.012f*(cloud(u,v,30,60,571,3)-.5f),v,11,150,561,4),s=step(.60f,.625f,strip);
        high-=.16f*s;gone=max(gone,.55f*s);
        float cut=(1-step(0,.012f,fabsf(strip-.612f)))*step(.45f,.6f,cloud(u,v,24,70,581,3));
        bare[i]=gone;lip[i]=max(rim,.55f*cut);
        float fine=(light[i]-mid[i])/(mid[i]+.02f);
        h[i]=high+.06f*(ring[i]>0?step(.05f,.6f,ring[i]):0)-.26f*dark[i]*(.45f+1.1f*pore[i])+.05f*clamp(fine,-1.f,1.f);
    }});
    F fibre=blur(light,22,0),wave=blur(light,40,9);
    F wide1=blur(h,4,4),wide2=blur(h,14,14);
    {   // The cherry keeps the colours of the scan, without its broad light and shade. Its pores are cork, rust
        // brown and raised, and where a layer has come off the skin under it is new and red.
        vector<uint8_t> skin(n*4);
        rows(N,[&](int y){for(int x=0;x<N;x++){size_t i=size_t(y)*N+x;
            float u=(x+.5f)/N,v=(y+.5f)/N,k=powf(.086f/(low[i]+.004f),.86f),l=light[i]*k;
            float C[3]={c[0][i]*k*1.10f,c[1][i]*k*.97f,c[2][i]*k*.96f};
            auto to=[&](float r,float g,float b,float w){C[0]+=(r-C[0])*w;C[1]+=(g-C[1])*w;C[2]+=(b-C[2])*w;};
            float rust=sat(.75f*dark[i]+.45f*pore[i]*(1-dark[i])),bright=.55f+5.2f*l;
            // Level bands of grey film between bands that shine red.
            float film=step(.40f,.64f,cloud(u,v,2,26,711,4));
            to(l*1.72f,l*.80f,l*.60f,.62f*(1-film)*(1-rust));
            to(.128f,.047f,.028f,.55f*bare[i]*(1-rust));
            to(.235f*bright,.122f*bright,.066f*bright,.70f*rust);
            for(int q=0;q<3;q++)skin[4*i+q]=coded8(enc(C[q]));
            // Never quite nothing: a point that counts as clear would turn black when the picture is made smaller.
            skin[4*i+3]=coded8(max(.04f,rust));
        }});
        save(out+"CherrySkin.rgba",skin);
    }
    vector<uint8_t> one(n*4),two(n*4);
    double mean[3]={},cover=0;
    rows(N,[&](int y){for(int x=0;x<N;x++){size_t i=size_t(y)*N+x;
        float u=(x+.5f)/N,v=(y+.5f)/N;
        float line=clamp((fibre[i]-wave[i])/(wave[i]+.02f),-1.f,1.f),speck=clamp((light[i]-mid[i])/(mid[i]+.02f),-1.f,1.f);
        float warm=cloud(u,v,5,18,601,4),grey=cloud(u,v,3,70,611,4),chalk=cloud(u,v,30,60,621,3);
        // Chalky white, with cream where the sun has been, and a grey film in level bands.
        float C[3]={.640f,.622f,.580f},cream[3]={.600f,.535f,.450f},film[3]={.420f,.415f,.405f},pink[3]={.610f,.455f,.355f};
        auto to=[&](const float* a,float w){for(int k=0;k<3;k++)C[k]+=(a[k]-C[k])*w;};
        to(cream,.75f*step(.40f,.70f,warm));
        to(film,.65f*step(.50f,.72f,grey));
        // What lies under a torn layer is fresh: pink and buff.
        to(pink,.72f*bare[i]*step(.25f,.6f,cloud(u,v,7,16,631,3)));
        float m=(1+.55f*line)*(1+.22f*speck)*(.90f+.22f*chalk);
        // A thin rust-coloured edge round each pore, then the pore itself.
        float rust[3]={.36f,.235f,.15f},black[3]={.062f,.047f,.038f};
        to(rust,.42f*step(.10f,.55f,ring[i])*(1-dark[i]));
        float l=lip[i];
        if(l>0)m*=1-.62f*l;else m*=1-.10f*l;
        for(int k=0;k<3;k++)C[k]*=m;
        float in=dark[i]*(.86f+.14f*pore[i]);
        float crumb=.65f+1.1f*sat(light[i]/(low[i]+.01f)-.6f);
        for(int k=0;k<3;k++)C[k]+=(black[k]*crumb-C[k])*in;
        for(int k=0;k<3;k++)one[4*i+k]=coded8(enc(C[k]));
        one[4*i+3]=coded8(in);
        auto at=[&](int a,int b){return h[size_t((y+b)&(N-1))*N+((x+a)&(N-1))];};
        float sx=(2*(at(1,0)-at(-1,0))+at(1,1)-at(-1,1)+at(1,-1)-at(-1,-1))/(8*mm);
        float sy=(2*(at(0,1)-at(0,-1))+at(1,1)-at(1,-1)+at(-1,1)-at(-1,-1))/(8*mm);
        // The crumbs of the scan itself. Its green points up, and the picture runs down.
        sx=.75f*sx-.42f*t[0][i];sy=.75f*sy+.42f*t[1][i];
        float q=1/sqrtf(1+sx*sx+sy*sy);
        float open=min(1.f,1.04f*expf(-1.1f*max(0.f,wide1[i]-h[i])-.6f*max(0.f,wide2[i]-h[i])))*(1-.35f*max(0.f,l));
        two[4*i]=coded8(.5f-.5f*sx*q);two[4*i+1]=coded8(.5f-.5f*sy*q);
        two[4*i+2]=coded8(.62f+h[i]*.30f);two[4*i+3]=coded8(open);
    }});
    for(size_t i=0;i<n;i+=31){for(int k=0;k<3;k++)mean[k]+=lin(one[4*i+k]/255.f);cover+=one[4*i+3]/255.;}
    printf("mean colour %.3f %.3f %.3f, pores %.3f\n",mean[0]*31/n,mean[1]*31/n,mean[2]*31/n,cover*31/n);
    save(out+"BirchPaper.rgba",one);save(out+"BirchForm.rgba",two);
    broad.join();
}
