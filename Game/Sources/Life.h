// What lives on the tree: ivy, ferns, brackets, holes and seeps. Life.swift says
// where each of them is.
#pragma once
#include "Common.h"
#include "Leaves.h"

// MARK: Light. The same sums as scenePixel, for things that are not in its list.

inline float3 lifeLight(float3 base,float3 N,float3 V,float3 p,float3 own,float ao,float rough,float through,constant Frame& f,
                        texture2d<float> sky,texture3d<float> field,depth2d<float> shadows) {
    float3 L=f.light.xyz;
    float wet=f.weather.y;
    base*=1.f-.28f*wet;
    rough=mix(rough,.32f,wet);
    float NoL=dot(N,L), lit=underCrown(own,f,sky,field)*visibility(p+N*.0016f+L*.002f,f,shadows);
    float3 sun=sunlit(f)*lit, ambient=mix(f.ground.xyz,f.skylight.xyz,saturate(.55f+.5f*N.y));
    // Light that the leaves and the lit trunk throw back from below. Without it the underside is black.
    float3 back=float3(.30f,.37f,.14f)*(f.ground.xyz/float3(.24f,.26f,.17f))*saturate(-1.1f*N.y)+f.skylight.xyz*.15f+f.ground.xyz*.5f;
    float3 c=base*(ambient*ao+back*sqrt(ao))+base*sun*(max(0.f,NoL)*ao+through*saturate(.4f-.6f*NoL));
    float3 H=normalize(L+V);
    float NoH=saturate(dot(N,H)), a=rough*rough, a2=a*a, d=a2/(3.14159f*pow(NoH*NoH*(a2-1.f)+1.f,2.f));
    c+=sun*(max(0.f,NoL)*d*.05f*ao/(4.f*max(.2f,dot(N,V))));
    float edge=pow(1.f-saturate(dot(N,V)),5.f), up=saturate(.5f+.6f*reflect(-V,N).y);
    c+=fireLight(p,N,V,base,rough,f)*ao;
    return c+f.skylight.rgb*(ao*up*(.02f+.20f*edge)*(1.f-.8f*rough+.5f*wet));
}
// Trees that come into view arrive grain by grain, and nothing is seen through the forest floor.
inline bool lifeGone(float4 clip,float3 p,constant Frame& f,constant Place& at) {
    float grain=fract(52.9829189f*fract(dot(clip.xy,float2(.06711056f,.00583715f))));
    if(at.origin.w<=grain)return true;
    float3 d=f.eyeTime.xyz-p;
    if(f.look.w>0.f && dot(d,d)>2.2f && grain<f.look.w*1.6f)return true;
    return p.y<f.eyeTime.y-f.floor.x;
}

// MARK: Ivy and ferns.

// The rows of a leaf from stalk to tip and how wide it is there, as Life.swift has them.
constant float2 ivyRows[6]={{-.45f,.09f},{-.30f,.50f},{.02f,.75f},{.42f,.75f},{.74f,.44f},{1.05f,.07f}};
// The leaves go one after the other, each over twelve metres, from the first number to the second. Those that
// stay as far as the trunk is seen grow to fill their room. A leaf is a few pixels long by then.
constant float ivyFirst=7.f, ivyLast=30.f, ivyStays=.38f;
inline float ivyShown(float rank,float far) {
    if(rank<=ivyStays)return 1.f-smoothstep(26.f,40.f-4.f*rank,far);
    float from=mix(ivyLast-12.f,ivyFirst,(rank-ivyStays)/(1.f-ivyStays));
    return 1.f-smoothstep(from,from+12.f,far);
}
inline float ivyGain(float far) {return 1.f/sqrt(1.f-.55f*smoothstep(8.f,28.f,far));}
// Fold and bend come in from the flat card on this way, and the finer light with them.
inline float ivyForm(float far) {return 1.f-smoothstep(2.f,6.f,far);}

// The air in front of a pixel of ivy, worked out where it lies.
inline float3 lifeAir(float3 c,float3 p,constant Frame& f) {return leafAir(c,half4(airAt(p,f)),f);}
struct Frond {
    float4 clip [[position]];
    float3 world, own;
    float2 uv;
    half3 normal, across;
    // Sky, age, and two numbers of its own.
    half4 kind [[flat]];
    // Across and along the blade, then 1 for a fern.
    half3 chart;
};
// `own` is its place on the straight tree, for the shade of the crown.
struct Unfolded { float3 p, n, side, own; float2 uv, chart; float4 kind; bool fern, gone; };

