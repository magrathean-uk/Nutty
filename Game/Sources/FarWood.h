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
    float kind [[flat]], cell [[flat]];
    // Worked out at the corners, for leaves lie many deep: the sun that gets here, the light of the
    // sky, the colour of the air with how much of it lies between, and the hue of the blades.
    half3 sun, sky;
    half4 air;
    half hue;
};

// The colour of the air between the trees at this hour, looking along `d`.
inline float3 farAir(float3 d,constant Frame& f) {
    float day=1.f-f.skylight.w;
    float3 air=f.skylight.rgb*mix(float3(.30f),float3(.20f,.26f,.24f),day)+f.sun.rgb*mix(.030f,.022f,day);
    float sun=saturate(dot(d,f.light.xyz));
    // Lit mist round the sun, wide and without an edge.
    air+=f.sun.rgb*f.sun.w*(.030f*pow(sun,6.f)+.11f*pow(sun,30.f))*(1.f-.6f*f.skylight.w);
    return air;
}
inline float farThick(float range) { return 1.f-exp(-.0095f*max(0.f,range-3.f)); }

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
    float patch=smoothstep(.60f-.13f*deep,.74f-.13f*deep,dapple);
    FarLight l;
    l.sun=f.sun.rgb*mix(.04f+.96f*patch,1.f,.30f*deep*deep);
    l.sky=mix(f.ground.rgb,f.skylight.rgb,saturate(.55f+.45f*up))*(.38f+.40f*deep);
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
        back=mix(back,gold*float3(.72f,.80f,1.1f),t);
        lit=mix(lit,gold,t);
    }
    return lit*sun*l.sun+back*sky*l.sky;
}
inline float3 farNight(float3 c,float leaf,constant Frame& f) {
    return mix(c,dot(c,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),mix(.45f,.72f,leaf)*f.skylight.w);
}

// An old trunk is never straight. The bends come round with the period of the wood.
inline float3 farBend(float y,uint n) {
    float a=y*.392699f, k=float(n)*1.7f;
    return float3(.30f*sin(a+k)+.11f*sin(2.f*a+2.3f*k),0,.27f*cos(a+1.6f*k)+.12f*sin(2.f*a+k));
}
// How stout a trunk still is with `above` metres of it to go.
inline float farTaper(float above) { return mix(.20f,1.f,smoothstep(0.f,15.f,above)); }
// What stands under the floor is cut off before it is drawn. To throw it away pixel by pixel would
// make the trunks that are hidden behind others cost as much as those in view.
struct FarCorner {
    FarRaster at;
    float over [[clip_distance]];
};
vertex FarCorner farOakVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                              constant Place& at [[buffer(2)]],uint i [[vertex_id]],
                              texture2d<float> noise [[texture(9)]]) {
    Vertex a=v[i];
    float s=sin(at.spin.x), c=cos(at.spin.x), size=at.spin.y;
    float3 p=a.p.xyz, n=a.n.xyz;
    float attach=a.uv.z, y=p.y, slim=1.f;
    FarCorner corner;
    thread FarRaster& o=corner.at;
    if(a.p.w<.5f) {
        float above=at.tone.y-y, angle=atan2(p.x,p.z);
        // Broad ribs, and roots that run out into the floor.
        float girth=at.spin.w*farTaper(above);
        float over=y+at.origin.y-(f.eyeTime.y-f.floor.x);
        float toe=.5f+.5f*cos(5.f*angle+float(at.part.x));
        girth*=1.f+.05f*sin(3.f*angle+.9f*y)+.035f*sin(5.f*angle-1.7f*y)+(.35f+1.0f*toe)*exp(-2.1f*max(0.f,over));
        p.xz*=girth;
    } else {
        p.xz*=size;
        // The swollen foot of a limb was made for a trunk 0.3 m thick. High up it shrinks with the trunk.
        slim=min(1.f,at.spin.w*farTaper(at.tone.y-attach)/.3f);
        float near=mix(slim,1.f,smoothstep(0.f,1.5f,length(p.xz)));
        p.xz*=near;
        p.y=attach+(p.y-attach)*near;
        // A limb of a stout tree is stouter, where it leaves the trunk.
        float free=saturate(length(p.xz)*.3f);
        float t=f.eyeTime.w*1.1f+attach*2.f+float(at.part.x);
        p+=(bearing*sin(t)+float3(0,.35f,0)*sin(1.7f*t+p.x))*(.05f*free*free);
    }
    p=float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s);
    n=float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
    p+=farBend(at.spin.z+(a.p.w<.5f ? y : attach),at.part.x);
    o.world=p+at.origin.xyz;
    o.normal=n;
    o.uv=a.uv.xy;
    if(a.p.w<.5f) o.uv=float2(a.uv.x*max(1.f,round(at.spin.w*3.6f)),-(at.spin.z+y)/16.f)+float2(float(at.part.x)*.37f,0);
    o.above=at.tone.y-y;
    o.height=at.spin.z+y;
    o.kind=a.p.w;
    o.cell=a.uv.w;
    float3 d=o.world-f.eyeTime.xyz;
    float range=length(d);
    float3 way=d/range;
    float3 own=float3(o.world.x+f.skyShift.x,o.height,o.world.z+f.skyShift.z);
    FarLight l=farLight(own,o.above,a.p.w>1.5f ? .25f : n.y,f,noise);
    o.sun=half3(l.sun);
    o.sky=half3(l.sky);
    if(a.p.w>.5f && a.p.w<1.5f) {
        // The trunk keeps light from the foot of a limb.
        float foot=mix(1.f,smoothstep(.15f,1.3f,length(a.p.xz)),slim*slim);
        o.sun*=half(foot);
        o.sky*=half(.45f+.55f*foot);
    }
    o.air=half4(half3(farAir(way,f)),half(.72f*farThick(range)));
    o.hue=half(fract(o.cell*.37f+noise.sample(soft,farWander(own)*.013f+at.tone.x,level(0)).r*.8f)*.999f);
    float z=dot(d,f.look.xyz);
    o.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    corner.over=o.world.y-f.eyeTime.y+f.floor.x;
    return corner;
}

