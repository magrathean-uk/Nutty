// The trees round about, the wood behind them and the forest floor.
//
// Its pictures hold no colour. Red is what the sun gives back, green what the sky does, blue is 1 on
// leaves, and alpha is coverage. The hour, the weather and the season colour them here.
// See Tools/farwood.py.
#pragma once
#include "Common.h"

// Nothing far off is met at a slant that calls for more than this.
constexpr sampler farSoft(address::repeat,filter::linear,mip_filter::linear,max_anisotropy(2));

struct FarRaster {
    float4 clip [[position]];
    float3 world, normal;
    float2 uv;
    // Metres of the tree still above this point, and its height in the measure of the wood.
    float above, height;
    // Worked out at the corners, for leaves lie many deep: the sun that gets here, the light of the
    // sky and the air in between, as airAt gives it.
    half3 sun, sky;
    half4 air;
};

// Patches of sun wander through the crowns. `p` is measured from the wood, and all that depends on
// the height comes round with its period, or a leap would end in another light than it began.
inline float2 farWander(float3 p) { float a=p.y*.392699f; return p.xz+float2(3.1f*sin(a)+1.2f*cos(2.f*a),2.8f*cos(a+.7f)); }
inline float farDapple(float3 p,texture2d<float> noise) {
    float2 q=farWander(p);
    return noise.sample(soft,q*.0043f+.31f,level(0)).r*.62f+noise.sample(soft,q*.0117f+.77f,level(0)).r*.38f;
}
struct FarLight { float3 sun, sky; };
// Direct light and light from all round for a place with `above` metres of tree over it.
inline FarLight farLit(float dapple,float above,float up,constant Frame& f) {
    float deep=exp(-.045f*max(0.f,above-3.f));
    float patch=smoothstep(.55f-.12f*deep,.68f-.12f*deep,dapple);
    FarLight l;
    l.sun=f.sun.rgb*mix(.07f+.93f*patch,1.f,.30f*deep*deep);
    l.sky=mix(f.ground.rgb,f.skylight.rgb,saturate(.55f+.45f*up))*(.44f+.36f*deep);
    return l;
}
inline FarLight farLight(float3 p,float above,float up,constant Frame& f,texture2d<float> noise) {
    return farLit(farDapple(p,noise),above,up,f);
}
// Leaves give back a dull green and let a bright yellow one through.
inline float3 farLeaf(float sun,float sky,FarLight l,float through,float hue,float turned,constant Frame& f) {
    float3 back=mix(float3(.40f,.88f,.20f),float3(.60f,.95f,.22f),hue);
    float3 lit=mix(back,mix(float3(.40f,.86f,.045f),float3(.72f,.96f,.055f),hue)*.78f,through);
    if(turned>0.f) {
        float t=turned*smoothstep(.05f,.35f,hue+.35f*turned);
        float3 gold=mix(float3(1.9f,.72f,.12f),float3(1.75f,1.12f,.14f),fract(hue*3.7f));
        back=mix(back,gold*float3(.72f,.80f,.80f),t);
        lit=mix(lit,gold,t);
    }
    return lit*sun*l.sun+back*sky*l.sky;
}
inline float3 farNight(float3 c,float leaf,constant Frame& f) {
    return moonlit(c,mix(.45f,.72f,leaf),f);
}

