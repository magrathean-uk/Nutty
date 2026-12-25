// LifeAtlas OUT-COLOUR OUT-RELIEF : draws the leaves of ivy and the fronds of polypody from the way they
// grow: lobes from one point, veins that fork towards the rim and a fine net between them. Raw 8-bit RGBA,
// 2048 x 2048, in cells of 512. Rows 0 and 1 hold eight ivy leaves. Below stand two fronds, each two cells
// high, and two beards of lichen. Everything is worked out from fixed numbers.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <thread>
#include <vector>
using namespace std;
constexpr int side=2048, cell=512;
constexpr float pi=3.14159265f;
struct P { float x,y; };
static P operator+(P a,P b){return{a.x+b.x,a.y+b.y};}
static P operator-(P a,P b){return{a.x-b.x,a.y-b.y};}
static P operator*(P a,float k){return{a.x*k,a.y*k};}
static float dot(P a,P b){return a.x*b.x+a.y*b.y;}
static float len(P a){return hypotf(a.x,a.y);}
static float ease(float a,float b,float x){float t=clamp((x-a)/(b-a),0.f,1.f);return t*t*(3-2*t);}
static float mix(float a,float b,float t){return a+(b-a)*t;}
static float hashed(int x,int y,int s){
    uint32_t h=uint32_t(x)*374761393u+uint32_t(y)*668265263u+uint32_t(s)*2246822519u;
    h=(h^(h>>13))*1274126177u;h^=h>>16;return float(h>>8)/16777216.f;
}
static float noise(float x,float y,int s){
    int i=int(floorf(x)),j=int(floorf(y));float f=x-i,g=y-j;f=f*f*(3-2*f);g=g*g*(3-2*g);
    return mix(mix(hashed(i,j,s),hashed(i+1,j,s),f),mix(hashed(i,j+1,s),hashed(i+1,j+1,s),f),g);
}
static float clouds(float x,float y,int s){return .5f*noise(x,y,s)+.27f*noise(2.1f*x,2.1f*y,s+1)+.15f*noise(4.3f*x,4.3f*y,s+2)+.08f*noise(8.9f*x,8.9f*y,s+3);}
// The distance to the nearest wall between cells of a net.
static float net(float x,float y,int s){
    int i=int(floorf(x)),j=int(floorf(y));float a=9,b=9;
    for(int v=-1;v<2;v++)for(int u=-1;u<2;u++){
        float d=hypotf(i+u+hashed(i+u,j+v,s)-x,j+v+hashed(i+u,j+v,s+7)-y);
        if(d<a){b=a;a=d;}else b=min(b,d);
    }
    return b-a;
}
struct Seg { P a,b; float wa,wb,rank; };
struct Lobe { float angle,length,wide,bend; };
struct Shape {
    int own; vector<Lobe> lobes; vector<Seg> veins; bool ivy=true;
    P axis(const Lobe& l,float s) const {
        float a=l.angle+l.bend*s; return P{sinf(a),cosf(a)}*(l.length*s);
    }
    // Above nothing inside the leaf. A soft union rounds the bays between the lobes.
    float field(P p) const {
        if(!ivy)return frond(p);
        float sum=0; const float k=17.f;
        for(const auto& l:lobes){
            float s=len(p)/l.length, best;
            float a=l.angle+l.bend*min(s,1.f); P d{sinf(a),cosf(a)};
            float along=dot(p,d)/l.length, off=fabsf(p.x*d.y-p.y*d.x);
            if(along<0)best=l.wide*.62f-len(p)*1.1f;
            else {
                // Widest a third of the way out, then nearly straight to a short point.
                float w=l.wide*(.62f+1.5f*along*(1-along)*(1-along))*powf(max(0.f,1-along),.62f);
                best=along>1 ? -(along-1)*l.length-off : w-off;
            }
            sum+=expf(k*best);
        }
        return logf(sum)/k-.030f+.006f*(noise(p.x*9+own*5,p.y*9,own)-.5f);
    }
    float frond(P p) const {
        // The stalk is bare below. Then the leaflets stand to left and right in turn, joined at the foot.
        float best=-1, y=p.y;
        const int n=17;
        for(int side=-1;side<=1;side+=2)for(int i=0;i<n;i++){
            float at=.20f+.76f*(float(i)+(side<0 ? .5f : 0.f))/n, t=(at-.20f)/.76f;
            float length=.172f*powf(max(0.f,sinf(pi*(.17f+.80f*t))),.75f)*(.93f+.14f*hashed(i,side,own));
            float lift=.22f+.35f*t+.10f*(hashed(i,side,own+3)-.5f);
            P root{0,at-.004f}, d{side*cosf(lift),sinf(lift)}, q=p-root;
            float s=dot(q,d)/length, off=q.x*d.y-q.y*d.x; off+=side*.05f*length*s*s;
            if(s<-.1f||s>1.05f)continue;
            float saw=.0011f*(1-fabsf(2*(s*13-floorf(s*13))-1));
            float w=.0185f*(1-.42f*t)*powf(max(0.f,1-powf(max(0.f,s),3.2f)),.5f)*(1+.30f*expf(-s*9))+saw*(s<.95f);
            best=max(best,w-fabsf(off));
        }
        float wing=y>.19f&&y<.95f ? .0065f*(1-.6f*y)-fabsf(p.x) : -1.f;
        if(y>.90f)best=max(best,.0085f*(1-powf((y-.90f)/.095f,2))-fabsf(p.x));
        float stalk=y>-.01f&&y<.95f ? .0042f*(1-.75f*y)-fabsf(p.x) : -1.f;
        return max(best,max(wing,stalk));
    }
};
static float toSeg(P p,const Seg& s,float& at){
    P d=s.b-s.a;at=clamp(dot(p-s.a,d)/max(1e-9f,dot(d,d)),0.f,1.f);return len(p-(s.a+d*at));
}
static Shape ivyShape(int n){
    Shape s;s.own=n;
    auto r=[&](int k){return hashed(n,k,91)-.5f;};
    // From deeply cut young leaves to the almost whole ones of old wood.
    const float cut[8]={.70f,.50f,.62f,.40f,.85f,.55f,.05f,.25f};
    float c=cut[n], one=.5f*r(9);
    float wide=mix(.42f,.27f,min(1.f,c));
    s.lobes.push_back({.03f*r(1),1.f,wide,.10f*r(2)});
    for(int side=-1;side<=1;side+=2){
        int k=side<0 ? 10 : 20;
        s.lobes.push_back({side*(.90f+.12f*r(k)),mix(.70f,.80f,min(1.f,c))*(1+.16f*r(k+1)),wide*.80f,side*(-.16f+.14f*r(k+2))});
        s.lobes.push_back({side*(1.93f+.18f*r(k+3)),(.50f+.04f*one)*(1+.22f*r(k+4)),wide*.66f,side*(-.12f)});
    }
    for(size_t i=0;i<s.lobes.size();i++){
        const auto& l=s.lobes[i];
        P last{0,0};const int steps=12;
        float thick=i==0 ? .0125f : i%2==1 ? .0105f : .0075f;
        for(int j=1;j<=steps;j++){
            float t=float(j)/steps*.97f;P q=s.axis(l,t);
            s.veins.push_back({last,q,thick*(1-.82f*(t-.08f)),thick*(1-.82f*t),1});last=q;
        }
        int ribs=i==0 ? 5 : i%2==1 ? 4 : 2;
        for(int j=0;j<ribs;j++)for(int h=-1;h<=1;h+=2){
            float t=.24f+.60f*(j+.5f*(h>0)+.3f*hashed(n*9+int(i),j,h+5))/ribs;
            P q=s.axis(l,t), tip=s.axis(l,min(1.f,t+.05f))-q;float a=atan2f(tip.x,tip.y)+h*(.80f+.15f*hashed(n,j,int(i)+h));
            float step=.028f, w=.0058f*(1-.4f*t);
            for(int m=0;m<11;m++){
                a-=h*(.030f+.05f*hashed(m,j,n+int(i)*5+h));P next=q+P{sinf(a),cosf(a)}*step;
                if(s.field(next)<.012f)break;
                s.veins.push_back({q,next,w,w*.84f,.48f});
                if(m==3||m==6){
                    // One fork towards the rim.
                    float b=a+(m==3 ? h : -h)*.62f;P u=next;float ww=w*.7f;
                    for(int e=0;e<5;e++){P v=u+P{sinf(b),cosf(b)}*(step*.8f);if(s.field(v)<.01f)break;s.veins.push_back({u,v,ww,ww*.8f,.36f});u=v;ww*=.8f;b-=h*.05f;}
                }
                q=next;w*=.84f;
            }
        }
    }
    return s;
}
static uint8_t level8(float x){return uint8_t(lroundf(clamp(x,0.f,1.f)*255));}
static float srgb(float x){x=max(0.f,x);return x<.0031308f ? 12.92f*x : 1.055f*powf(x,1/2.4f)-.055f;}