inline half4 farBark(FarRaster i,constant Frame& f,constant Place& at,texture2d<float> bark,texture2d<float> grain,
                     texture2d<float> noise) {
    float3 p=i.world;
    float3 N=normalize(i.normal);
    float3 T=surfaceU(dfdx(p),dfdy(p),dfdx(i.uv),dfdy(i.uv),float3(N.z,0,-N.x)), B=cross(N,T);
    float4 g=grain.sample(farSoft,i.uv);
    float2 slope=(g.xy*2.f-1.f)*2.3f;
    N=normalize(N+T*slope.x+B*slope.y);
    float3 base=bark.sample(farSoft,i.uv).rgb*mix(float3(.90f,.88f,.86f),float3(1.55f,1.45f,1.34f),at.tone.x);
    base*=mix(.28f,1.25f,smoothstep(.34f,.60f,g.z));
    // Moss keeps to the damp side and to the lower trunk, and lies on the backs of limbs.
    float patch=noise.sample(soft,farWander(float3(i.uv.x*4.f,i.height,at.tone.x*40.f))*.021f,level(0)).r;
    float low=exp(-.35f*max(0.f,p.y-f.eyeTime.y+f.floor.x));
    float moss=smoothstep(.42f,.75f,patch*.7f+.35f*low+.25f*dot(N,float3(-.4f,.5f,-.75f)));
    base=mix(base,float3(.075f,.105f,.025f)*(.5f+g.z),.75f*moss);
    base=mix(base,base*float3(.52f,.5f,.5f),.55f*f.weather.y);
    float3 c=base*(float3(i.sun)*saturate(dot(N,f.light.xyz))+float3(i.sky)*(.8f+.3f*N.y));
    c=farNight(c,0,f);
    c=mix(c,float3(i.air.rgb),float(i.air.a));
    return half4(half3(finishLight(c,f.ground.w)),1);
}

fragment half4 farBarkPixel(FarRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
                            texture2d<float> noise [[texture(9)]]) {
    return farBark(i,f,at,bark,grain,noise);
}
// Only for a tree that comes or goes. It is laid over the wood behind it, without its far side.
fragment half4 farFadingPixel(FarRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
                              texture2d<float> noise [[texture(9)]]) {
    half4 c=farBark(i,f,at,bark,grain,noise);
    c.a=half(at.origin.w*smoothstep(-.02f,.10f,dot(normalize(i.normal),normalize(f.eyeTime.xyz-i.world))));
    return c;
}