// `rows` is the number of the last crosspiece: 5 close by, 2 further off, 1 for a flat card.
inline Unfolded unfoldLife(uint id,float x01,float row,uint rows,device const Vertex* list,constant Frame& f,constant Place& at,
                           device const float4* weights) {
    Vertex v=list[id];
    Unfolded o;
    float4 a=openBytes(v.uv.y), b=openBytes(v.uv.z);
    uint cell=uint(v.p.w);
    o.fern=cell>=8;
    float fold=a.x, bend=a.y*2.f-1.f, size=v.uv.x;
    o.kind=b;
    float4 weight=weights[id];
    float2 lean;
    float3 anchor=grown(v.p.xyz+at.origin.xyz,at.grow.x,f,lean);
    if(at.grow.x>0)v.n=turnedBy(leaning(lean),v.n);
    if(o.fern)anchor+=bendOak(weight,f.breeze);
    float far=length(f.eyeTime.xyz-anchor);
    // A frond is as long as a hand and stands alone, so it stays until it is as small as a leaf of ivy.
    float shown=o.fern ? 1.f-smoothstep(28.f,40.f,far) : ivyShown(b.w,far);
    size*=shown*(o.fern ? 1.f : ivyGain(far));
    float form=rows==1 ? 0.f : ivyForm(far);
    // Young leaves of ivy are small.
    if(!o.fern)size*=mix(.70f,1.f,smoothstep(.10f,.45f,b.y));
    float3 radial=leant(lean,normalize(float3(v.p.x,0,v.p.z)+1e-5f));
    o.gone=shown<=0.f;
    float t=f.breeze.x/1.13f, own=6.2831853f*fract(b.z*7.3f+b.w*3.1f), g=gustAt(t-.3f*b.z,v.p.xyz);
    float3 at0, slope;
    if(o.fern) {
        float y=row/float(rows), x=(x01*2.f-1.f)*.25f;
        // Water weighs the frond down, and the wind lifts it.
        bend+=.10f*f.weather.y-(.10f*g+.05f*(.3f+g)*sin(2.1f*t+own));
        float sway=.10f*(.2f+g)*sin(1.7f*t+own*2.f);
        at0=float3(x+sway*y*y,y,abs(x)*fold-bend*y*y);
        slope=float3(-sign(x)*fold,2.f*bend*y,1.f);
        o.chart=float2(x*4.f,y);
        o.uv=(float2(float(cell-8u)+x*2.f+.5f,2.f+2.f*(1.f-y)))/4.f;
    } else {
        float2 line=rows==5 ? ivyRows[uint(row)] : float2(rows==1 ? (row<.5f ? -.32f : 1.05f) : row<.5f ? -.45f : row<1.5f ? .30f : 1.05f,.75f);
        float y=line.x, x=(x01*2.f-1.f)*line.y, up=max(0.f,y);
        // Only outwards: a leaf cannot flutter into the bark.
        float lift=.0019f/max(.012f,v.uv.x)*g*(.5f+.5f*sin(5.3f*t+own));
        at0=float3(x,y,(abs(x)*fold-bend*(x*x+up*up)+lift*up)*form);
        slope=float3((2.f*bend*x-sign(x)*fold)*form,(2.f*bend*up-lift)*form,1.f);
        o.chart=float2(x,y);
        o.uv=float2(float(cell%4u)+(x+.75f)/1.5f,float(cell/4u)+(1.05f-y)/1.5f)/4.f;
    }
    o.p=anchor+turned(v.n,at0*size);
    o.n=normalize(turned(v.n,slope));
    o.side=turned(v.n,float3(1,0,0));
    if(!o.fern) {
        // A paw and the squirrel's body press the leaves flat.
        float press=0.f;
        float3 near=homeward(o.p,f);
        for(uint j=0;j<2;j++) {
            float4 w=f.paw[j];
            float3 d=near-float3(sin(w.x)*w.z,w.y,cos(w.x)*w.z);
            press=max(press,(1.f-smoothstep(.030f,.075f,length(d)))*(1.f-saturate(w.w*50.f)));
        }
        if(f.floor.w>0.f) {
            float3 out=float3(sin(f.feedback.x),0,cos(f.feedback.x));
            float2 q=float2(dot(near.xz,float2(out.z,-out.x))/.055f,(near.y-f.floor.z)/.115f);
            press=max(press,f.floor.w*(1.f-smoothstep(.7f,1.5f,length(q)))*step(0.f,dot(near,out)));
        }
        o.p-=radial*(max(0.f,dot(o.p-anchor,radial))*press*.9f);
    }
    o.own=v.p.xyz+upright(lean,o.p-anchor);
    return o;
}
inline Frond lifeCorner(Unfolded u,constant Place& at,constant Frame& f) {
    Frond o={};
    o.clip=float4(0,0,-1,1);
    if(u.gone)return o;
    o.world=u.p;o.own=inCrown(u.own+at.origin.xyz,at);o.uv=u.uv;o.normal=half3(u.n);o.across=half3(u.side);
    o.kind=half4(u.kind);
    o.chart=half3(half2(u.chart),u.fern ? 1 : 0);
    float3 d=u.p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
vertex Frond lifeNearVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    uint c=i%18;
    return lifeCorner(unfoldLife(i/18,float(c%3)*.5f,float(c/3),5,v,f,at,weights),at,f);
}
vertex Frond lifeMiddleVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    uint c=i%9;
    return lifeCorner(unfoldLife(i/9,float(c%3)*.5f,float(c/3),2,v,f,at,weights),at,f);
}
vertex Frond lifeFarVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                           device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    uint c=i%4;
    return lifeCorner(unfoldLife(i/4,float(c&1),float(c>>1),1,v,f,at,weights),at,f);
}
// In the shadow a leaf is a kite of its rows: close enough for a shade of a few centimetres.
vertex float4 lifeShadowVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    uint c=i%18;
    Unfolded u=unfoldLife(i/18,mix(.5f,float(c%3)*.5f,.86f),float(c/3),5,v,f,at,weights);
    if(u.gone)return float4(0,0,-1,1);
    return float4(shadowNdc(u.p,f),1);
}

