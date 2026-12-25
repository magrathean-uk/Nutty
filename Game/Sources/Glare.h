// The glare round what is brighter than white paper: the sun between leaves, a glint on wet bark. Small and
// soft, as the eye itself makes it, and only on a screen that goes above white. See Glare.swift.
#pragma once
#include "Common.h"

constexpr sampler glareSampler(filter::linear,address::clamp_to_edge);
// Only what is above white, a quarter as wide and high. One dazzling point must not count for more than
// a patch of them, or it would flicker as it moves from pixel to pixel.
fragment half4 glarePick(Sky i [[stage_in]],texture2d<float> image [[texture(0)]]) {
    float2 one=1.f/float2(image.get_width(),image.get_height()), st=i.p.xy*4.f*one;
    float3 sum=0;
    float all=0;
    for(int k=0;k<4;k++) {
        float3 c=image.sample(glareSampler,st+one*float2(k&1 ? 1.f : -1.f,k&2 ? 1.f : -1.f)).rgb;
        float w=1.f/(1.f+max(c.r,max(c.g,c.b)));
        sum+=max(c-1.f,0.f)*w;
        all+=w;
    }
    return half4(half3(sum/all),1);
}
// Two rounds of this, one across and one up, make a soft spot about thirty pixels wide. `way` is the step.
fragment half4 glareSpread(Sky i [[stage_in]],texture2d<float> image [[texture(0)]],constant float4& way [[buffer(0)]]) {
    float2 st=i.p.xy/float2(image.get_width(),image.get_height());
    float3 c=image.sample(glareSampler,st).rgb*.204f;
    constexpr float at[3]={1.407f,3.294f,5.201f}, much[3]={.304f,.0782f,.0162f};
    for(int k=0;k<3;k++)c+=(image.sample(glareSampler,st+way.xy*at[k]).rgb+image.sample(glareSampler,st-way.xy*at[k]).rgb)*much[k];
    return half4(half3(c),1);
}
// Laid over the finished picture. Light only adds to light.
fragment half4 glareLay(Sky i [[stage_in]],texture2d<float> image [[texture(0)]]) {
    float2 st=i.p.xy/(4.f*float2(image.get_width(),image.get_height()));
    return half4(half3(image.sample(glareSampler,st).rgb*float3(.34f,.31f,.27f)),0);
}
