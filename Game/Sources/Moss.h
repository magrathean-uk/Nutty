// Fronds of moss on the bark by the paws.
#pragma once
#include "Fire.h"

// Measured crop origins and stem bases in the 2048-square moss atlas.
// `axis` and `across` are packed by MossBeds.Shoot in Oak.swift.
struct Sprig { packed_float3 root; uint axis, across, kind; };
// Three signed numbers of ten bits. The library has no call for them in every version of the language.
inline float3 unpacked(uint v) {return float3(int3(uint3(v<<22,v<<12,v<<2))>>22)*(.0125f/511.f);}
constant float4 patches[] = {
    {98,178,227,354}, {555,125,167,996}, {871,110,178,968},
    {1292,325,317,623}, {1694,349,227,354}, {112,1316,311,400},
    {537,1331,341,495}, {995,1275,251,549}, {1440,1318,341,495}
};
constant float bases[] = {224,626,1011,1327,1820,278,679,1152,1582};
struct MossPoint {
    float4 clip [[position]];
    float3 p;
    half3 normal;
    float2 uv;
    half3 tone;
};

inline float loadAt(float3 root,constant Frame& f) {
    float press=0;
    for(uint k=0;k<2;k++){
        float4 a=f.paw[k];
        float3 delta=(root-float3(sin(a.x)*a.z,a.y+.008f,cos(a.x)*a.z))*float3(51,32,51);
        float distance=dot(delta,delta);
        press=max(press,(1-smoothstep(.36f,1.42f,distance))*(1-smoothstep(.0005f,.0065f,a.w)));
    }
    return press;
}

vertex MossPoint sprigVertex(device const Sprig* data [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                             uint v [[vertex_id]],uint n [[instance_id]]) {
    Sprig s=data[n];
    float3 own=s.root;
    float2 lean;
    float3 root=grown(own,at.grow.x,f,lean);
    float3 delta=root-f.eyeTime.xyz;
    float3 R=leant(lean,normalize(float3(own.x,0,own.z)));
    float distance2=dot(delta,delta);
    MossPoint out={};
    if(distance2>3.0f || dot(delta,R)>.023f){
        out.clip=float4(0,0,-1,1);
        return out;
    }
    uint id=s.kind&255;
    float4 chart=patches[id];
    float2 q=float2(v&1,v>>1);
    float2 pixel=chart.xy+float2(q.x,1-q.y)*chart.zw;
    float u=(pixel.x-bases[id])/chart.w;
    float wind=.025f*sin(3.1f*f.eyeTime.w+own.x*8.f+own.y*5.f);
    float3 axis=leant(lean,unpacked(s.axis)), across=leant(lean,unpacked(s.across));
    float3 stem=axis;
    float pressure=loadAt(own,f);
    // Leave the stem base pinned and fold the tip against the grain.
    stem-=R*dot(stem,R)*pressure*.91f;
    stem.y-=pressure*length(axis)*.58f;
    // A shoot is some 4 mm long. It begins where that is less than 4 pixels of a phone and has a metre to grow.
    float fade=1-smoothstep(.70f,1.72f,sqrt(distance2));
    float3 p=root+fade*(stem*q.y+across*(u+wind*q.y));
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    out.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    out.p=p;
    out.normal=half3(normalize(R+.59f*normalize(cross(axis,across))));
    out.uv=pixel/2048.f;
    out.tone=half3(q.y,float((s.kind>>8)&255)/255.f,pressure);
    return out;
}

fragment half4 sprigPixel(MossPoint i [[stage_in]],constant Frame& f [[buffer(1)]],
                          texture2d<float> sky [[texture(3)]],depth2d<float> shadow [[texture(6)]],
                          texture2d<float> atlas [[texture(7)]],texture3d<float> field [[texture(8)]]) {
    float4 v=atlas.sample(leafSampler,i.uv);
    float coverage=1.f;
    if(f.feedback.w<0)coverage=smoothstep(.10f,.65f,v.a);
    else if(v.a<.35f)discard_fragment();
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0) return half4(0);
    #endif
    float3 N=float3(i.normal),L=f.light.xyz;
    // Muted roots and translucent, lighter tips.
    float3 c=v.rgb*float3(.62f,.66f,.36f)+float3(.022f,.030f,.008f);
    float3 base=c*mix(.47f,1.16f,float(i.tone.y))*(.62f+.38f*float(i.tone.x));
    float sun=underCrown(homeward(i.p,f),f,sky,field)*visibility(i.p+N*.0009f,f,shadow)*(.08f+.92f*abs(dot(N,L)));
    float3 ambient=float3(.50,.57,.50)*max(1.f+(f.skylight.xyz-noonSky),0.f);
    float3 sunlight=float3(1.38,1.15,.76)+(f.sun.xyz-noonSun)*float3(.368f,.367f,.330f);
    float3 lit=base*(ambient+sunlight*sun);
    lit*=1.f-.68f*float(i.tone.z);
    lit=moonlit(lit,.55f,f);
    lit+=fireLeaf(i.p,N,base,base*.7f,f);
    return half4(half3(finishLight(lit,f.ground.w)),coverage);
}
