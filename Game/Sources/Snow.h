// Winter on the wood: snow on limbs and in the furrows, rime, the slippery places of the rules, and what comes
// down through the air. Season.swift says how much there is of each. Snow has a height of its own: on a limb it is
// drawn up out of the wood, and a drift is a sheet of its own that lies on the bark.
#pragma once
#include "Dapple.h"
#include "Bark.h"
#include "Moss.h"
#include "Fur.h"
#include "Leaves.h"

// As the frame has them: wet, snow, frost, thaw.
#define seasonSnow(f) ((f).bark.y)
#define seasonFrost(f) ((f).bark.z)
#define seasonThaw(f) ((f).bark.w)

// Old snow gives back nearly all light, a little less of the red.
// Held a little under that, or it would burn out on a
// phone and lose its shape.
constant float3 snowWhite=float3(.655f,.69f,.725f);

// MARK: On limbs

// Slow humps along a limb, 0 to 1. Snow never lies evenly, and here and there some has slid off.
inline float snowHumps(float3 p) {
    float a=sin(p.x*7.1f+1.7f*sin(p.z*5.3f)+p.y*2.f), b=sin(p.z*8.7f+1.3f*sin(p.x*6.1f)-p.y*3.1f), c=sin(p.x*19.f+p.z*23.f+2.f*a);
    return saturate(.58f+.22f*a+.20f*b+.10f*c);
}
// How far a corner of a limb is lifted by the snow on it. The cap is as deep as the limb can carry, and it hangs over
// a little to both sides, which rounds its edge.
inline float3 snowLift(Vertex v,constant Frame& f) {
    float snow=seasonSnow(f);
    if(snow<=0.f || v.p.w<1.f || v.p.w>=2.f)return float3(0);
    float3 n=v.n.xyz;
    float top=smoothstep(-.05f,.60f,n.y);
    if(top<=0.f)return float3(0);
    float thick=fract(v.p.w)>.001f ? .13f : clamp(v.uv.z,.002f,.3f);
    // Close by the trunk the crown above keeps some of it off. In the fork itself it gathers.
    float deep=min(.060f,.62f*thick+.0025f)*snow*(.35f+.9f*snowHumps(v.p.xyz))*(1.f-.35f*seasonThaw(f));
    return (float3(0,.90f,0)+n*.75f)*(top*deep);
}

// Single crystals that throw the sun straight at the eye. `q` is metres on the snow and `pixel` the size of a pixel
// there. The crystals keep their places. Only the light on them comes and goes as the eye moves.
inline float snowSparkle(float2 q,float pixel,float3 N,float3 H) {
    // Further off no single one can be seen.
    if(pixel>=.0030f)return 0.f;
    float size=exp2(ceil(log2(max(pixel*1.6f,.0006f))));
    float2 c=floor(q/size), in=fract(q/size)-.5f;
    float3 h=fract(sin(float3(dot(c,float2(127.1f,311.7f)),dot(c,float2(269.5f,183.3f)),dot(c,float2(419.2f,371.9f)))+size*977.f)*43758.5453f);
    if(h.z<.80f)return 0.f;
    float3 facet=normalize(N+float3(h.x-.5f,fract(h.x*7.3f+h.y*3.1f)-.5f,h.y-.5f)*1.7f);
    float t=saturate(dot(facet,H)), t2=t*t, t8=t2*t2*t2*t2, t32=t8*t8*t8*t8;
    return t32*t32*t32*(1.f-smoothstep(.25f,.5f,length(in)))*smoothstep(.0030f,.0008f,pixel);
}
// MARK: On bark