// An old trunk is never straight. The bends come round with the period of the wood.
// Some old ones are nearly upright and some lean twice as far. The young ones, from FarOaks.old on, are bowed.
inline float3 farBend(float y,uint n) {
    float a=y*.392699f, k=float(n)*1.7f;
    float far=n>=19 ? 2.1f+.8f*fract(float(n)*.618f) : .6f+1.3f*fract(float(n)*.618f);
    return far*float3(.30f*sin(a+k)+.11f*sin(2.f*a+2.3f*k),0,.27f*cos(a+1.6f*k)+.12f*sin(2.f*a+k));
}
// How stout a trunk still is with `above` metres of it to go.
inline float farTaper(float above) { return .025f+.975f*pow(saturate(above/15.f),.72f); }
// What a corner becomes further off, and where it shrinks to. See FarWoodModel.swift.
struct FarShape { float4 plain, root; };
// Nothing may appear at once. High over the eye a trunk begins as a point, a limb as a thread and each spray
// as nothing, and all of them grow for some seconds at full speed. `from` is where one begins. It differs from
// spray to spray, so that no edge of the wood is seen to come down, and the wood is there before its leaves. FarView.sight is the largest number here.
inline float farTrunkGrown(float over) { return 1.f-smoothstep(22.f,57.f,over); }
inline float farGrown(float over,float from) {
    return 1.f-smoothstep(from-16.f,from,over);
}
// How far a storey has gone over to its plain shape, complete before the meshes are exchanged at 15 m.
inline float farPlain(float distance) { return smoothstep(7.f,14.8f,distance); }
// Where a corner of the far wood belongs. `over` is its height above the floor.
struct FarPoint { float3 p, n; float over, slim, grown=1.f; };
inline float3 farTrunk(float angle,float y,float floor,constant Frame& f,constant Place& at) {
    // Broad ribs, and roots that run out into the floor.
    float high=y+at.origin.y;
    float girth=at.spin.w*farTaper(at.tone.y-y)*farTrunkGrown(high-f.eyeTime.y);
    float toe=.5f+.5f*cos(5.f*angle+float(at.part.x));
    girth*=1.f+.05f*sin(3.f*angle+.9f*y)+.035f*sin(5.f*angle-1.7f*y)+(.35f+1.0f*toe)*exp(-2.1f*max(0.f,high-floor));
    return float3(sin(angle)*girth,y,cos(angle)*girth);
}
inline FarPoint farPlace(Vertex a,uint i,device const FarShape* shapes,constant Frame& f,constant Place& at) {
    FarPoint o;
    float s=sin(at.spin.x), c=cos(at.spin.x), size=at.spin.y;
    float3 p=a.p.xyz, n=a.n.xyz;
    float attach=a.uv.z, y=p.y, floor=f.eyeTime.y-f.floor.x;
    o.slim=1.f;
    if(at.part.z>0) {
        // What grows on the floor.
        p*=size;
        float t=f.eyeTime.w*1.3f+float(at.part.x);
        p+=bearing*(.03f*p.y*p.y*sin(t+p.x*2.f));
        o.p=float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s)+at.origin.xyz;
        o.n=float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
        o.over=1.f;
        return o;
    }
    if(a.p.w<.5f) {
        // Fourteen sides and sixteen joints go over into half as many: every other corner moves on to the
        // line between its neighbours.
        constexpr float side=6.2831853f/14.f, joint=.5f;
        uint k=i%15, j=i/15;
        float angle=float(k)*side, bend=(at.part.y&1u)>0 ? 0.f : farPlain(at.tone.w);
        p=farTrunk(angle,y,floor,f,at);
        if(bend>0.f && ((k|j)&1)) {
            float da=(k&1) ? side : 0.f, dy=(j&1) ? joint : 0.f;
            p=mix(p,.5f*(farTrunk(angle-da,y+dy,floor,f,at)+farTrunk(angle+da,y-dy,floor,f,at)),bend);
        }
    } else {
        FarShape shape=shapes[i];
        float rank=shape.root.w, over=at.origin.y+shape.root.y-f.eyeTime.y;
        p=mix(p,shape.plain.xyz,farPlain(at.tone.w));
        float grown=farGrown(over,a.p.w<1.5f ? 62.f-6.f*rank : 42.f+20.f*fract(rank*61.7f));
        // Thin twigs far off are hidden in the leaves. Each goes at a distance of its own.
        if(shape.plain.w>0.f)grown*=1.f-smoothstep(9.f+6.f*rank,15.5f+6.f*rank,at.tone.w);
        // The last sprays of the share are the ones that are just coming.
        if(a.p.w>1.5f)grown*=smoothstep(0.f,.07f,as_type<float>(at.part.w)-rank);
        p=shape.root.xyz+(p-shape.root.xyz)*grown;
        o.grown=grown;
        // The swollen foot of a limb was made for a trunk 0.3 m thick. High up it shrinks with the trunk.
        o.slim=min(1.f,at.spin.w*farTaper(at.tone.y-attach)/.3f);
        // Near the top of a tree the limbs are shorter as well.
        float whole=mix(.74f,1.f,smoothstep(0.f,.45f,o.slim));
        p.xz*=size*whole;
        p.y=attach+(p.y-attach)*whole;
        // Only wood close by the trunk is drawn in. A spray would be pulled into streaks.
        if(a.p.w<1.5f) {
            float near=mix(o.slim,1.f,smoothstep(0.f,.8f,length(p.xz)));
            p.xz*=near;
            p.y=attach+(p.y-attach)*near;
        }
        float free=saturate(length(p.xz)*.3f);
        float t=f.eyeTime.w*1.1f+attach*2.f+float(at.part.x);
        p+=(bearing*sin(t)+float3(0,.35f,0)*sin(1.7f*t+p.x))*(.05f*free*free);
    }
    p=float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s);
    o.n=float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
    p+=farBend(at.spin.z+(a.p.w<.5f ? y : attach),at.part.x);
    o.p=p+at.origin.xyz;
    o.over=o.p.y-floor;
    // A limb that leaves its trunk below the floor, or close above it, is not there at all. It would
    // stand in the litter like a dead sapling.
    if(a.p.w>.5f && attach+at.origin.y-floor<2.6f)o.over=-1.f;
    return o;
}
// What stands under the floor is cut off before it is drawn. To throw it away pixel by pixel would
// make the trunks that are hidden behind others cost as much as those in view.
struct FarCorner {
    FarRaster at;
    float over [[clip_distance]];
};
vertex FarCorner farOakVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                              constant Place& at [[buffer(2)]],device const FarShape* shapes [[buffer(4)]],
                              uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    Vertex a=v[i];
    FarCorner corner;
    thread FarRaster& o=corner.at;
    FarPoint q=farPlace(a,i,shapes,f,at);
    float y=a.p.y;
    bool trunk=a.p.w<.5f, low=at.part.z>0;
    o.world=q.p;
    o.normal=q.n;
    o.uv=a.uv.xy;
    if(trunk) o.uv=float2(a.uv.x*max(1.f,round(at.spin.w*3.6f)),-(at.spin.z+y)/16.f)+float2(float(at.part.x)*.37f,0);
    o.above=low ? 8.f : at.tone.y-y;
    o.height=at.spin.z+y;
    float3 d=o.world-f.eyeTime.xyz;
    float3 own=float3(o.world.x+f.skyShift.x,o.height,o.world.z+f.skyShift.z);
    FarLight l=farLight(own,o.above,q.n.y,f,noise);
    o.sun=half3(l.sun);
    // A round limb is darkest underneath, where only the floor lights it, and that is what one sees.
    o.sky=half3(l.sky*(trunk ? 1.f : .72f+.32f*q.n.y));
    if(!trunk && !low) {
        // The trunk keeps light from the foot of a limb.
        float foot=mix(1.f,smoothstep(.25f,.95f,length(a.p.xz)),q.slim*q.slim);
        o.sun*=half(.25f+.75f*foot);
        o.sky*=half(.72f+.28f*foot);
    }
    o.air=half4(airAt(o.world,f));
    float z=dot(d,f.look.xyz);
    o.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    corner.over=q.over;
    return corner;
}

