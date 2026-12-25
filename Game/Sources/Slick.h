// The slippery places of the rules, as what they are: wet moss, water and ice, and wet leaves. Each lies on the bark of
// its tree in bands of a quarter of a metre, as finely woven as its way from the eye asks for. All of them know how high
// the bark stands under them, so moss begins in the furrows and ice is thickest there. `Patch.cover` in Season.swift says
// where the claws slide. What is seen here follows it to within two fingers. A drift is a part of the bark, see Snow.h.
//
// `at.spin` is the angle, the height and half the size, `at.tone` how much of it is there, a number of its own, and the
// foot and the rows of the grid of radii in buffer 4. `at.dress` is the habit of the bark, as `at.spin` of a trunk has
// it. `at.part` is which kind of place, which tree, and the corners of the weave or the tufts of a band. `at.grow.z` is
// the first band and `at.grow.w` how fine it is, 0 the finest.
#pragma once
#include "Snow.h"
#include "Rim.h"

// Single tufts and thin water go so many times as far as the line of the rules. Winter.swift has the same number.
constant float slickBand=.25f, slickGirth=.3f, slickReach=1.12f;

struct SlickPoint {
    float4 clip [[position]];
    float3 world, local;
    half3 normal;
    // Metres round the trunk from the middle and up from the foot, then -1 to 1 over the place.
    float2 at, chart;
    half4 air;
    // The sun that the crowns let through, before the limbs of the map.
    half sun;
    // What strays in from all round on the bark as a whole, and the slow number by which the sorts of moss change.
    half4 round;
    float turn;
    // Where the tile of an oak's bark lies, which piece of it, and how far the bark of young wood is.
    float4 lie;
};

// MARK: Where it lies

inline Relief barkUnder(RimBark b,constant Place& at,float turn,float y,float seen) {
    uint kind=at.part.y>>4;
    return kind==0u ? rimOak(b,turn,y,at.dress,seen) : kind==1u ? rimPine(b,turn,y,at.dress,seen) : rimSmooth(b,turn,y,at.dress,0.f,kind==2u,seen);
}
// The same for the pixels. All that changes slowly comes from the corners, and an oak then takes one look at its picture.
// The sums are those of rimOak and rimPatch in Rim.h. Change both together.
inline float4 oakLies(float turn,float y,float4 habit) {
    float rest=habit.y-8.f*float(int(habit.y*.125f)), tiles=floor(rest), own=2.f*fract(rest), wave=6.2831853f*own;
    float x=turn*6.2831853f, s0=sin(1.31f*y+wave), bent=.0105f*sin(.83f*y+wave)+.0050f*sin(2.1f*y+2.f*wave);
    float run=.74f*y-5.72f*exp(-max(y,-3.f)/13.f)+.075f*s0, h=y+37.f*own, slow=sin(1.3f*h);
    float piece=3.2f+.62f*sin(x+1.9f*h+.8f*slow)+.42f*sin(2.f*x-3.1f*h+1.7f)+.3f*sin(3.f*x+4.7f*h+slow)+.035f*sin(9.f*x+31.f*h);
    float stray=.55f*sin(x+.19f*y+wave)+.40f*sin(2.f*x-.61f*y+2.f*wave)+.28f*sin(5.f*x+2.3f*y+2.f*s0)+.12f*sin(12.f*x-5.3f*y+2.f*s0);
    return float4((turn+habit.x/1.885f*y+bent)*tiles,-run*tiles/(2.f*tileWidth),piece,mix(-1.45f,.05f,smoothstep(12.f,150.f,y+30.f*own))+stray);
}
inline Patch pieceOf(float f) {
    float i=round(f), next=f<i ? i-1.f : i+1.f;
    float2 stride=float2(.3719f,.6180f);
    return {fract(i*stride),fract(next*stride),.5f*saturate(1.f-(.5f-abs(f-i))/.09f),0,0};
}
inline float3 barkSeen(RimBark b,constant Place& at,float4 lie,float turn,float y,float seen) {
    if(at.part.y>>4!=0u) {Relief r=barkUnder(b,at,turn,y,seen);return float3(r.slope,r.high);}
    Patch pick=pieceOf(lie.z);
    const int kind=int(at.dress.y*.125f);
    if(kind>0 || fract(at.dress.y)>0.f)become(pick,lie.w,.05f,kind,young);
    float4 g=rimForm(b,pick.kind,pick.from+lie.xy,seen);
    if(pick.share>0.f)g=rimMet(g,rimForm(b,pick.otherKind,pick.other+lie.xy,seen),pick.share);
    return float3(g.xy*2.f-1.f,g.z);
}
// How deep inside it one is: 1 in the middle, about one half a finger's breadth inside the line of the rules, 0 on it.
inline float slickInside(float2 chart) {return 1.f-smoothstep(.76f,slickReach,length(chart));}
// How far moss has closed over the bark. Above 0 it covers it. `h` is the height of the bark, `broad` a slow number
// and `fine` a quick one, each about a half.
inline float mossLevel(float inside,float h,float broad,float fine) {
    return 1.30f*inside-.385f+1.25f*(broad-.5f)*(1.18f-inside)+.24f*(fine-.5f)-1.05f*(h-.42f)*(1.30f-inside);
}
// The mats and cushions as a whole: slopes and height of swellings as wide as a hand.
inline float4 mossHills(float2 at,float salt,texture2d<float> crust,float pixel) {
    return crust.sample(soft,at*float2(1.9f,1.25f)+salt*float2(.37f,.61f),level(max(1.5f,log2(pixel*1900.f))));
}
inline float mossThick(float lies,float hill) {return smoothstep(-.05f,.75f,lies)*(.003f+.019f*hill*hill);}
// The same for water and ice: how far it is above the rim of the sheet.
inline float glazeLevel(float inside,float h,float a,float b) {return 1.22f*inside-.27f+.42f*(a-.5f)+.55f*(b-.5f)*(1.3f-inside)-.34f*(h-.5f)*(1.35f-inside);}
// Where a hand lies nothing may rise through it.
inline float underPaws(float rise,float3 p,constant Frame& f) {
    for(uint k=0;k<2;k++) {
        float3 d=p-float3(sin(f.paw[k].x)*f.paw[k].z,f.paw[k].y,cos(f.paw[k].x)*f.paw[k].z);
        rise=min(rise,.0012f+.045f*smoothstep(.026f,.060f,length(d)));
    }
    return rise;
}
// The forms of all barks, as RIM_BARK in Rim.h has them. In a simulator every tree is an oak, and the slots of the other
// barks are taken.
#ifdef __APPLE_EMBEDDED_SIMULATOR__
#define SLICK_BARK texture2d<float> form [[texture(14)]],texture2d_array<float> rinds [[texture(HIGH(39))]]
#define SLICK_FORMS RimBark{form,rinds,form,form,form}
#else
#define SLICK_BARK texture2d<float> form [[texture(14)]],texture2d<float> pine [[texture(23)]],texture2d<float> paper [[texture(25)]], \
    texture2d<float> birch [[texture(27)]],texture2d_array<float> rinds [[texture(HIGH(39))]]
#define SLICK_FORMS RimBark{form,rinds,pine,paper,birch}
#endif
#define SLICK_PLACE constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],device const float* radii [[buffer(4)]], \
    texture2d<float> sky [[texture(3)]],texture2d<float> crust [[texture(HIGH(35))]],SLICK_BARK