// How deep a drift of the rules lies here: above 1 in the middle, 0 on the rim that Patch.cover has, and less outside.
// `lane` takes the place in that drift: metres to the side of its middle and up from it, and a number of its own.
inline float driftAt(float3 own,float pixel,uint line,constant Frame& f,thread float3& lane) {
    uint4 list=f.drifts[line==2 ? 1 : 0];
    float deep=-1.f, angle=9.f;
    for(uint k=0;k<4;k++) {
        uint d=list[k];
        if(d==0u)break;
        float tall=.3f+1.9f*float(d>>14&31u)/31.f, y=(own.y-float(d&16383u)*(200.f/16383.f))/tall;
        if(abs(y)>1.12f)continue;
        if(angle>8.f)angle=atan2(own.x,own.z);
        float x=angle-(float(d>>24)*(6.2831853f/255.f)-3.1415927f);
        x-=6.2831853f*round(x/6.2831853f);
        float wide=.5f+.6f*float(d>>19&31u)/31.f, here=1.f-sqrt(x*x/(wide*wide)+y*y);
        if(here>deep) {
            deep=here;
            lane=float3(x*length(own.xz),y*tall,fract(float(d&16383u)*.6180340f));
        }
    }
    return deep;
}
// How far paws have pressed the snow down here, how far they have cleared it, and how the wall of the hollow leans.
struct Trodden { float down, bare; float2 slope; };
// One round or long dent of a print, in millimetres, joined to those before it: how far outside of it `q` lies, and which
// way is out. Snow closes over the gap between two dents, so the nearest does not win by itself.
inline void dent(thread float3& all,float2 q,float2 from,float2 to,float r) {
    float2 way=to-from, d=q-from-way*saturate(dot(q-from,way)/max(dot(way,way),1e-3f));
    float far=length(d), out=far-r, h=saturate(.5f+.5f*(all.x-out)/2.2f);
    all=float3(mix(all.x,out,h)-1.1f*h*(1.f-h),mix(all.yz,d/max(far,1e-3f),h));
}
// The foot of a red squirrel. In front four toes, the outer two turned aside, three pads and two at the heel: 34 by 24 mm.
// Behind five, of which the middle three lie side by side, four pads and a long sole: 47 by 29 mm. A claw pricks the
// snow ahead of each toe.
inline float3 pawPrint(float2 q,bool hind) {
    float3 d=float3(99.f,0,1);
    float2 m=float2(abs(q.x),q.y);
    if(hind) {
        dent(d,m,float2(5.4f,14.f),float2(5.9f,19.5f),2.3f);
        dent(d,m,float2(0.f,15.f),float2(0.f,21.f),2.3f);
        dent(d,m,float2(10.5f,7.f),float2(13.6f,11.5f),2.2f);
        dent(d,m,float2(3.2f,6.4f),float2(3.2f,6.6f),3.5f);
        dent(d,m,float2(8.3f,2.2f),float2(8.6f,2.6f),3.3f);
        dent(d,m,float2(2.f,0.f),float2(1.2f,-15.f),5.6f);
        dent(d,m,float2(6.5f,24.6f),float2(6.6f,25.2f),.75f);
        dent(d,m,float2(0.f,26.4f),float2(0.f,27.f),.75f);
        dent(d,m,float2(16.6f,14.8f),float2(17.f,15.3f),.75f);
    } else {
        dent(d,m,float2(3.4f,10.5f),float2(4.3f,14.8f),2.2f);
        dent(d,m,float2(8.6f,5.f),float2(11.6f,8.f),2.1f);
        dent(d,m,float2(0.f,3.f),float2(0.f,3.2f),3.4f);
        dent(d,m,float2(5.6f,-.4f),float2(5.7f,-.6f),3.1f);
        dent(d,m,float2(3.4f,-9.6f),float2(3.5f,-10.f),2.9f);
        dent(d,m,float2(5.2f,19.4f),float2(5.3f,20.f),.75f);
        dent(d,m,float2(14.4f,10.8f),float2(14.8f,11.2f),.75f);
    }
    if(q.x<0.f)d.y=-d.y;
    return d;
}
// One foot lies nearest to a place, and only that one is worked out. With the shape in the loop over all prints every
// pixel of bark carried it two dozen times, and the start screen took ten times as long without a flake of snow.
struct Step { float2 q; float far, torn, slid; bool hind; };
inline void nearer(thread Step& s,float2 q,bool hind,float torn=0.f,float slid=0.f) {
    float far=dot(q,q);
    if(far<s.far)s={q,far,torn,slid,hind};
}
// The prints of this run, in millimetres from the nearest one. SnowMarks in Winter.swift packs them.
inline void ownSteps(thread Step& s,float3 own,constant Frame& f) {
    float angle=atan2(own.x,own.z), r=length(own.xz);
    for(uint k=0;k<24;k++) {
        uint2 d=k&1u ? f.prints[k/2].zw : f.prints[k/2].xy;
        if(d.y==0u)break;
        float torn=float(d.y>>16&255u)*.01f, y=fract(own.y/32.f)*32.f-float(d.x&65535u)*(32.f/65535.f);
        y-=32.f*round(y/32.f);
        float x=angle-(float(d.x>>16)*(6.2831853f/65535.f)-3.1415927f);
        x=(x-6.2831853f*round(x/6.2831853f))*r;
        // The claws drag down from where they struck. Each foot points a little outward, and snow gives way, so a
        // print is somewhat wider than the foot.
        float slid=clamp(-y,0.f,torn), side=d.y>>24&1u ? -.17f : .17f;
        float2 q=float2(x,y+slid);
        nearer(s,(q*.98f+float2(-q.y,q.x)*side)*880.f,(d.y>>24&2u)!=0u,torn,slid);
    }
}
// Somebody was here before. Up every drift leads the trail of another squirrel, in bounds of four prints: the hind feet
// side by side and ahead, the hands behind them and closer together. The fresh snow has softened it.
inline bool oldSteps(thread Step& s,float3 lane) {
    float step=.36f+.10f*lane.z, up=lane.y+lane.z*step, n=floor(up/step);
    // It wanders a little and no two bounds are the same.
    float own=fract(sin(n*12.9898f+lane.z*78.233f)*43758.547f), aside=.10f*sin(n*.9f+lane.z*30.f)+.05f*(lane.z-.5f);
    float2 q=float2(lane.x-aside,(fract(up/step)-.5f)*step-.02f*(own-.5f))*1000.f;
    float turn=.16f*(own-.5f), side=q.x<0.f ? -1.f : 1.f, before=s.far;
    q=float2(q.x-q.y*turn,q.y+q.x*turn);
    float2 h=q-float2(30.f*side,28.f);
    nearer(s,float2(h.x*.985f-h.y*.17f*side,h.y*.985f+h.x*.17f*side)*.86f,true);
    nearer(s,(q-float2(13.f*side,side>0.f ? -34.f-9.f*own : -46.f+9.f*own))*.86f,false);
    return s.far<before;
}
inline Trodden troddenAt(float3 own,float3 lane,bool fresh,bool older,float grit,constant Frame& f) {
    Trodden t={0.f,0.f,float2(0)};
    Step s={float2(0),1600.f,0.f,0.f,false};
    if(fresh && abs(own.y-f.eyeTime.y)<3.4f)ownSteps(s,own,f);
    bool old=older && oldSteps(s,lane);
    if(s.far>=1600.f)return t;
    float3 e=pawPrint(s.q,s.hind);
    // It does not take a clean stamp: the rim crumbles in, and more snow has fallen into an old one.
    float off=e.x+(old ? 3.4f : 2.6f)*grit, gone=1.f-.45f*s.slid/max(s.torn,.01f), soft=old ? .62f : 1.f;
    float in=(1.f-smoothstep(old ? -3.4f : -2.6f,old ? 2.4f : 1.5f,off))*gone;
    // The wall stands steep and a low ridge of pushed snow runs round it.
    float steep=1.35f*soft*exp(-.30f*soft*(off+.4f)*(off+.4f))-.30f*soft*smoothstep(1.5f,3.f,off)*(1.f-smoothstep(3.f,8.f,off));
    t.slope=-e.yz*(steep*gone);
    t.down=old ? .85f*in : in;
    t.bare=old ? .14f*in : (1.f-smoothstep(-2.5f,0.f,off))*(.20f+3.5f*min(s.torn,.2f));
    return t;
}
// Snow and rime on bark. It comes after the bark and after the wet, and before the light. `line` says which tree.
inline void snowOnBark(thread Surface& s,Raster i,Spot at,constant Frame& f,texture2d<float> detail,float direct,uint line) {
    float snow=seasonSnow(f), frost=seasonFrost(f), thaw=seasonThaw(f);
    if(snow+frost<=0.f)return;
    bool trunk=i.kind<.5f;
    float3 G=normalize(i.normal.xyz), own=at.own;
    if(trunk)G=upright(float2(i.lean),G);
    float2 q=trunk ? float2(i.uv.x*1.885f,own.y) : own.xz+own.y*float2(.31f,.17f);
    float2 qx=trunk ? float2(at.tx.x*1.885f,at.dx.y) : at.dx.xz+at.dx.y*float2(.31f,.17f);
    float2 qy=trunk ? float2(at.ty.x*1.885f,at.dy.y) : at.dy.xz+at.dy.y*float2(.31f,.17f);
    float pixel=max(length(qx),length(qy));
    float4 fine=detail.sample(soft,q*5.3f,gradient2d(qx*5.3f,qy*5.3f));
    float4 wide=detail.sample(soft,q*.9f+.3f,gradient2d(qx*.9f,qy*.9f));
    float grit=fine.z-.5f, broad=wide.z-.5f;
    // The wind has driven it against one side of every trunk.
    float2 out=normalize(own.xz+float2(1e-5f,0));
    float weather=smoothstep(-.25f,.85f,-dot(out,f.blowing.xy));
    float slope=s.normal.y, sunk=1.f-saturate(s.ao);
    float cover=0.f, body=0.f, lies=-1.f, drift=0.f, trough=1.f;
    float3 heap=0.f;
    Trodden trod={0.f,0.f,float2(0)};
    if(snow>0.f) {
        if(trunk) {
            // It holds on every ledge that looks up and fills the furrows, first on the weather side.
            float humps=.5f+.5f*sin(q.x*3.33f+1.3f*q.y+2.f*sin(.9f*q.y+q.x*3.33f));
            float ledge=smoothstep(.10f,.62f,slope), furrow=smoothstep(.25f,.75f,sunk);
            lies=(.30f+.70f*weather)*ledge*1.15f+weather*(.55f*furrow+.62f*humps*humps*weather-.12f)+.45f*grit+.5f*broad;
            lies-=1.16f-.72f*snow;
            float3 lane=0.f;
            float deep=driftAt(own,pixel,line,f,lane);
            if(deep>-.12f) {
                // Long low ridges lie across the wind, steep on the side it blows to. They run into each other.
                float bend=.62f*sin(q.x*6.66f+1.7f*q.y)+.30f*sin(q.x*16.65f-5.1f*q.y+1.f)+.32f*broad;
                float run=q.y*8.5f+bend, w=fract(run), rise=smoothstep(0.f,.70f,w)*(1.f-smoothstep(.70f,1.f,w));
                float up=w<.70f ? 1.f : -1.7f, there=smoothstep(.0006f,.0001f,pixel*.12f);
                float bent=.62f*6.66f*cos(q.x*6.66f+1.7f*q.y)+.30f*16.65f*cos(q.x*16.65f-5.1f*q.y+1.f);
                float slant=up*rise*(1.f-rise)*4.f*(.24f+.16f*saturate(.5f+broad));
                // The furrows are full before the first plate is under. Towards the rim only they are, then single flecks.
                float level=2.9f*deep-.30f+.17f*(rise-.45f)+(1.05f-.8f*saturate(deep*1.6f))*(furrow-.42f)+.55f*ledge+1.05f*broad+.42f*grit;
                // Pieces have broken out and left clean edges.
                float gone=smoothstep(.16f,.21f,broad+.25f*(rise-.5f)-.10f*saturate(deep*2.f));
                level-=gone*1.1f*(1.f-.5f*saturate(deep*1.5f));
                level-=1.5f*(1.f-snow);
                drift=smoothstep(-.12f,.10f,deep);
                trough=rise;
                heap=float3(0,-slant*there,0)+float3(out.y,0,-out.x)*(-slant*bent*.10f*there);
                lies=max(lies,level);
            }
            if(lies>-.2f && pixel<.006f) {
                trod=troddenAt(own,lane,line<2 && pixel<.004f,deep>.03f,grit,f);
                lies-=trod.bare*(.35f+.9f*lies);
            }
        } else {
            // On a limb it starts along the crest and comes down both flanks as it deepens.
            float steep=G.y+.32f*(slope-G.y);
            lies=(steep-mix(1.05f,.40f,sqrt(snow)))*1.5f+.34f*grit+.40f*broad+.25f*weather*max(0.f,G.y+.2f);
        }
        float edge=.09f+smoothstep(.0006f,.006f,pixel)*.16f;
        if(drift>0.f)edge=mix(edge,.045f+smoothstep(.0008f,.008f,pixel)*.20f,drift);
        cover=smoothstep(-edge,edge,lies);
        body=smoothstep(0.f,.35f,lies);
    }
    float spark=direct>0.f ? snowSparkle(q,pixel,s.normal,normalize(at.view+f.light.xyz)) : 0.f;
    float3 sunny=f.sun.xyz*(direct*spark);
    if(frost>0.f && cover<1.f) {
        // Rime grows on edges and crumbs that stand free, and hardly in the furrows.
        float free=smoothstep(.45f,.95f,s.ao)*(.35f+.65f*saturate(.6f+.6f*slope));
        float rime=frost*free*smoothstep(-.10f,.22f,grit+.35f*broad+.12f*weather)*(1.f-.8f*thaw);
        s.base=mix(s.base,max(s.base,float3(.52f,.57f,.62f)),.40f*rime);
        s.rough=mix(s.rough,.75f,rime);
        s.glow+=sunny*(rime*2.2f);
    }
    // Beside a thick edge the bark lies in its shade.
    if(drift>0.f)s.ao*=1.f-.45f*drift*smoothstep(-.32f,-.02f,lies);
    if(cover<=0.f)return;
    // Soft and rounded: the plates under it only show where it is thin.
    float3 crust=normalize(G+(s.normal-G)*mix(.45f,.08f-.06f*drift,body)+float3(fine.x-.5f,0,fine.y-.5f)*.34f+float3(wide.x-.5f,0,wide.y-.5f)*mix(.48f,.12f,drift*body));
    if(drift>0.f || trod.down>0.f) {
        float3 T=float3(out.y,0,-out.x), up=float3(0,1,0);
        float3 lumps=(T*(fine.x-.5f)+up*(fine.y-.5f))*.60f+(T*(wide.x-.5f)+up*(wide.y-.5f))*mix(2.4f,.22f,smoothstep(.0f,.6f,lies));
        float3 driven=G+(s.normal-G)*mix(.75f,.03f,smoothstep(0.f,1.1f,lies))+lumps+heap;
        crust=normalize(mix(crust,driven,max(drift,trod.down)));
        crust=normalize(crust+T*trod.slope.x+up*trod.slope.y);
    }
    float3 white=snowWhite*(.96f+.08f*grit)*mix(float3(1),float3(.80f,.86f,.90f),.6f*thaw);
    // In full sun a film would give up its last tones. This keeps them.
    white*=1.f-.26f*direct;
    // The troughs between the ridges, the hollows of the crust and what lies thin over a furrow are deeper in shade.
    if(drift>0.f)white*=mix(1.f,saturate(.80f+.20f*trough+.04f*broad+.10f*grit),drift);
    // Pressed snow is denser and bluer, and the bottom of a print sees less of the sky.
    white*=mix(float3(1),float3(.80f,.86f,.94f),trod.down);
    // Its edge is thin, and there the bark shines through and the light comes round.
    s.base=mix(s.base,white,cover*mix(.80f,1.f,body));
    s.normal=normalize(mix(s.normal,crust,cover));
    s.ao=mix(s.ao,mix(.80f,1.f,body)*(1.f-.40f*trod.down)*i.normal.w,cover);
    s.rough=mix(s.rough,mix(.88f,.45f,.6f*thaw),cover);
    s.furrow=mix(s.furrow,1.f,cover);
    s.transmission=mix(s.transmission,.20f*(1.f-.4f*body),cover);
    // Moss and lichen under it are out of sight, and so is their bloom.
    s.fuzz*=1.f-cover;
    s.glow*=1.f-cover;
    s.glow+=sunny*(cover*3.5f*(1.f-thaw));
}

