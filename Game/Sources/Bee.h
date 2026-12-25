// A bumblebee and the bramble it visits. Bee.swift shapes and moves them; its hair and skin are drawn as the robin's are.
#pragma once
#include "Robin.h"

struct BrambleRaster { float4 clip [[position]]; float3 world, normal; float3 uv; float direct, open; float kind [[flat]]; };
vertex BrambleRaster brambleVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                   texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                   texture3d<float> field [[texture(8)]],uint i [[vertex_id]]) {
    Vertex v=vertices[i];
    BrambleRaster o;
    float2 lean;
    float3 p=grown(v.p.xyz+at.origin.xyz,at.grow.x,f,lean);
    o.world=p;
    o.normal=leant(lean,v.n.xyz);
    o.uv=v.uv.xyz;
    o.kind=v.p.w;
    o.open=v.n.w;
    o.direct=underCrown(v.p.xyz,f,sky,field)*visibility(p+f.light.xyz*.004f+o.normal*.0015f,f,shadows);
    o.clip=squirrelClip(p,f);
    return o;
}
vertex float4 brambleDepth(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint i [[vertex_id]]) {
    float2 lean;
    return float4(shadowNdc(grown(vertices[i].p.xyz+at.origin.xyz,at.grow.x,f,lean),f),1);
}
fragment half4 bramblePixel(BrambleRaster i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    float3 p=i.world, V=normalize(f.eyeTime.xyz-p), N=normalize(i.normal), L=f.light.xyz;
    if(dot(N,V)<0.f && i.kind>30.5f)N=-N;
    float s=i.uv.x, t=i.uv.y, own=i.uv.z, thin=0.f, gloss=0.f;
    float3 base;
    if(i.kind<30.5f)base=mix(float3(.075f,.095f,.036f),float3(.105f,.050f,.036f),squirrelNoise(p*90.f))*(.75f+.5f*squirrelNoise(p*900.f));
    else if(i.kind<31.5f) {
        // Side veins run out to the teeth; between them the blade swells.
        // Two sizes of teeth point forward along the rim.
        float e=abs(s), a=t*9.f-e*1.2f+own*3.f, b=t*27.f-e*2.f;
        if(e>1.f-.13f*fract(a)-.06f*fract(b))discard_fragment();
        float rib=t*8.f-e*1.9f, saw=abs(fract(rib)-.5f)*2.f, fine=saturate(1.4f-fwidth(rib)*2.f);
        float vein=max(smoothstep(.16f,.02f,1.f-saw)*fine*smoothstep(1.f,.6f,e),smoothstep(.07f,.02f,e));
        base=mix(float3(.024f,.054f,.016f),float3(.046f,.080f,.024f),own*.7f+.3f*squirrelNoise(p*260.f));
        base=mix(base,float3(.105f,.140f,.058f),vein*.55f);
        base=mix(base,float3(.16f,.075f,.035f),smoothstep(.86f,1.05f,e)*.45f*own);
        N=normalize(N+normalize(cross(N,float3(0,1,.1f)))*((saw-.5f)*.70f*fine*(s<0.f ? -1.f : 1.f)));
        thin=.55f;
        gloss=.05f;
    } else if(i.kind<32.5f) {
        // Crumpled petals, white with a breath of pink towards the rim.
        if(t>.985f-.09f*squirrelNoise(float3(s*3.5f,own*40.f,1.f))-.03f*squirrelNoise(float3(s*14.f,own*40.f,5.f)))discard_fragment();
        float line=squirrelNoise(float3(s*13.f,t*2.2f,own*30.f));
        base=mix(float3(.50f,.475f,.465f),float3(.50f,.335f,.385f),saturate(.18f+.55f*own)*smoothstep(.1f,1.f,t));
        base*=.90f+.16f*line;
        base=mix(base,float3(.34f,.38f,.20f),smoothstep(.22f,.0f,t)*.6f);
        N=normalize(N+(line-.5f)*.35f*normalize(cross(N,float3(.2f,1,0))));
        thin=.8f;
    } else {
        base=t>.85f ? mix(float3(.30f,.25f,.12f),float3(.16f,.11f,.06f),own) : float3(.52f,.56f,.34f);
        thin=.4f;
    }
    base*=1.f-.15f*f.weather.y;
    SquirrelLight l=squirrelLamps(i.direct,p,f);
    float NL=dot(N,L);
    float3 c=base*(l.sun*saturate((NL+.15f)/1.15f)*.85f+squirrelAmbient(N,p,l)+lowSun(N,f))*i.open;
    c+=base*sqrt(max(base,0.f))*l.sun*(thin*saturate(-NL)*.9f);
    float3 H=normalize(L+V);
    c+=l.sun*(gloss*pow(saturate(dot(N,H)),22.f))+squirrelAmbient(reflect(-V,N),p,l)*(gloss*.6f+.10f*f.weather.y)*pow(1.f-saturate(dot(N,V)),3.f);
    if(f.skylight.w>0.f)c+=base*f.sun.xyz*(moonSide(N,f)*f.skylight.w);
    return half4(half3(robinFinish(c,p,f)),1);
}