// A place on the drawn bark. `up` is how far the plates at the outline have been drawn out of it, see rimSunk.
struct SlickSeat { float3 p, R; float turn, h, up; };
inline SlickSeat slickSeat(float angle,float y,float seen,constant Frame& f,constant Place& at,device const float* radii,RimBark bark) {
    SlickSeat s;
    s.R=float3(sin(angle),0,cos(angle));
    float r=barkRadius(angle,y,at.tone.zw,f,radii);
    s.turn=angle/6.2831853f+.5f;
    Relief b=barkUnder(bark,at,s.turn,y,seen);
    s.h=b.high;
    float share=rimShare(s.R.xz,r,rimEye(y,f,at),0.f);
    s.up=share*(max(0.f,b.high-gripLevel)*b.depth*rimDeep+.0035f);
    s.p=s.R*r+float3(0,y,0);
    return s;
}
inline float crownSun(float3 local,float3 G,constant Frame& f,constant Place& at,texture3d<float> field,texture2d<float> sky);
inline float3 slickAmbient(float3 N,float ao,float under,constant Frame& f);
// Bands further off than two metres have pixels without drops, cracks and bubbles. What they leave out is gone by there.
inline float slickClose(float far) {return smoothstep(1.92f,1.55f,far);}
// `part` is 0 for the whole width of the place, 1 for the middle, where moss has closed for good, and 2 and 3 for what is
// left of it to both sides.
constant float mossClosed=.84f;
inline SlickPoint slickPoint(uint i,uint n,uint part,constant Frame& f,constant Place& at,device const float* radii,
                             texture2d<float> sky,texture2d<float> crust,texture3d<float> field,RimBark bark) {
    uint wide=at.part.z, high=at.part.w, kind=at.part.x;
    float2 g=float2(float(i%wide)/float(wide-1),float(i/wide)/float(high-1));
    float low=(float(at.grow.z+n)+g.y)*slickBand-slickReach*at.spin.w;
    float2 chart;
    chart.y=min(slickReach,low/at.spin.w);
    // Each row is as long as the ellipse of the rules is wide there, and a little over.
    float most=sqrt(max(part==1u ? 0.f : .02f,slickReach*slickReach-chart.y*chart.y)), least=sqrt(max(0.f,mossClosed*mossClosed-chart.y*chart.y));
    chart.x=part==0u ? (g.x*2.f-1.f)*most : part==1u ? (g.x*2.f-1.f)*least : part==2u ? -mix(most,least,g.x) : mix(least,most,g.x);
    float angle=at.spin.x+chart.x*at.spin.z, y=at.spin.y+chart.y*at.spin.w;
    SlickSeat s=slickSeat(angle,y,5.2f+.7f*float(at.grow.w),f,at,radii,bark);
    SlickPoint o;
    o.at=float2(chart.x*at.spin.z*slickGirth,y);
    o.chart=chart;
    o.turn=s.turn;
    float inside=slickInside(chart), rise;
    float4 hill=mossHills(o.at,at.tone.y,crust,.004f);
    if(kind==0u)rise=.0008f+mossThick(mossLevel(inside,s.h,hill.z,.5f),hill.z);
    else rise=.0010f+.0035f*saturate(glazeLevel(inside,s.h,.5f,hill.z))*(kind==1u ? seasonFrost(f) : .3f);
    rise=underPaws(rise+s.up,s.p+at.origin.xyz,f);
    float3 p=s.p+s.R*rise+at.origin.xyz;
    o.local=p;
    float2 lean;
    o.world=grown(p,at.grow.x,f,lean);
    o.normal=half3(leant(lean,s.R));
    o.air=half4(airAt(o.world,f));
    o.sun=half(crownSun(p,float3(o.normal),f,at,field,sky));
    o.round=half4(half3(slickAmbient(normalize(float3(o.normal)+f.zenith.xyz*(kind==0u ? 0.f : .5f)),.9f,1.f,f)),
                  half(crust.sample(soft,o.at*.61f+at.tone.y*.23f,level(3.f)).z));
    o.lie=oakLies(s.turn,y,at.dress);
    float3 d=o.world-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=seen(onView(d,f),z,f);
    // A little nearer than the bark, more so far off, where the grid of the trunk is coarser than this one.
    o.clip.z-=.00006f+.00006f*z;
    return o;
}
#define SLICK_VERTEX(NAME,N,PART) \
vertex SlickPoint NAME(SLICK_PLACE,texture3d<float> field [[texture(8)]],uint i [[vertex_id]],uint n [[instance_id]]) { \
    return slickPoint(i,N,PART,f,at,radii,sky,crust,field,SLICK_FORMS); \
}
SLICK_VERTEX(slickVertex,n,0u)
SLICK_VERTEX(mossCoreVertex,n,1u)
SLICK_VERTEX(mossRimVertex,n/2u,2u+(n&1u))
#undef SLICK_VERTEX

// MARK: The light on it