// Ivy and ferns hold a little snow in the cup of each blade, and rime along the veins and the rim.
inline void snowOnFrond(thread Tissue& t,float3 N,float3 V,float3 blade,float own,float vein,float along,constant Frame& f) {
    // The green of summer goes dull in the cold.
    float snow=seasonSnow(f), frost=seasonFrost(f)*(1.f-.8f*seasonThaw(f)), dull=1.f-f.trees.x;
    t.top=mix(t.top,float3(dot(t.top,float3(.3f,.6f,.1f)))*float3(.80f,.86f,.50f),.60f*dull);
    t.through*=1.f-.6f*dull;
    if(snow+frost<=0.f)return;
    float3 G=normalize(blade);
    // Only the side that looks up has any, and one sees it from that side alone.
    float up=saturate(G.y*(dot(G,V)<0.f ? -1.f : 1.f));
    float lies=smoothstep(-.10f,.12f,up*1.2f+.30f*N.y+.35f*own-.25f*vein-.20f*abs(along-.5f)-(1.32f-.72f*snow));
    float rime=frost*(.25f+.55f*vein)*(.4f+.6f*up)*(1.f-lies);
    t.top=mix(mix(t.top,float3(.58f,.63f,.67f),.6f*rime),snowWhite,.94f*lies);
    t.through*=1.f-.8f*lies;
    t.rough=mix(t.rough,.85f,max(lies,rime));
}

