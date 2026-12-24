#pragma once
#include "Common.h"

// Finds: acorn, heart, winged seeds and ember.
// Albedo, normal and light of the small things on the bark. The charts are those of
// FindModels, and T runs towards rising uv.x. `glow` is added after the sun and sky.
struct FindLook { float3 base, normal, glow; float rough, transmission; };

// How far a point is from the seam between two jittered cells, for cracks between plates.
inline float findCrack(float3 p) {
    float3 cell=floor(p), q=p-cell;
    float first=8.f, second=8.f;
    for(int z=-1;z<=1;z++)for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        float3 o=float3(x,y,z), id=cell+o;
        float3 h=fract(sin(float3(dot(id,float3(127.1f,311.7f,74.7f)),dot(id,float3(269.5f,183.3f,246.1f)),
                                  dot(id,float3(113.5f,271.9f,124.6f))))*437.5453f);
        float d=length(o+h-q);
        if(d<first){second=first;first=d;}
        else second=min(second,d);
    }
    return second-first;
}

inline FindLook findLook(float kind,float4 uv,float3 local,float3 N,float3 T,float3 V,float time,
                         texture2d<float> detail) {
    FindLook o={float3(.2f),N,float3(0),.7f,0};
    T-=N*dot(T,N);
    T=T*rsqrt(max(dot(T,T),1e-12f));
    float3 B=cross(N,T);
    // Three planar samples of the shared detail, free of chart seams.
    float4 grit=(detail.sample(tile,local.xy*9.f)+detail.sample(tile,local.yz*9.f+.37f)
                 +detail.sample(tile,local.zx*9.f+.71f))/3.f;
    if(kind<8.5f){
        // Ripe chestnut shell, streaked from cup to point and paler at the end.
        float wander=detail.sample(tile,float2(uv.x*2.f,uv.y*.11f)).z;
        float fine=detail.sample(tile,float2(uv.x*7.f,uv.y*.06f+.3f)).z;
        float streak=saturate(.5f+(wander-.5f)*1.5f+(fine-.5f)*1.3f
                              +.13f*sin(uv.x*182.2124f+3.f*sin(uv.x*25.13274f+uv.y*2.f)));
        o.base=mix(float3(.105f,.015f,.006f),float3(.50f,.125f,.018f),streak);
        o.base=mix(o.base,float3(.60f,.27f,.055f),.55f*smoothstep(.45f,.82f,uv.y));
        o.base=mix(o.base,float3(.66f,.49f,.27f),smoothstep(.73f,.86f,uv.y));
        o.base=mix(o.base,float3(.12f,.052f,.022f),smoothstep(.885f,.93f,uv.y));
        o.normal=normalize(N+T*(fine-.5f)*.12f);
        o.rough=mix(.23f,.6f,smoothstep(.72f,.9f,uv.y));
        // A little fill lifts the polished shell off dark bark when the sun is behind it.
        o.glow=o.base*(.07f+.16f*pow(1.f-saturate(dot(N,V)),3.f));
    } else if(kind<9.5f){
        // Dry grey-brown cup: dark under each scale, weathered at its tip.
        float3 scale=mix(float3(.19f,.092f,.040f),float3(.38f,.225f,.108f),uv.z);
        o.base=mix(scale*.45f,scale*1.25f,smoothstep(.05f,.95f,uv.y));
        o.base*=clamp(1.f+(grit.z-.5f)*1.5f,.55f,1.5f);
        float2 slope=grit.xy*2.f-1.f;
        o.normal=normalize(N+(T*slope.x+B*slope.y)*.45f);
        o.rough=.88f;
        o.glow=o.base*.04f;
    } else if(kind<10.5f){
        // Waxy seed: deep red, darker at the point, with a soft bloom at the edge.
        o.base=mix(float3(.12f,.003f,.008f),float3(.36f,.012f,.012f),smoothstep(.06f,.6f,uv.y));
        o.base*=clamp(1.f+(grit.z-.5f)*.55f,.75f,1.25f);
        float edge=pow(1.f-saturate(dot(N,V)),3.f);
        o.glow=float3(.035f,.001f,.002f)+float3(.09f,.022f,.020f)*edge;
        o.rough=.22f;
        o.transmission=.14f;
    } else if(kind<11.5f){
        if(uv.y<-.5f){
            o.base=mix(float3(.14f,.085f,.028f),float3(.30f,.20f,.065f),grit.z);
            o.rough=.55f;
            o.transmission=.08f;
        } else {
            // Paper wing: a stout rib on the thick edge and veins curving off it.
            float along=uv.x-.34f*uv.y*uv.y-.16f*uv.y+.018f*sin(uv.y*17.f+uv.x*23.f);
            float wave=abs(fract(along*11.f)-.5f)*2.f;
            float vein=smoothstep(.62f,.95f,wave)*smoothstep(.98f,.55f,uv.y);
            float rib=1.f-smoothstep(.08f,.2f,uv.y);
            float fibre=detail.sample(tile,float2(uv.x*.8f,uv.y*2.6f)).z;
            o.base=mix(float3(.27f,.165f,.060f),float3(.43f,.30f,.125f),saturate(uv.y+(fibre-.5f)));
            o.base=mix(o.base,float3(.085f,.042f,.014f),max(.85f*vein,rib));
            o.normal=normalize(N+B*(wave-.5f)*.14f);
            o.rough=.52f;
            o.transmission=mix(.4f,.08f,max(vein,rib));
            o.glow=o.base*.04f;
        }
    } else if(kind<12.5f){
        float breath=.82f+.18f*sin(time*1.7f);
        float bristle=clamp(1.f+(grit.z-.5f)*2.2f,.45f,1.8f);
        if(uv.z>.5f){
            // The inside is paler and warmed by the coal it holds.
            o.base=float3(.21f,.112f,.047f)*(.7f+.6f*grit.w);
            o.glow=float3(.34f,.075f,.008f)*breath*pow(saturate(1.f-uv.y),1.6f);
            o.rough=.6f;
        } else {
            o.base=float3(.092f,.060f,.036f)*bristle;
            float2 slope=grit.xy*2.f-1.f;
            o.normal=normalize(N+(T*slope.x+B*slope.y)*.6f);
            o.rough=.9f;
        }
        // Fresh pale tissue along the split.
        float torn=smoothstep(.34f,.47f,abs(uv.x-.5f))*smoothstep(.2f,.45f,uv.y);
        o.base=mix(o.base,float3(.36f,.215f,.095f),.75f*torn);
    } else if(kind<13.5f){
        // Charred plates over a live core. The cracks widen and close with each slow breath.
        float breath=.5f+.5f*sin(time*1.7f);
        float gap=findCrack(local*235.f+(grit.xyz-.5f)*.5f);
        float crack=1.f-smoothstep(.02f,.12f+.08f*breath,gap);
        float heat=.75f+.5f*grit.w;
        o.base=float3(.030f,.012f,.008f)*(1.f-crack)+float3(.10f,.02f,.004f)*crack;
        float3 hot=mix(float3(.85f,.11f,.004f),float3(1.7f,.55f,.06f),crack*crack);
        o.glow=hot*crack*heat*(.72f+.38f*breath)+float3(.055f,.006f,.001f)*(.7f+.5f*breath);
        o.rough=.8f;
    } else {
        // Torn oak: dark furrowed bark on one face, pale stringy wood everywhere else.
        if(uv.y>.5f){
            float furrow=detail.sample(tile,float2(local.x*5.f,(local.y+local.z)*34.f)+uv.w).z;
            o.base=float3(.085f,.062f,.045f)*clamp(1.f+(furrow-.5f)*2.4f,.4f,1.9f);
            o.rough=.92f;
        } else {
            float strand=detail.sample(tile,float2(local.x*3.f,(local.y+local.z*1.7f)*90.f)+uv.w).z;
            o.base=mix(float3(.30f,.165f,.070f),float3(.68f,.48f,.255f),saturate(.5f+(strand-.5f)*2.2f));
            o.base*=.86f+.28f*uv.w;
            o.rough=.82f;
            o.transmission=.06f;
        }
        float2 slope=grit.xy*2.f-1.f;
        o.normal=normalize(N+(T*slope.x+B*slope.y)*.4f);
    }
    return o;
}