// The sun that the crowns let through to it, by the same sums as for the bark beside it.
inline float crownSun(float3 local,float3 G,constant Frame& f,constant Place& at,texture3d<float> field,texture2d<float> sky) {
    float turned=smoothstep(-.10f,.05f,dot(G,f.light.xyz));
    if(turned<=0.f)return 0.f;
    float3 crowned=inCrown(local,at);
    float direct=crownBroad(crowned,f,sky)*woodSpots(crowned,f,field);
    if(direct>.035f) {
        float2 veils=veilsOf(any(abs(at.origin.xz)>.01f) ? 4 : 0,crowned,f,field);
        direct*=veils.x*mix(.62f,1.f,veils.y);
    }
    return saturate((direct-.035f)*1.036f)*turned;
}
inline float slickSun(SlickPoint i,float3 G,constant Frame& f,depth2d<float> shadows) {
    return i.sun>.004h ? float(i.sun)*visibility(i.world+G*.004f,f,shadows) : 0.f;
}
// As sceneLight has it for bark. `through` is how much light goes on inside.
inline float3 slickAmbient(float3 N,float ao,float under,constant Frame& f) {
    float night=f.skylight.w;
    float3 strewn=mix(float3(dot(f.sun.xyz,float3(.25f,.62f,.13f))),f.sun.xyz,.62f), sky=mix(f.ground.xyz,f.skylight.xyz,saturate(.55f+N.y*.5f));
    sky=sky*float3(.92f,.95f,.96f)+strewn*float3(.033f,.032f,.022f)*((1.f-.6f*f.weather.x)*(.50f+.68f*saturate(.5f+.5f*dot(N,f.light.xyz))))+lowSun(N,f);
    sky*=mix(shadeSky,1.f,night)*mix(float3(.085f,.055f,.038f),float3(1),under);
    return sky*ao+(f.skylight.xyz*.17f+f.ground.xyz*float3(.70f,.66f,.62f))*((.04f+.88f*ao*ao)*(1.f-.6f*night)*mix(.06f,1.f,under));
}
inline float3 slickLight(float3 base,float3 N,float ao,float rough,float through,float direct,float3 V,float under,constant Frame& f) {
    float3 L=f.light.xyz, H=normalize(L+V);
    float NoL=saturate(dot(N,L)), NoV=max(.05f,saturate(dot(N,V))), NoH=saturate(dot(N,H));
    float a=rough*rough, a2=a*a, d=a2/(3.14159f*pow(NoH*NoH*(a2-1.f)+1.f,2.f)), k=(rough+1.f)*(rough+1.f)*.125f;
    float spec=min(24.f,d*(.03f+.97f*pow(1.f-saturate(dot(H,V)),5.f))/(4.f*mix(NoV,1.f,k)*mix(NoL,1.f,k)));
    // Light runs on inside what lets it through, round the edge of its own shade.
    float wrap=mix(NoL,saturate((dot(N,L)+.40f)/1.40f),through);
    float3 c=base*slickAmbient(N,ao,under,f)+sunlit(f)*(direct*mix(1.f,ao,.7f))*(base*wrap+spec*NoL);
    if(f.skylight.w>0.f) {
        float side=saturate(dot(N,L));
        c+=f.sun.xyz*f.skylight.w*(base*(side*side*ao*ao*(.45f+direct)*2.4f));
    }
    return c;
}
inline half4 slickDone(float3 c,float cover,half4 air,constant Frame& f) {
    if(f.skylight.w>0.f)c=moonlit(c,.45f,f);
    c=c*float(air.w)+float3(air.rgb);
    return half4(half3(finishLight(c,f.ground.w)),half(cover));
}
// Water beads on what does not take it in. In a net of cells each holds one drop at most: slopes, then how much of it
// is there. `q` is metres. Most are fine as dew, and one in twenty has run together into a real drop.
inline float3 beads(float2 q,float cell,float share,float pixel) {
    float2 c=floor(q/cell), in=fract(q/cell)-.5f;
    float4 h=fract(sin(float4(dot(c,float2(127.1f,311.7f)),dot(c,float2(269.5f,183.3f)),dot(c,float2(419.2f,371.9f)),dot(c,float2(71.7f,157.3f)))+share)*43758.5453f);
    if(h.z>share)return float3(0);
    float w=h.w*h.w, r=.040f+.055f*h.w+.27f*w*w*w*w*h.w;
    float2 d=in-(h.xy-.5f)*(1.f-2.f*r);
    float far=length(d*float2(1.f,.8f))/r;
    return float3(d/r,(1.f-smoothstep(.8f,1.f+pixel/(cell*r),far))*saturate(cell*r*1.6f/pixel));
}
// What a bead sends to the eye: the sky from its upper half, the sun as a point, and the dark round its foot.
inline float3 beadLight(float3 bead,float3 G,float3 T,float3 B,float3 V,float direct,constant Frame& f) {
    float r2=min(1.f,dot(bead.xy,bead.xy));
    float3 N=normalize(G*sqrt(1.f-.8f*r2)+T*bead.x*.9f+B*bead.y*.9f), R=reflect(-V,N);
    float glint=pow(saturate(dot(R,f.light.xyz)),220.f);
    // Only a small window of sky stands in it. The rest is the dark wood, and light that gathers at its lower rim.
    float window=.50f*smoothstep(.80f,.97f,R.y)+.10f*smoothstep(.3f,1.f,r2)*saturate(bead.y);
    return f.skylight.xyz*window+sunlit(f)*(glint*14.f*(.04f+direct));
}

// MARK: Moss