inline half4 frondPixel(bool close,Frond i,constant Frame& f,constant Place& at,texture2d<float> scan,texture2d<float> relief,
                        texture2d<float> sky,texture3d<float> field,depth2d<float> shadows) {
    float4 colour=scan.sample(leafSampler,i.uv,bias(-.4f));
    float softness=saturate(scan.calculate_clamped_lod(leafSampler,i.uv)*.2f), cut=mix(.5f,.36f,softness), cover=1.f;
    if(f.feedback.w<0.f)cover=saturate((colour.a-cut)/max(length(float2(dfdx(colour.a),dfdy(colour.a))),.02f)+.5f);
    else if(colour.a<cut)discard_fragment();
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0.f)return half4(0);
    #endif
    if(cover<=0.f || lifeGone(i.clip,i.world,f,at))discard_fragment();
    float3 p=i.world, V=normalize(f.eyeTime.xyz-p), N=normalize(float3(i.normal)), T=normalize(float3(i.across));
    float4 r=relief.sample(leafSampler,i.uv);
    float2 bump=r.xy*2.f-1.f;
    N=normalize(N+(T*bump.x+cross(N,T)*bump.y)*mix(.45f,.68f,close ? ivyForm(length(f.eyeTime.xyz-p)) : 0.f));
    float sky0=i.kind.x, age=i.kind.y, own=i.kind.z;
    bool fern=i.chart.z>.5h;
    Tissue t;
    if(fern) {
        t.top=colour.rgb*float3(.85f+.4f*own,1.f,.9f)*(.50f+.35f*age);
        t.under=t.top*float3(1.15f,1.1f,1.3f);
        t.through=t.top*float3(.95f,1.0f,.42f)*(1.f-.5f*r.z);
        t.rough=.55f;
    } else {
        // Young leaves are bright and yellow, old ones nearly black, and some go bronze in the cold.
        float young=1.f-smoothstep(.10f,.34f,age), bronze=smoothstep(.72f,.95f,fract(own*5.7f+age));
        t.top=colour.rgb*mix(float3(.92f,.95f,.95f),float3(1.32f,1.34f,.95f),young)*(.80f+.45f*fract(own*3.3f));
        t.top=mix(t.top,t.top*float3(1.9f,.95f,.80f),.55f*bronze*(1.f-r.z));
        t.under=float3(.085f,.125f,.055f)*(1.f+.6f*r.z);
        t.through=t.top*float3(.75f,.95f,.35f)*(.35f+.65f*young);
        // Wax shows most between the veins.
        t.rough=.36f+.22f*r.z+.16f*fract(own*11.f);
    }
    snowOnFrond(t,N,V,float3(i.normal),own,r.z,i.chart.y,f);
    // The leaf above lies over the stalk of this one, and little light comes in under it.
    float open=sky0*(fern ? 1.f : mix(.42f,1.f,smoothstep(-.35f,.55f,float(i.chart.y))));
    // The blade is never quite flat. Seen along it, some of it still faces the eye, or the whole
    // patch would turn to one blue sheen.
    if(!fern)N=normalize(N+V*(dot(N,V)>0.f ? max(0.f,.34f-dot(N,V)) : 0.f));
    float3 lifted=p+(dot(N,f.light.xyz)<0.f ? -N : N)*.0016f+f.light.xyz*.0022f;
    float lit=underCrown(i.own,f,sky,field);
    if(close)lit*=visibility(lifted,f,shadows);
    else {
        // One look at the shadow will do for a leaf of a few pixels.
        float3 q=shadowNdc(lifted,f);
        lit*=mix(1.f,shadows.sample_compare(cmp,q.xy*float2(.5f,-.5f)+.5f,q.z-.00012f),1.f-smoothstep(.82f,.98f,max(abs(q.x),abs(q.y))));
    }
    // Rain leaves a film on the wax, but a leaf of ivy is too uneven to be a mirror.
    float3 c=leafLit(t,N,V,lit,open,(fern ? 1.f : .55f)*f.weather.y,f);
    // A leaf has little blue of its own, so blue tells how much is sheen. The green must show through
    // it, or a patch in low sun looks cut from white paper.
    // Sheen has the colour of the light, warm by day.
    float3 tint=f.sun.rgb/max(f.sun.g,.001f);
    float sheen=max(0.f,c.b-.40f*c.g)/max(.25f,tint.b-.40f)*f.ground.w;
    c=max(c-tint*((sheen-sheen/(1.f+7.f*sheen))/max(f.ground.w,.001f)),c*.22f);
    float most=max(c.r,max(c.g,c.b))*f.ground.w;
    if(most>.55f)c*=(.55f+.30f*(1.f-exp(-(most-.55f)*1.1f)))/most;
    c+=fireLeaf(p,N,t.top,t.through,f);
    return half4(half3(finishLight(lifeAir(c,p,f),f.ground.w)),half(cover));
}
#define FROND_PIXEL(NAME,CLOSE) \
fragment half4 NAME(Frond i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
                    texture2d<float> scan [[texture(20)]],texture2d<float> relief [[texture(21)]],texture2d<float> sky [[texture(3)]], \
                    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) { \
    return frondPixel(CLOSE,i,f,at,scan,relief,sky,field,shadows); \
}
FROND_PIXEL(lifeNearPixel,true)
FROND_PIXEL(lifeFarPixel,false)
#undef FROND_PIXEL

