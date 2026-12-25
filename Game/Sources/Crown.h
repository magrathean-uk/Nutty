// The bare crown: fine twigs against the sky, with buds, catkins, rime and snow. Each spray is wood of its own: a
// shoot that goes on from the limb, others that fork from it to the left and right in turn, and buds at their ends.
// They are ribbons that face the eye, laid over the finished sky, so that a twig finer than a pixel still covers
// its share. Winter.swift says where a spray grows and how many shoots it has at which distance.
#pragma once
#include "Common.h"
#include "Leaves.h"
#include "Birch.h"
#include "Snow.h"
#include "Clusters.h"

struct TwigCard { packed_float3 root; float size; packed_float3 axis; uint look; };
struct TwigPoint {
    float4 clip [[position]];
    // Across the ribbon, and from which side on snow lies on it.
    float2 at;
    half3 bark, snow;
    half4 air;
    half there;
};
// As Twigs in Winter.swift: shoots of a spray close by, further off and far away, and the rows of corners of one.
constant uint twigShoots=28, twigForks=20, twigFew=8, twigRows=6;
// Five straight pieces make a shoot, and the last two of them are its bud.
constant float twigRow[6]={0.f,.34f,.68f,1.f,1.f,1.f};
struct WoodShoot { float3 root, way, side; float length, foot, end; };
// Where a shoot is after a share `t` of its length. It turns a little at every bud and grows on towards the light.
inline float3 onShoot(WoodShoot s,float t,float own,float lift) {
    float3 bow=float3(0,lift*s.length*t*t,0);
    float zig=(t<.34f ? t/.34f : t<.68f ? 1.f-2.f*(t-.34f)/.34f : -1.f+(t-.68f)/.32f)*(own<.5f ? 1.f : -1.f);
    return s.root+s.way*(s.length*t)+s.side*(zig*s.length*(.030f+.060f*fract(own*7.7f)))+bow;
}
inline float3 anyAside(float3 a,float turn) {
    float3 x=normalize(cross(a,abs(a.y)<.8f ? float3(0,1,0) : float3(1,0,0))), y=cross(a,x);
    return x*cos(turn)+y*sin(turn);
}
// Beyond some six metres a bud in its winter sleep is smaller than two pixels. It shrinks to nothing on the way there, and
// then its two rows of corners can go. Winter.swift and the object stage ask the same.
inline float budSeen(float far,constant Place& at) {return max(1.f-smoothstep(5.f,6.8f,far),smoothstep(0.f,.25f,at.dress.y));}
// How bare the crown is before this spray.
inline float twigBare(float own,constant Place& at) {return smoothstep(.55f*own,.55f*own+.45f,at.dress.w);}
// The corners of one row: which spray, which of its shoots and which row. `hand` is the side of the first, and with SIDES 2
// the other one follows, for all but the last few lines are the same for both.
template<uint SIDES> inline void twigCorners(thread TwigPoint* out,uint n,uint k,uint row,float hand,device const TwigCard* cards,constant Frame& f,constant Place& at,
                            device const float4* weights,texture2d<float> sky) {
    for(uint c=0;c<SIDES;c++){out[c]=TwigPoint{};out[c].clip=float4(0,0,-1,1);}
    TwigCard card=cards[n];
    float4 look=unpack_unorm4x8_to_float(card.look);
    const bool birch=(card.look&255u)>=8u;
    float own=look.y;
    // They have been there all summer behind the leaves. A spray is only drawn as the crown opens before it.
    float bare=twigBare(own,at);
    if(bare<=0.f)return;
    float4 weight=weights[n];
    float2 lean;
    float3 still=float3(card.root)+at.origin.xyz, on=grown(still,at.grow.x,f,lean), root=on+bendOak(weight,f.breeze), d=root-f.eyeTime.xyz;
    if(root.y<f.eyeTime.y-f.floor.x)return;
    float far=length(d);
    float there=bare;
    // The finest go first. Twigs.sight has the distances at which a whole lot of them has gone.
    if(k>=twigForks)there*=1.f-smoothstep(3.5f,6.5f,far);
    else if(k>=twigFew)there*=1.f-smoothstep(8.f,14.5f,far);
    // Nothing on the lens.
    there*=smoothstep(.45f,1.3f,far);
    if(f.look.w>0.f)there*=stageThere(f);
    if(there<=.004f)return;
    float3 A=leant(lean,card.axis);
    float4 h=chance(n*31u+k,51), g=chance(n*31u+k,52);
    float size=card.size, lift=birch ? -.30f : .16f;
    WoodShoot s={float3(0),A,anyAside(A,own*6.28f),size,.0011f+.0026f*size,.00085f};
    float mine=own;
    bool bud=false, catkin=false;
    if(k>0) {
        // The plane in which the spray spreads lies more or less level, as on every oak.
        float3 flat0=cross(A,float3(0,1,0));
        float3 wide=normalize(length(flat0)>.25f ? flat0+anyAside(A,own*40.f)*.35f : anyAside(A,own*40.f));
        uint first=k<twigFew ? k : k<twigForks ? 1u+(k-twigFew)/2u : 1u+(k-twigForks)%7u;
        float4 p=chance(n*31u+first,51), q=chance(n*31u+first,52);
        float t=.12f+.80f*(float(first)-.5f+.5f*(p.x-.5f))/7.f, side=first&1u ? 1.f : -1.f;
        float open=birch ? .42f+.25f*p.y : .72f+.42f*p.y;
        float3 out=normalize(wide*side+cross(A,wide)*(1.1f*(p.z-.5f)));
        WoodShoot a;
        a.root=onShoot(s,t,mine,lift);
        a.way=normalize(A*cos(open)+out*sin(open));
        a.side=normalize(cross(a.way,cross(a.way,A)+float3(.01f,0,.01f)));
        a.length=size*(.62f*(1.f-.72f*t))*(.65f+.6f*q.x);
        a.foot=mix(s.foot,s.end,t)*.80f;a.end=.0007f;
        s=a;mine=q.y;
        if(k>=twigFew) {
            uint second=k<twigForks ? (k-twigFew)%2u : 2u;
            float u=second==0u ? .36f+.18f*h.x : second==1u ? .66f+.16f*h.x : .30f+.55f*h.x;
            float turn=second==1u ? -1.f : 1.f;
            float bend=(birch ? .45f : .80f)+.3f*(h.y-.5f);
            WoodShoot b;
            b.root=onShoot(s,u,mine,lift);
            b.way=normalize(s.way*cos(bend)+(s.side*turn+cross(s.way,s.side)*(1.2f*(h.z-.5f)))*sin(bend));
            b.side=normalize(cross(b.way,s.way)+float3(.01f,.01f,0));
            b.length=s.length*(.50f-.26f*u)*(.7f+.7f*g.x);
            b.foot=mix(s.foot,s.end,u)*.8f;b.end=.00062f;
            if(k>=twigForks) {
                // Close by one sees the buds along a shoot, and on a birch the catkins that wait for March.
                bud=true;catkin=birch;
                b.root=onShoot(s,birch ? 1.f : u,mine,lift);
                b.length=.0001f;
                if(birch)b.way=normalize(float3(.5f*(h.x-.5f),-1.f,.5f*(h.y-.5f))+s.way*.35f);
            }
            s=b;mine=g.y;
        }
    }
    float swell=at.dress.y;
    float3 way=s.way;
    float t=twigRow[row];
    float3 p=onShoot(s,t,mine,lift);
    float before=row==0 ? 0.f : twigRow[max(row,1u)-1u], after=row<3 ? twigRow[row+1u] : 1.f;
    if(row<3 || k==0)way=normalize(onShoot(s,min(1.f,after),mine,lift)-onShoot(s,before,mine,lift)+s.way*1e-5f);
    float r=mix(s.foot,s.end,sqrt(t));
    // The bud at its end: a cone with a waist. Catkins are longer, and hang out full in spring.
    float budLong=(birch ? .0065f : .0072f)*(1.f+.9f*swell), budWide=(birch ? .0013f : .0021f)*(1.f+.7f*swell);
    if(catkin){budLong=.026f+.034f*swell;budWide=.0024f+.0012f*swell;}
    if(!catkin){float close=budSeen(far,at);budLong*=close;budWide=mix(min(r,budWide),budWide,close);}
    if(row==4){p+=way*(budLong*.42f);r=budWide;}
    if(row==5){p+=way*budLong;r=.0002f;}
    if(bud && row<3)r=.0008f;
    if(bud && catkin && row>=3)r=row==3 ? budWide*.8f : row==4 ? budWide : budWide*.35f;
    float along=row>=4 ? 1.f : t;
    float time=f.breeze.x/1.13f, gust=gustAt(time-.45f*weight.x,still-at.origin.xyz);
    float lever=saturate(length(p)/max(size,.05f));
    if(birch)p+=birchHang(weight,.55f*lever,f);
    else {
        float sway=lever*lever*size;
        p+=s.side*(sway*(.012f+.05f*gust)*sin(2.1f*time*(.8f+.5f*own)+own*31.f))+bearing*(sway*.05f*gust);
        // Snow weighs it down.
        p.y-=sway*.13f*seasonSnow(f);
    }
    p+=root;
    float3 toEye=f.eyeTime.xyz-p;
    float range=length(toEye);
    float3 V=toEye/max(range,1e-4f), side=cross(way,V);
    side/=max(length(side),.10f);
    // Those that stay far off stand for the others too.
    float stout=k<twigFew ? 1.f+.55f*smoothstep(8.f,18.f,far) : 1.f;
    r*=stout;
    float snow=seasonSnow(f)*(1.f-.55f*seasonThaw(f)), frost=seasonFrost(f)*(1.f-.8f*seasonThaw(f));
    // It lies along the top of a twig, highest where that is level, and the wind has taken it here and there.
    float level0=1.f-way.y*way.y, kept=smoothstep(.15f,.60f,fract(h.w*3.1f+.37f*float(row)+mine)+.10f*snow);
    float load=min(.0060f,.0004f+1.6f*r)*snow*level0*sqrt(level0)*kept*(birch ? .45f : 1.f)*(row==5 ? 0.f : 1.f);
    float upper=side.y>=0.f ? 1.f : -1.f;
    float3 raise=float3(0,load,0)+side*(upper*load*.18f);
    float least=.00027f*range, wide=max(r,least);
    // How much of the ribbon the snow takes, as one sees it from here.
    float shownSnow=length(raise-V*dot(raise,V));
    // Grey-brown bark, purple-brown on a birch, paler where it is young, and buds of their own colour.
    float3 base=mix(birch ? float3(.066f,.042f,.036f) : float3(.090f,.074f,.058f),birch ? float3(.105f,.062f,.050f) : float3(.140f,.110f,.080f),along*(.4f+.6f*mine));
    if(row>=4 && !catkin)base=mix(birch ? float3(.10f,.060f,.030f) : float3(.165f,.088f,.046f),float3(.19f,.21f,.060f),smoothstep(.35f,1.f,swell));
    if(catkin && row>=2)base=mix(float3(.115f,.080f,.045f),float3(.33f,.27f,.070f),smoothstep(.15f,.8f,swell));
    base*=1.f-.30f*f.weather.y;
    // Rime lines every twig.
    base=mix(base,float3(.62f,.67f,.71f),saturate(frost*(.10f+.16f*h.x)));
    // Snow is lit from above, and against the sun its rim glows.
    float back=pow(saturate(-dot(V,f.light.xyz)),3.f);
    float3 over=mix(f.ground.xyz,f.skylight.xyz,.80f)*.95f+lowSun(float3(0,1,0),f);
    // Less than a millimetre from side to side: one haze and one shade of the crown for both.
    const half4 air=half4(airAt(p,f));
    float3 where=inCrown(p-(on-still),at);
    float sun=crownBroad(where,f,sky)*mix(.35f,1.f,look.z);
    for(uint c=0;c<SIDES;c++,hand=-hand) {
        thread TwigPoint& o=out[c];
        float3 edge=side*(hand*wide);
        if(hand==upper)edge+=raise;
        o.at=float2(hand*upper,1.f-2.f*shownSnow/max(1e-6f,shownSnow+2.f*wide));
        if(shownSnow<1e-5f)o.at.y=2.f;
        const float3 at0=p+edge;
        o.there=half(there*saturate((r+.5f*shownSnow)/max(1e-6f,wide+.5f*shownSnow)));
        o.air=air;
        float3 L=f.light.xyz, N=normalize(V+side*(hand*.8f));
        float3 ambient=mix(f.ground.xyz,f.skylight.xyz,saturate(.52f+.48f*N.y))*.86f+lowSun(N,f);
        o.bark=half3(base*(ambient+f.sun.xyz*(sun*saturate(dot(N,L))*.92f)));
        o.snow=half3(snowWhite*(over+f.sun.xyz*(sun*(.62f*saturate(L.y+.25f)+.40f*back))));
        o.bark+=half3(f.sun.xyz*(back*sun*.20f*frost));
        float3 e=at0-f.eyeTime.xyz;
        o.clip=seen(onView(e,f),dot(e,f.look.xyz),f);
    }
}
vertex TwigPoint twigVertex(device const TwigCard* cards [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],uint i [[vertex_id]]) {
    TwigPoint o;
    twigCorners<1>(&o,i/(twigShoots*twigRows*2),i/(twigRows*2)%twigShoots,i/2%twigRows,i&1 ? 1.f : -1.f,cards,f,at,weights,sky);
    return o;
}
// The same in clusters. Each spray is asked for by itself, and sends its stout shoots, the forks and the finest ones as
// three lots, as far as they are there. They stay in the order of the list, for they are laid one over the other.
struct TwigLots { uint first; ushort place; uchar card[192], lot[192]; };
constant uint twigLot[4]={0,twigFew,twigForks,twigShoots};
[[object,max_total_threadgroups_per_mesh_grid(192)]]
void twigObject(object_data TwigLots& out [[payload]],mesh_grid_properties grid,device const TwigCard* cards [[buffer(0)]],
                constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const float4* weights [[buffer(4)]],
                device const uint2* tasks [[buffer(5)]],uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]] COUNTED) {
    const Task task(tasks[group]);
    constant Place& at=places[task.place];
    threadgroup uchar lots[64];
    uint mine=0;
    if(lane<task.many) {
        TwigCard card=cards[task.first+lane];
        float2 lean;
        float3 root=grown(float3(card.root)+at.origin.xyz,at.grow.x,f,lean)+bendOak(weights[task.first+lane],f.breeze);
        // With the bow, the snow and the sway of its longest shoot.
        float far=length(root-f.eyeTime.xyz), reach=1.35f*card.size+.12f;
        if(twigBare(unpack_unorm4x8_to_float(card.look).y,at)>0.f && far>.45f && root.y>=f.eyeTime.y-f.floor.x
           && inPicture(root,reach,f) && !behindPost(root,reach,postOf(at),f))mine=far<6.5f ? 3 : far<14.5f ? 2 : 1;
        if(mine>0)count_triangles(twigLot[mine]*(budSeen(far,at)>0.f ? 10 : 6));
    }
    lots[lane]=uchar(mine);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint before=0, all=0;
    for(uint k=0;k<64;k++){if(k<lane)before+=lots[k];all+=lots[k];}
    for(uint k=0;k<mine;k++){out.card[before+k]=uchar(lane);out.lot[before+k]=uchar(k);}
    if(lane==0){out.first=task.first;out.place=ushort(task.place);grid.set_threadgroups_per_grid(uint3(all,1,1));}
}
using TwigMesh=metal::mesh<TwigPoint,void,144,120,topology::triangle>;
// One thread to a row of a shoot.
[[mesh]] void twigMesh(TwigMesh out,object_data const TwigLots& in [[payload]],device const TwigCard* cards [[buffer(0)]],
                       constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const float4* weights [[buffer(4)]],
                       texture2d<float> sky [[texture(3)]],uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]]) {
    constant Place& at=places[in.place];
    uint n=in.first+in.card[group], lot=in.lot[group], from=twigLot[lot], shoots=twigLot[lot+1]-from;
    float2 lean;
    float3 root=grown(float3(cards[n].root)+at.origin.xyz,at.grow.x,f,lean)+bendOak(weights[n],f.breeze);
    uint rows=budSeen(length(root-f.eyeTime.xyz),at)>0.f ? twigRows : twigRows-2;
    if(lane==0)out.set_primitive_count(shoots*(rows-1)*2);
    if(lane>=shoots*rows)return;
    uint one=lane/rows, row=lane%rows, a=lane*2;
    TwigPoint two[2];
    twigCorners<2>(two,n,from+one,row,-1.f,cards,f,at,weights,sky);
    out.set_vertex(a,two[0]);
    out.set_vertex(a+1,two[1]);
    if(row+1<rows) {
        uint i=(one*(rows-1)+row)*6;
        uchar c[6]={uchar(a),uchar(a+1),uchar(a+2),uchar(a+2),uchar(a+1),uchar(a+3)};
        for(uint k=0;k<6;k++)out.set_index(i+k,c[k]);
    }
}
fragment half4 twigPixel(TwigPoint i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    // Bark below, snow above, with the soft line that a pixel makes between them.
    float line=max(fwidth(i.at.x),.02f);
    half white=half(smoothstep(-line,line,i.at.x-i.at.y));
    half3 c=mix(i.bark,i.snow,white);
    float3 lit=leafAir(float3(c),i.air,f);
    return half4(half3(finishLight(lit,f.ground.w)),i.there);
}

// It needs the sprays from here.
#include "Spring.h"