// Three sorts share a place. Hypnum hangs down in feathered mats and covers most. Dicranum and Grimmia make round
// cushions on the ridges, and the stars of Mnium stand in the wet of the furrows. All of them are young and bright at the
// tip and brown at the root.
struct MossLook { half3 base; half2 slope; half high, young, star; };
inline MossLook mossAt(float2 q,float2 qx,float2 qy,Patch pick,float star,float broad,texture2d<float> mat,texture2d<float> tufts) {
    constexpr float2 hung=1.f/float2(.108f,.108f), stars=1.f/float2(.19f,.19f);
    MossLook m;
    half4 g=half4(mat.sample(close,q*hung+pick.from,gradient2d(qx*hung,qy*hung)));
    if(pick.share>0.f) {
        half4 o=half4(mat.sample(close,q*hung+pick.other,gradient2d(qx*hung,qy*hung)));
        g=mix(g,o,half(winner(pick.share,g.z,o.z)));
    }
    half share=0.h;
    if(star>-.35f) {
        half4 o=half4(tufts.sample(close,q*stars,gradient2d(qx*stars,qy*stars)));
        // The higher shoots win the seam.
        share=smoothstep(-.10h,.10h,half(star)+.7h*(o.z-g.z+.15h));
        g=mix(g,o,share);
    }
    m.slope=g.xy*2.h-1.h;
    m.high=g.z;m.young=g.w;m.star=share;
    half tip=smoothstep(.42h,.92h,g.w)*smoothstep(.35h,.80h,g.z), up=smoothstep(.12h,.78h,g.z);
    half3 hypnum=mix(mix(half3(.020h,.017h,.008h),half3(.044h,.056h,.016h),up),half3(.132h,.150h,.038h),tip);
    // Old mats go golden brown in the middle.
    hypnum=mix(hypnum,dot(hypnum,half3(.3h,.6h,.1h))*half3(1.65h,1.02h,.30h),.55h*smoothstep(.52h,.80h,half(broad))*(1.h-.5h*tip));
    half3 cushion=mix(mix(half3(.016h,.018h,.008h),half3(.026h,.046h,.014h),up),half3(.074h,.112h,.032h),smoothstep(.45h,.95h,g.w*.5h+g.z*.5h));
    m.base=mix(hypnum,cushion,share);
    return m;
}
// SOLID is the closed middle. There is no bark to be seen in it, so the chip need not light any. FAR has no fine shapes.
template<bool SOLID,bool FAR> inline half4 mossMat(SlickPoint i,constant Frame& f,constant Place& at,texture2d<float> tufts,texture2d<float> crust,texture2d<float> mat,
                                          depth2d<float> shadows,texture2d_array<float> lapSky,texture2d_array<float> lapSun,RimBark bark) {
    float2 q=float2(i.at.x,-i.at.y), qx=dfdx(q), qy=dfdy(q);
    float pixel=max(length(qx),length(qy)), thin=max(1e-5f,min(length(qx),length(qy)));
    float inside=slickInside(i.chart);
    if(!SOLID && inside<=0.f){discard_fragment();return half4(0);}
    float seen=max(1.5f,log2(sqrt(pixel*thin)*4096.f/(2.f*tileWidth))+1.f);
    // Well inside the moss has closed over every plate, and nobody can tell what is under it.
    float h=!SOLID && inside<.87f ? barkSeen(bark,at,i.lie,i.turn,i.at.y,seen).z : .55f;
    h=mix(h,.55f,smoothstep(.70f,.87f,inside));
    float4 hill=mossHills(i.at,at.tone.y,crust,pixel);
    float slow=float(i.round.w);
    Patch pick=pieceOf(i.lie.z*2.3f+at.tone.y);
    // The stars like the furrows, and there are whole cushions of them.
    float star=1.7f*(slow-.62f)+.45f*(.45f-h)*(1.2f-inside);
    float3 G=normalize(float3(i.normal)), T=normalize(cross(f.zenith.xyz,G)), B=cross(T,G), to=f.eyeTime.xyz-i.world;
    float away=length(to);
    float3 V=to/away;
    MossLook m=mossAt(q,qx,qy,pick,star,slow,mat,tufts);
    float lies=mossLevel(inside,h,hill.z,.5f+3.f*(hill.x-.5f))+.45f*smoothstep(.76f,.874f,inside), edge=lies+.62f*(m.high-.62f), wide=.05f+smoothstep(.0004f,.006f,pixel)*.22f;
    float there=SOLID ? 1.f : smoothstep(-wide,wide,edge);
    // Beside and under its rim the bark is wet and lies in its shade.
    float shade=.52f*smoothstep(-.55f,.0f,lies)*(1.f-there);
    float cover=there+shade;
    if(!SOLID && cover<=.02f){discard_fragment();return half4(0);}
    float near=smoothstep(.0045f,.0008f,pixel);
    float2 slope=float2(m.slope)*mix(.55f,.95f,near)+(hill.xy*2.f-1.f)*float2(1.f,-1.f)*mix(.50f,.45f,near);
    float3 N=normalize(G+T*slope.x+B*slope.y);
    // No band so far off has an animal on it.
    float2 under=FAR ? float2(1) : underAnimal(i.local,f,lapSky,lapSun);
    float direct=slickSun(i,G,f,shadows)*under.y;
    float wet=f.bark.x, frost=seasonFrost(f), tip=smoothstep(.45f,.9f,m.high*.6f+m.young*.4f);
    // Water fills the gaps between the leaves: deeper and stronger in colour, never paler.
    float3 base=float3(m.base)*mix(.92f,.70f,wet);
    base=mix(float3(dot(base,float3(.25f,.65f,.10f))),base,1.f+.22f*wet);
    base=mix(base,float3(.58f,.63f,.66f),.62f*frost*tip);
    float white=seasonSnow(f)*smoothstep(.40f,.70f,.45f*saturate(N.y+.35f)+.45f*hill.z+.30f*(m.high-.5f)+.30f*(seasonSnow(f)-.5f));
    base=mix(base,snowWhite,.92f*white);
    float NoV=saturate(dot(N,V)), body=smoothstep(0.f,.5f,lies);
    float ao=mix(.30f,1.f,smoothstep(.22f,.82f,float(m.high)))*mix(.75f,1.f,body);
    // A low view does not look down between the shoots.
    ao=mix(ao,1.f,.35f*pow(1.f-saturate(dot(G,V)),2.f));
    if(!FAR)ao*=1.f-.6f*loadAt(i.local,f);
    float3 c=slickLight(base,N,ao,mix(.92f,.50f,wet*tip),.65f,direct,V,under.x,f);
    // The tips let the light through that comes from behind them, and the mat is bright where it turns away.
    float behind=pow(saturate(dot(-V,f.light.xyz)*.5f+.5f),5.f);
    c+=float3(m.base)*float3(1.25f,1.45f,.45f)*sunlit(f)*(direct*behind*tip*.8f)+base*float3(i.round.rgb)*(under.x*ao*.11f*(1.f-NoV)*(1.f-NoV)*(1.f-NoV));
    if(wet>0.f) {
        float3 R=reflect(-V,N);
        float shine=(.012f+.055f*pow(1.f-NoV,5.f))*smoothstep(-.1f,.7f,R.y)*tip*ao;
        c+=f.skylight.xyz*(wet*shine*(1.f-white)*under.x);
        if(!FAR && pixel<.0022f) {
            float3 bead=beads(q,.0062f,.42f*wet,pixel);
            bead.z*=slickClose(away)*smoothstep(.45f,.7f,float(m.high))*(1.f-white);
            c=mix(c,c*.70f+beadLight(bead,N,T,B,V,direct,f)*mix(.25f,.6f,under.x),bead.z);
        }
        // Further off the drops are points of light that come and go as one passes.
        if(!FAR)c+=sunlit(f)*(slickClose(away)*wet*tip*(.01f+direct)*1.6f*snowSparkle(q*.6f,pixel*.6f,N,normalize(V+f.light.xyz)));
    }
    if(!FAR && frost>0.f)c+=f.sun.xyz*(slickClose(away)*direct*2.f*frost*tip*snowSparkle(q,pixel,N,normalize(V+f.light.xyz)));
    if(f.flame.w>0.f)c+=fireLight(i.world,N,V,base,.6f,f)*ao;
    return slickDone(c*(there/cover),cover,i.air,f);
}
// A simulator has no room for the mat. The older tufts are nearer to it than the clouds that lie in that slot there.
#ifdef __APPLE_EMBEDDED_SIMULATOR__
#define MOSS_MAT tufts
#else
#define MOSS_MAT mat
#endif
#define MOSS_PIXEL(NAME,SOLID,FAR) \
fragment half4 NAME(SlickPoint i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
                    texture2d<float> tufts [[texture(15)]],texture2d<float> crust [[texture(HIGH(35))]],texture2d<float> mat [[texture(HIGH(43))]], \
                    depth2d<float> shadows [[texture(6)]], \
                    texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]],SLICK_BARK) { \
    return mossMat<SOLID,FAR>(i,f,at,tufts,crust,MOSS_MAT,shadows,lapSky,lapSun,SLICK_FORMS); \
}
MOSS_PIXEL(mossMatPixel,false,false)
MOSS_PIXEL(mossFarMatPixel,false,true)
MOSS_PIXEL(mossSolidPixel,true,false)
MOSS_PIXEL(mossFarSolidPixel,true,true)
#undef MOSS_PIXEL