// MARK: Wood, flesh and what lies on the bark.

struct Growth {
    float4 clip [[position]];
    float3 world, own;
    float4 normal, uv;
    float kind [[flat]];
};
vertex Growth lifeGrowthVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    Growth o;
    float3 p=v[i].p.xyz+bendOak(weights[i],f.breeze);
    float2 lean;
    o.own=inCrown(p+at.origin.xyz,at);o.world=grown(p+at.origin.xyz,at.grow.x,f,lean);o.normal=float4(leant(lean,v[i].n.xyz),v[i].n.w);o.uv=v[i].uv;o.kind=floor(v[i].p.w);
    float3 d=o.world-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
vertex float4 lifeGrowthShadow(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    float2 lean;
    return float4(shadowNdc(grown(v[i].p.xyz+bendOak(weights[i],f.breeze)+at.origin.xyz,at.grow.x,f,lean),f),1);
}
// Colour from the root of a bracket to its rim, `s` from 0 to 1.
inline float3 flesh(float kind,bool top,float s,float own,float4 n,float4 m,float2 q,thread float& rough,thread float& ridge) {
    float drift=.05f*(n.x-.5f)+.04f*(m.y-.5f);
    if(kind<1.5f) {
        // Turkey tail: narrow silky zones, a pale growing rim, cream pores below.
        if(!top){rough=.9f;return float3(.205f,.168f,.118f)*(.55f+.9f*n.z)*(.45f+.55f*s);}
        float z=s+drift, band=.5f+.5f*sin(z*31.f+own*9.f), broad=.5f+.5f*sin(z*13.f+own*17.f);
        float3 c=mix(float3(.075f,.046f,.028f),float3(.235f,.158f,.092f),band);
        c=mix(c,float3(.120f,.118f,.112f),.65f*smoothstep(.55f,.95f,broad)*fract(own*7.7f));
        c=mix(c,float3(.050f,.060f,.026f),.5f*(1.f-smoothstep(.1f,.45f,s))*fract(own*3.1f));
        ridge=cos(z*31.f+own*9.f)*.18f;
        rough=.62f;
        return mix(c,float3(.33f,.275f,.195f),smoothstep(.86f,.97f,z))*(.75f+.5f*n.z);
    }
    if(kind<2.5f) {
        // Chicken of the woods, past its first glow: ochre going over to a pale sulphur rim.
        if(!top){rough=.85f;return mix(float3(.150f,.088f,.030f),float3(.285f,.178f,.048f),s)*(.55f+.9f*n.z);}
        float3 c=mix(float3(.27f,.135f,.040f),float3(.34f,.180f,.050f),smoothstep(.1f,.7f,s+drift));
        c=mix(c,float3(.40f,.290f,.110f),smoothstep(.80f,.98f,s+drift));
        c=mix(c,float3(.36f,.25f,.13f),.5f*smoothstep(.55f,.75f,m.z));
        ridge=.10f*cos((s+drift)*19.f);
        rough=.78f;
        return c*(.72f+.5f*n.z);
    }
    // An old bracket: furrowed cocoa brown with a white rim, and white below.
    if(!top){rough=.92f;return mix(mix(float3(.075f,.052f,.035f),float3(.190f,.158f,.118f),smoothstep(.15f,.8f,s+drift*3.f)),float3(.090f,.060f,.038f),.6f*smoothstep(.48f,.68f,m.z))*(.55f+.9f*n.z);}
    float z=s+.4f*drift, ring=sin(z*27.f+own*9.f);
    float3 c=mix(float3(.052f,.031f,.019f),float3(.135f,.088f,.054f),.5f+.5f*ring);
    c=mix(c,float3(.105f,.090f,.070f),.6f*smoothstep(.45f,.7f,m.z));
    ridge=.35f*cos(z*27.f+own*9.f);
    rough=.72f;
    return mix(c,float3(.34f,.300f,.235f),smoothstep(.93f,.985f,z))*(.65f+.7f*n.z);
}
fragment half4 lifeGrowthPixel(Growth i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               texture2d<float> detail [[texture(2)]],texture2d<float> sky [[texture(3)]],
                               depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0.f)return half4(0);
    #endif
    if(lifeGone(i.clip,i.world,f,at))discard_fragment();
    float3 p=i.world, V=normalize(f.eyeTime.xyz-p), N=normalize(i.normal.xyz), base;
    float rough=.85f, ridge=0.f, through=0.f, ao=i.normal.w;
    float3 dx=dfdx(p), dy=dfdy(p);
    if(i.kind<.5f) {
        // The stem of old ivy: grey-brown, stringy along its length.
        float2 q=float2(i.uv.x*i.uv.z*9.f,i.uv.y*3.1f+i.uv.w);
        float4 n=detail.sample(tile,q), m=detail.sample(tile,q*float2(1.4f,.45f)+.3f);
        base=mix(float3(.030f,.021f,.014f),float3(.112f,.082f,.056f),saturate(1.5f*(m.z-.32f)+.5f*(n.z-.5f)));
        base=mix(base,float3(.060f,.064f,.030f),.35f*smoothstep(.5f,.75f,m.w));
        float3 T=surfaceU(dx,dy,dfdx(i.uv.xy),dfdy(i.uv.xy),float3(1,0,0));
        N=normalize(N+T*((m.x-.5f)*1.1f+(n.x-.5f)*.6f));
        ao*=.55f+.45f*sqrt(max(0.f,1.f-min(1.f,i.uv.x*i.uv.x)));
    } else {
        bool top=i.uv.w>=1.f;
        float own=fract(i.uv.w), s=saturate(i.uv.z);
        float4 n=detail.sample(tile,i.uv.xy*(i.kind<1.5f ? 9.f : 5.f)+own), m=detail.sample(tile,i.uv.xy*1.7f+own*3.f);
        base=flesh(i.kind,top,s,own,n,m,i.uv.xy,rough,ridge);
        float3 T=surfaceU(dx,dy,dfdx(i.uv.xy),dfdy(i.uv.xy),float3(1,0,0)), B=normalize(cross(N,T));
        float2 out=normalize(i.uv.xy+1e-5f);
        N=normalize(N+(T*out.x+B*out.y)*(ridge*smoothstep(.1f,.3f,s))+(T*(n.x-.5f)+B*(n.y-.5f))*(top ? .7f : .35f));
        through=i.kind<2.5f && top ? .15f*s : 0.f;
        // The limb and the brackets below keep most of the light from the underside, and the rim is
        // too thick to shine.
        ao*=top ? mix(1.f,.5f,smoothstep(.9f,1.f,s)) : mix(.40f,.80f,s*s);
        // Growth runs outwards in faint rings, and here and there a drop or a tooth has left its mark.
        if(!top)base*=(1.f+.16f*sin(s*34.f+5.f*m.y+own*20.f))*mix(1.f,.45f,smoothstep(.60f,.74f,m.w));
    }
    if(dot(N,V)<0.f && i.kind<.5f)N=normalize(N-V*dot(N,V)*1.1f);
    float3 c=lifeLight(base,N,V,p,i.own,ao,rough,through,f,sky,field,shadows);
    return half4(half3(finishLight(lifeAir(c,p,f),f.ground.w)),1);
}
// Holes, seeps and the deep shade under ivy: skins that melt into the bark.
fragment half4 lifeSkinPixel(Growth i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                             texture2d<float> detail [[texture(2)]],texture2d<float> sky [[texture(3)]],
                             depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0.f)return half4(0);
    #endif
    if(lifeGone(i.clip,i.world,f,at))discard_fragment();
    float3 p=i.world, d=f.eyeTime.xyz-p, V=normalize(d), N=normalize(i.normal.xyz);
    float far=length(d);
    if(i.kind>5.5f) {
        float a=.80f*i.uv.x*(1.f-smoothstep(12.f,38.f,far));
        // It covers much bark, so it is a plain stain and not worked out like a surface.
        return half4(half3(.0055h,.0068h,.0042h)*half(1.f-.7f*f.skylight.w),half(a));
    }
    if(i.kind>4.5f) {
        // Sap has soaked the bark. The streak breaks up over the plates and dries towards its end.
        float4 n=detail.sample(tile,float2(i.uv.x*.05f+i.uv.z,i.uv.y*.55f)), m=detail.sample(tile,float2(i.uv.x*.31f,i.uv.y*1.7f)+i.uv.z);
        float x=abs(i.uv.x)+.9f*(n.z-.5f)+.35f*(m.z-.5f), t=i.uv.y;
        float a=(1.f-smoothstep(.25f,.95f,x*(1.f+.5f*t)))*smoothstep(0.f,.05f,t)*(1.f-smoothstep(.35f,1.f,t+.5f*(n.w-.5f)));
        float3 c=float3(.012f,.009f,.007f)*f.skylight.rgb;
        // A thin wet shine where it is thickest.
        float3 B=normalize(N+float3(m.x-.5f,n.x-.5f,m.y-.5f)*.9f), R=reflect(-V,B);
        c+=f.skylight.rgb*(.05f*smoothstep(.55f,.75f,m.z)*saturate(R.y))*a;
        return half4(half3(finishLight(lifeAir(c,p,f),f.ground.w)),half(.72f*a));
    }
    float3 dx=dfdx(p), dy=dfdy(p);
    float3 T=surfaceU(dx,dy,dfdx(i.uv.xy),dfdy(i.uv.xy),float3(1,0,0));
    T=normalize(T-N*dot(T,N));
    float3 B=normalize(cross(N,T));
    if(dot(B,dx)*dfdx(i.uv.y)+dot(B,dy)*dfdy(i.uv.y)<0.f)B=-B;
    bool scar=i.uv.w>=1.f;
    float own=fract(i.uv.w)*6.2831853f, wide=i.uv.z, turnAt=atan2(i.uv.y,i.uv.x), r=length(i.uv.xy);
    float4 n=detail.sample(tile,i.uv.xy*7.f+own), m=detail.sample(tile,i.uv.xy*2.3f+own*.7f);
    float round=1.f+(scar ? .13f : .035f)*sin(2.f*turnAt+own)+(scar ? .07f : .02f)*sin(5.f*turnAt+own*3.f)+.05f*(m.z-.5f);
    float R=wide*round, k=r/R;
    float3 base, c;
    float cover=1.f-smoothstep(scar ? 1.55f : 1.25f,scar ? 2.05f : 1.62f,k+.55f*(m.z-.5f)+.3f*(n.z-.5f));
    float2 out=i.uv.xy/max(1e-5f,r);
    if(k<1.f) {
        // Follow the sight in until it meets the wall or the floor.
        float3 w=float3(dot(-V,T),dot(-V,B),dot(-V,N));
        float2 e=w.xy;
        float a=max(1e-6f,dot(e,e)), b=dot(i.uv.xy,e), t=(-b+sqrt(max(0.f,b*b-a*(r*r-R*R))))/a;
        float depth=scar ? .017f : .10f, down=max(0.f,-w.z)*t;
        bool floor=down>depth;
        if(floor){t=depth/max(1e-4f,-w.z);down=depth;}
        float2 q=i.uv.xy+e*t;
        float4 g=detail.sample(tile,floor ? q*6.f : float2(atan2(q.y,q.x)*.07f,down*3.f)+own);
        float open=exp(-down/(R*(scar ? 1.6f : .62f)));
        if(scar) {
            // Old heartwood: grey, split along the grain and dark in the middle.
            float crack=smoothstep(.62f,.8f,detail.sample(tile,float2(q.x*7.f,q.y*.9f)+own).w);
            base=mix(float3(.105f,.080f,.058f),float3(.035f,.024f,.016f),saturate(crack+.7f*(1.f-smoothstep(.0f,.75f,length(q)/R))));
            base*=.55f+.9f*g.z;
        } else base=mix(float3(.075f,.044f,.024f),float3(.19f,.120f,.066f),g.z)*(.8f+.4f*g.w);
        float3 inward=floor ? N : normalize(-T*q.x-B*q.y+N*(R*.25f));
        c=lifeLight(base,inward,V,p,i.own,open*(scar ? .7f : .55f),.85f,0.f,f,sky,field,shadows)*mix(open,1.f,scar ? .35f : 0.f);
        c*=mix(1.f,.35f,smoothstep(.75f,1.f,k)*(floor ? 1.f : 0.f));
    } else {
        // The lip: worn smooth by feet round a hole, rolled and grey round a scar.
        float lip=(k-1.f)/(scar ? .75f : .32f);
        base=mix(scar ? float3(.128f,.106f,.080f) : float3(.150f,.098f,.058f),scar ? float3(.082f,.070f,.054f) : float3(.090f,.070f,.050f),smoothstep(.2f,1.f,lip));
        base*=.5f+n.z;
        if(scar)base*=1.f-.45f*smoothstep(.6f,.9f,.5f+.5f*sin(turnAt*9.f+4.f*m.z+own))*smoothstep(.3f,.9f,lip);
        float slope=lip<1.f ? cos(lip*3.14159f)*(scar ? 1.f : .9f) : 0.f;
        N=normalize(N-(T*out.x+B*out.y)*slope+(T*(n.x-.5f)+B*(n.y-.5f))*.9f);
        c=lifeLight(base,N,V,p,i.own,i.normal.w*mix(.55f,1.f,smoothstep(0.f,.3f,lip)),scar ? .8f : .6f,0.f,f,sky,field,shadows);
    }
    return half4(half3(finishLight(lifeAir(c,p,f),f.ground.w)),half(cover));
}