// The same spots of sun as on the tree that is climbed, swaying with the crowns above. `q` is in metres. Where a
// spot is hardly a pixel wide only the mean is left.
inline float farSpots(float2 q,float wide,constant Frame& f,texture3d<float> field) {
    constexpr sampler round(coord::normalized,s_address::repeat,t_address::repeat,r_address::clamp_to_edge,filter::linear);
    float root=field.sample(round,float3((q+1.6f*f.wood.zw)/woodPeriod,(veilSlices-.5f)/veilSlices),level(0)).r;
    return mix(.30f+1.7f*root*root,1.f,smoothstep(.05f,.20f,wide));
}
inline half4 farBark(FarRaster i,constant Frame& f,constant Place& at,texture2d<float> bark,texture2d<float> grain,
                     texture2d<float> noise,texture3d<float> field) {
    float3 p=i.world;
    float3 N=normalize(i.normal);
    // The height comes round with the period of the wood, sixteen metres, so eight of them count as one round here.
    float spots=dot(N,f.light.xyz)<-.5f ? 1.f : farSpots(float2(.4f*dot(N.xz,normalize(float2(f.light.z,-f.light.x)))+7.3f*at.tone.x,i.height*(woodPeriod*.125f)),
                         max(length(dfdx(p)),length(dfdy(p))),f,field);
    float3 T=surfaceU(dfdx(p),dfdy(p),dfdx(i.uv),dfdy(i.uv),float3(N.z,0,-N.x)), B=cross(N,T);
    float4 g=grain.sample(farSoft,i.uv);
    float2 slope=(g.xy*2.f-1.f)*2.3f;
    N=normalize(N+T*slope.x+B*slope.y);
    float3 base=bark.sample(farSoft,i.uv).rgb*mix(float3(.90f,.88f,.86f),float3(1.55f,1.45f,1.34f),at.tone.x);
    base*=mix(.28f,1.25f,smoothstep(.34f,.60f,g.z));
    // The upper bits say what kind of tree it is, as for the trees that are climbed. See TreeKind.
    const uint kind=at.part.y>>4;
    float bare=1.f;
    if(kind==1u) {
        // Orange paper, grey where old sheets still hold.
        float l=dot(base,float3(.24f,.65f,.11f)), old=noise.sample(soft,float2(i.uv.x*.11f,i.height*.012f)+.3f,level(1)).r;
        base=mix(l*float3(2.30f,1.24f,.84f),l*float3(1.36f,1.10f,.90f),smoothstep(.40f,.62f,old))+float3(.030f,.013f,.006f);
        bare=.25f;
    } else if(kind==2u) {
        // White paper with black lips across it, and black where it broke open.
        float lips=grain.sample(farSoft,float2(i.uv.y*5.f,i.uv.x*.7f+.2f)).z, broke=noise.sample(soft,float2(i.uv.x*.21f,i.height*.031f),level(0)).r;
        float black=max(smoothstep(.40f,.30f,lips),smoothstep(.60f,.70f,broke+.35f*(.5f-g.z)));
        base=mix(float3(.44f,.42f,.385f)*(.78f+.35f*g.z),float3(.055f,.047f,.040f),.88f*black);
        bare=.12f;
    } else if(kind==3u) {
        float level1=noise.sample(soft,float2(i.uv.x*.03f,i.height*.11f)+.6f,level(0)).r, l=dot(base,float3(.24f,.65f,.11f));
        base=mix(l*float3(1.75f,.98f,.78f),l*float3(1.5f,1.36f,1.25f),smoothstep(.4f,.6f,level1));
        bare=.35f;
    } else if(kind==4u) {
        // Smooth and grey, with green where the damp lies.
        float level1=noise.sample(soft,float2(i.uv.x*.05f,i.height*.021f)+.6f,level(0)).r;
        base=mix(float3(.185f,.186f,.170f),float3(.105f,.118f,.078f),smoothstep(.4f,.62f,level1))*(.80f+.35f*g.z);
        bare=.5f;
    }
    // Moss keeps to the damp side and to the lower trunk, and lies on the backs of limbs.
    float patch=noise.sample(soft,farWander(float3(i.uv.x*4.f,i.height,at.tone.x*40.f))*.021f,level(0)).r;
    float low=exp(-.35f*max(0.f,p.y-f.eyeTime.y+f.floor.x));
    float moss=smoothstep(.42f,.75f,patch*.7f+.35f*low+.25f*dot(N,float3(-.4f,.5f,-.75f)));
    base=mix(base,float3(.075f,.105f,.025f)*(.5f+g.z),.75f*moss*bare);
    base=mix(base,base*float3(.52f,.5f,.5f),.55f*f.weather.y);
    if(f.bark.y+f.bark.z>0.f) {
        // Snow on the backs of limbs, and driven against the weather side of the trunks.
        float side=smoothstep(-.1f,.9f,-dot(normalize(i.normal),float3(f.blowing.x,0,f.blowing.y)));
        float lies=1.35f*N.y+.40f*side+.9f*side*(patch-.5f)+1.5f*(g.z-.5f)-1.10f+.72f*f.bark.y;
        base=mix(base,float3(.42f,.45f,.48f),.16f*f.bark.z*(1.f-.8f*f.bark.w)*smoothstep(.50f,.75f,g.z)*saturate(.5f+N.y));
        base=mix(base,float3(.66f,.69f,.73f),f.bark.y*smoothstep(-.30f,.40f,lies));
    }
    float3 c=base*(float3(i.sun)*(spots*saturate(dot(N,f.light.xyz)))+float3(i.sky)*(.8f+.3f*N.y));
    c=farNight(c,0,f);
    c=c*float(i.air.a)+float3(i.air.rgb);
    return half4(half3(finishLight(c,f.ground.w)),1);
}