// Shoots that stand up from the mat near by, and at the outline of the trunk out of it. Each has a place of its own, and
// as the eye goes away those with a high number sink first while the others grow a little.
struct TuftPoint {
    float4 clip [[position]];
    float3 world, local;
    half3 normal;
    float2 uv;
    half4 air;
    // How far up the shoot, its own number, how open it stands, and the sun of the crown.
    half4 tone;
    half2 lit;
};
constant uchar feathers[7]={0,3,4,5,6,7,8};
vertex TuftPoint tuftVertex(SLICK_PLACE,texture3d<float> field [[texture(8)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    TuftPoint o={};
    o.clip=float4(0,0,-1,1);
    uint many=at.part.z, k=n%many, band=at.grow.z+n/many, one=band*4096u+k, salt=71u+uint(at.tone.y*97.f);
    float4 h=chance(one,salt), b=chance(one,salt+1u);
    float y=(float(band)+h.x)*slickBand-slickReach*at.spin.w;
    float2 chart=float2((h.y*2.f-1.f)*slickReach,y/at.spin.w);
    float inside=slickInside(chart);
    if(inside<=0.f)return o;
    y+=at.spin.y;
    float angle=at.spin.x+chart.x*at.spin.z;
    float3 R=float3(sin(angle),0,cos(angle));
    float3 way=rimEye(y,f,at)-R*slickGirth;
    float far=length(way), most=1500.f*pow(.42f/max(.42f,far),1.85f);
    float there=saturate((most-float(k))/(.18f*most))*(1.f-smoothstep(2.2f,3.1f,far));
    // What looks away from the eye is behind the trunk, but for a finger's breadth that shows past its edge.
    if(there<=0.f || dot(way,R)<-.045f)return o;
    SlickSeat s=slickSeat(angle,y,5.2f,f,at,radii,SLICK_FORMS);
    float2 on=float2(chart.x*at.spin.z*slickGirth,y);
    float hill=mossHills(on,at.tone.y,crust,.004f).z, lies=mossLevel(inside,s.h,hill,h.z);
    if(lies<=0.f)return o;
    uint id=feathers[uint(b.x*6.999f)];
    float4 shape=patches[id];
    float size=(.0065f+.0085f*b.y*b.y)*(.60f+.55f*smoothstep(0.f,.7f,lies))*min(1.9f,sqrt(1500.f/max(most,1.f)))*there;
    float2 q=float2(v&1,float(v>>1)*.5f);
    float2 pixel=shape.xy+float2(q.x,1-q.y)*shape.zw;
    float u=(pixel.x-bases[id])/shape.w;
    float3 T=float3(R.z,0,-R.x), down=float3(0,-1,0);
    // It leans out and down, each its own way, and its end hangs.
    float aside=2.2f*(b.z-.5f), lift=.45f+.75f*b.w;
    float3 along=normalize(down*cos(aside)+T*sin(aside)), axis=along*cos(lift)+R*sin(lift);
    float3 side=normalize(cross(axis,R)+.8f*(h.w-.5f)*R);
    float3 root=s.p+s.R*(s.up+.0008f+mossThick(lies,hill)*.82f)+at.origin.xyz;
    // Nothing stands up through a hand.
    size*=smoothstep(.004f,.040f,underPaws(1.f,root,f));
    if(size<.001f)return o;
    float press=loadAt(root,f), stir=.05f*sin(3.1f*f.eyeTime.w+40.f*h.w+root.y*9.f)*q.y;
    float3 p=root+size*(1.f-.6f*press)*((axis*q.y+down*(.34f*q.y*q.y)-R*(press*.4f*q.y))+side*(u+stir));
    o.local=p;
    float2 lean;
    o.world=grown(p,at.grow.x,f,lean);
    float3 N=normalize(cross(side,axis+down*(.68f*q.y)));
    if(dot(N,R)<0.f)N=-N;
    o.normal=half3(leant(lean,normalize(N+.45f*R)));
    o.uv=pixel/2048.f;
    o.air=half4(airAt(o.world,f));
    o.tone=half4(half(q.y),half(h.w),half(mix(.60f,1.f,q.y)*(1.f-.6f*press)),half(b.x));
    float3 crowned=inCrown(p,at);
    o.lit=half2(half(crownBroad(crowned,f,sky)*crownField(crowned,f,field)),0);
    float3 d=o.world-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=seen(onView(d,f),z,f);
    o.clip.z-=.00012f+.00006f*z;
    return o;
}
fragment half4 tuftPixel(TuftPoint i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> atlas [[texture(7)]],depth2d<float> shadows [[texture(6)]],
                         texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]]) {
    float4 a=atlas.sample(leafSampler,i.uv);
    float cover=1.f;
    if(f.feedback.w<0)cover=smoothstep(.10f,.65f,a.a);
    else if(a.a<.35f)discard_fragment();
    if(cover<=0.f)discard_fragment();
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    float s=i.tone.x, own=i.tone.y, ao=i.tone.z, wet=f.bark.x, frost=seasonFrost(f);
    float light=dot(a.rgb,float3(.25f,.65f,.10f));
    float3 V=normalize(f.eyeTime.xyz-i.world), N=normalize(float3(i.normal)), L=f.light.xyz;
    // Seen edge-on a shoot is still a round braid, so no part of it looks away from the eye.
    N=normalize(N+V*(.35f-min(0.f,1.7f*dot(N,V))));
    // Dark and brown at the root, the green of the mat along it, and pale new growth at the end.
    float3 hue=mix(float3(.72f,.98f,.22f),float3(1.08f,1.02f,.22f),own);
    float3 base=mix(float3(.040f,.052f,.012f),hue*(.040f+.95f*light),smoothstep(.0f,.35f,s));
    base=mix(base,float3(.150f,.168f,.044f)*(.55f+2.6f*light),.5f*smoothstep(.55f,1.f,s)*(.4f+.6f*own));
    base*=mix(.95f,.74f,wet);
    base=mix(base,float3(.58f,.63f,.66f),.6f*frost*smoothstep(.4f,1.f,s));
    base=mix(base,snowWhite,.85f*seasonSnow(f)*smoothstep(.2f,.7f,N.y+.4f*own));
    float2 under=underAnimal(i.local,f,lapSky,lapSun);
    float direct=saturate((float(i.lit.x)-.035f)*1.036f);
    if(direct>0.f)direct*=visibility(i.world+L*.004f,f,shadows)*under.y;
    float3 c=slickLight(base,N,ao,mix(.9f,.42f,wet),.7f,direct,V,under.x,f);
    float behind=saturate(-dot(N,L)*sign(dot(N,V))), glow=pow(saturate(dot(-V,L)*.5f+.5f),4.f);
    c+=base*float3(1.2f,1.4f,.45f)*sunlit(f)*(direct*(.35f*behind+.75f*glow)*smoothstep(.2f,.8f,s));
    if(wet>0.f) {
        // One in three carries a drop at its end.
        float2 d=float2(fwidth(i.uv.x),fwidth(i.uv.y));
        float hang=step(.75f,fract(own*7.3f))*smoothstep(.88f,.95f,s)*wet*saturate(.0011f/max(1e-5f,max(d.x,d.y)));
        float3 R=reflect(-V,N);
        c+=hang*(f.skylight.xyz*.030f*saturate(.2f+R.y)+sunlit(f)*(.02f+direct)*1.6f*pow(saturate(dot(R,L)),24.f));
        c+=f.skylight.xyz*(wet*.012f*pow(1.f-saturate(dot(N,V)),5.f)*saturate(.5f+.5f*R.y)*ao*under.x);
    }
    if(f.flame.w>0.f)c+=fireLight(i.world,N,V,base,.6f,f)*ao;
    return slickDone(c,cover,i.air,f);
}

// MARK: Water and ice

