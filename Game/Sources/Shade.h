// The shade that the squirrel's body lays on the bark under it, seen from behind and while it waits.
#pragma once
#include "Common.h"

// The sun's map throws its shadow where the sun gets through. This is the other half: how much of the
// soft light of the wood its body, limbs and brush keep from the bark. It is dark and small where a
// hand or a foot stands and wide and faint below the belly. Worked out at the corners of a sheet
// that lies on the bark; BodyShade.swift lays it out.
constant uint bodySolids=22;
struct BodyShade { float4 clip [[position]]; float dark; float shown [[flat]]; };
// `at.spin` holds the number of places across and along, then the angle and the height of its middle.
// `at.tone` holds its half width, and how far it goes up and down, in metres.
vertex BodyShade bodyShadeVertex(constant Frame& wood [[buffer(1)]],constant Place& at [[buffer(2)]],
                                 device const float* radii [[buffer(3)]],device const float4* solid [[buffer(4)]],
                                 uint i [[vertex_id]]) {
    constant Frame& f=nearFrame(wood);
    BodyShade o;
    uint wide=uint(at.spin.x), high=uint(at.spin.y);
    float u=float(i%wide)/float(wide-1)*2.f-1.f, v=float(i/wide)/float(high-1);
    float height=at.spin.w+mix(at.tone.y,-at.tone.z,v);
    float angle=at.spin.z+u*at.tone.x*f.feedback.z;
    float r=surfaceRadius(angle,height,f,radii);
    float3 N=float3(sin(angle),0,cos(angle)), p=N*r+float3(0,height,0);
    float open=1.f;
    for(uint k=0;k<bodySolids;k++) {
        float4 one=solid[k*2], two=solid[k*2+1];
        float3 line=two.xyz-one.xyz, to=p-one.xyz;
        float s=saturate(dot(to,line)/max(1e-9f,dot(line,line)));
        float3 gap=one.xyz+line*s-p;
        float d=length(gap), rad=mix(one.w,two.w,s), near=saturate(rad/max(d,rad*.8f));
        // More than its bare size on the sky: the coat reaches further, and in the wood most light comes
        // in low, from the sides that a body so close to the bark keeps shut.
        open*=1.f-.86f*pow(near,1.35f)*saturate(dot(gap,N)/max(d,1e-5f)*.8f+.30f);
    }
    float edge=smoothstep(1.f,.72f,abs(u))*smoothstep(0.f,.10f,v)*smoothstep(1.f,.80f,v);
    // Above a broken rim there is no bark to lie on.
    edge*=smoothstep(0.f,.03f,f.grid.z+f.grid.y/f.grid.w-.10f-height);
    o.dark=(1.f-open)*edge;
    o.shown=at.origin.w;
    o.clip=float4(0,0,-1,1);
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    // A little nearer than the bark it lies on, without moving in the picture.
    o.clip.z-=.00012f;
    return o;
}
fragment half4 bodyShadePixel(BodyShade i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    // What little light is left in there is brown by day and blue under the moon.
    half3 left=mix(half3(.006h,.0045h,.003h),half3(.0008h,.0014h,.0028h),half(f.skylight.w));
    return half4(left,half(min(.90f,i.dark)*i.shown*(1.f-.3f*f.skylight.w)));
}