fragment half4 farLeafPixel(FarRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            texture2d<float> sprays [[texture(16)]]) {
    float3 p=i.world, d=p-f.eyeTime.xyz;
    d=normalize(d);
    float3 N=normalize(i.normal);
    float facing=-dot(N,d), lit=dot(N,f.light.xyz);
    // How squarely the card itself is met. On edge its leaves would be drawn out to streaks.
    float flat=abs(dot(normalize(cross(dfdx(p),dfdy(p))),d));
    // Seen from the side the light falls on, or from the other one with the light coming through.
    bool through=facing*lit<0.f;
    float2 grad=float2(length(float2(dfdx(i.uv.x),dfdy(i.uv.x))),length(float2(dfdx(i.uv.y),dfdy(i.uv.y))));
    float lod=clamp(log2(max(grad.x,grad.y)*512.f),0.f,5.f);
    float2 inset=clamp(i.uv,.004f*exp2(lod),1.f-.004f*exp2(lod));
    float2 cell=float2(fmod(i.cell,4.f),floor(i.cell*.25f)+(through ? 2.f : 0.f));
    float4 s=sprays.sample(leafSampler,(cell+inset)*.25f,level(max(0.f,lod-.6f)));
    // Close by the edge is drawn sharper than the picture has it.
    float a=saturate((s.a-.5f)*clamp(1.6f-lod*.6f,1.f,1.6f)+.5f)*smoothstep(.30f,.60f,flat)*at.origin.w;
    float leaf=s.b, sun=s.r*s.r*.6f, sky=s.g*s.g*.6f;
    float hue=i.hue;
    FarLight l;
    l.sun=float3(i.sun)*(.35f+.75f*abs(lit));
    l.sky=float3(i.sky);
    float3 c=farLeaf(sun,sky,l,through ? 1.f : 0.f,hue,at.tone.z,f);
    // Against the sun a blade glows.
    c+=c*(through ? 1.f : 0.f)*.9f*pow(saturate(dot(d,f.light.xyz)),6.f)*f.sun.w*(1.f-f.skylight.w);
    c=mix(float3(1.2f,1.f,.8f)*(sun*l.sun+sky*l.sky),c,leaf);
    c=farNight(c,leaf,f);
    c=mix(c,float3(i.air.rgb),float(i.air.a));
    return half4(half3(finishLight(c,f.ground.w)),half(a));
}