// Water that froze as it ran down makes ropes with round ends, one over the other. Slope across, then height.
inline float2 ropesOf(float2 at,float wide,float salt) {
    float x=at.x/wide+.35f*sin(at.y*3.1f+salt)+.16f*sin(at.y*9.7f+2.f*salt), c=floor(x);
    float own=fract(sin(c*127.1f+salt*31.7f)*43758.5453f), y=at.y*(1.6f+1.5f*own)+own*17.f, low=fract(y);
    // It swells towards its lower end and stops there.
    float half_=.20f+.26f*(1.f-low)*smoothstep(0.f,.10f,low), t=(x-c-.5f)/half_;
    float high=saturate(1.f-t*t)*smoothstep(0.f,.08f,low)*step(.25f,own);
    return float2(high>0.f ? -2.f*t*high : 0.f,high*(.45f+.55f*(1.f-low)));
}
// Wet bark under a sheet of water, or under clear ice. The picture behind is only dimmed, so one sees the bark through
// it, darker, and darkest in the furrows. What it mirrors and what is shut up in it comes on top. WATER has nothing of
// ice in it, and FAR ice no cracks and no bubbles.
template<bool WATER,bool FAR> inline half4 glazed(SlickPoint i,constant Frame& f,constant Place& at,RimBark bark,texture2d<float> crust,texture2d<float> crown,texture2d<float> forms,
                    depth2d<float> shadows,texture2d_array<float> lapSky,texture2d_array<float> lapSun) {
    const float frost=WATER ? 0.f : seasonFrost(f), amount=max(f.bark.x,frost), ice=WATER ? 0.f : frost/max(.001f,frost+f.bark.x*(1.f-frost)), night=f.skylight.w;
    float2 q=float2(i.at.x,-i.at.y), qx=dfdx(q), qy=dfdy(q);
    float pixel=max(length(qx),length(qy)), thin=max(1e-5f,min(length(qx),length(qy))), inside=slickInside(i.chart), salt=at.tone.y;
    if(inside<=0.f || amount<=0.f){discard_fragment();return half4(0);}
    float3 under=barkSeen(bark,at,i.lie,i.turn,i.at.y,max(1.f,log2(sqrt(pixel*thin)*4096.f/(2.f*tileWidth))));
    float h=under.z;
    // It runs in strands. Ice is lumpy and its strands have grown together.
    float2 run=float2(i.at.x*3.1f+.05f*sin(i.at.y*5.f+salt),i.at.y*.55f+salt*.61f);
    // The waves are those of a crust of snow. Read as finely as it is, its grains would glitter in the water.
    float4 a=crust.sample(tile,run+float2(0,WATER ? f.eyeTime.w*.045f : 0.f),bias(WATER ? 1.6f : .8f)), b=crust.sample(soft,i.at*float2(1.7f,.8f)+salt*float2(.37f,.61f));
    float lies=glazeLevel(inside,h,a.z,b.z)-(1.f-amount)*.75f;
    // By night nothing draws a line round it: it thins out over the furrows.
    float edge=mix(.10f,.030f+night*(.10f+.24f*(1.f-h)),ice)+smoothstep(.0006f,.006f,pixel)*.10f, there=smoothstep(-.4f*edge,edge,lies);
    float3 slopeOf=float3(dfdx(lies),dfdy(lies),0);
    if(there<=0.f){discard_fragment();return half4(0);}
    float3 G=normalize(float3(i.normal)), T=normalize(cross(f.zenith.xyz,G)), B=cross(T,G), to=f.eyeTime.xyz-i.world;
    float away=length(to), close=FAR ? 0.f : slickClose(away), near=smoothstep(.006f,.0010f,pixel);
    float3 V=to/away;
    float2 ropes1=WATER ? float2(0) : ropesOf(i.at,.036f,salt), ropes2=WATER || FAR ? float2(0) : ropesOf(i.at+float2(.013f,.4f),.017f,salt+5.f)*close;
    // Its surface is smooth over a rough ground. Where it is thin the plates still show in it.
    float thick=saturate(lies*1.1f)*(.30f+.95f*(1.f-h))+.45f*ice*max(ropes1.y,.6f*ropes2.y);
    float2 slope=(a.xy*2.f-1.f)*mix(.42f,.30f,ice)+(b.xy*2.f-1.f)*float2(.55f,.40f)+under.xy*mix(.42f,.14f,saturate(thick));
    slope.x+=ice*(ropes1.x*.62f+ropes2.x*.40f);
    slope*=mix(.6f,1.f,near);
    float3 N=G+T*slope.x+B*slope.y;
    if(!WATER && !FAR && lies<.22f) {
        // The rim is round like that of a drop. Running water is too thin for one: its bright line broke up into grains.
        float3 dx=T*qx.x+B*qx.y, dy=T*qy.x+B*qy.y, r1=cross(dy,G), r2=cross(G,dx);
        float det=dot(dx,r1), lift=smoothstep(.22f,.0f,lies)*mix(.012f,.022f*(1.f-night),ice)*near*close;
        float3 bend=abs(det)>1e-14f ? (slopeOf.x*r1+slopeOf.y*r2)*(lift/det) : float3(0);
        N-=bend*min(1.f,.9f/max(1e-4f,length(bend)));
    }
    N=normalize(N);
    float3 R=reflect(-V,N);
    float2 lap=FAR ? float2(1) : underAnimal(i.local,f,lapSky,lapSun);
    float direct=slickSun(i,G,f,shadows)*lap.y;
    // A sheet of water on rough bark is no mirror. Seen from a low angle its waves hide each other, and far off all of
    // them lie in one pixel: without this a wet place high up shone white at night, as if it had light of its own.
    float past=1.f-saturate(dot(N,V)), past2=past*past, smoothly=mix(mix(.16f,.30f,ice),mix(.34f,.80f,ice),near), fresnel=.025f+(smoothly-.025f)*(past2*past2*past);
    // What stands in it: straight up the sky between twigs or leaves, and further down the dark wood. So each wave has a
    // bright side and a dark one. A wave that leans away from the eye mirrors only the trunk.
    // It is read coarsely: the least tilt of a wave goes over many twigs, and each point would mirror another one.
    float gaps=crown.sample(soft,float2(.5f+.31f*R.x,.20f+.16f*R.z),level(5.f+1.f*(1.f-near))).b;
    float open=mix(mix(.10f,2.1f,smoothstep(.22f,.80f,gaps)),1.05f,.75f*(1.f-f.trees.x));
    float high=mix(saturate(.85f*R.y+.38f),.07f+1.55f*smoothstep(.60f,.97f,R.y)*smoothstep(-.10f,.36f,dot(R,G)),ice);
    float3 mirrored=f.skylight.xyz*(open*high*(1.f-.42f*ice*night)*mix(.15f,1.f,lap.x));
    float NoH=saturate(dot(N,normalize(V+f.light.xyz))), hard=mix(.0040f,.0011f,ice)+(1.f-near)*.006f, broad=.05f, d1=NoH*NoH*(hard-1.f)+1.f, d2=NoH*NoH*(broad-1.f)+1.f;
    float spot=hard/(3.14159f*d1*d1)*.035f+broad/(3.14159f*d2*d2)*mix(.0035f,.012f,ice);
    float3 light=mirrored*(fresnel*mix(.62f,1.25f,ice)+.022f)+sunlit(f)*(min(spot,20.f)*(.03f+direct)*saturate(dot(N,f.light.xyz)*2.f+.1f));
    // Running water shines along its crests alone. An even shine would lie on the bark like a grey cloth.
    if(ice<1.f)light*=mix(.18f+1.5f*smoothstep(.52f,.78f,a.z+.35f*(b.z-.5f)),1.f,ice);
    float milk=0.f;
    float3 pale=float3(0);
    if(!WATER) {
        float body=smoothstep(.30f,.75f,thick), square=.45f+.55f*saturate(dot(V,G)*1.6f), veil=smoothstep(.55f,.80f,b.z+.30f*(a.z-.5f));
        milk=body*(.30f*veil*square+.10f*max(ropes1.y,ropes2.y))+.34f*(1.f-night)*smoothstep(.13f,.02f,lies)*near;
        if(!FAR && body*close>.02f && pixel<.006f) {
            // Cracks and bubbles lie inside, so they slide against the surface as the eye goes by.
            float2 deep=q-float2(dot(V,T),dot(V,B))/max(.35f,dot(V,G))*(.006f*saturate(thick));
            // They run on over the edge of their tile, so it is bent by a slow number and is never seen twice alike.
            float2 shut=forms.sample(tile,deep*(1.f/.50f)+.030f*(b.xy-.5f)+salt*float2(.37f,.73f)).rg;
            milk+=close*body*(.80f*shut.x+.80f*shut.y*smoothstep(.50f,.70f,b.z));
        }
        milk=ice*saturate(milk);
        pale=float3(.56f,.62f,.66f)*(float3(i.round.rgb)*lap.x+sunlit(f)*(direct*.55f*saturate(.35f+dot(G,f.light.xyz))));
    }
    // Bark under water is darker, and the furrows, where it stands, darkest of all.
    float dark=mix(.52f,.38f,ice)*smoothstep(0.f,.18f,lies)+.26f*smoothstep(.62f,.22f,h)*smoothstep(0.f,.3f,lies);
    float alpha=saturate(there*(dark+(1.f-dark)*milk+fresnel*mix(.10f,.45f,ice)));
    float3 c=(light+pale*milk)*(there/max(alpha,.02f));
    return slickDone(c,alpha,i.air,f);
}
#define GLAZE_PIXEL(NAME,WATER,FAR) \
fragment half4 NAME(SlickPoint i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],texture2d<float> crust [[texture(HIGH(35))]], \
                    texture2d<float> crown [[texture(3)]],texture2d<float> forms [[texture(HIGH(45))]],depth2d<float> shadows [[texture(6)]], \
                    texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]],SLICK_BARK) { \
    return glazed<WATER,FAR>(i,f,at,SLICK_FORMS,crust,crown,forms,shadows,lapSky,lapSun); \
}
GLAZE_PIXEL(glazePixel,false,false)
GLAZE_PIXEL(glazeFarPixel,false,true)
GLAZE_PIXEL(waterPixel,true,false)
#undef GLAZE_PIXEL
// The wet under the leaves. Most of it is hidden, so it only darkens the bark and gleams a little along its crests.
fragment half4 filmPixel(SlickPoint i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],texture2d<float> crust [[texture(HIGH(35))]]) {
    float inside=slickInside(i.chart), amount=at.tone.x;
    if(inside<=0.f || amount<=0.f){discard_fragment();return half4(0);}
    float salt=at.tone.y, frost=seasonFrost(f);
    float4 a=crust.sample(tile,float2(i.at.x*3.1f,i.at.y*.55f+salt*.61f)), b=crust.sample(tile,i.at*float2(1.7f,.8f)+salt*float2(.37f,.61f));
    float lies=glazeLevel(inside,.5f,a.z,b.z)-(1.f-amount)*.75f, there=smoothstep(-.06f,.14f,lies);
    if(there<=0.f){discard_fragment();return half4(0);}
    float3 G=normalize(float3(i.normal)), T=normalize(cross(f.zenith.xyz,G)), B=cross(T,G), V=normalize(f.eyeTime.xyz-i.world);
    float2 slope=(a.xy*2.f-1.f)*.42f+(b.xy*2.f-1.f)*float2(.55f,.40f);
    float3 N=normalize(G+T*slope.x+B*slope.y), R=reflect(-V,N);
    float fresnel=.025f+.16f*pow(1.f-saturate(dot(N,V)),5.f), crest=.12f+1.f*smoothstep(.52f,.78f,a.z+.35f*(b.z-.5f));
    float3 light=f.skylight.xyz*(fresnel*crest*.45f*saturate(.85f*R.y+.38f));
    float alpha=there*mix(.62f,.40f,frost)*smoothstep(0.f,.18f,lies);
    return slickDone(light*(there/max(alpha,.02f)),alpha,i.air,f);
}

