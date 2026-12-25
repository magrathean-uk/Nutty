// Makes the two leaf textures and the table of leaf shapes from the atlas of scans.
// LeafAtlas COLOUR.rgba NORMAL.rgb SIZE LEAVES.csv OUT-COLOUR.rgba OUT-RELIEF.rgba OUTLINES.txt >shapes.txt
// Colour: a green leaf is kept as a share of its own mean, so that its age and the season can
// tint it. A dry leaf keeps the colour of the scan. Relief: slope across, slope up, veins, and
// how far a point lies from the rim.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <sstream>
#include <string>
#include <thread>
#include <vector>
using namespace std;
using Plane=vector<float>;
static const int across=8, down=6, stations=5, slices=18;

static vector<uint8_t> load(const char* name,size_t size) {
    ifstream f(name,ios::binary);
    vector<uint8_t> v((istreambuf_iterator<char>(f)),{});
    if(v.size()!=size){fprintf(stderr,"%s has the wrong size\n",name);exit(1);}
    return v;
}
static float linear(float v){return v<=.04045f ? v/12.92f : pow((v+.055f)/1.055f,2.4f);}
static float coded(float v){v=min(1.f,max(0.f,v));return v<=.0031308f ? v*12.92f : 1.055f*pow(v,1/2.4f)-.055f;}

// A blur that takes nothing from outside the leaf.
static Plane blur(const Plane& in,const Plane& mask,int w,int h,float sigma) {
    int r=int(ceil(sigma*2.5f));
    vector<float> k(r+1);
    for(int i=0;i<=r;i++)k[i]=exp(-.5f*i*i/(sigma*sigma));
    Plane a(w*h),b(w*h),c(w*h),d(w*h);
    for(int y=0;y<h;y++)for(int x=0;x<w;x++) {
        float s=0,t=0;
        for(int i=max(-r,-x);i<=min(r,w-1-x);i++){float m=k[abs(i)]*mask[y*w+x+i];s+=m*in[y*w+x+i];t+=m;}
        a[y*w+x]=s;b[y*w+x]=t;
    }
    for(int y=0;y<h;y++)for(int x=0;x<w;x++) {
        float s=0,t=0;
        for(int i=max(-r,-y);i<=min(r,h-1-y);i++){s+=k[abs(i)]*a[(y+i)*w+x];t+=k[abs(i)]*b[(y+i)*w+x];}
        c[y*w+x]=t>1e-4f ? s/t : 0;
    }
    return c;
}

// The walls between scattered points, 1 on a wall and 0 inside a cell.
// They are half as long again across the side veins, which rise at `hand` 1 to the right.
static Plane net(int w,int h,float edge,uint32_t seed,float hand) {
    auto spot=[&](int x,int y,int k) {
        uint32_t v=uint32_t(x)*0x9e3779b1u^uint32_t(y)*0x85ebca77u^(seed*0xc2b2ae3du+uint32_t(k)*0x27d4eb2fu);
        v=(v^(v>>15))*0x2c1b3c6du;v=(v^(v>>12))*0x297a2d39u;
        return float((v^(v>>15))>>8)/16777216.f;
    };
    Plane out(size_t(w)*h);
    for(int py=0;py<h;py++)for(int px=0;px<w;px++) {
        // Along the side vein and across it, shifted so that both stay above nothing.
        float x=(px*.74f*hand-py*.67f)*1.25f+2.f*(w+h),y=(px*.67f*hand+py*.74f)*.82f+2.f*(w+h);
        int cx=int(x/edge),cy=int(y/edge);
        float first=1e9f,second=1e9f;
        for(int j=cy-2;j<=cy+2;j++)for(int i=cx-2;i<=cx+2;i++) {
            float dx=(i+spot(i,j,0))*edge-x,dy=(j+spot(i,j,1))*edge-y,d=sqrt(dx*dx+dy*dy);
            if(d<first){second=first;first=d;}else second=min(second,d);
        }
        float t=1-min(1.f,(second-first)/(.30f*edge));
        out[py*w+px]=t*t*(3-2*t);
    }
    return out;
}