// The wood behind the ring: one long picture on three rounds of trees, each further off and paler,
// with the forest floor in front of them.
vertex Sky farLayersVertex(uint i [[vertex_id]]) {
    float2 p=float2(i==1 ? 3 : -1,i==2 ? 3 : -1);
    return {float4(p,.99998f,1),p};
}
inline float3 floorLook(float2 at,float2 dx,float2 dy,constant Frame& f,texture2d<float> litter,texture2d<float> noise) {
    // Two lays of the same tile, one turned, so that no pattern shows from high up.
    float2 q=float2(at.x*.809f-at.y*.588f,at.x*.588f+at.y*.809f);
    float broad=noise.sample(soft,at*.0021f+.2f,level(0)).r, mid=noise.sample(soft,at*.0083f+.6f,level(0)).r;
    float other=smoothstep(.42f,.58f,mid);
    float3 c=0;
    if(other<1.f) c+=(1.f-other)*litter.sample(tile,at*.25f,gradient2d(dx*.25f,dy*.25f)).rgb;
    if(other>0.f) c+=other*litter.sample(tile,q*.183f+.4f,gradient2d(dx*.183f,dy*.183f)).rgb;
    float wild=smoothstep(.40f,.62f,.6f*broad+.4f*mid);
    float lum=dot(c,float3(.3f,.6f,.1f));
    c=mix(c,float3(.30f,.46f,.11f)*(lum*1.6f),.8f*wild);
    float patch=smoothstep(.50f,.66f,farDapple(float3(at.x,0,at.y),noise));
    return c*(f.sun.rgb*(.04f+.42f*patch)+f.skylight.rgb*.38f);
}
fragment half4 farLayersPixel(Sky i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              texture2d<float> noise [[texture(9)]],texture2d<float> strip [[texture(17)]],
                              texture2d<float> litter [[texture(18)]]) {
    float3 d=normalize(f.look.xyz+i.uv.x*f.rightX.xyz*f.rightX.w+i.uv.y*f.upY.xyz*f.upY.w);
    float2 o=f.eyeTime.xz+at.origin.xz;
    float high=f.eyeTime.y+at.origin.y, flat=max(length(d.xz),.02f);
    float ground=d.y<-.001f ? f.floor.x/-d.y : 1e6f;
    float pixel=max(length(dfdx(d)),length(dfdy(d)));
    float3 air=farAir(d,f), sum=0;
    float open=1.f, mist=0;
    float4 seen=0;
    float3 where=0;
    // How the place on the floor changes is worked out for every pixel, or it would break at the edges.
    // The floor itself is only looked up where no tree hides it.
    float2 lies=o+d.xz*min(ground,400.f), dx=dfdx(lies), dy=dfdy(lies);
    bool floor=ground<1e5f;
    // One look at the patches of sun does for all rounds. They only differ far off.
    float patch=farDapple(float3(o.x,high,o.y)+d*(24.f/flat),noise);
    const float3 radius=float3(20.f,31.f,50.f), repeats=float3(4.f,6.f,10.f);
    float along=dot(o,d.xz/flat), back=pow(saturate(dot(d,f.light.xyz)),4.f);
    // The tree tops are even in the measure of the wood, but for the few metres of their ragged line.
    float lowest=at.spin.z>0.f ? min(at.spin.x,at.spin.y) : at.spin.x;
    // High up the round is met at a slant and its leaves would be drawn as lines.
    float slant=1.f-smoothstep(.62f,.82f,d.y);
    for(uint k=0;k<3 && slant>0.f;k++) {
        float R=radius[k], t=(sqrt(max(0.f,along*along+R*R-dot(o,o)))-along)/flat;
        if(ground<t)break;
        float3 p=float3(o.x,high,o.y)+d*t;
        // Above the highest tops there is nothing to look up.
        if(p.y>max(at.spin.x,at.spin.z>0.f ? at.spin.y : at.spin.x)+9.6f)continue;
        float turn=atan2(p.z,p.x)*.15915494f;
        float2 uv=float2(turn*repeats[k]+float(k)*.37f,-(p.y+float(k)*5.3f)/16.f);
        if(k==1)uv.x=-uv.x;
        float2 step=float2(pixel*t*repeats[k]/(6.2831853f*R),pixel*t/(16.f*flat));
        float4 s=strip.sample(farSoft,uv,gradient2d(float2(step.x,0),float2(0,step.y)));
        // Between the trees there is nothing to light.
        if(s.a<.01f)continue;
        // The tops of the trees make an uneven line, ragged with leaves. It closes after a full turn.
        float line=0, stands=1.f;
        if(p.y>lowest-10.f) {
            line=2.4f*sin(turn*31.415927f+float(k)*2.f)+1.6f*sin(turn*75.398224f+1.3f)+1.1f*sin(turn*163.36282f+float(k));
            float old=at.spin.x+line, fresh=at.spin.y+line, reach=p.y-6.f*(s.a-.5f);
            stands=mix(1.f-smoothstep(old-3.f,old+1.5f,reach),1.f-smoothstep(fresh-3.f,fresh+1.5f,reach),at.spin.z);
        }
        float a=s.a*stands*slant;
        if(a<.01f)continue;
        // Down by the floor it is dark and damp.
        float haze=farThick(t), share=open*a*(1.f-haze), damp=1.f-.6f*exp(-.8f*max(0.f,p.y-high+f.floor.x));
        mist+=open*a*haze;
        seen+=share*float4(s.r*s.r*.6f*damp,s.g*s.g*.6f*damp,s.b,1.f);
        where+=share*float3(min(30.f,max(0.f,mix(at.spin.x,at.spin.y,at.spin.z)+line-p.y)),float(k),uv.x);
        open*=1.f-a;
        if(open<.01f)break;
    }
    if(seen.w>0.f) {
        // All rounds are lit in one go. Three times over it would cost as much as the whole ring.
        float3 way=where/seen.w, got=seen.xyz/seen.w;
        FarLight l=farLit(fract(patch+way.y*.09f),way.x,0.f,f);
        float hue=abs(fract(patch*3.f+way.y*.3f+.5f*way.z)*2.f-1.f);
        float3 c=farLeaf(got.x*(1.f+1.4f*back),got.y,l,.7f,hue,at.tone.z*smoothstep(.25f,.6f,hue+.3f*at.tone.z),f);
        c=mix(float3(1.25f,1.f,.78f)*(got.x*l.sun+got.y*l.sky),c,got.z);
        sum+=seen.w*farNight(c,got.z,f);
    }
    sum+=mist*air;
    if(open>.01f && floor) {
        float3 under=farNight(floorLook(lies,dx,dy,f,litter,noise),.3f,f);
        sum+=open*mix(under,air,farThick(ground));
        open=0;
    }
    if(open>0.f) {
        // Behind the last round nothing is made out any more. Low down there is only wood and mist.
        float tops=mix(at.spin.x,at.spin.y,at.spin.z)-high;
        float edge=clamp(tops/70.f,-.1f,.62f);
        float a=1.f-smoothstep(edge-.05f,edge+.28f,d.y);
        sum+=open*a*air*.86f;
        open*=1.f-a;
    }
    float a=1.f-open;
    return half4(half3(finishLight(sum/max(a,.001f),f.ground.w)),half(a*at.origin.w));
}