fragment half4 farBarkPixel(FarRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
                            texture2d<float> noise [[texture(9)]],texture3d<float> field [[texture(8)]]) {
    return farBark(i,f,at,bark,grain,noise,field);
}
// Only for a tree that comes or goes. It is laid over the wood behind it, without its far side.
fragment half4 farFadingPixel(FarRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
                              texture2d<float> noise [[texture(9)]],texture3d<float> field [[texture(8)]]) {
    half4 c=farBark(i,f,at,bark,grain,noise,field);
    c.a=half(at.origin.w*smoothstep(-.02f,.10f,dot(normalize(i.normal),normalize(f.eyeTime.xyz-i.world))));
    return c;
}

// Leaves lie many deep, so all their light is worked out at the corners. A pixel only looks up what
// share of the sun and of the sky is given back, once for a blade lit from this side and once for one
// that the light comes through.
struct SprayRaster {
    float4 clip [[position]];
    float2 uv;
    half3 sun, sky, sunThrough, skyThrough;
    half4 air;
    // How squarely the card is met, and how sharp its edges are drawn.
    half2 edge;
    // Where its picture lies, and 1 where the light comes through it.
    float3 cell [[flat]];
};
struct SprayCorner {
    SprayRaster at;
    float over [[clip_distance]];
};
vertex SprayCorner farSprayVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                  constant Place& at [[buffer(2)]],device const FarShape* shapes [[buffer(4)]],
                                  uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    Vertex a=v[i];
    SprayCorner corner;
    thread SprayRaster& o=corner.at;
    o={};
    FarPoint q=farPlace(a,i,shapes,f,at);
    o.clip=float4(0,0,-1,1);
    corner.over=q.over;
    if(q.over<0.f || q.grown<=0.f)return corner;
    // How squarely the whole card is met. On edge its leaves would be drawn out to streaks.
    float3 face;
    face.x=fmod(a.n.w,1024.f)/511.5f-1.f;
    face.z=floor(a.n.w/1024.f)/511.5f-1.f;
    face.y=sqrt(max(0.f,1.f-face.x*face.x-face.z*face.z));
    float turnS=sin(at.spin.x), turnC=cos(at.spin.x);
    face=float3(face.x*turnC+face.z*turnS,face.y,face.z*turnC-face.x*turnS);
    float3 d=q.p-f.eyeTime.xyz;
    float range=length(d), cell=a.uv.w;
    float3 way=d/range;
    float met=dot(face,way);
    if(abs(met)<.24f)return corner;
    float3 own=float3(q.p.x+f.skyShift.x,at.spin.z+a.p.y,q.p.z+f.skyShift.z);
    bool low=at.part.z>0;
    FarLight l=farLight(own,low ? 9.f : at.tone.y-a.p.y,.25f,f,noise);
    float lit=.35f+.75f*abs(dot(q.n,f.light.xyz));
    l.sun*=lit;
    float hue=fract(cell*.37f+noise.sample(soft,farWander(own)*.013f+at.tone.x,level(0)).r*.8f)*.999f;
    if(low) {
        // Ferns and brambles are darker towards their middle, and stay green for longer than the oaks.
        float open=smoothstep(-.1f,.9f,a.p.y);
        l.sun*=open*(cell<18.f ? 1.f : .8f);
        l.sky*=.35f+.75f*open;
        hue*=cell<18.f ? .75f : .35f;
    }
    float turned=at.tone.z*(low ? .35f : 1.f);
    if(!low) {
        // The crowns of the other kinds: dark and blue, light and yellow, and red in autumn.
        const uint kind=at.part.y>>4;
        float3 tint=kind==1u ? float3(.52f,.66f,.86f) : kind==2u ? float3(1.16f,1.12f,.92f) : kind==3u ? mix(float3(.92f,.98f,1.05f),float3(1.12f,.48f,.60f),turned) : float3(1.f);
        l.sun*=tint;l.sky*=tint;
    }
    float glow=1.f+.9f*pow(saturate(dot(way,sunWay(f))),6.f)*f.sun.w*(1.f-f.skylight.w);
    FarLight sun{l.sun,float3(0)}, sky{float3(0),l.sky};
    o.sun=half3(farNight(farLeaf(1.f,0.f,sun,0.f,hue,turned,f),1.f,f)*f.ground.w);
    o.sky=half3(farNight(farLeaf(0.f,1.f,sky,0.f,hue,turned,f),1.f,f)*f.ground.w);
    o.sunThrough=half3(farNight(farLeaf(1.f,0.f,sun,1.f,hue,turned,f),1.f,f)*f.ground.w*glow);
    o.skyThrough=half3(farNight(farLeaf(0.f,1.f,sky,1.f,hue,turned,f),1.f,f)*f.ground.w*glow);
    float4 air=airAt(q.p,f);
    o.air=half4(half3(air.rgb*f.ground.w),half(air.a));
    o.uv=a.uv.xy;
    // The first eight sprays have a second picture, of the light that comes through.
    bool through=met*dot(face,f.light.xyz)>0.f;
    o.cell=float3(fmod(cell,4.f),floor(cell*.25f)+(through && cell<8.f ? 2.f : 0.f),through);
    o.edge=half2(half(smoothstep(.24f,.52f,abs(met))),half(clamp(2.1f-.055f*range,1.f,1.6f)));
    float z=dot(d,f.look.xyz);
    o.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    return corner;
}
// finishLight in half precision. The exposure is in the light already.
inline half3 farFinish(half3 c) {
    c=max(mix(half3(dot(c,half3(.25h,.65h,.10h))),c,1.10h),0.h);
    return saturate(c*(2.51h*c+.052h)/(c*(2.50h*c+.62h)+.142h));
}
constexpr sampler spraySampler(filter::linear,mip_filter::linear,address::clamp_to_edge,lod_clamp(0.f,5.f));
fragment half4 farLeafPixel(SprayRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            texture2d<half> sprays [[texture(16)]]) {
    bool through=i.cell.z>0.f;
    half4 s=sprays.sample(spraySampler,(i.cell.xy+i.uv)*float2(.25f,.2f),bias(-.6f));
    half leaf=s.b*half(1.f-f.trees.x);
    // As the leaves go, the twigs that held them are left.
    half a=saturate((s.a-.5h)*i.edge.y+.5h)*i.edge.x*half(at.origin.w)*(1.h-leaf);
    // A twig finer than a pixel still takes its share of the light.
    a=max(a,saturate(s.a*2.2h)*i.edge.x*half(at.origin.w)*half(1.f-f.trees.x)*(1.h-s.b));
    if(a<.004h)discard_fragment();
    half sun=s.r*s.r*.6h, sky=s.g*s.g*.6h;
    half3 c=through ? sun*i.sunThrough+sky*i.skyThrough : sun*i.sun+sky*i.sky;
    // Twigs are grey-brown, whether the blades are green or gold.
    c*=mix(mix(half3(1.5h,.80h,2.2h),half3(.60h,1.05h,2.4h),half(at.tone.z)),half3(1),s.b);
    if(f.bark.y+f.bark.z>0.f) {
        half white=half(max(.75f*f.bark.y,.30f*f.bark.z))*smoothstep(.10h,.42h,s.g)*(1.h-s.b);
        c=mix(c,half3((f.skylight.rgb*.48f+f.sun.rgb*.09f)*f.ground.w),white);
    }
    c=c*i.air.a+i.air.rgb;
    return half4(f.laid.w<0.f ? max(c,0.h) : farFinish(c),a);
}

