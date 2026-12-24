// What every shader of the wood shares: the frame, the light of the hour, the wind and the shade.
#pragma once
#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 p, n, uv; };
struct Frame {
    float4 eyeTime, rightX, upY, look, light;
    float4 paw[2];
    float4 focus, feedback, grid, shoulder[2], sunX, sunY, breeze;
    float4 skyShift;
    // Direct light, light from above and from below. See Daylight.swift.
    float4 sun, skylight, ground;
    // Rain, wet and autumn, then 1 where leaves may fall. See Weather.swift.
    float4 weather;
    // Height of the eye above the forest floor, and the one the far forest is looked up from.
    float4 floor;
};
// Where one draw belongs. Matches Placement in Renderer.swift.
struct Place { float4 origin, spin; uint4 part; float4 tone; };
struct Raster {
    float4 clip [[position]];
    float3 world;
    float4 normal;
    float4 uv;
    float kind [[flat]];
    float rim;
    float3 local;
    float parting;
#if defined(CHECK_CULLING)
    float collar [[flat]];
#endif
};
struct Sky { float4 p [[position]]; float2 uv; };
constexpr sampler tile(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
constexpr sampler soft(filter::linear, mip_filter::linear, address::repeat);
constexpr sampler leafSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler cmp(coord::normalized, address::clamp_to_edge, filter::linear, compare_func::less_equal);

// Today's light, as in ForestFrame. The time of day is measured as a difference from it, so
// that at noon every correction is exactly nothing.
constant float3 noonSun=float3(3.75f,3.13f,2.30f), noonSky=float3(.75f,.86f,1.04f);
// How golden the direct light is. 0 at noon, in the morning and under the moon.
inline float warmth(float3 sun) {
    return saturate(((sun.r-sun.b)/max(sun.r,.001f)-.40f)*3.f);
}
float3 finishLight(float3 c,float exposure) {
    c=max(c*exposure,0.0f);
    float3 shown=saturate(c*(2.51f*c+0.03f)/(c*(2.43f*c+0.59f)+0.14f));
    // When the eye is opened up for dusk and night, a thin cold veil keeps the blacks from
    // closing: the next branch and its open side must stay readable on a phone.
    return shown+float3(.009f,.012f,.024f)*saturate((exposure-1.f)*7.f)*(1.f-shown);
}
// What the wood fades into below a high branch.
inline float3 deepMist(constant Frame& f) {
    return mix(f.skylight.xyz*float3(.17f,.24f,.13f)+f.sun.xyz*.015f,float3(.020f,.042f,.085f),f.skylight.w);
}

float3 shadowNdc(float3 p,constant Frame& f) {
    float3 L=f.light.xyz;
    float3 A=normalize(cross(float3(0,1,0),L));
    float3 B=cross(L,A);
    float3 v=p-f.focus.xyz;
    return float3(dot(v,A)/2.05f,dot(v,B)/2.05f,.5f-dot(v,L)*.071f);
}
// At a given height the two actual trunk triangles form a pair of segments.
// Intersect the radial ray with the relevant segment. Interpolating in UV alone
// would leave the claw floating on the chord, most visibly beside a branch.
inline float surfaceRadius(float angle,float height,constant Frame& f,device const float* radii) {
    constexpr float tau=6.28318530718f;
    float x=fract(angle/tau+.5f)*f.grid.x;
    float y=clamp((height-f.grid.z)*f.grid.w,0.f,f.grid.y-.001f);
    uint stride=uint(f.grid.x)+1;
    uint k=uint(y)*stride+uint(x);
    float a=radii[k], b=radii[k+1], c=radii[k+stride], d=radii[k+stride+1];
    float step=tau/f.grid.x, v=fract(y);
    float left=sin(fract(x)*step),right=sin((1.f-fract(x))*step);
    if(right*b*(1-v) >= left*c*v)
        return sin(step)*mix(a,c,v)*b/(left*a+right*b);
    return sin(step)*mix(b,d,v)*c/(left*c+right*d);
}

// The wind, as OakBreeze in Oak.swift has it. Change both together.
constant float3 bearing=float3(.829f,0,.559f);
inline float gustAt(float time,float3 p) {
    float along=dot(p.xz,bearing.xz), r=length(p.xz);
    float open=1.f-.82f*smoothstep(-.2f,.75f,along/max(.01f,r))*(1.f-smoothstep(1.4f,3.8f,r));
    float t=time-along/3.2f;
    float swell=sin(t*.47f+5.3f)+.7f*sin(t*.761f+4.23f)+.45f*sin(t*.2113f+.23f);
    return open*smoothstep(-.3f,1.5f,swell);
}
inline float3 bendOak(float4 weight,float4 clock) {
    if(weight.x<=0.f)return float3(0);
    float time=clock.x/1.13f;
    float3 p=weight.ywz/weight.x;
    float lift=saturate((p.y+2.f)/17.f);
    float a=.054f+.047f*lift, b=.012f+.015f*lift;
    float g=gustAt(time-.45f*weight.x,p);
    float phase=-p.x*.82f-p.z*.37f+p.y*.43f;
    float ripple=p.z*1.12f-p.x*1.36f+p.y*.29f;
    float main=a*(.4f*g+(.1f+.38f*g)*sin(1.13f*time+phase));
    float across=a*.2f*g*sin(1.87f*time+1.3f*phase);
    float fine=b*(.15f+.85f*g)*sin(2.74f*time+ripple);
    return float3(bearing.x*main-bearing.z*across+.6f*fine,
                  -.13f*main+.8f*fine,
                  bearing.z*main+bearing.x*across+.5f*fine)*weight.x;
}
inline float visibility(float3 p,constant Frame& f,depth2d<float> map) {
    float3 q=shadowNdc(p,f);
    float2 st=q.xy*float2(.5,-.5)+.5;
    float2 o=float2(.00039,.00020);
    float bias=.00012;
    float s=map.sample_compare(cmp,st+o,q.z-bias)+map.sample_compare(cmp,st-o,q.z-bias);
    s+=map.sample_compare(cmp,st+float2(-o.y,o.x),q.z-bias)+map.sample_compare(cmp,st+float2(o.y,-o.x),q.z-bias);
    return mix(1.f,.25f*s,1.f-smoothstep(.82f,.98f,max(abs(q.x),abs(q.y))));
}

// The distant wood sets the broad shade. The actual oak crown has its
// own transmission at the point where the sun ray crosses the leaves.
// The volume wraps in time and fades beyond the near-trunk receivers.
inline float underCrown(float3 p,constant Frame& f,texture2d<float> sky,texture3d<float> field) {
    float3 L=f.light.xyz;
    float3 planar=p-L*p.y/max(.1f,L.y);
    float2 lightUV=planar.xz*float2(.16f,.104f)+float2(.116f,.125f);
    float mask=sky.sample(soft,lightUV,level(3.7f)).g;
    float broad=.18f+.82f*smoothstep(.07f,.64f,mask);
    // The shade was worked out for the first 18 m. Higher up it runs back and forth.
    float high=fmod(abs(p.y),36.f);
    float3 q=float3(p.x,high>18.f ? 36.f-high : high,p.z);
    float2 uv=float2(dot(q,f.sunX.xyz)+.5f,dot(q,f.sunY.xyz)+f.sunY.w);
    float coverage=1.f-smoothstep(.1764f,.25f,dot(p.xz,p.xz));
    constexpr sampler sun(coord::normalized,s_address::clamp_to_edge,t_address::clamp_to_edge,
                          r_address::repeat,filter::linear);
    float light=field.sample(sun,float3(uv,f.sunX.w),level(0)).r;
    return broad*mix(1.f,light,coverage);
}
float3 surfaceU(float3 dx, float3 dy, float2 tx, float2 ty,float3 fallback) {
    float det=tx.x*ty.y-ty.x*tx.y;
    float3 direction = (dx*ty.y-dy*tx.y)*(det<0?-1.f:1.f);
    return dot(direction,direction)>1e-26f ? normalize(direction) : fallback;
}

// What a material hands to the light in scenePixel.
struct Surface {
    float3 base, normal, glow=0;
    float ao, rough=.84f, fuzz=0, transmission=0, coverage=1;
    // The share of the sun that the bark's own plates let through.
    float furrow=1;
    // A leaf's midrib, and where its blade is thin.
    float rib=0, thin=0;
};
// Where a pixel lies, for its material. `own` is its place on its own tree. The rest are the
// changes of place and chart from one pixel to the next.
struct Spot {
    float3 own, view, dx, dy;
    float2 tx, ty, rx, ry;
};
// How rain changes a material: how much deeper its colour gets, how smooth and how shiny.
struct Wetness { float dim=.2f, gloss=.3f, shine=.5f; };

// Drops and loose leaves: flat pieces that are worked out from their number, the clock and the eye.
struct Mote {
    float4 clip [[position]];
    float2 uv;
    float4 tone;
    float3 normal;
    float kind [[flat]];
};
inline float4 chance(uint n,uint salt) {
    uint4 x=uint4(n,n^0x5bd1e995u,n+0x9e3779b9u,n*2654435761u)+salt*uint4(1013904223u,1664525u,69069u,362437u);
    x=(x^(x>>16))*0x7feb352du;
    x=(x^(x>>15))*0x846ca68bu;
    return float4((x^(x>>16))>>8)/16777216.f;
}
// View units: the same length across and up, before the frame of the screen.
inline float2 onView(float3 d,constant Frame& f) {
    return float2(dot(d,f.rightX.xyz),dot(d,f.upY.xyz))/dot(d,f.look.xyz);
}
inline float4 seen(float2 view,float z,constant Frame& f) {
    return float4(view/float2(f.rightX.w,f.upY.w)*z,z*1.0002f-.008f,z);
}