int main(int argc,char** argv) {
    if(argc!=8)return 1;
    const int n=atoi(argv[3]);
    auto colour=load(argv[1],size_t(n)*n*4), normal=load(argv[2],size_t(n)*n*3);
    struct Row{float length=0,u=0,v=0;} rows[across*down];
    ifstream csv(argv[4]);
    string line;
    getline(csv,line);
    while(getline(csv,line)) {
        vector<string> f;
        string s;
        stringstream in(line);
        while(getline(in,s,','))f.push_back(s);
        rows[stoi(f[0])]={stof(f[4]),stof(f[7]),stof(f[8])};
    }
    vector<uint8_t> out(size_t(n)*n*4), relief(size_t(n)*n*4);
    vector<string> table(across*down), outlines(across*down);
    auto work=[&](int cell) {
        int x0=(cell%across)*n/across, x1=(cell%across+1)*n/across;
        int y0=(cell/across)*n/down, y1=(cell/across+1)*n/down;
        int w=x1-x0,h=y1-y0;
        bool dry=cell>=24;
        Plane mask(w*h),lum(w*h),r(w*h),g(w*h),b(w*h);
        double mean[3]={0,0,0},total=0;
        for(int y=0;y<h;y++)for(int x=0;x<w;x++) {
            const uint8_t* p=&colour[(size_t(y+y0)*n+x+x0)*4];
            int i=y*w+x;
            mask[i]=p[3]>127;
            r[i]=linear(p[0]/255.f);g[i]=linear(p[1]/255.f);b[i]=linear(p[2]/255.f);
            lum[i]=.4f*r[i]+.6f*g[i];
            if(mask[i]>0){mean[0]+=r[i];mean[1]+=g[i];mean[2]+=b[i];total++;}
        }
        for(double& m:mean)m/=total;
        // Distance from the rim, in two sweeps.
        Plane rim(w*h);
        for(int i=0;i<w*h;i++)rim[i]=mask[i]>0 ? 1e6f : 0;
        auto pull=[&](int x,int y,int a,int c,float d) {
            float v=x+a<0||x+a>=w||y+c<0||y+c>=h ? 0 : rim[(y+c)*w+x+a];
            rim[y*w+x]=min(rim[y*w+x],v+d);
        };
        for(int y=0;y<h;y++)for(int x=0;x<w;x++){pull(x,y,-1,0,1);pull(x,y,0,-1,1);pull(x,y,-1,-1,1.414f);pull(x,y,1,-1,1.414f);}
        for(int y=h-1;y>=0;y--)for(int x=w-1;x>=0;x--){pull(x,y,1,0,1);pull(x,y,0,1,1);pull(x,y,1,1,1.414f);pull(x,y,-1,1,1.414f);}
        // Veins hold less blue than the blade on the green scans and are darker on the dry ones.
        // The bright rim of the scan is no vein.
        Plane sign(w*h),inside(w*h),vein(w*h);
        for(int i=0;i<w*h;i++) {
            sign[i]=dry ? -log(lum[i]+.01f) : -log((b[i]+.004f)/(lum[i]+.01f));
            inside[i]=rim[i]>5;
        }
        Plane fine=blur(sign,inside,w,h,2), wide=blur(sign,inside,w,h,11);
        double spread=0,count=1;
        for(int i=0;i<w*h;i++)if(inside[i]>0) {
            vein[i]=fine[i]-wide[i];
            spread+=vein[i]*vein[i];
            count++;
        }
        float sd=sqrt(spread/count);
        for(int i=0;i<w*h;i++) {
            float t=min(1.f,max(0.f,(vein[i]/sd-.35f)/2.4f))*min(1.f,max(0.f,(rim[i]-5)/8));
            vein[i]=t*t*(3-2*t);
        }
        // The midrib: the clearest line of vein from the stalk to the tip.
        int top=h,foot=min(h-2,int(rows[cell].v*n)-y0),stem=int(rows[cell].u*n)-x0;
        for(int i=0;i<w*h;i++)if(mask[i]>0){top=i/w;break;}
        Plane ridge=blur(vein,mask,w,h,4), best(w*h,-1e9f);
        vector<int8_t> from(w*h);
        best[foot*w+min(w-1,max(0,stem))]=0;
        // It keeps near the line through the stalk and the middle of the leaf, or it would run
        // out along a side vein.
        double mx=0,my=0;
        for(int i=0;i<w*h;i++)if(mask[i]>0){mx+=i%w;my+=i/w;}
        float lean=float((mx/total-stem)/(my/total-foot));
        for(int y=foot-1;y>=top;y--)for(int x=1;x<w-1;x++)for(int k=-1;k<=1;k++) {
            float v=best[(y+1)*w+x+k]-(k ? .03f : 0);
            if(v>best[y*w+x]){best[y*w+x]=v;from[y*w+x]=int8_t(k);}
            float off=(x-stem-lean*(y-foot))/(.06f*w);
            if(k==1)best[y*w+x]+=(mask[y*w+x]>0 ? ridge[y*w+x] : -.5f)-.12f*off*off;
        }
        int start=top+max(2,(foot-top)/25),x=0;
        for(int k=0;k<w;k++)if(best[start*w+k]>best[start*w+x])x=k;
        vector<float> rib(h,float(x));
        for(int y=start;y<=foot;y++){rib[y]=float(x);if(y<foot)x+=from[y*w+x];}
        // The side veins: from the tip of each lobe down to the midrib, along the clearest line.
        Plane ribs(w*h);
        auto draw=[&](float cx,float cy,float r,float strength) {
            for(int y=max(0,int(cy-r-2));y<=min(h-1,int(cy+r+2));y++)for(int k=max(0,int(cx-r-2));k<=min(w-1,int(cx+r+2));k++) {
                float d=hypot(k-cx,y-cy),t=min(1.f,max(0.f,r+1-d))*strength;
                ribs[y*w+k]=max(ribs[y*w+k],t);
            }
        };
        if(!dry)for(int s=-1;s<=1;s+=2) {
            vector<float> reach(h,0);
            for(int y=start;y<foot;y++)for(int k=0;k<w;k++)if(mask[y*w+k]>0)reach[y]=max(reach[y],s*(k-rib[y]));
            const int near=int(.05f*h);
            for(int y=start+near/2;y<foot-near;y++) {
                bool peak=reach[y]>.11f*w;
                for(int k=max(start,y-near);k<=min(foot-1,y+near)&&peak;k++)peak=reach[k]<reach[y]||(reach[k]==reach[y]&&k>=y);
                if(!peak)continue;
                // Step by step inwards, down by nothing, one or two.
                int steps=int(reach[y])-5, x0=int(rib[y])+s*steps;
                vector<float> score(size_t(steps+1)*h,-1e9f);
                vector<int8_t> step(size_t(steps+1)*h,0);
                score[y]=0;
                int end=-1,endY=0;
                float bestEnd=-1e9f;
                for(int i=1;i<=steps+int(.2f*w);i++) {
                    if(size_t(i+1)*h>score.size()){score.resize(size_t(i+1)*h,-1e9f);step.resize(size_t(i+1)*h,0);}
                    int px=x0-s*i;
                    if(px<1||px>=w-1)break;
                    for(int q=y;q<foot;q++)for(int d=0;d<=2;d++) {
                        if(q-d<y||score[size_t(i-1)*h+q-d]<-1e8f)continue;
                        float v=score[size_t(i-1)*h+q-d]+(mask[q*w+px]>0 ? ridge[q*w+px] : -.6f)-.10f*(d-.9f)*(d-.9f);
                        if(v>score[size_t(i)*h+q]){score[size_t(i)*h+q]=v;step[size_t(i)*h+q]=int8_t(d);}
                        if(s*(px-rib[q])<=1 && score[size_t(i)*h+q]/i>bestEnd){bestEnd=score[size_t(i)*h+q]/i;end=i;endY=q;}
                    }
                }
                if(end<0)continue;
                vector<float> path(end+1);
                for(int i=end,q=endY;i>=0;i--){path[i]=float(q);if(i>0)q-=step[size_t(i)*h+q];}
                for(int round=0;round<30;round++)for(int i=1;i<end;i++)path[i]=.5f*path[i]+.25f*(path[i-1]+path[i+1]);
                for(int i=0;i<=end;i++) {
                    float t=float(i)/end;
                    draw(float(x0-s*i),path[i],.4f+1.9f*t,.35f+.6f*t);
                }
            }
        }
        if(!dry)for(int y=start;y<=foot;y++){float t=float(y-start)/(foot-start);draw(rib[y],float(y),.8f+2.2f*t,.6f+.4f*t);}
        for(int i=0;i<w*h;i++)vein[i]=max(vein[i],ribs[i]);
        // The scans are too flat to show the net between the side veins. Draw it in: cells of three
        // millimetres with smaller cells inside them, uneven and never twice the same.
        Plane relieved=vein;
        if(!dry) {
            const Plane coarse[2]={net(w,h,19,cell*2+1,-1),net(w,h,19,cell*2+1,1)};
            const Plane small[2]={net(w,h,9,cell*2+2,-1),net(w,h,9,cell*2+2,1)};
            for(int i=0;i<w*h;i++) {
                const int hand=i%w>rib[i/w];
                float inner=min(1.f,max(0.f,(rim[i]-4)/14));
                relieved[i]=max(vein[i],inner*(.34f*coarse[hand][i]+.13f*small[hand][i]));
                vein[i]=max(vein[i],inner*(.24f*coarse[hand][i]+.13f*small[hand][i]));
            }
        }
        // The blade swells between its veins.
        Plane soft=blur(relieved,mask,w,h,3.f);
        for(int y=0;y<h;y++)for(int x=0;x<w;x++) {
            int i=y*w+x;
            size_t j=(size_t(y+y0)*n+x+x0)*4;
            const uint8_t* q=&normal[(size_t(y+y0)*n+x+x0)*3];
            auto at=[&](int a,int c){return soft[min(h-1,max(0,y+c))*w+min(w-1,max(0,x+a))];};
            float inner=min(1.f,rim[i]/6);
            float sx=(at(2,0)-at(-2,0))*1.5f*inner+(q[0]/127.5f-1)*.7f*inner;
            float sy=-(at(0,2)-at(0,-2))*1.5f*inner+(q[1]/127.5f-1)*.7f*inner;
            relief[j]=uint8_t(127.5f+127.f*max(-1.f,min(1.f,sx)));
            relief[j+1]=uint8_t(127.5f+127.f*max(-1.f,min(1.f,sy)));
            relief[j+2]=uint8_t(255*min(1.f,vein[i]));
            relief[j+3]=uint8_t(255*min(1.f,rim[i]/(h*.13f)));
            float c[3]={r[i],g[i],b[i]};
            if(!dry){
                // Mostly its light and shade, with a little of the blotches' own colour. The
                // pale line round the scan goes.
                float light=lum[i]/float(.4*mean[0]+.6*mean[1]);
                float cap=1+.8f*min(1.f,rim[i]/12);
                for(int k=0;k<3;k++) {
                    float own=c[k]/max(.03f,float(mean[k]));
                    c[k]=.36f*min(cap,light+(k==2 ? .1f : .55f)*(own-light));
                }
            }
            for(int k=0;k<3;k++)out[j+k]=uint8_t(255*coded(c[k])+.5f);
            out[j+3]=colour[j+3];
        }
        // A straight-sided strip that holds the whole outline, as narrow as it can be.
        float high=max(0,top-2),low=min(h-1,foot+3);
        vector<float> left(h,1e6f),right(h,-1e6f);
        for(int y=0;y<h;y++)for(int k=0;k<w;k++)if(colour[(size_t(y+y0)*n+k+x0)*4+3]>40){left[y]=min(left[y],k-2.f);right[y]=max(right[y],k+3.f);}
        float side[2][stations];
        auto place=[&](int k){return high+(low-high)*k/(stations-1);};
        for(int s=0;s<2;s++) {
            float sign=s ? 1 : -1;
            for(int k=0;k<stations;k++) {
                float a=place(max(0,k-1)),c=place(min(stations-1,k+1)),m=-1e6f;
                for(int y=int(a);y<=int(c);y++)m=max(m,sign*(s ? right[y] : left[y]));
                side[s][k]=m;
            }
            for(int round=0;round<60;round++)for(int k=0;k<stations;k++) {
                float need=-1e6f;
                for(int part=-1;part<=0;part++) {
                    int a=k+part;
                    if(a<0||a+1>=stations)continue;
                    float ya=place(a),yb=place(a+1);
                    for(int y=int(ceil(ya));y<=int(yb);y++) {
                        float t=(y-ya)/(yb-ya),own=part ? t : 1-t,other=part ? side[s][k-1] : side[s][k+1];
                        float want=sign*(s ? right[y] : left[y]);
                        if(want<-1e5f||own<.02f)continue;
                        need=max(need,(want-(1-own)*other)/own);
                    }
                }
                // Give way a little at a time, so that both neighbours share the slack.
                if(need>-1e5f)side[s][k]=max(need,side[s][k]-(side[s][k]-need)*.3f);
            }
            for(int k=0;k<stations;k++)side[s][k]*=sign;
        }
        // The outline itself, for the shadow: where the blade begins and ends on 18 lines across.
        for(int k=0;k<slices;k++) {
            int y=min(h-1,int(high+(low-high)*k/(slices-1)));
            float a=rib[min(foot,max(start,y))],c=a;
            for(int q=0;q<w;q++)if(mask[y*w+q]>0){a=min(a,float(q));c=max(c,float(q));}
            char pair[8];
            snprintf(pair,sizeof pair,"%02x%02x",int(a/w*255+.5f),int(c/w*255+.5f));
            outlines[cell]+=pair;
        }
        char text[512];
        int at=snprintf(text,sizeof text,"        [%.4f,%.4f,%.4f",rows[cell].length*(foot-top)/(foot-top+2.f),high/h,foot/float(h));
        for(int k=0;k<stations;k++) {
            float m=rib[min(foot,max(start,int(place(k))))];
            at+=snprintf(text+at,sizeof text-at,", %.3f,%.3f,%.3f",min(m-1,side[0][k])/w,m/w,max(m+1,side[1][k])/w);
        }
        snprintf(text+at,sizeof text-at,"]");
        table[cell]=text;
    };
    vector<thread> crew;
    for(int t=0;t<6;t++)crew.emplace_back([&,t]{for(int c=t;c<across*down;c+=6)work(c);});
    for(auto& t:crew)t.join();
    ofstream(argv[5],ios::binary).write((char*)out.data(),out.size());
    ofstream(argv[6],ios::binary).write((char*)relief.data(),relief.size());
    ofstream lines(argv[7]);
    for(auto& line:outlines)lines<<"        \""<<line<<"\",\n";
    for(size_t i=0;i<table.size();i++)printf("%s%s\n",table[i].c_str(),i+1<table.size() ? "," : "");
}
