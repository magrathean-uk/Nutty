// Five more kinds of oak bark, so that no two trees wear the same: long ropes, broad flakes, small blocks, a
// net of fine ridges, and the thin young bark that every old oak still has high up. Each comes from a scan of
// real bark, height and colour from the same spot. Pieces of the scan are laid side by side, each where it fits
// its neighbours best, until they close as a tile. Holes, resin and moss of the scans are left out. The hue is
// that of oak. The channels are those of Tools/Plates.cpp and one tile is as large, 0.9425 m square.
// Floors of furrows are painted only a little darker: the game works out their shade itself.
//
// The last picture, Growths, says where lichens sit and where rain runs down.
#include <algorithm>
#include <cmath>
#include <complex>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <thread>
#include <vector>
using namespace std;
using F=vector<float>;
using C=complex<float>;
constexpr int N=4096, band=640;
constexpr float mm=942.5f/N, deep=15.f;
constexpr size_t n=size_t(N)*N;
static int workers=4;
static void need(bool ok,const char* what){if(!ok){fprintf(stderr,"Rinds: %s\n",what);exit(1);}}
template<class T> static vector<T> load(string f,size_t k){
    vector<T> d(k);auto p=fopen(f.c_str(),"rb");need(p,f.c_str());need(fread(d.data(),sizeof(T),k,p)==k,"short file");fclose(p);return d;
}
template<class T> static void rows(int m,T work){
    vector<thread> t;const int k=workers;
    for(int i=0;i<k;i++)t.emplace_back([=]{for(int y=int(size_t(m)*i/k);y<int(size_t(m)*(i+1)/k);y++)work(y);});
    for(auto& x:t)x.join();
}
static float sat(float x){return clamp(x,0.f,1.f);}
static float step(float a,float b,float x){x=sat((x-a)/(b-a));return x*x*(3-2*x);}
static float lin(float u){return u<=.04045f?u/12.92f:powf((u+.055f)/1.055f,2.4f);}
static float enc(float u){u=sat(u);return u<=.0031308f?12.92f*u:1.055f*powf(u,1/2.4f)-.055f;}
static float lum(float r,float g,float b){return .24f*r+.65f*g+.11f*b;}
static uint8_t octet(float x){return uint8_t(255*sat(x)+.5f);}
// Three box passes each way, near enough to a Gaussian, on a picture whose sides are powers of two and close.
static F blur(F a,int r,int W=N,int H=N){
    F b(a.size());const float share=1.f/(2*r+1);
    for(int pass=0;pass<6;pass++){
        const F& s=a;F& d=b;const int w=pass&1?H:W,h=pass&1?W:H;
        rows(h,[&,r,w,h](int y){
            const float* in=&s[size_t(y)*w];double sum=0;
            for(int x=-r;x<=r;x++)sum+=in[x&(w-1)];
            for(int x=0;x<w;x++){d[size_t(x)*h+y]=float(sum)*share;sum+=in[(x+r+1)&(w-1)]-in[(x-r)&(w-1)];}
        });
        swap(a,b);
    }
    return a;
}
static uint32_t mix(uint32_t x){x^=x>>16;x*=0x7feb352du;x^=x>>15;x*=0x846ca68bu;return x^(x>>16);}
static float chance(int x,int y,uint32_t salt){return float(mix(uint32_t(x)*73856093u^uint32_t(y)*19349663u^salt*83492791u)>>8)/16777216.f;}
static int wrap(int i,int k){return (i%k+k)%k;}
// Smooth noise that closes on the tile, 0 to 1. `a` cells across and `b` along.
static float cloud(float x,float y,int a,int b,uint32_t salt,int layers,float fall=.55f){
    float s=0,h=.5f,w=0;
    for(int k=0;k<layers;k++,a*=2,b*=2){
        float u=x*a,v=y*b;int i=int(floorf(u)),j=int(floorf(v));u-=i;v-=j;
        u=u*u*u*(u*(u*6-15)+10);v=v*v*v*(v*(v*6-15)+10);
        auto at=[&](int p,int q){return chance(wrap(i+p,a),wrap(j+q,b),salt+k);};
        s+=h*((at(0,0)*(1-u)+at(1,0)*u)*(1-v)+(at(0,1)*(1-u)+at(1,1)*u)*v);w+=h;h*=fall;
    }
    return s/w;
}
// The cell a point lies in: millimetres to its edge, how squarely that edge lies across the trunk, where its
// middle lies, and three numbers of its own. `tall` is how many times longer than wide the cells grow.
struct Cell{float edge,across,dx,dy,a,b,c;int id;};
static Cell cellAt(float x,float y,int nx,int ny,uint32_t salt,float loose=1){
    x*=nx;y*=ny;const int i=int(floorf(x)),j=int(floorf(y));
    const float wx=942.5f/nx,tall=(942.5f/ny)/wx;
    float best=1e9f,ax=0,ay=0;int bi=0,bj=0;
    // Every other row is set off by half a cell, as in a wall of bricks.
    auto to=[&](int u,int v,float& dx,float& dy){
        int q=wrap(j+v,ny),p=wrap(i+u,nx);
        dx=(i+u+(q&1?.5f:0.f)+.5f+loose*(chance(p,q,salt)-.5f)-x)*wx;dy=(j+v+.5f+loose*(chance(p,q,salt+1)-.5f)-y)*wx;
    };
    for(int v=-2;v<3;v++)for(int u=-2;u<3;u++){
        float dx,dy;to(u,v,dx,dy);float d=dx*dx+dy*dy;
        if(d<best){best=d;ax=dx;ay=dy;bi=wrap(i+u,nx);bj=wrap(j+v,ny);}
    }
    float edge=1e9f,across=0;
    for(int v=-3;v<4;v++)for(int u=-3;u<4;u++){
        float dx,dy;to(u,v,dx,dy);
        float ex=dx-ax,ey=dy-ay,l=ex*ex+ey*ey;if(l<1e-3f)continue;
        float d=(.5f*(dx+ax)*ex+.5f*(dy+ay)*ey)/sqrtf(l);
        if(d<edge){edge=d;across=fabsf(ey)/sqrtf(l);}
    }
    return {edge,across,ax,ay*tall,chance(bi,bj,salt+2),chance(bi,bj,salt+3),chance(bi,bj,salt+4),bj*nx+bi};
}
static vector<C> roots(int m){vector<C> t(m/2);for(int i=0;i<m/2;i++)t[i]=polar(1.f,-6.28318530718f*i/m);return t;}
static void fft(C* a,int m,bool back,const vector<C>& turn){
    for(int i=1,j=0;i<m;i++){int bit=m>>1;for(;j&bit;bit>>=1)j^=bit;j^=bit;if(i<j)swap(a[i],a[j]);}
    for(int len=2;len<=m;len*=2)for(int i=0;i<m;i+=len)for(int k=0;k<len/2;k++){
        C w=turn[k*(m/len)];if(back)w=conj(w);
        C u=a[i+k],v=a[i+k+len/2];v=C(v.real()*w.real()-v.imag()*w.imag(),v.real()*w.imag()+v.imag()*w.real());
        a[i+k]=u+v;a[i+k+len/2]=u-v;
    }
}
static vector<C> turned(const vector<C>& a,int W,int H){
    vector<C> t(a.size());constexpr int b=32;
    rows(H/b,[&](int k){for(int x=0;x<W;x+=b)for(int j=k*b;j<k*b+b;j++)for(int i=x;i<x+b;i++)t[size_t(i)*H+j]=a[size_t(j)*W+i];});
    return t;
}
static void fft2(vector<C>& a,int W,int H,bool back){
    const auto tw=roots(W),th=roots(H);
    rows(H,[&](int y){fft(&a[size_t(y)*W],W,back,tw);});
    a=turned(a,W,H);
    rows(W,[&](int y){fft(&a[size_t(y)*H],H,back,th);});
    a=turned(a,H,W);
}
// The height whose slopes these are, without what is broader than `widest` pixels: the scan has drifted there.
static F raised(const F& sx,const F& sy,int W,int H,float widest){
    const size_t m=size_t(W)*H;vector<C> a(m);
    // Both are real, so one goes along as the other half.
    for(size_t i=0;i<m;i++)a[i]=C(sx[i],sy[i]);
    fft2(a,W,H,false);
    vector<C> b(m);const float low=6.28318530718f/widest;
    rows(H,[&](int y){for(int x=0;x<W;x++){
        const C u=a[size_t(y)*W+x],v=conj(a[size_t((H-y)&(H-1))*W+((W-x)&(W-1))]);
        const C p=(u+v)*.5f,q=(u-v)*C(0,-.5f);
        float kx=6.28318530718f/W*(x<=W/2?x:x-W),ky=6.28318530718f/H*(y<=H/2?y:y-H),k=kx*kx+ky*ky;
        b[size_t(y)*W+x]=k==0?C(0):(C(0,-kx)*p+C(0,-ky)*q)/k*(k/(k+low*low));
    }});
    fft2(b,W,H,true);
    F h(m);for(size_t i=0;i<m;i++)h[i]=b[i].real()/float(m);
    return h;
}
static float part(const F& a,float share){F s;for(size_t i=0;i<a.size();i+=31)s.push_back(a[i]);size_t k=size_t(share*(s.size()-1));nth_element(s.begin(),s.begin()+k,s.end());return s[k];}
// A closed picture of N made smaller, four channels at once. Every point takes in what lies under it.
static void save(string f,const vector<F>& c,int m,bool colour){
    vector<uint8_t> out(size_t(m)*m*4);const float r=float(N)/m,reach=1.15f*r;
    rows(m,[&](int y){for(int x=0;x<m;x++){
        float px=(x+.5f)*r-.5f,py=(y+.5f)*r-.5f,s[4]={},w=0;
        for(int j=int(ceilf(py-reach));j<=py+reach;j++)for(int i=int(ceilf(px-reach));i<=px+reach;i++){
            float k=(1-fabsf(i-px)/reach)*(1-fabsf(j-py)/reach);size_t at=size_t(j&(N-1))*N+(i&(N-1));
            for(int q=0;q<4;q++)s[q]+=k*c[q][at];
            w+=k;
        }
        for(int q=0;q<4;q++)out[(size_t(y)*m+x)*4+q]=octet(colour&&q<3?enc(s[q]/w):s[q]/w);
    }});
    auto p=fopen(f.c_str(),"wb");need(p&&fwrite(out.data(),1,out.size(),p)==out.size(),"short write");fclose(p);
}

