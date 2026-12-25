// Grows the nineteen trees of the ring, from the limb to the last twig, and hangs the leaves on them.
//   Tools/ringwood.sh          writes Assets/RingWood.bin
//
// They grow where they stand, all in one room, so each gives way to its neighbours and a winding gap of sky is
// left between their crowns. A limb is drawn first, as its kind carries it. From there the wood grows towards the
// places where there is light to be had (space colonisation, Runions 2007), and how thick each piece is follows
// from what it carries. No leaf is set by hand: it sits on a shoot, and the shoot on a twig.
//
// All repeats after 16 m, as the wood of the game does. FarWood.swift has the places, FarWoodModel.swift reads
// the file and FarWood.h unfolds it. Every number comes from a seed.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <functional>
#include <vector>
using std::vector; using std::min; using std::max;

struct V { float x=0,y=0,z=0; };
static V operator+(V a,V b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
static V operator-(V a,V b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
static V operator*(V a,float s){return {a.x*s,a.y*s,a.z*s};}
static float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static V cross(V a,V b){return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
static float len(V a){return std::sqrt(dot(a,a));}
static V unit(V a){float l=len(a);return l>1e-9f ? a*(1/l) : V{0,1,0};}
static V mix(V a,V b,float t){return a+(b-a)*t;}
static float clamp(float x,float a,float b){return min(b,max(a,x));}
static float smooth(float a,float b,float x){float t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t);}
static const V up{0,1,0};
static const float pi=3.14159265f;
static V flatSide(V way){V s=cross(up,way);return len(s)<.05f ? V{1,0,0} : unit(s);}
static V turnAbout(V v,V axis,float a){float c=std::cos(a),s=std::sin(a);return v*c+cross(axis,v)*s+axis*(dot(axis,v)*(1-c));}

struct Random {
    uint32_t x;
    explicit Random(uint32_t seed):x(seed*2654435761u+0x9e3779b9u){for(int i=0;i<4;i++)next();}
    float next(){x^=x<<13;x^=x>>17;x^=x<<5;return float(x>>8)/16777216.f;}
    float in(float a,float b){return a+(b-a)*next();}
    float bell(){return (next()+next()+next()-1.5f)/.7f;}
    V ball(){for(;;){V p{in(-1,1),in(-1,1),in(-1,1)};if(dot(p,p)<=1)return p;}}
};
// CanopySeed in Oak.swift.
struct Seed { uint32_t s; float next(){s=s*1664525u+1013904223u;return float(s>>8)/16777216.f;} };

// Numbers that can be tried from outside without building this again: RING_name=value.
#include <cstdlib>
#include <string>
static float tune(const char* name,float value){const char* v=getenv((std::string("RING_")+name).c_str());return v ? float(atof(v)) : value;}

// ---- the wood, as FarOaks.ring has it

constexpr float storey=8, clearing=6.6f;
enum Kind {oak=0,pine=1,birch=2};
// FarOaks.kinds has the same row.
static const Kind kinds[19]={oak,pine,oak,birch,oak,oak,pine,oak,birch,oak, birch,oak,pine,oak,birch,pine,oak,birch,pine};
struct Tree { float x,z,girth,size,offset; Kind kind; };
static vector<Tree> ring(){
    Seed r{0x51f0a6c3};
    vector<Tree> list;
    for(int i=0;i<19;i++){
        bool near=i<10; float step=2*pi/(near ? 10 : 9);
        float a=float(i)*step+.6f*step*(r.next()-.5f)+(near ? 0 : .3f);
        float far=near ? 11.4f+1.8f*r.next() : 14.5f+5*r.next(), old=r.next();
        float size=near ? .80f+.14f*r.next() : .86f+.26f*r.next(); r.next();
        float offset=storey*r.next(); r.next();
        list.push_back({std::sin(a)*far,std::cos(a)*far,.21f+.25f*old*old,size,offset,kinds[i]});
    }
    return list;
}
static vector<Tree> trees=ring();
// farBend in FarWood.h.
static V trunkBend(float y,int n){
    float a=y*.392699f,k=float(n)*1.7f;
    return {.30f*std::sin(a+k)+.11f*std::sin(2*a+2.3f*k),0,.27f*std::cos(a+1.6f*k)+.12f*std::sin(2*a+k)};
}
// How far a place still is inside the room of its own tree. Nothing grows over into that of a neighbour, nor into
// the clearing where the tree of the climb stands.
static float room(V p,int n){
    const Tree& t=trees[n]; float X=p.x+t.x,Z=p.z+t.z,best=std::hypot(X,Z)-clearing;
    float mine=p.x*p.x+p.z*p.z;
    for(int j=0;j<19;j++){
        if(j==n)continue;
        float ax=X-trees[j].x,az=Z-trees[j].z,d=std::hypot(trees[j].x-t.x,trees[j].z-t.z);
        best=min(best,(ax*ax+az*az-mine)/(2*d));
    }
    return min(best,5.7f-std::sqrt(mine));
}

// ---- what is written

struct Joint { float p[3],r,q[4],along; uint8_t light[8]; uint32_t mark; };
static_assert(sizeof(Joint)==48);
struct Leaf { uint16_t p[3],size; int16_t q[4]; uint8_t light[8]; };
static_assert(sizeof(Leaf)==24);
struct Chunk { uint32_t tree,part,kind,joints,tubes,twigs,leaves,count; float centre[3],radius; };

static void turned(V X,V Y,V Z,float* q){
    float t=X.x+Y.y+Z.z;
    if(t>0){float s=std::sqrt(t+1)*2;q[3]=.25f*s;q[0]=(Y.z-Z.y)/s;q[1]=(Z.x-X.z)/s;q[2]=(X.y-Y.x)/s;}
    else if(X.x>Y.y&&X.x>Z.z){float s=std::sqrt(1+X.x-Y.y-Z.z)*2;q[3]=(Y.z-Z.y)/s;q[0]=.25f*s;q[1]=(Y.x+X.y)/s;q[2]=(Z.x+X.z)/s;}
    else if(Y.y>Z.z){float s=std::sqrt(1+Y.y-X.x-Z.z)*2;q[3]=(Z.x-X.z)/s;q[0]=(Y.x+X.y)/s;q[1]=.25f*s;q[2]=(Z.y+Y.z)/s;}
    else{float s=std::sqrt(1+Z.z-X.x-Y.y)*2;q[3]=(X.y-Y.x)/s;q[0]=(Z.x+X.z)/s;q[1]=(Z.y+Y.z)/s;q[2]=.25f*s;}
}

// A leaf before it is packed. `along` runs from stalk to tip, `face` is its upper side.
struct Blade { V p,along,face; float size,own,sway,attach; };
struct Chain { vector<V> p; vector<float> r,sway; float attach; bool stout; };
struct Bough { vector<Chain> chains; vector<Blade> leaves; float angle=0; };

struct Node { V p; int parent; float r=0,sway=0; bool limb=false; vector<int> kids; };

// ---- growing

struct Habit {
    float step=.10f, kill=.17f, reach=1.6f, lift=.18f, on=.45f, tip=.0021f, pipe=2.25f;
};

// The nodes of the limb are there. The rest grows towards `light`.
static void colonise(vector<Node>& n,vector<V> light,const Habit& h,int from){
    struct Near {int node; float d;};
    vector<Near> near(light.size(),{-1,1e9f});
    auto look=[&](int i){for(size_t k=0;k<light.size();k++){float d=len(light[k]-n[i].p);if(d<near[k].d)near[k]={i,d};}};
    for(int i=from;i<int(n.size());i++)look(i);
    vector<char> gone(light.size(),0);
    for(int round=0;round<90;round++){
        vector<V> pull(n.size()); vector<int> count(n.size(),0); bool any=false;
        for(size_t k=0;k<light.size();k++){
            if(gone[k])continue;
            if(near[k].d<h.kill){gone[k]=1;continue;}
            if(near[k].d>h.reach)continue;
            pull[near[k].node]=pull[near[k].node]+unit(light[k]-n[near[k].node].p);count[near[k].node]++;any=true;
        }
        if(!any)break;
        int old=int(n.size()),grown=0;
        for(int i=0;i<old;i++){
            if(!count[i]||n[i].kids.size()>=3)continue;
            V before=n[i].parent>=0 ? unit(n[i].p-n[n[i].parent].p) : up;
            V way=unit(unit(pull[i])+before*h.on+up*h.lift);
            V p=n[i].p+way*h.step;
            bool there=false;
            for(int k:n[i].kids)there|=len(n[k].p-p)<h.step*.45f;
            if(there)continue;
            Node m;m.p=p;m.parent=i;
            n.push_back(m);n[i].kids.push_back(int(n.size())-1);grown++;
        }
        if(!grown)break;
        for(int i=old;i<int(n.size());i++)look(i);
    }
    // The way there was found step by step. Wood grows in smoother bows.
    for(int round=0;round<2;round++){
        vector<V> p(n.size());
        for(size_t i=0;i<n.size();i++){
            p[i]=n[i].p;
            if(n[i].limb||n[i].kids.empty())continue;
            V mean=n[n[i].parent].p; float w=1;
            for(int k:n[i].kids){mean=mean+n[k].p*(1.f/n[i].kids.size());}
            w=2;p[i]=mix(n[i].p,mean*(1/w),.5f);
        }
        for(size_t i=0;i<n.size();i++)n[i].p=p[i];
    }
}
static void thicken(vector<Node>& n,const Habit& h){
    vector<float> load(n.size(),0);
    for(int i=int(n.size())-1;i>=0;i--){
        if(load[i]==0)load[i]=std::pow(h.tip,h.pipe);
        float r=std::pow(load[i],1/h.pipe);
        // A limb is as thick as it was drawn, or thicker.
        n[i].r=n[i].limb ? max(n[i].r,min(r,n[i].r*1.25f)) : r;
        if(n[i].parent>=0)load[n[i].parent]+=load[i]*1.015f;
    }
    for(auto& a:n)if(!a.limb&&a.parent>=0)a.r=min(a.r,n[a.parent].r*.86f);
}
// Every fork carries on in its stoutest arm. Straight pieces lose their joints.
static const float loose=tune("loose",.014f);
static void chains(const vector<Node>& n,Bough& b,float attach){
    vector<std::pair<int,int>> starts{{-1,0}};
    while(!starts.empty()){
        auto [stem,i]=starts.back();starts.pop_back();
        vector<int> run;if(stem>=0)run.push_back(stem);
        for(int at=i;;){
            run.push_back(at);
            int next=-1;
            for(int k:n[at].kids)if(next<0||n[k].limb>n[next].limb||(n[k].limb==n[next].limb&&n[k].r>n[next].r))next=k;
            for(int k:n[at].kids)if(k!=next)starts.push_back({at,k});
            if(next<0)break;
            at=next;
        }
        if(run.size()<2)continue;
        Chain c;c.attach=attach;
        vector<char> keep(run.size(),0);keep[0]=keep.back()=1;
        std::function<void(int,int)> thin=[&](int a,int z){
            float worst=0;int at=-1;V A=n[run[a]].p,Z=n[run[z]].p,way=unit(Z-A);
            for(int k=a+1;k<z;k++){V d=n[run[k]].p-A;float off=len(d-way*dot(d,way))-.30f*n[run[k]].r;if(off>worst){worst=off;at=k;}}
            if(at>0&&worst>loose){keep[at]=1;thin(a,at);thin(at,z);}
        };
        thin(0,int(run.size())-1);
        for(size_t k=0;k<run.size();k++)if(keep[k]){
            const Node& a=n[run[k]];
            c.p.push_back(a.p);c.sway.push_back(a.sway);
            // It leaves its stem no thicker than it goes on.
            c.r.push_back(k==0&&stem>=0 ? min(a.r,n[run[1]].r*1.35f) : a.r);
        }
        c.stout=*std::max_element(c.r.begin(),c.r.end())>.019f;
        b.chains.push_back(c);
    }
}
static float swayAt(V p,float thin){float far=std::hypot(p.x,p.z);return clamp(.34f*(far/5)*(far/5)+thin,0,1);}

static void addLeaf(Bough& b,Random& r,V p,V along,V face,float size,float sway,float attach){
    face=face-along*dot(face,along);
    if(len(face)<.05f)face=flatSide(along);
    b.leaves.push_back({p,unit(along),unit(face),size,r.next(),sway,attach});
}
static void addShoot(Bough& b,V a,V m,V z,float r0,float r1,float s0,float s1,float attach){
    if(len(m-mix(a,z,.5f))<.010f)b.chains.push_back({{a,z},{r0,r1},{s0,s1},attach,false});
    else b.chains.push_back({{a,m,z},{r0,(r0+r1)*.5f,r1},{s0,(s0+s1)*.5f,s1},attach,false});
}

// The limb itself. `wish` is where it would go, in steps of 12 cm.
static vector<Node> limb(int n,V start,V way,float length,float radius,const std::function<V(float,V)>& wish,float margin,float end){
    vector<Node> list;
    const float step=.12f;int most=int(length/step);
    Node a;a.p=start;a.parent=-1;a.limb=true;a.r=radius;list.push_back(a);
    for(int i=1;i<=most;i++){
        float t=float(i)/most;
        way=unit(way+wish(t,way));
        // Where the room ends it turns up into the light, and then it stops.
        V p=list.back().p+way*step;
        float left=room(p,n)-margin;
        if(left<.7f)way=unit(way+up*(.30f*(1-left/.7f)));
        p=list.back().p+way*step;
        if(i>4&&room(p,n)<margin)break;
        Node m;m.p=p;m.parent=int(list.size())-1;m.limb=true;
        list[m.parent].kids.push_back(int(list.size()));
        list.push_back(m);
    }
    int count=int(list.size());
    for(int i=0;i<count;i++){float t=float(i)/max(1,count-1);list[i].r=radius*(1-t)*(1-.18f*std::sin(2.6f*t))+end*t;}
    return list;
}

// Points spread evenly through clouds, no two nearer than `apart`.
struct Cloud { V at; float wide,tall; };
static vector<V> places(Random& r,const vector<Cloud>& clouds,float apart,int n,float margin,float heart){
    vector<V> list;
    for(auto& c:clouds){
        int tries=int(9*c.wide*c.wide*c.tall*4.19f/(apart*apart*apart));
        for(int k=0;k<tries;k++){
            V q=r.ball();
            // A cloud of leaves is a bowl: full above and outside, open below.
            if(q.y<-.25f&&r.next()<.7f)continue;
            V p=c.at+V{q.x*c.wide,q.y*c.tall,q.z*c.wide};
            if(std::hypot(p.x,p.z)<heart||room(p,n)<margin+.12f*std::sin(p.x*3.1f+p.y*2.3f)*std::cos(p.z*2.9f))continue;
            bool free=true;
            for(auto& o:list)if(len(o-p)<apart){free=false;break;}
            if(free)list.push_back(p);
        }
    }
    return list;
}

static void swayAll(vector<Node>& n){
    for(auto& a:n)a.sway=swayAt(a.p,a.limb ? 0 : .22f*(1-smooth(.003f,.02f,a.r)));
}

static Bough oakBough(int n,Random& r,float y,float angle,float rise,float length,float radius,float full){
    Bough b;b.angle=angle;
    V out{std::sin(angle),0,std::cos(angle)};
    float phase=r.in(0,6.28f),sweep=r.in(-.05f,.05f),beat=r.in(3.2f,5.2f);int last=-1;V kink{};
    auto wish=[&](float t,V way){
        V side=flatSide(way);
        // It sags under its weight, goes on in elbows and turns up to the light at the end.
        int now=int(t*beat+phase);
        if(now!=last){last=now;float a=r.in(0,6.28f);kink=side*(.34f*std::cos(a))+up*(.20f*std::sin(a));return kink+side*sweep;}
        return side*(sweep+.035f*std::sin(phase+t*19))+up*(t<.4f ? -.035f : .030f+.05f*t);
    };
    auto nodes=limb(n,V{0,y,0},unit(out+up*rise),length,radius,wish,.35f,.011f);
    int count=int(nodes.size());
    if(count<10)return b;
    // An oak limb forks into two arms of nearly one strength.
    int fork=int(count*r.in(.38f,.55f)),stem=fork;
    {
        V way=unit(nodes[fork].p-nodes[fork-1].p);way=unit(turnAbout(way,up,(r.next()<.5f ? -1 : 1)*r.in(.6f,.95f))+up*r.in(.05f,.4f));
        int most=int(count*r.in(.40f,.58f));float r0=nodes[fork].r*.80f;float bow=r.in(-.05f,.05f);
        for(int i=0;i<most;i++){
            way=unit(way+flatSide(way)*(bow+.10f*std::sin(phase*2+i*.9f))+up*(.028f+.03f*r.bell()));
            V p=nodes[stem].p+way*.12f;
            if(room(p,n)<.35f)break;
            Node m;m.p=p;m.parent=stem;m.limb=true;m.r=r0*(1-.86f*float(i)/most);
            nodes[stem].kids.push_back(int(nodes.size()));stem=int(nodes.size());nodes.push_back(m);
        }
    }
    vector<Cloud> clouds;
    auto cloud=[&](int at,float size){
        V side=flatSide(unit(nodes[at].p-nodes[max(0,nodes[at].parent)].p));
        V c=nodes[at].p+side*(r.in(-.85f,.85f)*size)+up*r.in(-.05f,.60f);
        clouds.push_back({c,r.in(.62f,.98f)*size,r.in(.26f,.46f)*size});
    };
    int many=int(std::round(length*r.in(1.15f,1.5f)*full));
    for(int k=0;k<many;k++)cloud(int((.40f+.60f*(k+r.next())/many)*(count-1)),r.in(.75f,1.1f));
    for(int k=0;k<2+int(full*2);k++)cloud(fork+(stem-fork>0 ? count-fork+int(r.in(.35f,1)*(int(nodes.size())-count-1)) : 0),.9f);
    for(auto& c:clouds)c.at.y=max(c.at.y,y-.9f);
    Habit h;
    static const float apart=tune("oakApart",.21f),shoots=tune("oakShoots",.34f),fill=tune("oakFill",1.55f),big=tune("oakLeaf",1.22f);
    auto light=places(r,clouds,apart,n,.28f,.85f);
    colonise(nodes,light,h,count/5);
    thicken(nodes,h);swayAll(nodes);
    chains(nodes,b,y);
    // Leaves sit in rosettes at the ends of the shoots of this year.
    int all=int(nodes.size());
    for(int i=count;i<all;i++){
        const Node& a=nodes[i];
        if(a.limb&&!a.kids.empty())continue;
        bool end=a.kids.empty();
        if(!end&&(a.r>.0062f||r.next()>shoots))continue;
        V way=unit(a.p-nodes[a.parent].p),side=flatSide(way);
        if(!end){float hand=r.next()<.5f ? -1 : 1;way=unit(way*.55f+side*(hand*r.in(.5f,1))+up*r.in(.05f,.6f));}
        V aim=unit(way+up*r.in(.05f,.40f)+side*r.in(-.3f,.3f));
        float long_=r.in(.05f,.15f)*(end ? 1 : .85f);
        V mid=a.p+way*(long_*.5f),tip=mid+aim*(long_*.5f);
        float s1=clamp(a.sway+.10f,0,1);
        addShoot(b,a.p,mid,tip,min(a.r,.0030f),.0021f,a.sway,s1,y);
        int leaves=int((3+int(r.next()*4.2f))*fill+.5f);float spin=r.in(0,6.28f),young=r.in(.82f,1.14f);
        V e=flatSide(aim),f=cross(aim,e);
        for(int k=0;k<leaves;k++){
            float round=spin+k*2.39996f,open=r.in(.75f,1.35f);
            V o=e*std::cos(round)+f*std::sin(round);
            V along=unit(aim*std::cos(open)+o*std::sin(open)+up*.10f);
            // Each blade turns its face to the light as far as its stalk lets it.
            V face=unit(aim*.65f+up*.95f+V{r.bell()*.33f,0,r.bell()*.33f});
            float back=k<4 ? 0 : r.in(.2f,.6f);
            V foot=mix(tip,mid,back)+along*r.in(.006f,.016f);
            addLeaf(b,r,foot,along,face,r.in(.080f,.118f)*young*big,s1,y);
        }
    }
    return b;
}

static Bough birchBough(int n,Random& r,float y,float angle,float rise,float length,float radius,float full){
    Bough b;b.angle=angle;
    V out{std::sin(angle),0,std::cos(angle)};
    float phase=r.in(0,6.28f),sweep=r.in(-.03f,.03f);
    static const float big=tune("birchLeaf",1.25f),cords=tune("birchCords",.24f),apart=tune("birchApart",.25f),hang=tune("birchHang",1);
    // Up at a steep angle, then over in one long bow.
    auto wish=[&](float t,V way){return flatSide(way)*(sweep+.05f*std::sin(phase+t*11))+up*(.012f*std::sin(phase*2+t*17)-.035f*t-.055f*t*t);};
    auto nodes=limb(n,V{0,y,0},unit(out+up*rise),length,radius,wish,.22f,.0045f);
    int count=int(nodes.size());
    if(count<9)return b;
    vector<Cloud> clouds;
    int many=max(2,int(length*1.7f));
    for(int k=0;k<many;k++){
        int at=int((.30f+.70f*(k+r.next())/many)*(count-1));
        V side=flatSide(unit(nodes[at].p-nodes[max(0,at-1)].p));
        clouds.push_back({nodes[at].p+side*r.in(-.55f,.55f)+up*r.in(-.1f,.35f),r.in(.45f,.72f),r.in(.24f,.42f)});
    }
    Habit h;h.kill=.20f;h.lift=.10f;h.tip=.0015f;h.pipe=2.3f;
    colonise(nodes,places(r,clouds,apart,n,.20f,.75f),h,count/5);
    thicken(nodes,h);swayAll(nodes);
    chains(nodes,b,y);
    int all=int(nodes.size());
    // From the ends on the twigs hang like cords, with a leaf at every turn.
    auto cord=[&](auto&& self,V p,V way,float sway,float long_,float r0,int depth)->void{
        Chain c;c.attach=y;c.stout=false;
        int parts=max(3,int(long_/.17f));float step=long_/parts,gap=r.in(.030f,.044f),next=gap*r.in(.4f,1.5f),hand=r.next()<.5f ? -1 : 1;
        c.p.push_back(p);c.r.push_back(r0);c.sway.push_back(sway);
        V drift{r.bell()*.10f,0,r.bell()*.10f};
        for(int j=1;j<=parts;j++){
            float t=float(j)/parts;
            way=unit(way+(V{0,-1,0}+drift-way*.35f)*(.34f+.2f*t));
            V q=p+way*step;float s=clamp(sway+.42f*long_*t,0,1);
            while(next<step){
                V at=p+way*next,side=turnAbout(flatSide(unit(way+V{.03f,.01f,.02f})),way,r.in(0,6.28f));
                hand=-hand;
                V along=unit(way*.55f+side*hand*r.in(.6f,1)+V{0,-.25f,0});
                addLeaf(b,r,at+along*.012f,along,unit(side*r.in(-.5f,.5f)+up*.75f+drift*2+V{r.bell()*.4f,0,r.bell()*.4f}),r.in(.040f,.062f)*big,s,y);
                if(depth==0&&r.next()<.13f&&long_-step*j>.16f)self(self,at,unit(way*.5f+side*hand),s,long_*r.in(.28f,.55f)*(1-.5f*t),r0*.8f,1);
                next+=gap*r.in(.8f,1.25f);
            }
            next-=step;p=q;
            c.p.push_back(p);c.r.push_back(max(.0009f,r0*(1-.55f*t)));c.sway.push_back(s);
        }
        b.chains.push_back(c);
    };
    for(int i=0;i<all;i++){
        const Node& a=nodes[i];
        bool end=a.kids.empty();
        if(!end&&(a.r>.006f||r.next()>cords*full))continue;
        V way=a.parent>=0 ? unit(a.p-nodes[a.parent].p) : up;
        if(!end){V side=flatSide(way);way=unit(way*.5f+side*(r.next()<.5f ? -1 : 1)+up*.2f);}
        float long_=(end ? r.in(.35f,1.15f) : r.in(.18f,.65f))*(.55f+.45f*full)*hang;
        cord(cord,a.p,way,a.sway,long_,.0019f,0);
    }
    return b;
}

static Bough pineBough(int n,Random& r,float y,float angle,float rise,float length,float radius,bool dead){
    Bough b;b.angle=angle;
    V out{std::sin(angle),0,std::cos(angle)};
    float phase=r.in(0,6.28f),sweep=r.in(-.05f,.05f);int last=-1;float beat=r.in(4,7);
    auto wish=[&](float t,V way){
        V side=flatSide(way);int now=int(t*beat+phase);
        if(now!=last){last=now;float a=r.in(0,6.28f);return side*(.40f*std::cos(a))+up*(.30f*std::sin(a));}
        return side*sweep+up*(.02f+.05f*t*t+(way.y<-.2f ? .06f : 0));
    };
    auto nodes=limb(n,V{0,y,0},unit(out+up*rise),length,radius,wish,.30f,dead ? .006f : .010f);
    int count=int(nodes.size());
    if(count<5)return b;
    if(dead){
        // A dead limb keeps a few of its forks, broken off short.
        for(int k=0;k<4;k++){
            int at=int(r.in(.35f,.95f)*(count-1)),stem=at;V side=flatSide(unit(nodes[at].p-nodes[at-1].p));
            V way=unit(unit(nodes[at].p-nodes[at-1].p)*.6f+side*(k&1 ? 1 : -1)*r.in(.5f,1)+up*r.in(-.5f,.3f));
            int most=2+int(r.next()*5);
            for(int i=0;i<most;i++){way=unit(way+V{r.bell()*.16f,r.bell()*.12f,r.bell()*.16f});Node m;m.p=nodes[stem].p+way*.11f;m.parent=stem;m.limb=true;
                m.r=max(.0035f,nodes[at].r*.42f*(1-.7f*float(i)/most));nodes[stem].kids.push_back(int(nodes.size()));stem=int(nodes.size());nodes.push_back(m);}
        }
        swayAll(nodes);for(auto& a:nodes)a.sway*=.4f;
        chains(nodes,b,y);return b;
    }
    vector<Cloud> clouds;
    // Flat plates, one above the other, with sky between them.
    int many=max(3,int(length*1.6f));
    for(int k=0;k<many;k++){
        int at=int((.46f+.54f*(k+r.in(.3f,1))/many)*(count-1));
        V side=flatSide(unit(nodes[at].p-nodes[max(0,at-1)].p));
        clouds.push_back({nodes[at].p+side*(r.in(.25f,.95f)*(k&1 ? 1 : -1))+up*r.in(.15f,.5f),r.in(.60f,1.0f),r.in(.11f,.17f)});
    }
    static const float apart=tune("pineApart",.105f),shoots=tune("pineShoots",1.f);
    Habit h;h.kill=.15f;h.lift=.06f;h.tip=.0030f;h.pipe=2.3f;h.reach=2.0f;
    colonise(nodes,places(r,clouds,apart,n,.25f,.9f),h,count/4);
    thicken(nodes,h);swayAll(nodes);
    int all=int(nodes.size());
    chains(nodes,b,y);
    for(int i=count;i<all;i++){
        const Node& a=nodes[i];
        bool end=a.kids.empty();
        if(!end&&(a.r>.011f||r.next()>shoots))continue;
        V way=unit(a.p-nodes[a.parent].p),side=flatSide(way);
        if(!end)way=unit(way*.5f+side*((r.next()<.5f ? -1 : 1)*r.in(.5f,1)));
        // The ends turn up like candles.
        int round=end ? 3 : 1;
        for(int k=0;k<round;k++){
            float s=r.in(-1,1)*(k ? 1 : .3f);
            V aim=unit(way*r.in(.5f,1)+side*s+up*r.in(.35f,.95f));
            float long_=r.in(.10f,.19f);
            V foot=a.p,tip=foot+aim*long_;
            addShoot(b,foot,mix(foot,tip,.5f),tip,.0036f,.0030f,a.sway,a.sway,y);
            addLeaf(b,r,foot+aim*(long_*.12f),aim,up+V{r.bell()*.2f,0,r.bell()*.2f},long_,a.sway,y);
        }
    }
    return b;
}

// ---- light

// How much leaf there is in each quarter of a metre, over one whole period.
struct Shade {
    static constexpr float cell=.25f; static constexpr int W=192,H=64;
    vector<float> area=vector<float>(size_t(W)*W*H,0); bool round;
    explicit Shade(bool round):round(round){}
    int at(V p){
        int x=int(std::floor(p.x/cell))+W/2,z=int(std::floor(p.z/cell))+W/2,y=int(std::floor(p.y/cell));
        if(round)y=((y%H)+H)%H; else y+=12;
        return x<0||z<0||x>=W||z>=W||y<0||y>=H ? -1 : (y*W+z)*W+x;
    }
    void add(V p,float a){int i=at(p);if(i>=0)area[i]+=a;}
    float through(V p,V way){
        float sum=0;const float step=.2f;
        for(int i=1;i<=32;i++){int k=at(p+way*(step*(i-.25f)));if(k>=0)sum+=area[k];}
        return std::exp(-.55f*sum*step/(cell*cell*cell));
    }
};
static uint8_t byte(float x){return uint8_t(std::lround(clamp(x,0,1)*255));}
// The share that comes through from straight above and slanting from four sides, then the open sky.
static void lightAt(Shade& s,V p,uint8_t* to){
    const float k=.7071f;const V ways[5]={{0,1,0},{0,k,k},{k,k,0},{0,k,-k},{-k,k,0}};
    float t[5],sky=0;
    for(int i=0;i<5;i++){t[i]=s.through(p,ways[i]);to[i]=byte(t[i]);}
    sky=.28f*t[0]+.12f*(t[1]+t[2]+t[3]+t[4]);
    for(int i=0;i<4;i++){float a=i*pi/2+.8f;sky+=.06f*s.through(p,{.97f*std::sin(a),.25f,.97f*std::cos(a)});}
    to[5]=byte(sky);
}

int main(int argc,char** argv){
    const char* path=argc>1 ? argv[1] : "RingWood.bin";
    float full=argc>2 ? float(atof(argv[2])) : 1;
    struct Piece { int tree,part; vector<Bough> boughs; };
    vector<Piece> pieces;
    for(int n=0;n<19;n++)for(int part=0;part<3;part++){
        const Tree& t=trees[n];Random r(1000+n*37+part*7);Random own(77+n);
        Piece p{n,part,{}};bool top=part==2;
        // Trees of one kind differ in how many limbs they have, how these stand and how dense they are.
        float steep=own.in(-.25f,.25f),dense=own.in(.75f,1.2f)*full,spin=own.in(0,6.28f);
        int count=t.kind==oak ? 5+int(own.next()*2.5f) : t.kind==birch ? 9+int(own.next()*3) : 7;
        if(top)count=t.kind==pine ? 9 : count+4;
        for(int k=0;k<count;k++){
            float high=(k+r.in(.15f,.85f))/count,y=storey*high,a=spin+part*1.9f+k*2.39996f+r.in(-.45f,.45f);
            float shrink=top ? 1-.68f*high : 1,rise=0,long_,radius;
            // Of a few bearings it takes the one with the most room.
            float best=-1,way=a;
            for(int c=0;c<5;c++){float q=a+(c-2)*.28f,s=0;for(float d=1;d<5.6f;d+=.3f)if(room({std::sin(q)*d,0,std::cos(q)*d},n)>.35f)s=d;if(s-.25f*std::abs(c-2)>best){best=s-.25f*std::abs(c-2);way=q;}}
            Bough b;Random q(uint32_t(n*1009+part*211+k*17+5));
            if(t.kind==oak){
                rise=q.in(.20f,.85f)+steep+(top ? 1.3f*high : 0);long_=q.in(3.6f,5.6f)*shrink;radius=q.in(.055f,.115f)*(.55f+t.girth*1.4f)*(top ? 1-.5f*high : 1);
                b=oakBough(n,q,y,way,rise,long_,radius,dense*q.in(.65f,1.2f));
            }else if(t.kind==birch){
                rise=q.in(.8f,1.7f)+steep+(top ? 1.2f*high : 0);long_=q.in(2.0f,4.2f)*shrink;radius=.007f+.0085f*long_;
                b=birchBough(n,q,y,way,rise,long_,radius,dense);
            }else{
                bool dead=!top&&q.next()<.38f;
                rise=dead ? q.in(-.2f,.3f) : q.in(.0f,.6f)+steep+(top ? .9f*high : 0);long_=dead ? q.in(.5f,2.2f) : q.in(2.6f,4.8f)*shrink;radius=dead ? q.in(.016f,.034f) : q.in(.045f,.085f)*(top ? 1-.4f*high : 1);
                b=pineBough(n,q,y,way,rise,long_,radius,dead);
            }
            if(!b.chains.empty())p.boughs.push_back(b);
        }
        if(top){
            // The leader ends as a bough that stands upright.
            Random q(uint32_t(n*1009+991));Bough b;
            if(t.kind==oak)b=oakBough(n,q,6.4f,spin,6,2.4f,.04f,.9f);
            else if(t.kind==birch)b=birchBough(n,q,6.2f,spin,9,2.4f,.022f,1);
            else b=pineBough(n,q,6.6f,spin,7,2.0f,.03f,false);
            if(!b.chains.empty())p.boughs.push_back(b);
        }
        pieces.push_back(p);
    }
    Shade wood(true),tops(false);
    auto world=[&](const Piece& p,V q,float attach){
        const Tree& t=trees[p.tree];float foot=t.offset+(p.part==2 ? 0 : p.part*storey);
        return q+trunkBend(foot+attach,p.tree)+V{t.x,p.part==2 ? 0 : foot,t.z};
    };
    for(auto& p:pieces)for(auto& b:p.boughs)for(auto& l:b.leaves){
        float a=trees[p.tree].kind==pine ? .0105f : l.size*l.size*.42f;
        (p.part==2 ? tops : wood).add(world(p,l.p+l.along*(l.size*.5f),l.attach),a);
    }
    vector<Joint> joints;vector<Leaf> leaves;vector<Chunk> chunks;
    long byKind[3]={},stout=0,fine=0;
    for(auto& p:pieces){
        const Tree& t=trees[p.tree];Shade& s=p.part==2 ? tops : wood;
        Random r(uint32_t(9000+p.tree*3+p.part));
        // Every limb is a chunk of its own, so that what lies outside the picture or far off need not be drawn.
        for(auto& limb:p.boughs){
            Chunk c{};c.tree=p.tree;c.part=p.part;c.kind=t.kind;c.joints=uint32_t(joints.size());c.leaves=uint32_t(leaves.size());
            const vector<const Bough*> own{&limb};
            V low{1e9f,1e9f,1e9f},high{-1e9f,-1e9f,-1e9f};vector<V> all;
            auto bound=[&](V q){low={min(low.x,q.x),min(low.y,q.y),min(low.z,q.z)};high={max(high.x,q.x),max(high.y,q.y),max(high.z,q.z)};all.push_back(q);};
            float foot=t.offset+(p.part==2 ? 0 : p.part*storey);
            struct Ranked{const Chain* c;float rank;};
            vector<Ranked> lines;
            for(auto b:own)for(auto& k:b->chains)lines.push_back({&k,0});
            std::stable_partition(lines.begin(),lines.end(),[](const Ranked& a){return a.c->stout;});
            size_t thick=0;while(thick<lines.size()&&lines[thick].c->stout)thick++;
            // The finest go first with distance. Those of one thickness are mixed.
            auto weight=[&](const Chain* k){float l=0;for(size_t j=1;j<k->p.size();j++)l+=len(k->p[j]-k->p[j-1]);return k->r[0]*std::sqrt(l);};
            vector<std::pair<float,const Chain*>> order;
            for(size_t k=thick;k<lines.size();k++)order.push_back({-weight(lines[k].c)*r.in(.6f,1.5f),lines[k].c});
            std::stable_sort(order.begin(),order.end(),[](auto& a,auto& b){return a.first<b.first;});
            for(size_t k=0;k<order.size();k++)lines[thick+k]={order[k].second,(k+.5f)/order.size()};
            for(size_t k=0;k<lines.size();k++){
                const Chain& h=*lines[k].c;V e{};float along=0;
                V bend=trunkBend(foot+h.attach,p.tree);
                for(size_t j=0;j<h.p.size();j++){
                    V way=unit(h.p[min(j+1,h.p.size()-1)]-h.p[j ? j-1 : 0]);
                    if(j==0)e=flatSide(way);
                    V f=unit(cross(way,e));e=unit(cross(f,way));f=cross(e,way);
                    if(j)along+=len(h.p[j]-h.p[j-1]);
                    Joint o{};V q=h.p[j]+bend;o.p[0]=q.x;o.p[1]=q.y;o.p[2]=q.z;o.r=h.r[j];
                    turned(e,way,f,o.q);o.along=along;
                    lightAt(s,world(p,h.p[j],h.attach),o.light);
                    o.light[6]=byte(h.attach/storey);o.light[7]=byte(h.sway[j]);
                    // The first joint of each piece, whether it is a twig, and its rank.
                    o.mark=(j==0 ? 1u : 0u)|(h.stout ? 0u : 2u)|uint32_t(lines[k].rank*65535)<<16;
                    joints.push_back(o);bound(q);
                    if(h.stout){c.tubes++;stout++;}else{c.twigs++;fine++;}
                }
            }
            vector<const Blade*> blades;
            for(auto b:own)for(auto& l:b->leaves)blades.push_back(&l);
            for(size_t i=blades.size();i>1;i--)std::swap(blades[i-1],blades[size_t(r.next()*i)%i]);
            for(auto l:blades){
                Leaf o{};V q=l->p+trunkBend(foot+l->attach,p.tree);
                auto pack=[](float x){return uint16_t(std::lround(clamp(x,0,1)*65535));};
                o.p[0]=pack((q.x+8)/16);o.p[1]=pack((q.y+4)/20);o.p[2]=pack((q.z+8)/16);
                o.size=uint16_t(byte(l->size/.24f))|uint16_t(byte(l->own))<<8;
                V X=cross(l->along,l->face);float f[4];turned(X,l->along,l->face,f);
                for(int i=0;i<4;i++)o.q[i]=int16_t(std::lround(clamp(f[i],-1,1)*32767));
                lightAt(s,world(p,l->p+l->along*(l->size*.5f),l->attach),o.light);
                o.light[6]=byte(l->attach/storey);o.light[7]=byte(l->sway);
                leaves.push_back(o);bound(q);
            }
            c.count=uint32_t(blades.size());byKind[t.kind]+=c.count;
            V m=mix(low,high,.5f);c.centre[0]=m.x;c.centre[1]=m.y;c.centre[2]=m.z;for(auto& q:all)c.radius=max(c.radius,len(q-m));c.radius+=.30f;
            chunks.push_back(c);
        }
    }
    FILE* f=fopen(path,"wb");
    uint32_t head[4]={0x474e4952,uint32_t(chunks.size()),uint32_t(joints.size()),uint32_t(leaves.size())};
    // How the wood thins out with distance. The Swift side and the shader both take it from here: up to where all
    // of it is there, how fast it goes, the least that stays, then the same for twigs, and where shapes change.
    float draw[8]={tune("near",12.5f),tune("power",1.45f),tune("least",.07f),tune("twigNear",14),tune("twigPower",1.7f),tune("twigLeast",.08f),tune("second",19),tune("third",27)};
    fwrite(head,4,4,f);fwrite(draw,4,8,f);fwrite(chunks.data(),sizeof(Chunk),chunks.size(),f);
    fwrite(joints.data(),sizeof(Joint),joints.size(),f);fwrite(leaves.data(),sizeof(Leaf),leaves.size(),f);fclose(f);
    printf("%zu chunks, joints %ld stout %ld fine, leaves oak %ld pine %ld birch %ld, %.1f MB\n",chunks.size(),stout,fine,byKind[0],byKind[1],byKind[2],
           (48+chunks.size()*sizeof(Chunk)+joints.size()*sizeof(Joint)+leaves.size()*sizeof(Leaf))/1e6);
}
