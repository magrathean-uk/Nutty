// Leaves of the silver birch in the layout of the oak's atlas, for LeafAtlas.cpp to finish.
// BirchLeaves SCAN.rgba SIZE OUT-COLOUR.rgba OUT-NORMAL.rgb OUT-LEAVES.csv
// No free scan of a birch leaf is at hand. The six leaves of hornbeam in LeafSet014 have the same straight side
// veins and the same double teeth, so their own tissue and rim are drawn out into the outline of a birch: a
// triangle with its widest place low down, a long tip and a wedge at the stalk. The stalk is drawn.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <thread>
#include <vector>
using namespace std;
static const int N=4096, across=8, down=6;
static float sat(float x){return min(1.f,max(0.f,x));}
static float ease(float a,float b,float x){x=sat((x-a)/(b-a));return x*x*(3-2*x);}
static uint32_t mixed(uint32_t v){v^=v>>16;v*=0x7feb352du;v^=v>>15;v*=0x846ca68bu;return v^(v>>16);}
struct Leaf{int top=0,foot=0;vector<float> rib,left,right;};
int main(int argc,char** argv){
    if(argc!=6)return 1;
    const int n=atoi(argv[2]);
    ifstream f(argv[1],ios::binary);
    vector<uint8_t> in((istreambuf_iterator<char>(f)),{});
    if(in.size()!=size_t(n)*n*4)return 1;
    Leaf leaves[6];
    for(int k=0;k<6;k++){
        const int x0=k%3*n/3,x1=x0+n/3,y0=k/3*n/2,y1=y0+n/2;
        Leaf& l=leaves[k];
        vector<int> lo(n,1<<20),hi(n,-1);
        // Only the longest run in a row counts, or a speck beside the leaf would.
        for(int y=y0;y<y1;y++){
            int run=0,best=2;
            for(int x=x0;x<=x1;x++){
                if(x<x1&&in[(size_t(y)*n+x)*4+3]>127)run++;
                else{if(run>best){best=run;lo[y]=x-run;hi[y]=x-1;}run=0;}
            }
        }
        int wide=0;for(int y=y0;y<y1;y++)if(hi[y]>=0)wide=max(wide,hi[y]-lo[y]);
        l.top=y0;while(hi[l.top]<0)l.top++;
        l.foot=y1-1;while(hi[l.foot]<0||hi[l.foot]-lo[l.foot]<wide/9)l.foot--;
        const float a=.5f*(lo[l.top]+hi[l.top]),b=.5f*(lo[min(y1-1,l.foot+3)]+hi[min(y1-1,l.foot+3)]);
        const int h=l.foot-l.top;
        l.rib.resize(h+1);l.left.resize(h+1);l.right.resize(h+1);
        for(int i=0;i<=h;i++){
            // The rib runs straight but for the tip, which may hang to one side.
            float t=float(i)/h,m=0,w=0;
            int y=l.top+i;
            for(int q=max(l.top,y-h/30);q<=min(l.foot,y+h/30);q++)if(hi[q]>=0){m+=.5f*(lo[q]+hi[q]);w++;}
            l.rib[i]=a+(b-a)*t;
            if(w>0)l.rib[i]+=(m/w-l.rib[i])*(1-ease(.05f,.35f,t));
        }
        for(int i=0;i<=h;i++){
            // A rim without its teeth, so that they stay when the leaf is drawn out.
            float p=0,q=0,w=0;const int r=max(3,h/26);
            for(int j=max(0,i-r);j<=min(h,i+r);j++)if(hi[l.top+j]>=0){
                float g=1-abs(j-i)/float(r+1);
                p+=g*max(0.f,l.rib[j]-lo[l.top+j]);q+=g*max(0.f,hi[l.top+j]-l.rib[j]);w+=g;
            }
            l.left[i]=max(1.5f,p/max(1e-3f,w));l.right[i]=max(1.5f,q/max(1e-3f,w));
        }
    }
    vector<uint8_t> out(size_t(N)*N*4),flat(size_t(N)*N*3);
    for(size_t i=0;i<flat.size();i+=3){flat[i]=flat[i+1]=128;flat[i+2]=255;}
    vector<float> length(across*down),us(across*down),vs(across*down);
    auto work=[&](int cell){
        uint32_t seed=cell*7919u+13;
        auto chance=[&]{seed=mixed(seed+0x9e3779b9u);return (seed>>8)/16777216.f;};
        const int x0=cell%across*N/across,x1=(cell%across+1)*N/across,y0=cell/across*N/down,y1=(cell/across+1)*N/down;
        const int w=x1-x0,h=y1-y0;
        const Leaf& l=leaves[(cell*5+cell/6)%6];
        const bool mirror=cell/6%2;
        const float stalk=.30f+.07f*chance(),blade=(1-stalk)*(h-26),tip=y0+12.f,base=tip+blade,end=y1-13.f;
        const float wide=blade*(.36f+.075f*chance()),low=.66f+.09f*chance(),sharp=1.12f+.34f*chance(),wedge=1.55f+.75f*chance();
        const float bend=(chance()-.5f)*.10f*blade,hang=(chance()-.5f)*.07f*w,lop=(chance()-.5f)*.10f;
        const float mid=x0+.5f*w;
        auto rib=[&](float t){return mid+bend*(1-t)*(1-t)-bend*.3f;};
        auto half=[&](float t,float side){
            float s=t<low ? pow(t/low,sharp) : 1-pow((t-low)/(1-low),wedge);
            // The shoulders are a little rounded, as the two curves would meet in a corner.
            float d=(t-low)/.13f;s-=.045f*exp(-d*d);
            return wide*max(.004f,s)*(1+side*lop);
        };
        for(int y=y0;y<y1;y++)for(int x=x0;x<x1;x++){
            float c[3]={0,0,0},alpha=0;
            // Four looks for each point, as the rim is finer than one.
            float weight=0;
            for(int s=0;s<4;s++){
                float px=x+.25f+.5f*(s&1),py=y+.25f+.5f*(s>>1),t=sat((py-tip)/blade);
                float dx=px-rib(t),side=dx<0 ? -1.f : 1.f;
                float share=dx/half(t,side);
                share=min(1.6f,max(-1.6f,share));
                float from=t*(l.foot-l.top);int i=min(int(from),l.foot-l.top-1);float g=from-i;
                const bool left=(side<0)!=mirror;
                const auto& rim=left ? l.left : l.right;
                float sx=(l.rib[i]*(1-g)+l.rib[i+1]*g)+(left ? -1 : 1)*fabs(share)*(rim[i]*(1-g)+rim[i+1]*g);
                float sy=l.top+from;
                int u=min(n-2,max(0,int(sx-.5f))),v=min(n-2,max(0,int(sy-.5f)));
                float fu=sat(sx-.5f-u),fv=sat(sy-.5f-v),p[4];
                for(int k=0;k<4;k++){
                    auto at=[&](int a,int b){return float(in[(size_t(v+b)*n+u+a)*4+k]);};
                    p[k]=(at(0,0)*(1-fu)+at(1,0)*fu)*(1-fv)+(at(0,1)*(1-fu)+at(1,1)*fu)*fv;
                }
                float in1=py>=tip&&py<=base&&fabs(share)<1.45f ? sat((p[3]-90)/80) : 0;
                float q=sat((py-base+blade*.02f)/(end-base));
                // The stalk, thicker where it lets go of the twig.
                float line=rib(1)+hang*q*q,thick=3.1f+1.6f*pow(1-q,8)+2.2f*ease(.93f,1,q);
                float on=py>base-blade*.02f&&py<end ? sat(thick-fabs(px-line)+.5f) : 0;
                float e=.02f+in1;
                for(int k=0;k<3;k++)c[k]+=p[k]*e*(1-on)+on*(k==0 ? 176.f : k==1 ? 172.f : 92.f);
                weight+=e*(1-on)+on;
                alpha+=max(in1,on);
            }
            size_t o=(size_t(y)*N+x)*4;
            for(int k=0;k<3;k++)c[k]/=weight;
            if(cell>=24){
                // A leaf that dried on the twig: brown from the rim, with something of the yellow left.
                float light=.3f*c[0]+.6f*c[1]+.1f*c[2],k=light/150,g=.25f+.6f*fabs(sin(cell*2.4f));
                c[0]=k*(150+52*g);c[1]=k*(98+62*g);c[2]=k*(52+10*g);
            }
            for(int k=0;k<3;k++)out[o+k]=uint8_t(min(255.f,max(0.f,c[k])));
            out[o+3]=uint8_t(255*alpha/4+.5f);
        }
        // Blade and stalk together. A blade is three to five centimetres long.
        length[cell]=(.034f+.017f*chance())/(1-stalk);
        us[cell]=(rib(1)+hang)/N;vs[cell]=(end-1)/N;
    };
    vector<thread> crew;
    for(int t=0;t<6;t++)crew.emplace_back([&,t]{for(int c=t;c<across*down;c+=6)work(c);});
    for(auto& t:crew)t.join();
    ofstream(argv[3],ios::binary).write((char*)out.data(),out.size());
    ofstream(argv[4],ios::binary).write((char*)flat.data(),flat.size());
    ofstream csv(argv[5]);
    csv<<"cell,scan,row,column,length,a,b,u,v\n";
    for(int c=0;c<across*down;c++)csv<<c<<","<<c%6<<",0,0,"<<length[c]<<",0,0,"<<us[c]<<","<<vs[c]<<"\n";
}