// MARK: The slippery places

// A sheet that lies on the bark of any tree: at.spin is its angle, height and half its size, at.tone how much of it
// is there, a number of its own, and the foot and the rows of the grid of radii in buffer 4. at.part says which kind
// it is, which tree, and how many corners the sheet has across and along. Season.swift has the shape.
struct SheetPoint {
    float4 clip [[position]];
    float3 world, own;
    half3 normal, across;
    // Metres on the bark, and -1 to 1 over the patch.
    float2 at, chart;
    half4 air;
    half2 lit;
    float shown [[flat]], salt [[flat]];
};
inline float barkRadius(float angle,float height,float2 grid,constant Frame& f,device const float* radii) {
    constexpr float tau=6.28318530718f;
    float x=fract(angle/tau+.5f)*f.grid.x, y=clamp((height-grid.x)*f.grid.w,0.f,grid.y-.001f);
    uint stride=uint(f.grid.x)+1, k=uint(y)*stride+uint(x);
    float a=radii[k], b=radii[k+1], c=radii[k+stride], d=radii[k+stride+1];
    float step=tau/f.grid.x, v=fract(y), left=sin(fract(x)*step), right=sin((1.f-fract(x))*step);
    return right*b*(1-v)>=left*c*v ? sin(step)*mix(a,c,v)*b/(left*a+right*b) : sin(step)*mix(b,d,v)*c/(left*c+right*d);
}
// `cover` in Season.swift.
inline float patchCover(float2 chart) {return 1.f-smoothstep(.72f,1.f,length(chart));}
constant uint patchSeep=1;
// How far the sheet stands off the bark. It dips under at its rim, so the plates cut its outline.
inline float sheetRise(uint kind,float2 chart,float2 at,float shown,float salt) {
    float dome=saturate(1.f-dot(chart,chart));
    if(kind==patchSeep)return .0022f;
    float humps=.5f+.25f*sin(at.x*17.f+salt+1.3f*sin(at.y*7.f))+.25f*sin(at.y*13.f-at.x*6.f+salt*3.f);
    return -.004f+.015f*smoothstep(0.f,.45f,dome)*(.55f+.6f*humps);
}
inline float3 sheetPlace(uint kind,float2 c,constant Frame& f,constant Place& at,device const float* radii) {
    float angle=at.spin.x+c.x*at.spin.z, y=at.spin.y+c.y*at.spin.w;
    float3 R=float3(sin(angle),0,cos(angle)), p=R*barkRadius(angle,y,at.tone.zw,f,radii)+float3(0,y,0);
    float rise=sheetRise(kind,c,float2(c.x*at.spin.z*.3f,c.y*at.spin.w),at.tone.x,at.tone.y);
    // A paw presses it down.
    if(kind!=patchSeep && rise>0.f)rise*=1.f-.85f*loadAt(p+at.origin.xyz,f);
    return p+R*rise;
}
inline SheetPoint sheetPoint(uint i,constant Frame& f,constant Place& at,device const float* radii,texture2d<float> sky) {
    uint wide=at.part.z, high=at.part.w, kind=at.part.x;
    float2 chart=float2(float(i%wide)/float(wide-1),float(i/wide)/float(high-1))*2.f-1.f;
    // Closer to round than the square it starts from, which wastes no corners outside the patch.
    float most=max(abs(chart.x),abs(chart.y));
    chart*=most>0.f ? mix(1.f,most/length(chart),.85f) : 1.f;
    chart*=1.03f;
    float3 foot=at.origin.xyz;
    float3 p=sheetPlace(kind,chart,f,at,radii);
    constexpr float step=.02f;
    float3 u=sheetPlace(kind,chart+float2(step,0),f,at,radii)-sheetPlace(kind,chart-float2(step,0),f,at,radii), v=sheetPlace(kind,chart+float2(0,step),f,at,radii)-sheetPlace(kind,chart-float2(0,step),f,at,radii);
    SheetPoint o;
    o.own=inCrown(p+foot,at);
    // The rules have it on a straight trunk, the wood on a bent one.
    float2 lean;
    o.world=grown(p+foot,at.grow.x,f,lean);
    o.normal=half3(leant(lean,normalize(cross(u,v))));
    o.across=half3(leant(lean,normalize(u)));
    o.at=float2(chart.x*at.spin.z*.3f,chart.y*at.spin.w)+at.tone.y*float2(.37f,.61f);
    o.chart=chart;
    o.air=half4(airAt(o.world,f));
    o.lit=half2(half(crownBroad(o.own,f,sky)),0);
    o.shown=at.tone.x;
    o.salt=at.tone.y;
    float3 d=o.world-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=seen(onView(d,f),z,f);
    // A little nearer than the bark, more so far off, where the grid of the trunk is coarser than this one.
    o.clip.z-=.00010f+.00006f*z;
    return o;
}
vertex SheetPoint sheetVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              device const float* radii [[buffer(4)]],texture2d<float> sky [[texture(3)]],uint i [[vertex_id]]) {
    return sheetPoint(i,f,at,radii,sky);
}
// The light on whatever lies on the bark there.
inline float3 sheetLight(float3 base,float3 N,float3 face,float ao,float rough,float through,float direct,float3 V,constant Frame& f) {
    float3 L=f.light.xyz, H=normalize(L+V);
    float NoL=saturate(dot(N,L)), NoV=max(.05f,saturate(dot(N,V))), NoH=saturate(dot(N,H));
    float a=rough*rough, a2=a*a, d=a2/(3.14159f*pow(NoH*NoH*(a2-1.f)+1.f,2.f)), k=(rough+1.f)*(rough+1.f)*.125f;
    float spec=d*(.03f+.97f*pow(1.f-saturate(dot(H,V)),5.f))/(4.f*mix(NoV,1.f,k)*mix(NoL,1.f,k));
    float3 ambient=mix(f.ground.xyz,f.skylight.xyz,saturate(.55f+.5f*N.y));
    ambient=ambient*float3(1.f,.95f,.90f)+f.sun.xyz*(.032f*(.5f+.68f*saturate(.5f+.5f*dot(N,L))))+lowSun(N,f);
    ambient*=mix(.62f,1.f,saturate(.6f+.4f*face.y))*ao;
    // Light runs on inside what lets it through, round the edge of its own shade.
    float wrap=mix(NoL,saturate((dot(N,L)+.35f)/1.35f),through);
    return base*ambient+f.sun.xyz*direct*(base*wrap+spec*NoL)*mix(1.f,ao,.6f);
}
inline half4 sheetDone(float3 c,float cover,half4 air,constant Frame& f,float3 glow=0.f) {
    if(f.skylight.w>0.f)c=moonlit(c,.5f,f);
    c+=glow;
    c=c*float(air.w)+float3(air.rgb);
    return half4(half3(finishLight(c,f.ground.w)),half(cover));
}
inline float sheetSun(SheetPoint i,float3 N,constant Frame& f,texture3d<float> field,depth2d<float> shadows) {
    float direct=saturate((float(i.lit.x)*crownField(i.own,f,field)-.08f)*1.087f);
    return direct>0.f ? direct*visibility(i.world+N*.004f,f,shadows) : 0.f;
}
// A cushion of moss.
fragment half4 sheetPixel(SheetPoint i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                          texture2d<float> tufts [[texture(15)]],texture2d<float> crust [[texture(HIGH(35))]],
                          depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    float3 G=normalize(float3(i.normal)), T=normalize(float3(i.across)), B=cross(G,T), V=normalize(f.eyeTime.xyz-i.world);
    float cover=patchCover(i.chart), pixel=max(length(dfdx(i.at)),length(dfdy(i.at)));
    float there, soften=max(.05f,pixel*6.f);
    float3 c, glow=0.f;
    {
        float2 q=i.at*float2(3.3f,3.3f);
        float4 tuft=tufts.sample(tile,q), wide=crust.sample(tile,i.at*.8f+.2f);
        there=smoothstep(-soften,soften,cover-.42f+.55f*(tuft.z-.5f)+.45f*(wide.z-.5f));
        if(there<=0.f){discard_fragment();return half4(0);}
        float2 lean=(tuft.xy*2.f-1.f)*.85f;
        float3 N=normalize(G+T*lean.x+B*lean.y);
        float3 green=mix(float3(.030f,.052f,.013f),float3(.050f,.066f,.020f),wide.z);
        green*=(.30f+1.45f*smoothstep(.12f,.88f,tuft.z));
        // Wet, it is deeper and every tip holds a drop. In frost the tips are white.
        float wet=f.bark.x, frost=seasonFrost(f), tip=smoothstep(.45f,.85f,tuft.z);
        green*=1.f-.35f*wet;
        green=mix(green,float3(.58f,.63f,.66f),.62f*frost*tip);
        float snow=seasonSnow(f)*smoothstep(.38f,.70f,.5f*saturate(N.y+.35f)+.5f*wide.z+.25f*(tuft.z-.5f)+.25f*(seasonSnow(f)-.6f));
        green=mix(green,snowWhite,.9f*snow);
        float direct=sheetSun(i,G,f,field,shadows);
        c=sheetLight(green,normalize(mix(N,G,.6f*snow)),G,mix(.50f,1.f,smoothstep(.05f,.6f,tuft.z)),mix(.95f,.38f,wet*tip),.6f,direct,V,f);
        c+=f.skylight.xyz*(wet*tip*.10f*pow(1.f-saturate(dot(N,V)),2.f));
        c+=f.sun.xyz*(direct*2.f*frost*tip*snowSparkle(i.at,pixel,N,normalize(V+f.light.xyz)));
        glow=fireLight(i.world,N,V,green,mix(.95f,.38f,wet*tip),f);
    }
    return sheetDone(c,f.feedback.w<0 ? there : 1.f,i.air,f,glow);
}
// Water that runs down the bark, and the clear ice that it freezes to. One sees the bark through both.
fragment half4 seepPixel(SheetPoint i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> crust [[texture(HIGH(35))]],
                         texture2d<float> crown [[texture(3)]],
                         depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    float3 G=normalize(float3(i.normal)), T=normalize(float3(i.across)), B=cross(G,T), V=normalize(f.eyeTime.xyz-i.world);
    float wet=f.bark.x, frost=seasonFrost(f), cover=patchCover(i.chart);
    // It runs in strands. Ice is lumpy and its strands have grown together.
    float2 run=float2(i.at.x*2.6f+.05f*sin(i.at.y*5.f+i.salt),i.at.y*.42f);
    float4 a=crust.sample(tile,run+float2(0,wet>frost ? f.eyeTime.w*.035f : 0.f)), b=crust.sample(tile,i.at*float2(1.1f,.35f)+.61f);
    float ice=frost/max(.001f,frost+wet*(1.f-frost)), shown=max(wet,frost);
    float strands=1.1f*cover-.50f+.55f*(a.z-.5f)+.60f*(b.z-.5f)+.22f*ice;
    float there=smoothstep(-.02f,.22f,strands-(1.f-shown)*.7f);
    if(there<=0.f){discard_fragment();return half4(0);}
    float2 lean=(a.xy*2.f-1.f)*mix(.55f,.40f,ice)+(b.xy*2.f-1.f)*float2(.6f,.25f);
    float3 N=normalize(G+T*lean.x+B*lean.y), R=reflect(-V,N), H=normalize(V+f.light.xyz);
    float direct=sheetSun(i,G,f,field,shadows);
    float NoV=saturate(dot(N,V)), fresnel=.035f+.965f*pow(1.f-NoV,5.f);
    // What is really overhead: twigs or leaves, and the bright gaps between them.
    float gaps=crown.sample(soft,panorama(R),level(3.f)).b;
    float open=mix(mix(.12f,1.8f,smoothstep(.22f,.80f,gaps)),1.05f,.75f*(1.f-f.trees.x));
    float3 mirrored=f.skylight.xyz*open*saturate(.75f*R.y+.42f);
    float NoH=saturate(dot(N,H)), a2=mix(.0040f,.0012f,ice);
    float spot=a2/(3.14159f*pow(NoH*NoH*(a2-1.f)+1.f,2.f))*.035f;
    float3 light=mirrored*(fresnel*2.2f+.10f)+f.sun.xyz*(direct*min(spot,14.f)*saturate(dot(N,f.light.xyz)*2.f));
    // Air is shut in where the ice is thick, in milky threads.
    float milk=ice*smoothstep(.55f,.85f,b.z+.35f*(a.z-.5f))*.34f;
    float3 pale=float3(.50f,.56f,.60f)*(mix(f.ground.xyz,f.skylight.xyz,.6f)*.8f+f.sun.xyz*direct*.35f*saturate(.3f+dot(G,f.light.xyz)));
    // Bark under water is darker. That is what the rest of the cover does.
    float dark=mix(.38f,.32f,ice);
    float alpha=saturate(there*(dark+milk+fresnel*.5f));
    float3 c=(light*there+pale*(milk*there))/max(alpha,.02f);
    // Water and ice mirror a fire: a wide glint over what little they scatter.
    half4 o=sheetDone(c,alpha,i.air,f,fireLight(i.world,N,V,.06f,mix(.16f,.10f,ice),f)*2.f);
    return o;
}