// One scan at the size of the tile: height in mm, light, how red it is, and where it can not be used.
struct Scan{int W,H;F h,light,red,bad;};
// `crop` is the piece as it lies on disk, `stepx` and `stepy` how many of its pixels go to one of the tile.
struct Piece{const char* name;int w,h,W,H;float stepx,stepy;bool deepScan;float widest,pale,dark;};
static Scan read(const string& in,const Piece& p){
    Scan s{p.W,p.H,{}, {},{},{}};const size_t m=size_t(p.W)*p.H;
    const string base=in+p.name;F sx,sy;
    s.h.resize(m);s.light.resize(m);s.red.resize(m);s.bad.assign(m,0);
    auto lay=[&](auto& raw,int c,float top,auto put){
        rows(p.H,[&](int y){for(int x=0;x<p.W;x++){
            // A little average, or fine grain would turn into noise where the scan is made smaller.
            float v[3]={};const int k=max(1,int(ceilf(max(p.stepx,p.stepy))));
            for(int b=0;b<k;b++)for(int a=0;a<k;a++){
                float fx=min(p.w-1.001f,(x+(a+.5f)/k)*p.stepx),fy=min(p.h-1.001f,(y+(b+.5f)/k)*p.stepy);int i=int(fx),j=int(fy);fx-=i;fy-=j;
                for(int q=0;q<c;q++){auto z=[&](int u,int w){return raw[(size_t(j+w)*p.w+i+u)*c+q]/top;};
                    v[q]+=((z(0,0)*(1-fx)+z(1,0)*fx)*(1-fy)+(z(0,1)*(1-fx)+z(1,1)*fx)*fy)/(k*k);}
            }
            put(size_t(y)*p.W+x,x,y,v);
        }});
    };
    auto colour=[&](size_t i,int,int,const float* v){float r=lin(v[0]),g=lin(v[1]),b=lin(v[2]);s.light[i]=lum(r,g,b);s.red[i]=r/(g+.004f);
        s.bad[i]=step(1.10f,1.35f,g/(r+.004f))*step(.02f,.05f,g);};
    if(p.deepScan){
        {auto raw=load<uint16_t>(base+"-diff.rgb16",size_t(p.w)*p.h*3);lay(raw,3,65535,colour);}
        auto raw=load<uint16_t>(base+"-disp.gray16",size_t(p.w)*p.h);
        lay(raw,1,65535,[&](size_t i,int,int,const float* v){s.h[i]=v[0];});
        F low=blur(s.h,int(p.widest),p.W,p.H);for(size_t i=0;i<m;i++)s.h[i]-=low[i];
    } else {
        {auto raw=load<uint8_t>(base+"-diff.rgb",size_t(p.w)*p.h*3);lay(raw,3,255,colour);}
        sx.resize(m);sy.resize(m);
        auto raw=load<uint8_t>(base+"-nor.rgb",size_t(p.w)*p.h*3);
        lay(raw,3,255,[&](size_t i,int x,int y,const float* v){
            float nx=v[0]*2-1,ny=v[1]*2-1,nz=max(.18f,v[2]*2-1),rim=sat(min(min(x,p.W-1-x),min(y,p.H-1-y))/80.f);
            sx[i]=-nx/nz*rim;sy[i]=ny/nz*rim;});
        s.h=raised(sx,sy,p.W,p.H,p.widest);
    }
    // What is far paler or darker than all round it is resin, lichen or a hole.
    F low=blur(s.light,150,p.W,p.H),near=blur(s.light,10,p.W,p.H);
    for(size_t i=0;i<m;i++){float q=near[i]/(low[i]+.004f);s.bad[i]=max(s.bad[i],max(step(p.pale,p.pale+.4f,q),1-step(p.dark-.15f,p.dark,q)));}
    for(size_t i=0;i<m;i++)s.light[i]/=low[i]+.004f;
    float a=part(s.h,.03f),b=part(s.h,.97f);for(auto& x:s.h)x=(x-a)/(b-a);
    // One big knob or hole would be known again wherever the tile comes round.
    F knob=blur(s.h,40,p.W,p.H);
    for(size_t i=0;i<m;i++)s.bad[i]=max(s.bad[i],max(step(.95f,1.25f,knob[i]),step(.05f,.35f,-knob[i])));
    return s;
}
// Pieces of the scan as a closed tile. Where two of them meet, the higher bark wins, so that the join runs along
// the furrows. Returns height, light and redness.
static vector<F> quilt(const Scan& s,int each,uint32_t salt){
    constexpr int d=8,M=N/d;const int cols=N/each,size=each*7/4/d*d,sw=s.W/d,sh=s.H/d,k=size/d;
    // A coarse copy to choose by.
    F ch(size_t(sw)*sh),cl(ch.size()),cb(ch.size());
    rows(sh,[&](int y){for(int x=0;x<sw;x++){float a=0,b=0,c=0;for(int j=0;j<d;j++)for(int i=0;i<d;i++){size_t q=size_t(y*d+j)*s.W+x*d+i;a+=s.h[q];b+=s.light[q];c+=s.bad[q];}
        size_t q=size_t(y)*sw+x;ch[q]=a/(d*d);cl[q]=b/(d*d);cb[q]=c/(d*d);}});
    // How many bad points lie in any box.
    vector<double> sum(size_t(sw+1)*(sh+1));
    for(int y=0;y<sh;y++)for(int x=0;x<sw;x++)sum[size_t(y+1)*(sw+1)+x+1]=cb[size_t(y)*sw+x]+sum[size_t(y)*(sw+1)+x+1]+sum[size_t(y+1)*(sw+1)+x]-sum[size_t(y)*(sw+1)+x];
    auto spoilt=[&](int x,int y){auto at=[&](int a,int b){return sum[size_t(b)*(sw+1)+a];};return float((at(x+k,y+k)-at(x,y+k)-at(x+k,y)+at(x,y))/(k*k));};
    F th(size_t(M)*M),tl(th.size()),tw(th.size());vector<int> px(cols*cols),py(cols*cols);vector<float> used(ch.size());
    auto window=[&](float x){return sat(min(x,1-x)*2.f*1.75f/ .75f*.5f*2.f);};
    for(int n=0;n<cols*cols;n++){
        const int c=n%cols,r=n/cols,ox=c*each/d-(k-each/d)/2,oy=r*each/d-(k-each/d)/2;
        constexpr int tries=360;vector<float> cost(tries,1e9f);vector<int> at(tries);
        rows(tries,[&](int t){
            const int m=12,x=m+int(chance(n,t,salt)*(sw-k-2*m)),y=m+int(chance(n,t,salt+1)*(sh-k-2*m));at[t]=y*sw+x;
            float bad=spoilt(x,y),e=0,w=0;
            for(int j=0;j<k;j+=2)for(int i=0;i<k;i+=2){size_t q=size_t(wrap(oy+j,M))*M+wrap(ox+i,M);if(tw[q]<=0)continue;
                size_t u=size_t(y+j)*sw+x+i;float a=ch[u]-th[q],b=cl[u]-tl[q];e+=a*a+.30f*b*b;w+=1;}
            // The same spot twice in one tile would be seen.
            cost[t]=(w>0?e/w:0)+1.8f*bad+.060f*used[size_t(y+k/2)*sw+x+k/2];
        });
        int best=int(min_element(cost.begin(),cost.end())-cost.begin()),x=at[best]%sw,y=at[best]/sw;
        px[n]=x*d;py[n]=y*d;
        for(int j=0;j<k;j++)for(int i=0;i<k;i++){
            float w=min(window((i+.5f)/k),window((j+.5f)/k))+.001f;size_t q=size_t(wrap(oy+j,M))*M+wrap(ox+i,M),u=size_t(y+j)*sw+x+i;
            if(w>tw[q]){tw[q]=w;th[q]=ch[u];tl[q]=cl[u];}
        }
        for(int j=0;j<sh;j++)for(int i=0;i<sw;i++){float u=float(i-x-k/2)/k,v=float(j-y-k/2)/k;used[size_t(j)*sw+i]+=exp(-6*(u*u+v*v));}
    }
    vector<F> out(3,F(n));
    rows(N,[&](int row){for(int col=0;col<N;col++){
        float x=(col+.5f)/N,y=(row+.5f)/N,sx=each*.24f*(cloud(x,y,16,16,salt+31,4)-.5f)*2,sy=each*.24f*(cloud(x,y,16,16,salt+41,4)-.5f)*2;
        float w[9],v[9][3],most=-9;int count=0;const int c0=col/each,r0=row/each;
        for(int b=-1;b<2;b++)for(int a=-1;a<2;a++){
            int left=(c0+a)*each-(size-each)/2,top=(r0+b)*each-(size-each)/2,i=col-left,j=row-top;
            if(i<0||j<0||i>=size||j>=size)continue;
            float g=min(window((i+sx)/size),window((j+sy)/size));g=min(g,min(window((i+.5f)/size),window((j+.5f)/size))*4);
            if(g<=0)continue;
            const int id=wrap(r0+b,cols)*cols+wrap(c0+a,cols);size_t u=size_t(py[id]+j)*s.W+px[id]+i;
            v[count][0]=s.h[u];v[count][1]=s.light[u];v[count][2]=s.red[u];
            w[count]=g+.38f*min(1.2f,s.h[u])*min(1.f,g*5);most=max(most,w[count]);count++;
        }
        float sum=0,o[3]={};for(int q=0;q<count;q++){float g=exp((w[q]-most)*34.f);sum+=g;for(int z=0;z<3;z++)o[z]+=g*v[q][z];}
        for(int z=0;z<3;z++)out[z][size_t(row)*N+col]=o[z]/sum;
    }});
    return out;
}
// Lichen and resin of the scan are paler than any bark. The game lays its own lichens on, where they belong.
static float clean(float x){return x<1.12f?x:1.12f+.22f*(1-exp(-(x-1.12f)/.22f));}
int main(int argc,char** argv){
    need(argc>=4,"give the folder of raw sources, the target and the number of threads, then the kinds");
    const string in=string(argv[1])+"/",out=string(argv[2])+"/";workers=max(1,atoi(argv[3]));
    auto wanted=[&](const char* k){if(argc<5)return true;for(int i=4;i<argc;i++)if(string(argv[i])==k)return true;return false;};
    // `lies` says how high 2, 12, 30, 60, 90 and 99 parts in a hundred of the bark lie. The claws and the drawn stem
    // meet the bark at .74, so most of a plate has to lie there, with steep walls down to a dark floor.
    // `spread` is how much two plates differ, `redness` how much inner bark shows.
    struct Kind{Piece from;int each;float lies[6];float tone[3];float mark,spread,redness;};
    static const Kind kinds[]={
        {{"ropes",1900,8192,2048,8192,.92f,.94f,true,190,1.7f,.38f},1024,{.01f,.08f,.34f,.71f,.84f,.97f},{.120f,.100f,.079f},.80f,.55f,.45f},
        {{"flakes",2800,5700,2048,4096,1.24f,1.26f,false,500,1.45f,.42f},1024,{.01f,.10f,.42f,.73f,.84f,.97f},{.142f,.126f,.106f},.85f,.75f,.24f},
        {{"blocks",2048,2048,4096,2048,.48f,.86f,true,130,2.2f,.30f},512,{.05f,.25f,.60f,.76f,.84f,.95f},{.088f,.079f,.068f},.80f,.60f,.35f},
        {{"net",3300,6900,2048,4096,1.50f,1.50f,false,230,1.55f,.52f},1024,{.08f,.26f,.50f,.72f,.85f,.97f},{.146f,.132f,.110f},.95f,.55f,.40f},
        {{"young",3600,7300,4096,8192,.87f,.88f,false,520,1.28f,.62f},1024,{.32f,.48f,.62f,.74f,.81f,.90f},{.160f,.153f,.132f},.62f,.60f,.25f}};
    static const char* const names[]={"Ropes","Flakes","Blocks","Net","Young"};
    for(int kind=0;kind<5;kind++){
        if(!wanted(names[kind]))continue;
        const Kind& k=kinds[kind];const string name=names[kind];
        vector<F> q;{Scan s=read(in,k.from);q=quilt(s,k.each,1000+100*kind);}
        F& h=q[0];
        const float low0=k.lies[0],top=k.lies[5],share[6]={.02f,.12f,.30f,.60f,.90f,.99f};
        float at[6];for(int p=0;p<6;p++)at[p]=part(h,share[p]);
        for(size_t i=0;i<n;i++){
            int p=0;while(p<4&&h[i]>at[p+1])p++;
            float v=k.lies[p]+(k.lies[p+1]-k.lies[p])*clamp((h[i]-at[p])/(at[p+1]-at[p]),-.2f,1.2f);
            // The finest cracks and crumbs are seen in the colour of a scan but are lost in its height.
            h[i]=deep*sat(v)+.55f*clamp(q[1][i]-1,-.7f,.5f);
        }
        for(int p:{2,10,25,50,75,90,98})printf("%s %d%%: %.2f\n",name.c_str(),p,part(h,p*.01f)/deep);
        // The crumbs on this scan stand so high that they looked like fur from a low angle.
        if(kind==0){F calm=blur(h,4);for(size_t i=0;i<n;i++)h[i]+=.72f*(calm[i]-h[i]);}
        F a=blur(h,3),b=blur(h,11),c=blur(h,32),plate=blur(q[1],26),rust=blur(q[2],8);
        const float usual=part(rust,.5f);
        vector<F> form(4,F(n)),skin(4,F(n));
        rows(N,[&](int y){for(int x=0;x<N;x++){
            size_t i=size_t(y)*N+x;
            auto at=[&](int u,int v){return h[size_t((y+v)&(N-1))*N+((x+u)&(N-1))];};
            float sx=(2*(at(1,0)-at(-1,0))+at(1,1)-at(-1,1)+at(1,-1)-at(-1,-1))/(8*mm);
            float sy=(2*(at(0,1)-at(0,-1))+at(1,1)-at(1,-1)+at(-1,1)-at(-1,-1))/(8*mm);
            float l=1/sqrtf(1+sx*sx+sy*sy);
            form[0][i]=.5f-.5f*sx*l;form[1][i]=.5f-.5f*sy*l;form[2][i]=h[i]/deep;
            form[3][i]=min(1.f,1.10f*exp(-.42f*max(0.f,a[i]-h[i])-.24f*max(0.f,b[i]-h[i])-.13f*max(0.f,c[i]-h[i])));
            float px=(x+.5f)/N,py=(y+.5f)/N,t=(h[i]/deep-low0)/(top-low0);
            // Oak goes grey in the weather, but each plate in its own time.
            float broad=clamp(plate[i],.55f,1.28f),level=powf(clean(clamp(q[1][i]/max(plate[i],.5f),.25f,2.6f)),k.mark)*powf(broad,k.spread)*(.84f+.32f*cloud(px,py,6,5,911,4));
            float R=k.tone[0],G=k.tone[1],V=k.tone[2],grey=lum(R,G,V);
            float brown=.55f*step(.42f,.80f,cloud(px,py,14,6,931,4)+.25f*(broad-1));
            R+=(grey*1.27f-R)*brown;G+=(grey*.96f-G)*brown;V+=(grey*.66f-V)*brown;
            // Red inner bark: where the scan is redder than usual, and low on the walls.
            float low=1-step(.06f,.42f,t),fresh=k.redness*max(.6f*low,step(1.06f,1.45f,rust[i]/usual));
            R+=(grey*1.50f-R)*fresh;G+=(grey*.88f-G)*fresh;V+=(grey*.54f-V)*fresh;
            level*=(1-.22f*low)*(1+.16f*step(.70f,1.f,t));
            skin[0][i]=R*level;skin[1][i]=G*level;skin[2][i]=V*level;
            skin[3][i]=.5f+.5f*clamp((clean(q[1][i])-1)*1.6f,-1.f,1.f);
        }});
        save(out+name+"Form.rgba",form,2560,false);save(out+name+".rgba",skin,2048,true);
    }
    auto P01=[&](size_t i,float& x,float& y){x=((i&(N-1))+.5f)/N;y=((i>>12)+.5f)/N;};
    if(wanted("Growths")){
        // R: leafy grey-green lichen in rosettes. G: yellow crumbs. B: white crusts that press against each other.
        // Each is higher the sooner that place is overgrown, so the game chooses how much grows by one number.
        // A: long tracks of rain.
        vector<F> c(4,F(n));
        rows(N,[&](int row){for(int col=0;col<N;col++){
            size_t i=size_t(row)*N+col;float x,y;P01(i,x,y);
            float lobe=cloud(x,y,120,120,601,3)-.5f,far=cloud(x,y,34,34,611,3)-.5f,fine=cloud(x,y,360,360,641,2)-.5f,most=0;
            for(int layer=0;layer<2;layer++){
                int m=layer?29:13;float u=x*m,v=y*m;int a=int(floorf(u)),b=int(floorf(v));
                for(int q=-1;q<2;q++)for(int p=-1;p<2;p++){
                    int g=wrap(a+p,m),h=wrap(b+q,m);uint32_t salt=621+20*layer;
                    float du=a+p+chance(g,h,salt)-u,dv=b+q+chance(g,h,salt+1)-v,own=chance(g,h,salt+2),size=.22f+.55f*chance(g,h,salt+3);
                    float d=sqrtf(du*du+dv*dv*.75f)/size;
                    // The rim is cut into lobes of every size, and some old rosettes fall out in the middle.
                    d*=1+1.1f*far+.75f*lobe+.45f*fine;
                    if(d<1)most=max(most,.62f*own+.38f*step(0,.55f,1-d)*(1-.22f*step(.55f,1.f,1-d+.8f*lobe)*step(.6f,.95f,own)));
                }
            }
            c[0][i]=most;
            Cell g=cellAt(x+.004f*lobe,y+.004f*lobe,150,150,661,1);
            float where=cloud(x,y,11,9,671,4);
            c[1][i]=sat(.55f*step(.40f,.78f,where)+.45f*g.a)*step(.0f,.45f,2.6f*g.edge/6.2f*(.4f+.9f*g.b)+.3f*lobe);
            // Crusts are round and whole, with a rim as fine as a hair, and stop where they meet another.
            float first=0,second=0;
            for(int layer=0;layer<2;layer++){
                int m=layer?22:12;float u=x*m+.5f*far,v=y*m+.5f*far;int a=int(floorf(u)),b=int(floorf(v));
                for(int q=-1;q<2;q++)for(int p=-1;p<2;p++){
                    int g=wrap(a+p,m),h=wrap(b+q,m);uint32_t salt=701+20*layer;
                    float du=a+p+chance(g,h,salt)-u,dv=b+q+chance(g,h,salt+1)-v,own=chance(g,h,salt+2),size=.25f+.55f*chance(g,h,salt+3);
                    float d=sqrtf(du*du+dv*dv*.8f)/size*(1+.5f*far+.28f*lobe);
                    if(d<1){float z=.70f*own+.30f*step(0,.4f,1-d);if(z>first){second=first;first=z;}else second=max(second,z);}
                }
            }
            c[2][i]=sat(first*(1-.5f*(1-step(0,.05f,first-second))*step(.1f,.3f,second)));
            float track=cloud(x+.012f*(cloud(x,y,7,4,721,2)-.5f),y,26,2,731,4,.62f);
            c[3][i]=sat((track-.5f)*2.3f+.5f);
        }});
        // Every number becomes the share of the bark that is overgrown sooner, so that .9 leaves one part in ten.
        for(int k=0;k<3;k++){
            vector<uint32_t> many(65536);auto slot=[](float x){return int(65535*sat(x));};
            for(float x:c[k])many[slot(x)]++;
            vector<float> rank(65536);double sum=0;for(int i=0;i<65536;i++){rank[i]=float((sum+.5*many[i])/n);sum+=many[i];}
            for(auto& x:c[k])x=rank[slot(x)];
        }
        save(out+"Growths.rgba",c,2048,false);
    }
}