// Ice that hangs free from the lower ends of the plates, a few to a band.
vertex IcePoint dripVertex(SLICK_PLACE,uint i [[vertex_id]],uint n [[instance_id]]) {
    IcePoint o={};
    o.clip=float4(0,0,-1,1);
    float frost=seasonFrost(f);
    if(frost<.25f)return o;
    uint many=at.part.z, band=at.grow.z+n/many, one=band*64u+n%many, salt=171u+uint(at.tone.y*97.f);
    float4 h=chance(one,salt), b=chance(one,salt+1u);
    float y=(float(band)+h.x)*slickBand-slickReach*at.spin.w;
    float2 chart=float2((h.y*2.f-1.f)*.9f,y/at.spin.w);
    float inside=slickInside(chart);
    if(inside<.55f)return o;
    y+=at.spin.y;
    SlickSeat s=slickSeat(at.spin.x+chart.x*at.spin.z,y,5.2f,f,at,radii,SLICK_FORMS);
    if(s.h<.55f)return o;
    float t=float(i/2)/float(iceSteps-1), x=i&1 ? 1.f : -1.f, size=(.014f+.050f*b.x*b.x)*smoothstep(.25f,.8f,frost);
    float wide=(.0022f+.060f*size)*(1.f-pow(t,1.5f))*(1.f+.14f*sin(t*17.f+b.y*20.f));
    float3 p=s.p+s.R*(s.up+.0035f+.10f*size)+at.origin.xyz-float3(0,t*size,0);
    if(loadAt(p,f)>.1f)return o;
    float2 lean;
    p=grown(p,at.grow.x,f,lean);
    float3 d=p-f.eyeTime.xyz;
    float far=length(d), drawn=max(wide,.00022f*far);
    float end=abs(d.y)/far;
    // Seen from right below or above it is only a rod.
    if(far>6.f || far<.35f || end>.96f)return o;
    p+=f.rightX.xyz*(x*drawn);
    o.at=float2(x,t);
    o.air=half4(airAt(p,f));
    o.air.w*=half(wide/drawn*(1.f-smoothstep(4.f,6.f,far))*(1.f-smoothstep(.80f,.96f,end))*smoothstep(.35f,.7f,far));
    float back=pow(saturate(dot(d/far,f.light.xyz)),3.f);
    o.light=half3(f.skylight.xyz*.42f+f.sun.xyz*(.03f+.45f*back));
    o.spark=half3(f.sun.xyz*(.5f+1.6f*back));
    d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
fragment half4 dripPixel(IcePoint i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    // Clear in the middle, where the bark shines through, bright along one side and dark along the other.
    float x=i.at.x, t=i.at.y, rim=smoothstep(.40f,.95f,abs(x)), core=exp(-40.f*(x+.35f)*(x+.35f));
    float3 c=float3(i.light)*(.10f+.75f*core+.30f*rim*(x<0.f ? 1.f : .3f))*float3(.93f,.99f,1.02f);
    c+=float3(i.spark)*(exp(-90.f*(x-.30f)*(x-.30f))*(.10f+.5f*smoothstep(.80f,.97f,t)));
    if(f.skylight.w>0.f)c=moonlit(c,.4f,f);
    return half4(half3(finishLight(c+float3(i.air.rgb)*.6f,f.ground.w)),half(saturate(.30f+.40f*rim+.45f*core))*saturate(i.air.w));
}

// MARK: Wet leaves

// Leaves of last autumn that the wet has glued to the bark, one over the other. Most lie close. The rims of some have
// dried and curl up, and a few hold on by their upper end alone and tremble.
struct GluedLeaf {
    float4 clip [[position]];
    float3 world, local;
    half3 normal, across;
    float2 uv;
    half4 air;
    // The sun of the crown, its own number, how far this corner stands off, and how open it lies.
    half4 look;
};
vertex GluedLeaf gluedVertex(SLICK_PLACE,texture3d<float> field [[texture(8)]],uint i [[vertex_id]],uint n [[instance_id]]) {
    GluedLeaf o={};
    o.clip=float4(0,0,-1,1);
    uint across=at.part.z, rows=at.part.w, salt=41u+uint(at.tone.y*97.f);
    float4 h=chance(n,salt), k=chance(n,salt+1u), m=chance(n,salt+2u);
    // The first ones to come are the last to go.
    float there=smoothstep(0.f,.22f,at.tone.x*1.22f-k.x);
    if(there<=0.f)return o;
    // Spread evenly over the place, as seeds in a sunflower, and then strewn a little.
    float many=210.f*at.spin.z*at.spin.w+16.f, reach=sqrt((float(n)+.5f)/many)*.91f, way=float(n)*2.3999632f+at.tone.y;
    float2 c=float2(cos(way),sin(way))*reach+(h.xy-.5f)*.12f;
    float size=(.062f+.050f*h.z)*(.6f+.4f*there), turn=3.14159f+2.4f*(h.w-.5f)+(m.x>.8f ? 2.f : 0.f), s=sin(turn), co=cos(turn);
    // From the stem, which is what holds it.
    float2 q=float2(float(i%across)/float(across-1),float(i/across)/float(rows-1));
    float2 l=float2((q.x-.5f)*.75f,q.y);
    bool loose=m.y>.88f;
    float curl=k.y*k.y, rim=smoothstep(.12f,.40f,abs(l.x));
    float open=loose ? .35f+.55f*m.z+(.10f+.25f*f.blowing.z)*sin(f.eyeTime.w*(5.f+4.f*m.w)+40.f*m.x) : .02f+.30f*curl*smoothstep(.55f,1.f,q.y);
    float off=size*(open*q.y*q.y+.26f*curl*rim*(.4f+.6f*sin(3.1f*q.y+6.f*m.z))+.02f*sin(7.f*q.y+5.f*l.x+9.f*h.x));
    float2 on=size*float2(l.x*co-l.y*s,l.x*s+l.y*co)*float2(1.f,1.f);
    float angle=at.spin.x+c.x*at.spin.z+on.x/slickGirth, y=at.spin.y+c.y*at.spin.w+on.y+.5f*size;
    SlickSeat seat=slickSeat(angle,y,6.4f,f,at,radii,SLICK_FORMS);
    float3 R=seat.R, T=float3(R.z,0,-R.x), U=float3(0,1,0);
    // It gives a little over the plates it lies on.
    float rise=seat.up+.0016f+.0045f*m.w+max(0.f,off)+.0025f*(seat.h-.6f);
    float3 p=seat.p+at.origin.xyz;
    p+=R*underPaws(rise,p,f);
    o.local=p;
    float2 lean;
    o.world=grown(p,at.grow.x,f,lean);
    float3 X=T*co+U*s, Y=U*co-T*s;
    float steep=open*2.f*q.y, roll=.9f*curl*rim*sign(l.x);
    o.normal=half3(leant(lean,normalize(R-Y*steep-X*roll)));
    o.across=half3(leant(lean,X));
    uint cell=24u+uint(k.z*23.99f);
    o.uv=(float2(cell%8,cell/8)+float2(q.x,1.f-q.y))/float2(8,6);
    o.air=half4(airAt(o.world,f));
    float3 crowned=inCrown(p,at);
    o.look=half4(half(crownBroad(crowned,f,sky)*crownField(crowned,f,field)),half(k.w),half(saturate(off/.012f)),half(.55f+.45f*m.w));
    float3 d=o.world-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=seen(onView(d,f),z,f);
    o.clip.z-=.00008f+.00006f*z;
    return o;
}
fragment half4 gluedPixel(GluedLeaf i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> scan [[texture(10)]],
                          texture2d<float> relief [[texture(11)]],texture2d<float> crown [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                          texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]]) {
    float4 c0=scan.sample(leafSampler,i.uv);
    float cut=.46f, cover=1.f;
    if(f.feedback.w<0)cover=saturate((c0.a-cut)/max(length(float2(dfdx(c0.a),dfdy(c0.a))),.02f)+.5f);
    else if(c0.a<cut)discard_fragment();
    if(cover<=0.f)discard_fragment();
    float4 r=relief.sample(leafSampler,i.uv);
    float3 G=normalize(float3(i.normal)), T=normalize(float3(i.across)), V=normalize(f.eyeTime.xyz-i.world), L=f.light.xyz;
    float2 b=r.xy*2.f-1.f;
    bool behind=dot(G,V)<0.f;
    if(behind)G=-G;
    float wet=f.bark.x, frost=seasonFrost(f), own=i.look.y, off=i.look.z;
    float3 N=normalize(G+T*(b.x*.7f)+cross(G,T)*(b.y*.7f));
    // Umber, tan and a few that are still yellow. Water makes them dark and strong, and what has curled up is drier.
    float3 hue=own<.55f ? mix(float3(.42f,.31f,.22f),float3(.62f,.44f,.28f),own*1.8f) : own<.86f ? float3(.74f,.56f,.32f) : float3(1.02f,.92f,.34f);
    float soaked=wet*(1.f-.55f*off);
    float3 base=c0.rgb*hue*(1.f-.46f*soaked)*(1.f-.35f*r.z);
    base=mix(float3(dot(base,float3(.25f,.65f,.10f))),base,1.f+.18f*soaked);
    base=mix(base,float3(.55f,.60f,.64f),.55f*frost*smoothstep(.25f,.0f,r.w));
    base=mix(base,snowWhite,.85f*seasonSnow(f)*smoothstep(.35f,.8f,N.y+.5f*r.z));
    float2 under=underAnimal(i.local,f,lapSky,lapSun);
    float direct=saturate((float(i.look.x)-.035f)*1.036f);
    if(direct>0.f)direct*=visibility(i.world+G*.003f,f,shadows)*under.y;
    // What lies lower is in the shade of its neighbours, and all of it darkens to the rim, where it meets the wet.
    float ao=float(i.look.w)*mix(.62f,1.f,smoothstep(cut,.95f,c0.a))*(behind ? .5f : 1.f);
    float3 c=slickLight(base,N,ao,mix(.62f,.26f,soaked),.25f,direct,V,under.x,f);
    c+=base*float3(1.3f,1.f,.5f)*sunlit(f)*(direct*.45f*off*saturate(-dot(N,L)));
    float3 smooth_=normalize(mix(N,G,.45f)), R=reflect(-V,smooth_);
    float gaps=crown.sample(soft,panorama(R),level(3.f)).b, bright=mix(mix(.12f,1.9f,smoothstep(.22f,.80f,gaps)),1.05f,.75f*(1.f-f.trees.x));
    c+=f.skylight.xyz*(soaked*(.028f+.22f*pow(1.f-saturate(dot(smooth_,V)),5.f))*bright*saturate(.75f*R.y+.40f)*mix(.15f,1.f,under.x));
    if(f.flame.w>0.f)c+=fireLight(i.world,N,V,base,.5f,f)*ao;
    return slickDone(c,cover,i.air,f);
}
#undef SLICK_PLACE
#undef SLICK_BARK
#undef SLICK_FORMS
