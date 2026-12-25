// Light under a crown: what the leaves and limbs up the light leave of it, and how that moves in the wind.
#pragma once
#include "Common.h"

// Each gap between leaves is a pinhole. It throws a round picture of the sun, as wide as the way to the bark
// divided by 107. So the crown is drawn as the sun sees it, in layers by their distance up the light, and each
// layer is blurred by the disc of the sun at that distance. A place multiplies what the layers let through.
// Dapple.swift draws one layer after the other. It has the same numbers: how far a layer reaches across the
// light and up it, how it is drawn in towards its middle, and between which distances its leaves hang.
constant float2 veilReach=float2(4.5f,10.f);
constant float veilPull=.25f;
constant float veilSlices=25.f;
// The wood round about, further off than the own crown, as one picture that repeats after so many metres.
constant float woodPeriod=8.3333333f;

inline float2 veilSquash(float2 u) {return u*(1.f+veilPull)/(abs(u)+veilPull);}
// Texture sides for a metre across the light, in shares of the whole picture.
inline float2 veilScale(float2 q) {
    float2 u=abs(q)*veilPull/(1.f+veilPull-abs(q))+veilPull;
    return .5f*(1.f+veilPull)*veilPull/(u*u*veilReach);
}
// Where a place lies on the plane across the light that a layer was drawn for.
inline float2 acrossLight(float3 p,float3 L) {
    float c=sqrt(max(1e-4f,1.f-L.y*L.y));
    return float2(p.x*L.z-p.z*L.x,c*c*p.y-L.y*dot(p.xz,L.xz))/c;
}

// The other tree has its heights this much further up, so that the height alone tells which tree is meant.
constant float otherTree=512.f;
// A place as the shade of the crown knows it: measured from the axis of its own tree, as it would stand straight.
inline float3 inCrown(float3 p,constant Place& at) {
    bool other=any(abs(at.origin.xz)>.01f);
    return float3(p.x-at.origin.x,p.y+(other ? otherTree : 0.f),p.z-at.origin.z);
}
constexpr sampler veilSampler(coord::normalized,s_address::clamp_to_edge,t_address::clamp_to_edge,r_address::clamp_to_edge,filter::linear);

// A place in the picture of the wood round about.
inline float2 inWood(float3 p,constant Frame& f) {
    bool other=p.y>otherTree*.5f;
    float3 q=p-float3(0,other ? otherTree : 0.f,0);
    return float2(dot(q,f.sunX.xyz)+(other ? 3.1f : 0.f),dot(q,f.sunY.xyz)+(other ? f.wood.y : f.wood.x));
}
// Large light and dark from the trees round about. It changes slowly, so the corners of a mesh will do.
inline float crownBroad(float3 p,constant Frame& f,texture2d<float> sky) {
    float mask=sky.sample(soft,inWood(p,f)*float2(.16f,.12f)+float2(.116f,.125f),level(2.7f)).g;
    // Bare twigs hold back little.
    return mix(1.f,.74f+.26f*smoothstep(.07f,.64f,mask),.30f+.70f*f.trees.x);
}
// What the crown of the tree itself lets through, and in y how much of that the layers know. `nearest` leaves out
// layers close by, for Tests/SunTruth.metal.
// `first` is 0 for the layers of the tree that is climbed and 4 for those of the other one. Where a whole draw belongs to
// one tree all that hangs on it is worked out once and not for every pixel.
inline float2 veilsOf(uint first,float3 p,constant Frame& f,texture3d<float> field,uint nearest=0) {
    if(abs(p.y-f.veil[first].middle.x)>16.f)return float2(1,0);
    float3 L=homeLight(f);
    float along=alongLight(p.xz,f), left=1.f, known=1.f;
    for(uint k=nearest;k<4;k++) {
        // Nothing behind a place shades it.
        float share=smoothstep(-.2f,.1f,veilFrom[k]-along);
        if(share<=0.f)continue;
        constant auto& v=f.veil[first+k];
        float3 q=p+L*max(0.f,.5f*(veilFrom[k]+veilFrom[k+1])*(k==3 ? .8f : 1.f)-along);
        q.y-=v.middle.x;
        // The twigs have moved on since the layer was drawn.
        float up=clamp((p.y-v.middle.x)*.25f,-1.f,1.f);
        float2 sway=up<0.f ? mix(v.middle.zw,v.sway.xy,-up) : mix(v.middle.zw,v.sway.zw,up);
        float2 u=veilSquash((acrossLight(q,v.way.xyz)-sway)/veilReach);
        float inside=1.f-smoothstep(.90f,.98f,max(abs(u.x),abs(u.y)));
        known=min(known,inside);
        if(inside<=0.f)continue;
        // The root of the light is stored: deep shade needs finer steps than eight bits give it.
        float root=field.sample(veilSampler,float3(u.x*.5f+.5f,.5f-u.y*.5f,(v.way.w+.5f)/veilSlices),level(0)).r;
        left*=mix(1.f,root*root,share*inside);
        if(left<.01f)return float2(0,1);
    }
    return float2(left,known);
}
inline float2 crownVeils(float3 p,constant Frame& f,texture3d<float> field,uint nearest=0) {
    return veilsOf(abs(p.y-f.veil[0].middle.x)<=abs(p.y-f.veil[4].middle.x) ? 0 : 4,p,f,field,nearest);
}
// The spots that the crowns further off throw. They sway slowly and wide.
inline float woodSpots(float3 p,constant Frame& f,texture3d<float> field) {
    constexpr sampler round(coord::normalized,s_address::repeat,t_address::repeat,r_address::clamp_to_edge,filter::linear);
    float root=field.sample(round,float3((inWood(p,f)+f.wood.zw)/woodPeriod,(veilSlices-.5f)/veilSlices),level(0)).r;
    return mix(1.f,root*root,.30f+.70f*f.trees.x);
}
inline float crownField(float3 p,constant Frame& f,texture3d<float> field) {
    // Where the wood round about leaves next to nothing, the own crown need not be asked.
    float spots=max(0.f,woodSpots(p,f,field)-.04f)*1.0417f;
    if(spots<=0.f)return 0.f;
    float2 own=crownVeils(p,f,field);
    // Beyond the layers the crown counts by its mean.
    return own.x*mix(.62f,1.f,own.y)*spots;
}
inline float underCrown(float3 p,constant Frame& f,texture2d<float> sky,texture3d<float> field) {
    return crownBroad(p,f,sky)*crownField(p,f,field);
}
