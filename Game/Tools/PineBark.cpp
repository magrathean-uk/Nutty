// The bark of a Scots pine in two sets. `PinePlates` and `PineForm` are the thick plates of the lower
// trunk, cut from the scan "pine_bark". `PinePaper` and `PinePaperForm` are the thin orange bark higher
// up, which no free scan shows: leaves of paper laid out here, with the colours and the grain of the
// orange faces in the same scan. One tile of plates is 0.9425 m square, one of paper half of that.
// The channels are those of Tools/Plates.cpp.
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
constexpr int band=512;
static void need(bool ok,const char* what){if(!ok){fprintf(stderr,"PineBark: %s\n",what);exit(1);}}
template<class T> static void rows(int n,T work){
    vector<thread> t;constexpr int k=4;
    for(int i=0;i<k;i++)t.emplace_back([=]{for(int y=n*i/k;y<n*(i+1)/k;y++)work(y);});
    for(auto& x:t)x.join();
}
static float sat(float x){return clamp(x,0.f,1.f);}
static float step(float a,float b,float x){x=sat((x-a)/(b-a));return x*x*(3-2*x);}
static float lin(float u){return u<=.04045f?u/12.92f:powf((u+.055f)/1.055f,2.4f);}
static float enc(float u){u=sat(u);return u<=.0031308f?12.92f*u:1.055f*powf(u,1/2.4f)-.055f;}
static float lum(float r,float g,float b){return .24f*r+.65f*g+.11f*b;}
// Three box passes on a closed square tile. Radius in pixels.
static F blur(F a,int n,int r){
    F b(a.size());const float share=1.f/(2*r+1);
    for(int pass=0;pass<6;pass++){
        const F& s=a;F& d=b;
        rows(n,[&,r,n](int y){
            const float* in=&s[size_t(y)*n];double sum=0;
            for(int x=-r;x<=r;x++)sum+=in[x&(n-1)];
            for(int x=0;x<n;x++){d[size_t(x)*n+y]=float(sum)*share;sum+=in[(x+r+1)&(n-1)]-in[(x-r)&(n-1)];}
        });
        swap(a,b);
    }
    return a;
}
static uint32_t mix(uint32_t x){x^=x>>16;x*=0x7feb352du;x^=x>>15;x*=0x846ca68bu;return x^(x>>16);}
static float chance(int x,int y,uint32_t salt){return float(mix(uint32_t(x)*73856093u^uint32_t(y)*19349663u^salt*83492791u)>>8)/16777216.f;}
static int wrap(int i,int n){return (i%n+n)%n;}
// Smooth noise that closes on the tile, 0 to 1.
static float cloud(float x,float y,int n,uint32_t salt,int layers,int m=0,float fall=.55f){
    float s=0,a=.5f,w=0;if(!m)m=n;
    for(int k=0;k<layers;k++,n*=2,m*=2){
        float u=x*n,v=y*m;int i=int(floorf(u)),j=int(floorf(v));u-=i;v-=j;
        u=u*u*u*(u*(u*6-15)+10);v=v*v*v*(v*(v*6-15)+10);
        auto at=[&](int p,int q){return chance(wrap(i+p,n),wrap(j+q,m),salt+k);};
        s+=a*((at(0,0)*(1-u)+at(1,0)*u)*(1-v)+(at(0,1)*(1-u)+at(1,1)*u)*v);w+=a;a*=fall;
    }
    return s/w;
}
static void fft(C* a,int n,bool back){
    for(int i=1,j=0;i<n;i++){int bit=n>>1;for(;j&bit;bit>>=1)j^=bit;j^=bit;if(i<j)swap(a[i],a[j]);}
    static vector<C> turn;static int made=0;
    if(made!=n){turn.resize(n/2);for(int i=0;i<n/2;i++)turn[i]=polar(1.f,-6.28318530718f*i/n);made=n;}
    for(int len=2;len<=n;len*=2)for(int i=0;i<n;i+=len)for(int k=0;k<len/2;k++){
        C w=turn[k*(n/len)];if(back)w=conj(w);
        C u=a[i+k],v=a[i+k+len/2];v=C(v.real()*w.real()-v.imag()*w.imag(),v.real()*w.imag()+v.imag()*w.real());
        a[i+k]=u+v;a[i+k+len/2]=u-v;
    }
}
static void fft2(vector<C>& a,int n,bool back){
    {vector<C> warm(n);fft(warm.data(),n,false);}
    for(int pass=0;pass<2;pass++){
        rows(n,[&](int y){fft(&a[size_t(y)*n],n,back);});
        constexpr int b=64;
        for(int y=0;y<n;y+=b)for(int x=y;x<n;x+=b)for(int j=y;j<y+b;j++)for(int i=(x==y?j+1:x);i<x+b;i++)swap(a[size_t(j)*n+i],a[size_t(i)*n+j]);
    }
}
// The height whose slopes these are. What is broader than `widest` pixels is left out: the scan has drifted there.
static F raised(const F& sx,const F& sy,int n,float widest){
    vector<C> a(size_t(n)*n),b(size_t(n)*n);
    for(size_t i=0;i<a.size();i++){a[i]=sx[i];b[i]=sy[i];}
    fft2(a,n,false);fft2(b,n,false);
    const float w=6.28318530718f/n,low=6.28318530718f/widest;
    rows(n,[&](int y){for(int x=0;x<n;x++){
        size_t i=size_t(y)*n+x;
        float kx=w*(x<=n/2?x:x-n),ky=w*(y<=n/2?y:y-n),k=kx*kx+ky*ky;
        a[i]=k==0?C(0):(C(0,-kx)*a[i]+C(0,-ky)*b[i])/k*(k/(k+low*low));
    }});
    fft2(a,n,true);
    F h(a.size());const float share=1.f/(float(n)*n);
    for(size_t i=0;i<h.size();i++)h[i]=a[i].real()*share;
    return h;
}
static vector<uint8_t> load(string f,size_t n){
    vector<uint8_t> d(n);auto p=fopen(f.c_str(),"rb");need(p,f.c_str());need(fread(d.data(),1,n,p)==n,"short file");fclose(p);return d;
}
static uint8_t octet(float x){return uint8_t(255*sat(x)+.5f);}
static float cut(F s,float share){size_t k=size_t(share*(s.size()-1));nth_element(s.begin(),s.begin()+k,s.end());return s[k];}
static F thinned(const F& a){F s;for(size_t i=0;i<a.size();i+=31)s.push_back(a[i]);return s;}
// Slopes, height and open sky. `steep` makes the shade of thin things as clear as they are to the eye.
static void writeForm(string f,const F& h,int n,float mm,float deep,float scale){
    F a=blur(h,n,3),b=blur(h,n,11),c=blur(h,n,32);
    vector<uint8_t> two(size_t(n)*n*4);
    rows(n,[&](int y){for(int x=0;x<n;x++){
        size_t i=size_t(y)*n+x;
        auto at=[&](int u,int v){return h[size_t((y+v)&(n-1))*n+((x+u)&(n-1))];};
        float sx=(2*(at(1,0)-at(-1,0))+at(1,1)-at(-1,1)+at(1,-1)-at(-1,-1))/(8*mm);
        float sy=(2*(at(0,1)-at(0,-1))+at(1,1)-at(1,-1)+at(-1,1)-at(-1,-1))/(8*mm);
        float l=1/sqrtf(1+sx*sx+sy*sy);
        float open=min(1.f,1.10f*exp(-scale*(.42f*max(0.f,a[i]-h[i])+.24f*max(0.f,b[i]-h[i])+.13f*max(0.f,c[i]-h[i]))));
        two[4*i]=octet(.5f-.5f*sx*l);two[4*i+1]=octet(.5f-.5f*sy*l);two[4*i+2]=octet(h[i]/deep);two[4*i+3]=octet(open);
    }});
    auto p=fopen(f.c_str(),"wb");need(p,"cannot write");need(fwrite(two.data(),1,two.size(),p)==two.size(),"short write");fclose(p);
}
int main(int argc,char** argv){
    need(argc==3,"give the folder of raw sources and the target");
    string in=string(argv[1])+"/",out=string(argv[2])+"/";
    constexpr int N=4096,S=N+band;
    const size_t n=size_t(N)*N;
    auto diff=load(in+"diff.rgb",size_t(S)*S*3),nor=load(in+"nor.rgb",size_t(S)*S*3),arm=load(in+"arm.rgb",size_t(S)*S*3);
    // Close the piece in both directions. Inside the overlap the join wanders, and follows the furrows.
    F r(n),g(n),v(n),sx(n),sy(n),ao(n);
    rows(N,[&](int y){for(int x=0;x<N;x++){
        size_t i=size_t(y)*N+x;
        float px=(x+.5f)/N,py=(y+.5f)/N,w[2]={1,1};
        float stray=.42f*(cloud(px,py,24,7,4)-.5f);
        if(x<band)w[0]=step(.40f,.60f,(x+.5f)/band+stray);
        if(y<band)w[1]=step(.40f,.60f,(y+.5f)/band+stray);
        float sum=0,c[8]={};
        for(int b=0;b<2;b++)for(int a=0;a<2;a++){
            float s=(a?1-w[0]:w[0])*(b?1-w[1]:w[1]);
            if(s<=0||(a&&x>=band)||(b&&y>=band))continue;
            size_t k=(size_t(y+(b?N:0))*S+x+(a?N:0))*3;
            float nx=nor[k]/127.5f-1,ny=nor[k+1]/127.5f-1,nz=max(.18f,nor[k+2]/127.5f-1);
            c[0]+=s*lin(diff[k]/255.f);c[1]+=s*lin(diff[k+1]/255.f);c[2]+=s*lin(diff[k+2]/255.f);
            c[3]+=s*-nx/nz;c[4]+=s*ny/nz;c[5]+=s*arm[k]/255.f;sum+=s;
        }
        r[i]=c[0]/sum;g[i]=c[1]/sum;v[i]=c[2]/sum;sx[i]=c[3]/sum;sy[i]=c[4]/sum;ao[i]=c[5]/sum;
    }});
    diff.clear();nor.clear();arm.clear();
    constexpr float mm=942.5f/N,deep=15;
    F h=raised(sx,sy,N,700);
    for(auto& x:h)x*=mm;
    float lo=cut(thinned(h),.01f),mid=cut(thinned(h),.5f),hi=cut(thinned(h),.985f);
    printf("scan: height %.2f %.2f %.2f mm, open %.2f %.2f\n",lo,mid,hi,cut(thinned(ao),.02f),cut(thinned(ao),.5f));
    F wide=blur(ao,N,5);
    {   // The scan is of a tree that lost its plates. An old trunk has them thicker and the furrows open.
        float over=1/(hi-lo),flat=cut(thinned(ao),.6f),shut=cut(thinned(ao),.03f);
        for(size_t i=0;i<n;i++){
            float t=(h[i]-lo)*over, furrow=1-step(shut,flat,wide[i]);
            t=.30f+.72f*t-.36f*furrow;
            // Plates are flat on top and fall off in a wall.
            float s=t<.62f?t:.62f+(t-.62f)*.70f;
            h[i]=deep*clamp(s,.0f,1.f);
        }
    }
    for(int k:{2,10,25,50,75,90,98})printf("%d%%: height %.2f\n",k,cut(thinned(h),k*.01f)/deep);
    writeForm(out+"PineForm.rgba",h,N,mm,deep,1);
    F light(n);for(size_t i=0;i<n;i++)light[i]=lum(r[i],g[i],v[i]);
    F broad=blur(light,N,120);
    printf("mean colour %.4f %.4f %.4f\n",cut(thinned(r),.5f),cut(thinned(g),.5f),cut(thinned(v),.5f));
    {   // The orange faces, for the paper further down.
        vector<uint8_t> one(n*4);
        rows(N,[&](int y){for(int x=0;x<N;x++){
            size_t i=size_t(y)*N+x;
            float l=light[i],k=powf(.105f/(broad[i]+.004f),.55f),t=h[i]/deep;
            // Green dust is taken back to bark. The game grows its own.
            float R=r[i],G=g[i],B=v[i],green=step(.0f,.16f,(G-R*.92f)/(l+.004f));
            R+=(l*1.17f-R)*green*.8f;G+=(l*.96f-G)*green*.8f;B+=(l*.76f-B)*green*.8f;
            // Dust and shade in the furrows.
            float low=1-step(.18f,.55f,t);k*=1-.58f*low;
            // White runs of old resin belong to wounds and would repeat.
            float white=step(1.9f,3.2f,l/(broad[i]+.01f));k*=1-.55f*white;
            one[4*i]=octet(enc(R*k));one[4*i+1]=octet(enc(G*k));one[4*i+2]=octet(enc(B*k));
            one[4*i+3]=octet(.5f+.5f*clamp((l-broad[i]*.95f)/(broad[i]+.03f),-1.f,1.f));
        }});
        auto p=fopen((out+"PinePlates.rgba").c_str(),"wb");need(p&&fwrite(one.data(),1,n*4,p)==n*4,"short write");fclose(p);
    }
    // MARK: Paper. Leaves of bark a fraction of a millimetre thick lie over each other. Where one has gone
    // the next shows, so their edges run like the lines of a map, and each edge stands off a little.
    constexpr int M=2048;const size_t m=size_t(M)*M;constexpr float pm=471.25f/M,thick=3.2f;
    F ph(m),pr(m),pg(m),pb(m),edge(m),pale(m);
    F fine=blur(light,N,9);
    rows(M,[&](int y){for(int x=0;x<M;x++){
        size_t i=size_t(y)*M+x;
        float px=(x+.5f)/M,py=(y+.5f)/M;
        float wx=px+.030f*(cloud(px,py,9,201,4)-.5f)+.006f*(cloud(px,py,60,231,3)-.5f);
        float wy=py+.044f*(cloud(px,py,7,211,4)-.5f)+.006f*(cloud(px,py,60,241,3)-.5f);
        float high=0,lip=0,shade=0;float tone[3]={.0f,.0f,.0f};
        // Only here and there a sheet has come loose and stands off. Elsewhere two of them meet almost level.
        float loose=clamp((cloud(px,py,22,401,2)-.36f)*3.6f,0.f,1.f);
        // Broad sheets first, then smaller flakes upon them.
        struct Sheet{int across,along;float levels,rise,curl;uint32_t salt;int laps;};
        static constexpr Sheet sheets[3]={{9,4,1.7f,.46f,.22f,301,6},{17,8,1.3f,.34f,.26f,331,10},{34,17,1.1f,.18f,.20f,361,17}};
        uint32_t own=17;
        for(auto& s:sheets){
            float f=cloud(wx,wy,s.across,s.salt,3,s.along,.42f)*s.levels*1.7f+.22f*(cloud(px,py,130,s.salt+9,3)-.5f)+s.laps*wy;
            float k=floorf(f),t=f-k;
            // `t` runs from the free edge of a sheet, 0, to where the next one lies on it, 1.
            float free=exp(-t*11.f);
            high+=(.40f+.60f*loose)*s.rise*(1-t)+(.12f+1.1f*loose)*s.curl*free*step(0,.05f,t+.02f);
            lip=max(lip,free*(s.curl+.55f));
            shade=max(shade,step(.86f,1.f,t));
            own=own*31+uint32_t(wrap(int(k),s.laps)+7)*2654435u;
        }
        float a=chance(int(own&1023),int(own>>10&1023),5),b=chance(int(own&1023),int(own>>10&1023),6);
        // From salmon through orange to old buff, and where a leaf has just gone, the clear orange.
        static constexpr float hue[4][3]={{.330f,.150f,.076f},{.375f,.142f,.050f},{.300f,.160f,.098f},{.255f,.165f,.116f}};
        float q=2.999f*sat(.12f+.80f*step(.25f,.75f,cloud(px,py,4,431,4,3))+.34f*(a-.5f));int j=int(q);q-=j;q=step(.25f,.75f,q);
        for(int c=0;c<3;c++)tone[c]=hue[j][c]*(1-q)+hue[j+1][c]*q;
        float level=.84f+.32f*b;
        // The grain of the scan, read at its own size from places where the plates are whole.
        size_t from=size_t((y*1+700)&(N-1))*N+((x*1+260)&(N-1));
        float grain=clamp((light[from]+.02f)/(fine[from]+.02f),.72f,1.35f);
        level*=.35f+.65f*grain;
        // The rims are thin and pale, the wood under them lies in shade.
        float rim=lip*(.10f+1.05f*loose);
        level*=1+.24f*rim;level*=1-(.16f+.20f*loose)*shade;
        float grey=.42f*step(.52f,.80f,cloud(px,py,5,411,4));
        float l=lum(tone[0],tone[1],tone[2]);
        const float old[3]={1.22f,.97f,.80f},dry[3]={1.20f,1.0f,.72f};
        for(int c=0;c<3;c++){tone[c]+=(l*old[c]-tone[c])*grey;tone[c]+=(l*dry[c]-tone[c])*min(.6f,.5f*rim);}
        pr[i]=tone[0]*level;pg[i]=tone[1]*level;pb[i]=tone[2]*level;
        ph[i]=high+.10f*(cloud(px,py,120,421,3)-.5f)+.05f*(grain-1);
        pale[i]=.5f+.5f*clamp(rim-.3f,-1.f,1.f);
    }});
    float pl=cut(thinned(ph),.005f),pt=cut(thinned(ph),.995f);
    printf("paper %.2f to %.2f mm\n",pl,pt);
    for(auto& x:ph)x=clamp((x-pl)/(pt-pl),0.f,1.f)*thick;
    writeForm(out+"PinePaperForm.rgba",ph,M,pm,thick,2.2f);
    vector<uint8_t> one(m*4);
    for(size_t i=0;i<m;i++){one[4*i]=octet(enc(pr[i]));one[4*i+1]=octet(enc(pg[i]));one[4*i+2]=octet(enc(pb[i]));one[4*i+3]=octet(pale[i]);}
    auto p=fopen((out+"PinePaper.rgba").c_str(),"wb");need(p&&fwrite(one.data(),1,m*4,p)==m*4,"short write");fclose(p);
}