// Leaves of last autumn that the wet has glued to the bark, each a little curled at its rim.
struct StuckLeaf {
    float4 clip [[position]];
    float3 world, own;
    half3 normal, across;
    float2 uv;
    half4 air;
    half2 look;
};
constant uint stuckSide=4;
vertex StuckLeaf stuckVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],device const float* radii [[buffer(4)]],
                             texture2d<float> sky [[texture(3)]],uint i [[vertex_id]],uint n [[instance_id]]) {
    StuckLeaf o={};
    o.clip=float4(0,0,-1,1);
    float4 h=chance(n+uint(at.tone.y*911.f),41), k=chance(n+uint(at.tone.y*911.f),42);
    // The first ones to come are the last to go.
    float there=smoothstep(0.f,.22f,at.tone.x*1.22f-k.x);
    if(there<=0.f)return o;
    float reach=sqrt(h.x)*.88f, way=h.y*6.2831853f;
    float2 c=float2(cos(way),sin(way))*reach;
    float size=(.075f+.050f*h.z)*there, turn=h.w*6.2831853f, s=sin(turn), co=cos(turn);
    float2 q=float2(i%stuckSide,i/stuckSide)/float(stuckSide-1), m=(q-.5f)*float2(.75f,1.f)*size;
    float2 on=float2(m.x*co-m.y*s,m.x*s+m.y*co);
    float angle=at.spin.x+c.x*at.spin.z+on.x/.3f, y=at.spin.y+c.y*at.spin.w+on.y;
    float r=barkRadius(angle,y,at.tone.zw,f,radii);
    float3 R=float3(sin(angle),0,cos(angle)), T=float3(R.z,0,-R.x);
    // Its rim has let go here and there.
    float rim=dot(q-.5f,q-.5f)*4.f, curl=rim*(.003f+.010f*k.y*k.y)*(1.f+.5f*sin(way*3.f+q.x*4.f));
    float3 p=R*(r+.0020f+.0016f*float(n%5u)+curl)+float3(0,y,0);
    o.own=inCrown(p+at.origin.xyz,at);
    float2 lean;
    p=grown(p+at.origin.xyz,at.grow.x,f,lean);
    o.world=p;
    float2 tip=(q-.5f)*(.10f+.5f*k.y);
    o.normal=half3(leant(lean,normalize(R-T*(tip.x*co-tip.y*s)-float3(0,1,0)*(tip.x*s+tip.y*co))));
    o.across=half3(leant(lean,normalize(T*co+float3(0,1,0)*s)));
    uint cell=24+uint(k.z*23.99f);
    o.uv=(float2(cell%8,cell/8)+float2(q.x,1.f-q.y))/float2(8,6);
    o.air=half4(airAt(p,f));
    o.look=half2(half(crownBroad(o.own,f,sky)),half(k.w));
    float3 d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    o.clip.z-=.0001f;
    return o;
}
fragment half4 stuckPixel(StuckLeaf i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> scan [[texture(10)]],
                          texture2d<float> relief [[texture(11)]],
                          depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    float4 c0=scan.sample(leafSampler,i.uv);
    float cut=.46f, cover=1.f;
    if(f.feedback.w<0)cover=saturate((c0.a-cut)/max(length(float2(dfdx(c0.a),dfdy(c0.a))),.02f)+.5f);
    else if(c0.a<cut)discard_fragment();
    if(cover<=0.f)discard_fragment();
    float4 r=relief.sample(leafSampler,i.uv);
    float3 G=normalize(float3(i.normal)), T=normalize(float3(i.across)), V=normalize(f.eyeTime.xyz-i.world);
    float2 b=r.xy*2.f-1.f;
    float3 N=normalize(G+T*(b.x*.8f)+cross(G,T)*(b.y*.8f));
    float wet=f.bark.x, frost=seasonFrost(f), own=i.look.y;
    float3 base=c0.rgb*mix(float3(.46f,.36f,.27f),float3(.62f,.52f,.36f),own)*(1.f-.42f*wet)*(1.f-.3f*r.z);
    base=mix(base,float3(.55f,.60f,.64f),.5f*frost*smoothstep(.25f,.0f,r.w));
    float direct=saturate((float(i.look.x)*crownField(i.own,f,field)-.08f)*1.087f)*visibility(i.world+G*.003f,f,shadows);
    float3 c=sheetLight(base,N,G,.85f,mix(.62f,.22f,wet),.2f,direct,V,f);
    float3 R=reflect(-V,N);
    c+=f.skylight.xyz*(wet*(.05f+.7f*pow(1.f-saturate(dot(N,V)),5.f))*saturate(.6f*R.y+.5f));
    return sheetDone(c,cover,i.air,f,fireLeaf(i.world,N,base,base*.5f,f));
}