// The wings beat two hundred times a second. One sees the fan they sweep, thicker where they turn, and the light in it.
struct WingRaster { float4 clip [[position]]; float3 world, normal; float2 uv; float stroke [[flat]]; };
vertex WingRaster beeWingVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],uint i [[vertex_id]]) {
    uint wide=uint(at.spin.x), high=uint(at.spin.y);
    float a=float(i%wide)/float(wide-1)*2.f-1.f, t=float(i/wide)/float(high-1), side=at.spin.z, stroke=at.spin.w;
    // At rest `a` runs across the blade, in flight along the arc.
    float moving=saturate(stroke*4.f);
    float chord=.0031f*sqrt(max(0.f,1.f-pow(2.f*t-1.f,4.f)))*(.55f+.45f*t);
    float3 shut=float3(side*(.0012f+.0030f*t),.0030f+.0004f*t,.0016f-.0098f*t)+float3(side*a*chord*.75f,.0003f*a,0);
    float ang=a*stroke, r=.0100f*t;
    float3 fan=float3(side*(.0018f+r*cos(ang)),.0024f+r*(.28f+.25f*sin(ang)),.0012f-r*sin(ang)*.95f);
    float3 q=mix(shut,fan,moving);
    float3 n=normalize(mix(float3(side*.2f,1,0),float3(side*-.28f,1,.25f*a),moving));
    SquirrelBone m=robinBone(0,0,0,rig);
    WingRaster o;
    o.world=squirrelMove(m,q);
    o.normal=squirrelTurn(m,n);
    o.uv=float2(a,t);
    o.stroke=moving;
    o.clip=squirrelClip(o.world,f);
    return o;
}
fragment half4 beeWingPixel(WingRaster i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    float3 p=i.world, V=normalize(f.eyeTime.xyz-p), N=normalize(i.normal);
    if(dot(N,V)<0.f)N=-N;
    SquirrelLight l=squirrelLamps(.7f,p,f);
    float a=i.uv.x, t=i.uv.y, turn=smoothstep(.45f,1.f,abs(a));
    float shine=pow(saturate(dot(N,normalize(V+f.light.xyz))),14.f);
    float vein=smoothstep(.05f,.0f,abs(a-.75f))+smoothstep(.05f,.0f,abs(a+.10f-.35f*t));
    float cover=mix(.07f+.40f*vein,(.07f+.20f*turn)*smoothstep(0.f,.25f,t)*smoothstep(1.f,.86f,t),i.stroke);
    float3 c=float3(.10f,.085f,.065f)*(l.sun*.35f+squirrelAmbient(N,p,l))+l.sun*(shine*.55f)+squirrelAmbient(reflect(-V,N),p,l)*.30f;
    cover=saturate(cover+shine*.35f*mix(1.f,smoothstep(0.f,.3f,t)*smoothstep(1.f,.8f,t),i.stroke));
    return half4(half3(robinFinish(c,p,f)),half(cover));
}