int main(int,char** arg){
    vector<uint8_t> colour(size_t(side)*side*4),relief(size_t(side)*side*4);
    auto put=[&](int x,int y,float r,float g,float b,float a,float nx,float ny,float vein,float rim){
        size_t i=(size_t(y)*side+x)*4;
        float c[4]={srgb(r),srgb(g),srgb(b),a},d[4]={nx*.5f+.5f,ny*.5f+.5f,vein,rim};
        for(int k=0;k<4;k++){colour[i+k]=level8(c[k]);relief[i+k]=level8(d[k]);}
    };
    auto leaf=[&](int n){
        Shape s=ivyShape(n);
        const float unit=1.5f/cell;
        vector<float> high(cell*cell),vein(cell*cell),fine(cell*cell),field(cell*cell),far(cell*cell),wideAt(6);
        for(int j=0;j<cell;j++)for(int i=0;i<cell;i++){
            P p{(i+.5f)*unit-.75f,1.05f-(j+.5f)*unit};
            float f=s.field(p), best=0, near=1, major=1;
            for(const auto& v:s.veins){
                float at,d=toSeg(p,v,at),w=mix(v.wa,v.wb,at);
                best=max(best,v.rank*(1-ease(w*.35f,w*1.15f,d)));
                near=min(near,d/(.35f+.65f*v.rank));
                if(v.rank>.9f)major=min(major,d);
            }
            // The stalk bends a little and is round.
            float bend=.05f*sinf(3*p.y+n), stalk=.0155f-fabsf(p.x-bend*p.y*p.y*4);
            bool on=p.y<.02f&&p.y>-.445f&&stalk>f;
            float cellNet=1-ease(.03f,.16f,net(p.x*26+n*13,p.y*26,n)), tiny=1-ease(.05f,.22f,net(p.x*62+n*31,p.y*62,n+40));
            int k=j*cell+i;
            fine[k]=on ? 0 : .55f*cellNet+.35f*tiny;
            vein[k]=on ? .55f : best;
            field[k]=on ? stalk : f;
            far[k]=on ? 9 : major;
            // Veins lie sunk, and the blade swells between them.
            high[k]=on ? sqrtf(max(0.f,1-powf(1-stalk/.0155f,2)))*.03f
                       : .030f*ease(0,.075f,near)-.0035f*fine[k]*(1-best)+.010f*clouds(p.x*5+n,p.y*5,n+60)+.0016f*noise(p.x*130,p.y*130,n+3)
                         -.020f*(1-ease(0,.05f,f));
        }
        const float rows[6]={-.45f,-.30f,.08f,.50f,.80f,1.05f};
        for(int j=0;j<cell;j++)for(int i=0;i<cell;i++){
            int k=j*cell+i,l=j*cell+max(0,i-1),r=j*cell+min(cell-1,i+1),u=max(0,j-1)*cell+i,d=min(cell-1,j+1)*cell+i;
            P p{(i+.5f)*unit-.75f,1.05f-(j+.5f)*unit};
            float gx=(field[r]-field[l])/(2*unit),gy=(field[u]-field[d])/(2*unit);
            float gap=field[k]/max(.35f,hypotf(gx,gy)), a=clamp(gap/unit*.8f+.5f,0.f,1.f);
            float nx=-(high[r]-high[l])/(2*unit),ny=-(high[u]-high[d])/(2*unit);
            float v=vein[k],blotch=clouds(p.x*4.3f+n*7,p.y*4.3f,n+20),big=clouds(p.x*1.6f+n*3,p.y*1.6f,n+30);
            // Near-black green, paler where the net of veins lies under the skin.
            float dark=.55f+.62f*blotch+.30f*(big-.5f);
            float R=.0275f*dark,G=.0550f*dark,B=.0135f*dark;
            float halo=.55f*expf(-far[k]/.030f)+.30f*expf(-far[k]/.09f);
            R=mix(R,.058f,.55f*halo);G=mix(G,.104f,.55f*halo);B=mix(B,.034f,.55f*halo);
            float web=.30f*fine[k]*(.5f+blotch);
            R=mix(R,.055f,web);G=mix(G,.105f,web);B=mix(B,.035f,web);
            R=mix(R,.200f,v*.82f);G=mix(G,.262f,v*.82f);B=mix(B,.118f,v*.82f);
            // Specks of dirt and old wounds, and a thin rim.
            float speck=ease(.76f,.84f,noise(p.x*31+n*9,p.y*31,n+50))*ease(.5f,.7f,blotch);
            R=mix(R,.085f,.8f*speck);G=mix(G,.060f,.8f*speck);B=mix(B,.028f,.8f*speck);
            float rim=1-ease(.0f,.014f,gap);
            R=mix(R,.075f,.6f*rim);G=mix(G,.085f,.6f*rim);B=mix(B,.030f,.6f*rim);
            if(far[k]>5){float t=.7f+.6f*blotch;R=.115f*t;G=.098f*t;B=.045f*t;}
            put((n%4)*cell+i,(n/4)*cell+j,R,G,B,a,clamp(nx*1.5f,-1.f,1.f),clamp(ny*1.5f,-1.f,1.f),v,clamp(gap/.16f,0.f,1.f));
            if(a>.02f)for(int q=0;q<6;q++)if(fabsf(p.y-rows[q])<.21f)wideAt[q]=max(wideAt[q],fabsf(p.x));
        }
        printf("ivy %d half widths",n);for(float w:wideAt)printf(" %.2f",w);puts("");
    };
    auto fern=[&](int n){
        Shape s;s.own=n+70;s.ivy=false;
        const int w=cell,h=cell*2;const float unit=1.f/h;
        for(int j=0;j<h;j++)for(int i=0;i<w;i++){
            P p{(i+.5f)*unit-.25f,1-(j+.5f)*unit};
            float f=s.field(p),gx=(s.field({p.x+unit,p.y})-s.field({p.x-unit,p.y}))/(2*unit),gy=(s.field({p.x,p.y+unit})-s.field({p.x,p.y-unit}))/(2*unit);
            float gap=f/max(.4f,hypotf(gx,gy)),a=clamp(gap/unit*.8f+.5f,0.f,1.f);
            float rib=1-ease(.0016f,.0042f,gap<0 ? 1 : .0185f*(1-.42f*p.y)-f), middle=1-ease(.002f,.0045f,fabsf(p.x)*(1+p.y));
            // The brown heaps of spores show as bumps in two rows on each leaflet.
            float t=clouds(p.x*9+n*5,p.y*9,n+80), v=max(.6f*rib,middle), dark=.7f+.6f*t;
            float R=mix(.052f*dark,.17f,.5f*v),G=mix(.112f*dark,.22f,.5f*v),B=mix(.022f*dark,.075f,.5f*v);
            float old=ease(.62f,.75f,t)*ease(.6f,1.f,1-gap/.02f);
            R=mix(R,.13f,.5f*old);G=mix(G,.085f,.5f*old);B=mix(B,.03f,.5f*old);
            put(n*cell+i,2*cell+j,R,G,B,a,clamp(-gx*.25f*(1-ease(.004f,.012f,gap)),-1.f,1.f),clamp(-gy*.25f*(1-ease(.004f,.012f,gap)),-1.f,1.f),v,clamp(gap/.02f,0.f,1.f));
        }
    };
    vector<thread> all;
    for(int n=0;n<8;n++)all.emplace_back(leaf,n);
    for(int n=0;n<2;n++)all.emplace_back(fern,n);
    for(auto& t:all)t.join();
    // What lies outside the leaves takes their mean colour, so that small levels keep no dark rim.
    for(int c=0;c<16;c++){
        int x0=(c%4)*cell,y0=(c/4)*cell;double sum[3]={},n=1e-6;
        for(int j=0;j<cell;j++)for(int i=0;i<cell;i++){size_t k=(size_t(y0+j)*side+x0+i)*4;if(colour[k+3]>200){n++;for(int m=0;m<3;m++)sum[m]+=colour[k+m];}}
        for(int j=0;j<cell;j++)for(int i=0;i<cell;i++){size_t k=(size_t(y0+j)*side+x0+i)*4;if(colour[k+3]<128)for(int m=0;m<3;m++)colour[k+m]=uint8_t(sum[m]/n);}
    }
    ofstream(arg[1],ios::binary).write(reinterpret_cast<char*>(colour.data()),colour.size());
    ofstream(arg[2],ios::binary).write(reinterpret_cast<char*>(relief.data()),relief.size());
}