// MARK: Icicles

struct IcePoint { float4 clip [[position]]; float2 at; half4 air; half3 light; half3 spark; };
// Where one hangs, how long it can get, and how it goes with its limb.
struct IceSeat { packed_float3 root; float length; float4 weight; };
constant uint iceSteps=6;
vertex IcePoint iceVertex(device const IceSeat* seats [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                          uint i [[vertex_id]],uint n [[instance_id]]) {
    IcePoint o={};
    o.clip=float4(0,0,-1,1);
    IceSeat seat=seats[n];
    // It takes a night of frost on melting snow. In the thaw it drips and gets shorter.
    // By then the frost is over, so the thaw keeps them as long as there is snow to feed them.
    float cold=saturate(1.35f*min(1.f,seasonSnow(f)*1.6f)*max(seasonFrost(f)*(.75f+.5f*seasonThaw(f)),smoothstep(0.f,.3f,seasonThaw(f))));
    float long0=seat.length*cold;
    if(long0<.012f)return o;
    float2 lean;
    float3 root=grown(float3(seat.root)+at.origin.xyz,at.grow.x,f,lean)+bendOak(seat.weight,f.breeze), d=root-f.eyeTime.xyz;
    float far=length(d), t=float(i/2)/float(iceSteps-1), x=i&1 ? 1.f : -1.f;
    if(far>26.f || far<1.6f)return o;
    float own=fract(seat.length*733.1f);
    float wide=(.0060f+.024f*seat.length)*(1.f-pow(t,1.35f))*(1.f+.13f*sin(t*21.f+own*20.f));
    float drawn=max(wide,.00020f*far);
    float3 p=root-float3(0,t*long0,0)+f.rightX.xyz*(x*drawn)+float3(.006f*sin(t*5.f+own*9.f),0,.006f*cos(t*4.f+own*7.f))*t;
    o.at=float2(x,t);
    o.air=half4(airAt(p,f));
    // Seen from right below it is only a white scratch on the limb.
    o.air.w*=half(1.f-smoothstep(.90f,.985f,abs(d.y)/far));
    o.air.w*=half(wide/drawn*(1.f-smoothstep(20.f,26.f,far))*smoothstep(1.6f,2.6f,far));
    // It is a lens: it shows the bright side of the wood behind it, and the sun when that stands beyond.
    float back=pow(saturate(dot(d/far,f.light.xyz)),3.f);
    o.light=half3(f.skylight.xyz*.92f+f.sun.xyz*(.08f+.75f*back));
    o.spark=half3(f.sun.xyz*(.8f+2.0f*back));
    d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
fragment half4 icePixel(IcePoint i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    float x=i.at.x, t=i.at.y;
    float rim=smoothstep(.45f,.95f,abs(x)), core=1.f-smoothstep(.10f,.40f,abs(x+.22f));
    float3 c=float3(i.light)*(.30f+.75f*core+.18f*rim)*float3(.88f,.97f,1.03f);
    c+=float3(i.spark)*(exp(-60.f*(x-.35f)*(x-.35f))*(.12f+.35f*smoothstep(.86f,.98f,t)));
    if(f.skylight.w>0.f)c=moonlit(c,.4f,f);
    return half4(half3(finishLight(c+float3(i.air.rgb)*.6f,f.ground.w)),half(saturate(.40f+.34f*rim+.34f*core))*i.air.w);
}

// MARK: In the air

// Falling snowflakes, then powder that slides off a limb, then the breath of the squirrel, then what drips in the thaw.
// Winter.swift counts them.
constant uint snowflakes=9000, powder=150, breaths=7, drips=70;
struct Flake { float4 clip [[position]]; float2 at; half4 tone [[flat]]; half2 shape [[flat]], lobes [[flat]]; };
vertex Flake flakeVertex(constant Frame& f [[buffer(1)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    Flake o={};
    o.clip=float4(0,0,-1,1);
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    float t=f.eyeTime.w;
    float3 eye=f.eyeTime.xyz, L=f.light.xyz, p, went=float3(0);
    float alpha, radius, ragged=1.f;
    float4 h=chance(n,21), k=chance(n,22);
    // No two flakes have the same outline.
    o.lobes=half2(fract(k.zw*7.f+h.zw))*6.28h;
    if(n<snowflakes) {
        float amount=saturate(f.falls.y*float(snowflakes)-float(n));
        if(amount<=0.f)return o;
        // A few big ones close to the eye, more in the clearing about the trunk, and most of them so far off that
        // they are a veil before the crowns.
        uint sort=n%20;
        bool close=sort==0;
        float3 box=close ? float3(1.5f,2.1f,1.5f) : sort<8 ? float3(3.6f,5.f,3.6f) : float3(9.f,13.f,9.f);
        float3 centre=eye+f.look.xyz*(box.y*.40f);
        // They sink slowly and all lean the way the air goes. Gusts swell and turn, and take whole swarms along: what
        // is near each other goes the same way.
        float3 blow=float3(f.blowing.x,0,f.blowing.y), aside=float3(-blow.z,0,blow.x);
        float3 fall=float3(0,-(.62f+.55f*h.w),0)+blow*(.50f+.25f*k.x);
        float3 seat=h.xyz*box;
        float slow=t*.43f+dot(seat,float3(.55f,.31f,.47f)), late=t*.29f-dot(seat,float3(.23f,.42f,-.35f));
        float3 swirl=blow*(.55f*sin(slow)+.25f*sin(2.3f*slow+1.f))+aside*(.60f*sin(late)+.22f*cos(2.9f*late))+float3(0,.28f*sin(1.4f*slow+late),0);
        swirl*=.45f+.55f*f.falls.y+.7f*f.blowing.z;
        swirl+=float3(sin(t*(1.1f+k.y)+k.z*6.28f),.25f*sin(t*(1.7f+k.x)+k.w*6.28f),cos(t*(.9f+k.z)+k.y*6.28f))*(.05f+.06f*k.w);
        float3 rel=(fract((seat+fall*t+swirl-centre)/box)-.5f)*box;
        p=centre+rel;
        float3 rim=1.f-smoothstep(.40f,.5f,abs(rel)/box);
        // The trunk keeps them off its lee.
        float r=length(p.xz), lee=smoothstep(-.2f,.75f,dot(p.xz,bearing.xz)/max(.01f,r))*(1.f-smoothstep(.6f,2.4f,r));
        alpha=amount*rim.x*rim.y*rim.z*(1.f-.75f*lee)*smoothstep(.36f,.44f,r);
        radius=(.0052f+.0088f*k.y*k.y)*(close ? .60f : sort<8 ? .90f : 1.25f);
        // What a short exposure makes of it: the eye goes by at up to five metres in a second.
        went=(fall-float3(0,(1.5f+3.5f*f.focus.w)*step(.01f,f.focus.w),0))/170.f;
    } else if(n<snowflakes+powder) {
        // Now and then a limb lets go of its load. Dust hangs in the light and the clumps fall through it.
        uint group=(n-snowflakes)/50, one=(n-snowflakes)%50;
        if(seasonSnow(f)<.25f)return o;
        float pace=6.5f+1.7f*float(group), beat=t/pace+.37f*float(group), age=fract(beat)*pace;
        if(age>3.2f)return o;
        float4 w=chance(group+uint(floor(beat))%997u*3u,23);
        if(w.w>.35f+.5f*seasonThaw(f)+.4f*f.blowing.z)return o;
        float around=f.feedback.x+(w.x-.5f)*4.4f, out=.95f+1.3f*w.y;
        // Where it falls was settled as it let go, so it does not travel with the eye.
        float low=floor(eye.y/3.f)*3.f+2.2f+2.2f*w.z;
        bool clump=one<9;
        float drag=clump ? .25f : 2.4f, sink=clump ? 8.f : .55f;
        float down=(age-(1.f-exp(-drag*age))/drag)*(sink/drag)*(clump ? .45f : 2.4f);
        float open=1.f-exp(-1.7f*age);
        p=float3(sin(around)*out,low,cos(around)*out)+(h.xyz-.5f)*float3(.55f,.16f,.55f)*(clump ? .8f : 1.f+1.7f*open);
        p.y-=down*(.7f+.6f*k.x);
        p+=bearing*(clump ? 0.f : .35f*age*k.y);
        radius=clump ? .004f+.011f*k.z*k.z : .020f+.055f*open*k.z;
        alpha=(clump ? .95f : .085f*exp(-.55f*age))*smoothstep(0.f,.12f,age)*(1.f-smoothstep(2.4f,3.2f,age));
        if(clump)went=float3(0,-min(4.f,sink*age*.6f)/75.f,0);
        ragged=clump ? 1.f : 0.f;
    } else if(n>=snowflakes+powder+breaths) {
        // In the thaw every edge drips, each at a place and a pace of its own.
        float amount=saturate(seasonThaw(f)*float(drips)*1.2f-float(n-snowflakes-powder-breaths));
        if(amount<=0.f)return o;
        float pace=.9f+1.6f*k.x, beat=t/pace+k.y, age=fract(beat)*pace;
        // A column of the wood that repeats every nine metres, so a drip keeps its edge as the eye goes by.
        float low=h.x*9.f+9.f*floor((eye.y+5.5f-h.x*9.f)/9.f), around=h.y*6.2831853f, out=.62f+2.1f*h.z;
        p=float3(sin(around)*out,low-4.9f*age*age,cos(around)*out);
        went=float3(0,-9.8f*age,0)/75.f;
        radius=.0021f+.0011f*k.z;
        alpha=.80f*amount*smoothstep(0.f,.05f,age)*(1.f-smoothstep(.75f,.88f,age));
        ragged=0.f;
    } else {
        // Breath in the cold, from behind the squirrel only.
        float cold=max(seasonFrost(f),.7f*seasonSnow(f))*(1.f-.6f*seasonThaw(f));
        if(f.floor.w<=0.f || cold<=.05f)return o;
        uint one=n-snowflakes-powder;
        float beat=t/.52f+float(one)/float(breaths)*4.f, age=fract(beat*.25f)*4.f*.52f;
        // Its nose on the straight trunk, from there out to where the tree has bent.
        float3 R=float3(sin(f.feedback.x),0,cos(f.feedback.x));
        float2 lean;
        p=R*(f.feedback.y+.040f+.05f*(1.f-exp(-2.f*age)))+float3(0,f.floor.z+.115f,0);
        float up=p.y;
        p=grown(p,1,f,lean);
        p.y-=age*(.10f+.55f*f.focus.w);
        p+=bearing*(.10f*age)+(h.xyz-.5f)*.035f*age;
        radius=.007f+.030f*sqrt(age);
        alpha=.30f*cold*f.floor.w*smoothstep(0.f,.10f,age)*exp(-3.2f*age)*(1.f-smoothstep(1.2f,1.8f,age))*smoothstep(-.12f,-.05f,p.y-up);
        ragged=0.f;
    }
    if(alpha<=.002f)return o;
    float3 d=p-eye;
    float z=dot(d,f.look.xyz), far=length(d);
    if(z<.13f)return o;
    float2 at=onView(d,f);
    // The eye looks some way up the trunk, so what is close goes out of focus, wider and fainter.
    float sharp=radius/z, blur=.0042f*max(0.f,.95f/z-1.f), wide=min(sqrt(sharp*sharp+blur*blur),.024f);
    float least=.00052f*f.upY.w*2.f, drawn=max(wide,least);
    float2 tail=onView(d-went,f);
    float2 along=(tail-at)*.5f;
    float run=length(along);
    float share=min(1.f,sharp*sharp/(drawn*drawn))*drawn/(drawn+run*.7f);
    alpha*=max(share,min(1.f,share*5.f)*.62f);
    // The way ahead stays readable: in the middle nothing that is close and wide.
    float2 s=at/float2(f.rightX.w,f.upY.w);
    alpha*=mix(1.f,smoothstep(.40f,.95f,length(s)),smoothstep(1.6f,.7f,far)*step(float(n),float(snowflakes)));
    // One soft puff close to the lens would be a disc and no longer dust.
    if(ragged<=0.f && n<snowflakes+powder)alpha*=smoothstep(1.1f,2.4f,far);
    if(alpha<=.004f)return o;
    float2 way=run>1e-6f ? along/run : float2(0,1), across=float2(way.y,-way.x);
    o.clip=seen(at+along+way*(q.y*(drawn+run))+across*(q.x*drawn),z,f);
    o.at=q;
    o.shape=half2(half((drawn+run)/drawn),half(ragged*(1.f-smoothstep(1.3f,3.f,wide/max(sharp,1e-6f)))));
    // Lit from behind they glow. One looks up at their shaded side, so before a white sky they are grey.
    float back=saturate(dot(d/far,L)), b4=back*back*back*back;
    float3 light=mix(f.ground.xyz,f.skylight.xyz,n<snowflakes ? .30f : .75f)*.72f+f.sun.xyz*(.03f+.07f*(1.f-back)+.50f*b4);
    if(n<snowflakes) {
        // The film is set for the bark. There a flake is white, but with the open sky behind it a dark speck.
        float beyond=abs(eye.z*d.x-eye.x*d.z)/max(1e-3f,length(d.xz));
        light*=mix(1.45f,.17f,smoothstep(.30f,.60f,beyond)*smoothstep(-.1f,.45f,d.y/far)*(1.f-f.skylight.w));
    }
    if(n>=snowflakes+powder+breaths) {
        // A drop is a small lens. It shows the bright sky, and the sun flashes in it as it trembles.
        float flash=pow(saturate(.5f+.5f*sin(t*(31.f+17.f*k.w)+h.w*40.f)),6.f);
        light=f.skylight.xyz*.95f+f.sun.xyz*(.10f+.9f*b4+1.6f*flash*(.35f+.65f*back));
    }
    if(f.skylight.w>0.f)light=moonlit(light,.5f,f);
    light+=fireAir(p,f);
    float4 air=airAt(p,f);
    o.tone=half4(half3(finishLight(light*air.w+air.rgb,f.ground.w)),half(min(alpha,.96f)));
    return o;
}
// Powder where a paw comes down in snow: `spin` holds the angle round the trunk, the seconds since, a number of its own
// and how deep the snow was. A few crumbs fall, the rest is a small cloud that the wind draws out.
vertex Flake powderVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    Flake o={};
    o.clip=float4(0,0,-1,1);
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    float4 h=chance(n,61u+uint(at.spin.z)), k=chance(n,62u+uint(at.spin.z));
    float t=at.spin.y, deep=at.spin.w;
    if(float(n)>44.f*(.25f+.75f*deep))return o;
    float3 R=float3(sin(at.spin.x),0,cos(at.spin.x)), T=float3(R.z,0,-R.x), wind=float3(f.blowing.x,0,f.blowing.y);
    float a=h.x*6.2831853f, alpha, radius;
    float3 throw0=(T*cos(a)+float3(0,1,0)*sin(a))*(.18f+.55f*h.y)+R*(.18f+.55f*h.z), p=R*(f.feedback.y+.016f)+float3(0,at.origin.y,0)+(T*cos(a)+float3(0,sin(a),0))*.012f, went;
    bool crumb=n%4u==0u;
    if(crumb) {
        float gone=(1.f-exp(-2.2f*t))/2.2f;
        p+=throw0*(1.5f*gone)-float3(0,3.4f*t*t,0);
        went=float3(0,-6.8f*t,0)/150.f;
        radius=.0013f+.0030f*k.x*k.x;
        alpha=.95f*(1.f-smoothstep(.55f,.9f,t));
    } else {
        float gone=(1.f-exp(-7.f*t))/7.f;
        p+=throw0*gone+wind*(.42f*t*t+.10f*t)*(1.f+f.blowing.z)-float3(0,.16f*t*t,0)+(k.xyz-.5f)*(.05f*t);
        went=0.f;
        radius=.0035f+.030f*sqrt(t)*(.5f+.8f*k.x);
        alpha=.34f*smoothstep(0.f,.03f,t)*exp(-3.2f*t)*(1.f-smoothstep(.6f,.9f,t));
    }
    alpha*=smoothstep(.02f,.35f,deep);
    float2 lean;
    p=grown(p,at.grow.x,f,lean);
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz), far=length(d);
    if(z<.10f || alpha<.003f)return o;
    if(!crumb)alpha*=smoothstep(.12f,.40f,z);
    float2 mid=onView(d,f), along=(onView(d-went,f)-mid)*.5f;
    float run=length(along), sharp=radius/z, drawn=max(sharp,.00052f*f.upY.w*2.f);
    alpha*=min(1.f,sharp*sharp/(drawn*drawn))*drawn/(drawn+run*.7f);
    float2 way=run>1e-6f ? along/run : float2(0,1), across=float2(way.y,-way.x);
    o.clip=seen(mid+along+way*(q.y*(drawn+run))+across*(q.x*drawn),z,f);
    o.at=q;
    o.shape=half2(half((drawn+run)/drawn),crumb ? .6h : 0.h);
    float b=pow(saturate(dot(d/far,f.light.xyz)),4.f);
    float3 light=mix(f.ground.xyz,f.skylight.xyz,.6f)*.80f+f.sun.xyz*(.08f+.40f*b);
    if(f.skylight.w>0.f)light=moonlit(light,.5f,f);
    light+=fireAir(p,f);
    float4 air=airAt(p,f);
    o.tone=half4(half3(finishLight(light*air.w+air.rgb,f.ground.w)),half(min(alpha,.96f)));
    return o;
}
fragment half4 flakePixel(Flake i [[stage_in]]) {
    // A capsule, as long as it moved. Close ones are loose clusters and not discs.
    float2 p=i.at;
    p.y=max(0.f,abs(p.y)*float(i.shape.x)-(float(i.shape.x)-1.f));
    float r=length(p), turn=atan2(i.at.y,i.at.x);
    r*=1.f+float(i.shape.y)*(.13f*sin(2.f*turn+float(i.lobes.x))+.10f*sin(5.f*turn+float(i.lobes.y))+.09f*sin(7.f*turn+2.f*float(i.lobes.x)));
    half a=half(smoothstep(1.f,.25f,r))*i.tone.a;
    return half4(i.tone.rgb,a);
}