// The wood behind the ring: one long picture on three rounds of trees, each further off and paler,
// with the forest floor in front of them.
vertex Sky farLayersVertex(uint i [[vertex_id]]) {
    float2 p=float2(i==1 ? 3 : -1,i==2 ? 3 : -1);
    return {float4(p,.99998f,1),p};
}
inline float3 floorLook(float2 at,float2 dx,float2 dy,constant Frame& f,float turned,texture2d<float> litter,texture2d<float> noise,
                        texture3d<float> field) {
    // Two lays of the same tile, one turned, so that no pattern shows from high up.
    float2 q=float2(at.x*.809f-at.y*.588f,at.x*.588f+at.y*.809f);
    float broad=noise.sample(soft,at*.0021f+.2f,level(0)).r, mid=noise.sample(soft,at*.0083f+.6f,level(0)).r;
    float other=smoothstep(.42f,.58f,mid);
    float3 c=0;
    if(other<1.f) c+=(1.f-other)*litter.sample(farSoft,at*.25f,gradient2d(dx*.25f,dy*.25f)).rgb;
    if(other>0.f) c+=other*litter.sample(farSoft,q*.183f+.4f,gradient2d(dx*.183f,dy*.183f)).rgb;
    float wild=smoothstep(.40f,.62f,.6f*broad+.4f*mid);
    float lum=dot(c,float3(.3f,.6f,.1f));
    // Last year's leaves are a dull brown in summer. Only fresh ones are orange.
    c=mix(float3(1.34f,.92f,.54f)*lum,c,.15f+.85f*turned);
    c=mix(c,float3(.30f,.46f,.11f)*(lum*1.6f),.62f*wild);
    float patch=smoothstep(.50f,.66f,farDapple(float3(at.x,0,at.y),noise))
        *farSpots(at,max(length(dx),length(dy)),f,field);
    patch=mix(1.f,patch,.45f+.55f*f.trees.x);
    // Bluebells and wood anemones have their weeks while the light still falls to the floor.
    float spring=f.trees.y*(1.f-smoothstep(.55f,1.f,f.trees.x))*(1.f-f.bark.y);
    if(spring>0.f) {
        float sheet=noise.sample(soft,at*.031f+.11f,level(0)).r, tuft=noise.sample(soft,at*.37f+.7f,level(0)).r, star=noise.sample(soft,at*1.7f,level(0)).r;
        c=mix(c,float3(.105f,.185f,.045f)*(.5f+lum),.55f*spring*smoothstep(.35f,.6f,tuft));
        c=mix(c,float3(.150f,.135f,.46f)*(.55f+.9f*tuft),.62f*spring*smoothstep(.47f,.60f,sheet)*smoothstep(.34f,.62f,tuft+.25f*(star-.5f)));
        c=mix(c,float3(.66f,.68f,.64f),.75f*spring*smoothstep(.56f,.44f,sheet)*smoothstep(.72f,.80f,star));
    }
    if(f.bark.y>0.f) {
        // Snow, with what stands up out of the litter still showing through where it is thin.
        float drift=noise.sample(soft,at*.11f+.3f,level(0)).r, stands=smoothstep(.16f,.42f,lum);
        float lies=smoothstep(.0f,.35f,1.25f*f.bark.y-.45f*drift-.35f*stands);
        c=mix(c,float3(.64f,.68f,.72f)*(.80f+.30f*drift),lies);
    }
    return c*(f.sun.rgb*(.03f+.68f*patch)+f.skylight.rgb*.30f);
}
fragment half4 farLayersPixel(Sky i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              texture2d<float> noise [[texture(9)]],texture2d<float> strip [[texture(17)]],
                              texture2d<float> litter [[texture(18)]],texture3d<float> heavens [[texture(4)]],
                              texture3d<float> field [[texture(8)]]) {
    float3 d=normalize(f.look.xyz+i.uv.x*f.rightX.xyz*f.rightX.w+i.uv.y*f.upY.xyz*f.upY.w);
    float pixel=max(length(dfdx(d)),length(dfdy(d)));
    // Steeply up there is only sky.
    float tops=at.spin.x-f.eyeTime.y-at.origin.y;
    float edge=clamp(tops/70.f,-.1f,.62f);
    if(d.y>max(.82f,edge+.28f))return half4(0);
    float2 o=f.eyeTime.xz+at.origin.xz;
    float high=f.eyeTime.y+at.origin.y, flat=max(length(d.xz),.02f);
    float ground=d.y<-.001f ? f.floor.x/-d.y : 1e6f;
    float3 air=airColour(d,46.f,f), close=airColour(d,14.f,f), sum=0, S=sunWay(f);
    // Far haze is lit by the sky that stands behind it, and goes over into it without a seam.
    float4 behind=airGlow(float3(d.x,max(d.y,.035f),d.z),S,skyHour(f.air.x),heavens);
    float3 rim=behind.rgb+f.sun.rgb*(behind.a*ahead(dot(d,S),.62f)*.30f*min(1.f,f.sun.w));
    rim=mix(rim,float3(dot(rim,float3(.3f,.6f,.1f)))*float3(.92f,1.f,1.06f),.8f*f.air.y);
    air=mix(air,rim*.46f,.55f);
    // Soft shafts between the crowns. They all point to the sun, and pass slowly as the eye moves.
    float3 side=normalize(cross(S,float3(0,0,1))), fore=cross(side,S);
    float2 fan=float2(dot(d,side),dot(d,fore));
    float spread=length(fan), clear=f.sun.w*(1.f-f.skylight.w)*(1.f-f.weather.x);
    if(clear>.05f && spread>.2f) {
        float2 ring=fan/spread;
        float ray=noise.sample(soft,ring*.085f+float2(.13f,.57f)+.0021f*o,level(0)).r;
        ray=smoothstep(.46f,.72f,ray)*smoothstep(.2f,.5f,spread)*clear*(1.f-smoothstep(.35f,.8f,d.y))*smoothstep(-.75f,-.1f,d.y);
        air+=f.sun.rgb*float3(.110f,.112f,.066f)*ray;
        close+=f.sun.rgb*float3(.075f,.078f,.042f)*ray;
    }
    float open=1.f;
    float3 mist=0;
    float4 seen=0;
    float3 where=0;
    // How the place on the floor changes is worked out for every pixel, or it would break at the edges.
    // The floor itself is only looked up where no tree hides it.
    float2 lies=o+d.xz*min(ground,400.f), dx=dfdx(lies), dy=dfdy(lies);
    bool floor=ground<1e5f;
    // One look at the patches of sun does for all rounds. They only differ far off.
    float patch=farDapple(float3(o.x,high,o.y)+d*(24.f/flat),noise);
    const float3 radius=float3(23.f,42.f,60.f), repeats=float3(5.f,9.f,12.f);
    float along=dot(o,d.xz/flat), back=saturate(dot(d,S));
    back*=back;
    back*=back;
    // Where the ray meets a round is its own bearing and a little more, by how far it passes the middle.
    float bearingOf=atan2(d.z,d.x), aside=(o.y*d.x-o.x*d.z)/flat;
    // The tree tops are even in the measure of the wood, but for the few metres of their ragged line.
    // High up the round is met at a slant and its leaves would be drawn as lines.
    float slant=1.f-smoothstep(.62f,.82f,d.y);
    for(uint k=0;k<2 && slant>0.f;k++) {
        float R=radius[k], t=(sqrt(max(0.f,along*along+R*R-dot(o,o)))-along)/flat;
        if(ground<t)break;
        float3 p=float3(o.x,high,o.y)+d*t;
        // Above the highest tops there is nothing to look up.
        if(p.y>at.spin.x+9.6f)continue;
        float x=aside/R, turn=(bearingOf+x+.1666667f*x*x*x)*.15915494f;
        float2 uv=float2(turn*repeats[k]+float(k)*.37f,-(p.y+float(k)*5.3f)/16.f);
        if(k==1)uv.x=-uv.x;
        float2 step=float2(pixel*t*repeats[k]/(6.2831853f*R),pixel*t/(16.f*flat));
        float4 s=strip.sample(soft,uv,level(max(0.f,log2(max(step.x*4096.f,step.y*2048.f))-.15f)));
        // Between the trees there is nothing to light.
        if(s.a<.01f)continue;
        // Their feet are lost in the low growth, and not cut off along a line.
        float foot=p.y-high+f.floor.x;
        // The tops of the trees make an uneven line, ragged with leaves. It closes after a full turn.
        float line=0, stands=1.f;
        if(p.y>at.spin.x-10.f) {
            line=2.4f*sin(turn*31.415927f+float(k)*2.f)+1.6f*sin(turn*75.398224f+1.3f)+1.1f*sin(turn*163.36282f+float(k));
            float end=at.spin.x+line, reach=p.y-6.f*(s.a-.5f);
            stands=1.f-smoothstep(end-3.f,end+1.5f,reach);
        }
        float a=s.a*stands*slant*smoothstep(-.3f,2.6f,foot+1.4f*(s.r+s.g-.8f));
        // In winter one looks in between the twigs, less so far off, where they lie many deep.
        a*=1.f-s.b*(1.f-f.trees.x)*(k==0 ? .72f : .58f);
        if(a<.01f)continue;
        // Down by the floor it is dark and damp.
        // Without leaves in front the stems would stand there as dark scraps. Twigs veil them.
        float low=mistShare(t,foot,f), haze=mix(hazeShare(t,foot,f),1.f,.60f*(1.f-f.trees.x))*(1.f-low);
        float share=open*a*(1.f-haze-low), damp=1.f-.6f*exp(-.8f*max(0.f,foot));
        mist+=open*a*float3(haze*(k==0 ? float2(.5f,.5f) : float2(0,1)),low);
        seen+=share*float4(s.r*s.r*.6f*damp,s.g*s.g*.6f*damp,s.b,1.f);
        where+=share*float3(min(30.f,max(0.f,at.spin.x+line-p.y)),float(k),uv.x);
        open*=1.f-a;
        if(open<.01f)break;
    }
    if(seen.w>0.f) {
        // All rounds are lit in one go. Three times over it would cost as much as the whole ring.
        float3 way=where/seen.w, got=seen.xyz/seen.w;
        FarLight l=farLit(fract(patch+way.y*.09f),way.x,0.f,f);
        float hue=abs(fract(patch*3.f+way.y*.3f+.5f*way.z)*2.f-1.f);
        float3 c=farLeaf(got.x*(1.f+1.4f*back),got.y,l,.7f,hue,at.tone.z*smoothstep(.25f,.6f,hue+.3f*at.tone.z),f);
        float bare=1.f-f.trees.x;
        c=mix(float3(1.25f,1.f,.78f)*(got.x*l.sun+got.y*l.sky),c,got.z*(1.f-bare));
        // What is left of a far crown is a web of twigs, white after snow.
        c=mix(c,f.skylight.rgb*.46f+f.sun.rgb*.075f,bare*max(.62f*f.bark.y,.28f*f.bark.z)*smoothstep(.05f,.5f,got.y+.3f*got.z));
        sum+=seen.w*farNight(c,got.z,f);
    }
    sum+=mist.x*close+mist.y*air+mist.z*mistColour(f);
    if(open>.01f && floor) {
        // A white floor would end in a line against the mist. It goes over into it.
        float dim=max(f.bark.y,f.falls.z)*smoothstep(22.f,70.f,ground);
        float3 under=farNight(floorLook(lies,dx,dy,f,at.tone.z,litter,noise,field),.3f,f);
        under=mix(under,mix(close,air,smoothstep(10.f,45.f,ground))*mix(1.f,.86f,dim),mix(.8f,1.f,dim)*hazeShare(ground,0.f,f));
        sum+=open*mix(under,mistColour(f),mistShare(ground,0.f,f));
        open=0;
    }
    if(open>0.f) {
        // Behind the last round nothing is made out any more. Low down there is only wood and mist.
        float a=1.f-smoothstep(edge-.05f,edge+.28f,d.y);
        sum+=open*a*mix(air*.86f,mistColour(f),mistShare(70.f,f.floor.x+70.f*d.y,f));
        open*=1.f-a;
    }
    float a=1.f-open;
    return half4(half3(finishLight(sum/max(a,.001f),f.ground.w)),half(a*at.origin.w));
}
