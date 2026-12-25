// The bare crown: fine twigs against the sky, with buds, rime and snow. A card for each spray, cut close about the
// twig, laid over the finished sky and the wood behind it, so that a twig finer than a pixel still covers its share.
// The pictures are path traced. Tools/twigs.sh makes them and Crown.swift says where the cards grow.
#pragma once
#include "Common.h"
#include "Leaves.h"
#include "Birch.h"
#include "Snow.h"

struct TwigCard { packed_float3 root; float size; packed_float3 axis; uint look; };
struct TwigPoint {
    float4 clip [[position]];
    float2 uv;
    // Across and up in the picture as they lie in the wood.
    half3 across, along, out;
    half4 air;
    // How much of the twig is there, how much snow it is worth, sun, and whether it is close enough to be round.
    half4 look;
    half2 kind [[flat]];
};
constant float2 twigEdge[128]={
#include "TwigShapes.h"
};
vertex TwigPoint twigVertex(device const TwigCard* cards [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],uint i [[vertex_id]]) {
    TwigPoint o={};
    o.clip=float4(0,0,-1,1);
    uint n=i/8, corner=i%8;
    TwigCard card=cards[n];
    float4 look=unpack_unorm4x8_to_float(card.look);
    uint cell=(card.look&255u)%16u;
    const bool birch=cell>=8;
    float own=look.y;
    // They have been there all summer behind the leaves. A card is only drawn as the crown opens before it.
    float bare=smoothstep(.55f*own,.55f*own+.45f,at.dress.w);
    if(bare<=0.f)return o;
    float4 weight=weights[n];
    float2 lean;
    float3 still=float3(card.root)+at.origin.xyz, on=grown(still,at.grow.x,f,lean), root=on+bendOak(weight,f.breeze), d=root-f.eyeTime.xyz;
    if(root.y<f.eyeTime.y-f.floor.x)return o;
    float far=length(d);
    // Every other one is left out far off, where they lie many deep, each at a distance of its own.
    float there=bare*(fract(own*7.7f)<.5f ? 1.f : 1.f-smoothstep(9.f+7.f*own,13.f+8.f*own,far));
    if(fract(own*7.7f)>.27f)there*=1.f-smoothstep(15.f+5.f*own,21.f+6.f*own,far);
    float3 A=leant(lean,card.axis), V=-d/max(far,1e-4f);
    float time=f.breeze.x/1.13f, gust=gustAt(time-.45f*weight.x,still-at.origin.xyz);
    // It turns to the eye as far as it can without giving up the way it grows, and never flips over.
    float a0=own*40.f;
    float3 S0=normalize(cross(A,float3(cos(a0),.31f,sin(a0)))), Sv=cross(A,V);
    float end=length(Sv);
    // Seen from its end a picture would close up to a line.
    there*=smoothstep(.16f,.42f,end);
    Sv/=max(end,.05f);
    float3 S=normalize(Sv+S0*(.75f*dot(S0,Sv)));
    float2 edge=twigEdge[cell*8+corner];
    float u=(edge.x-.5f)*card.size, v=(1.f-edge.y)*card.size;
    if(own>.5f)u=-u;
    float3 p=root+S*u+A*v;
    if(birch) {
        // They hang, and swing from where they hold on.
        p+=birchHang(weight,.55f*(1.f-edge.y),f);
    } else {
        float sway=(1.f-edge.y)*(1.f-edge.y)*card.size;
        p+=S*(sway*(.012f+.05f*gust)*sin(2.1f*time*(.8f+.5f*own)+own*31.f))+bearing*(sway*.05f*gust);
        // Snow weighs it down.
        p.y-=sway*.10f*seasonSnow(f);
    }
    // Nothing on the lens.
    there*=smoothstep(.45f,1.3f,far);
    if(f.look.w>0.f)there*=1.f-f.look.w;
    if(there<=.004f)return o;
    o.uv=(float2(cell%4,cell/4)+edge)*.25f;
    o.across=half3(own>.5f ? -S : S);
    o.along=half3(A);
    o.out=half3(cross(S,A)*(dot(cross(S,A),V)<0.f ? -1.f : 1.f));
    o.air=half4(airAt(p,f));
    // From below one sees the bare underside of a twig, and its load only over the edge.
    float over=.55f+.45f*smoothstep(-.75f,.25f,V.y);
    float load=seasonSnow(f)*(birch ? .30f : 1.f)*(.70f+.45f*fract(own*3.3f))*over*(1.f-.5f*seasonThaw(f));
    float3 where=p-(on-still)-at.origin.xyz;
    o.look=half4(half(there),half(load),half(crownBroad(where,f,sky)*mix(.35f,1.f,look.z)),far<11.f ? 1.h : 0.h);
    o.kind=half2(birch ? 1.h : 0.h,half(at.dress.y));
    d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
fragment half4 twigPixel(TwigPoint i [[stage_in]],constant Frame& f [[buffer(1)]],
                         texture2d<float> twigs [[texture(HIGH(33))]],texture2d<float> form [[texture(HIGH(34))]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    constexpr sampler thin(filter::linear,mip_filter::linear,address::clamp_to_edge);
    // Brightness, bud, how soon snow lies, and cover.
    float4 t=twigs.sample(thin,i.uv,bias(-.4f));
    float load=i.look.y, buds=i.kind.y, frost=seasonFrost(f);
    // Snow is there from the crest outwards. Where a point holds only a part of a twig, it covers just as much.
    float lies=load>0.f ? smoothstep(1.f-load,1.f-load+.16f,t.b)*saturate(t.b*3.f) : 0.f;
    float bud=t.g*buds, cover=max(max(t.a,bud),lies);
    cover*=i.look.x;
    // Most of a card is empty, and no light need be worked out there.
    if(cover<.004f){discard_fragment();return half4(0);}
    float3 X=float3(i.across), Y=float3(i.along), Z=float3(i.out);
    float2 n=0.f;
    if(i.look.w>0.h)n=form.sample(thin,i.uv).xy*2.f-1.f;
    float3 N=normalize(X*n.x+Y*n.y+Z*sqrt(max(.05f,1.f-dot(n,n))));
    // Grey-brown bark, purple-brown on a birch, with the sheen of young wood.
    float3 base=mix(float3(.115f,.090f,.070f),float3(.088f,.054f,.046f),float(i.kind.x))*(.45f+1.5f*t.r);
    base=mix(base,mix(float3(.16f,.085f,.045f),float3(.20f,.21f,.060f),smoothstep(.35f,1.f,buds)),saturate(t.g*1.4f)*(.4f+.6f*buds));
    base*=1.f-.30f*f.weather.y;
    // Rime lines every twig, thicker on top.
    float rime=frost*(1.f-.8f*seasonThaw(f))*(.42f+.34f*N.y);
    base=mix(base,float3(.62f,.67f,.71f),saturate(rime));
    float white=saturate(lies/max(max(t.a,bud),max(lies,.02f)));
    base=mix(base,snowWhite,white);
    float3 L=f.light.xyz;
    float NoL=dot(N,L), lit=i.look.z;
    float sun=mix(saturate(NoL),saturate((NoL+.4f)/1.4f),white);
    float3 ambient=mix(f.ground.xyz,f.skylight.xyz,saturate(.52f+.48f*N.y))*mix(.80f,.95f,white)+lowSun(N,f);
    float3 c=base*(ambient+f.sun.xyz*(lit*sun*.92f));
    // Against the sun rime and thin snow glow.
    float back=pow(saturate(-dot(Z,L)),3.f);
    c+=f.sun.xyz*float3(.95f,.97f,1.f)*(back*lit*.22f*max(saturate(rime),white));
    c=leafAir(c,i.air,f);
    return half4(half3(finishLight(c,f.ground.w)),half(saturate(cover)));
}
