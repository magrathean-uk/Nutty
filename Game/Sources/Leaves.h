// Leaves: on the twigs, and those that let go.
#pragma once
#include "Common.h"

// Turn a blade about its stalk, where the movement is nothing.
inline Vertex bladeSway(Vertex v,float time,float4 weight) {
    if(weight.x<=0.f)return v;
    float wave=(v.p.w-6.f)*2.f, colour=v.uv.z;
    float stiff=.7f+.7f*fract(wave*7.31f+colour*3.7f);
    float t=time*(.78f+.5f*fract(wave*13.73f+colour*5.3f));
    float shift=6.2831853f*fract(wave*3.17f+colour*11.9f);
    float lag=.45f*weight.x+.35f*fract(wave*5.9f+colour*8.7f)+(v.uv.y>.5f ? .5f : 0.f);
    float g=gustAt(time-lag,weight.ywz/weight.x);
    float force=(.2f+.8f*g)*(.45f+.55f*min(1.f,4.f*weight.x))/stiff;
    float swing=sin(2.17f*t+shift)+.45f*sin(3.53f*t+2.f*shift);
    float flutter=sin(8.9f*t+3.f*shift)*g;
    float twist=force*(.18f*sin(2.83f*t+1.7f*shift)+.05f*flutter);
    float3 n=v.n.xyz;
    float3 move=n*(force*(.008f*swing+.0035f*flutter));
    move+=float3(-n.z,0,n.x)*(force*.005f*sin(1.31f*t+1.7f*shift));
    move+=bearing*(.006f*g/stiff);
    move+=n*((v.n.w-.5f)*.25f*twist);
    v.p.xyz+=move*v.uv.w;
    v.n.xyz=normalize(n+force*float3(.14f*swing,.12f*flutter,-.1f*swing)+float3(0,0,.4f*twist));
    return v;
}

// `turned` is how far this tree has gone into autumn.
inline void leafSurface(thread Surface& s,Raster i,Spot at,constant Frame& f,texture2d<float> leaf,float turned) {
    float3 N=s.normal, base;
    float2 uv=i.uv.xy;
    // Distance from the midrib in metres. The stored sum is one half there.
    float lever=(i.normal.w-.5f)*.25f;
    s.rib=saturate(1.6f-abs(lever)/max(.0008f,fwidth(lever)));
    s.thin=1.f-smoothstep(.45f,.95f,leaf.sample(leafSampler,uv,level(3.5f)).a);
    s.ao=1;
    // Each half is nearly flat, so the fold shows as a crease in the light.
    float3 face=normalize(cross(at.dx,at.dy));
    N=normalize(mix(N,dot(face,N)<0 ? -face : face,.55f));
    float4 albedo=leaf.sample(leafSampler,uv);
    if(f.feedback.w<0)s.coverage=smoothstep(.20f,.74f,albedo.a);
    else if(albedo.a<.46f)discard_fragment();
    bool below=dot(N,at.view)<0;
    bool autumn=uv.y>.5f;
    float3 hue=autumn ? mix(float3(.35f,.28f,.21f),float3(.86f,.67f,.46f),i.uv.z)
                      : mix(float3(.12f,.24f,.10f),float3(.73f,.82f,.34f),i.uv.z);
    base=albedo.rgb*hue*(1.f+.22f*s.rib);
    if(below){N=-N;base*=float3(1.08f,1.05f,1.17f);}
    s.rough=autumn ? .82f : mix(.68f,.39f,i.uv.z);
    s.transmission=autumn ? .29f : mix(.41f,.75f,i.uv.z);
    // On an autumn tree most green blades have turned, a spray at a time.
    if(uv.y<=.5f && turned>0.f && fract(i.uv.z*7.7f)<.86f) {
        float3 gold=mix(float3(1.9f,.62f,.13f),float3(1.9f,1.34f,.17f),fract(i.uv.z*13.1f));
        base=mix(base,dot(base,float3(.24f,.65f,.11f))*gold,turned);
    }
    s.base=base;
    s.normal=N;
}
// With the sun behind, the thin margin glows and the midrib stands dark.
inline float3 leafLight(float3 c,Surface s,float3 V,float3 L,float3 sunlight) {
    float behind=saturate(-dot(s.normal,L))*saturate(.4f-dot(V,L));
    c+=s.base*float3(1.25f,1.35f,.5f)*(s.transmission*behind*(.25f+1.1f*s.thin))*sunlight;
    return c*(1.f-.45f*s.rib*saturate(-2.f*dot(s.normal,L)));
}

// Loose leaves cross the wood on the wind, outside the trunk, and drop past it.
vertex Mote fallVertex(constant Frame& f [[buffer(1)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    float2 q=float2(v&1,v>>1);
    float t=f.eyeTime.w, autumn=f.weather.z;
    float3 eye=f.eyeTime.xyz;
    Mote o={};
    o.clip=float4(0,0,-1,1);
    float4 h=chance(n,5), k=chance(n,6);
    // The eye looks well up, so most of the air they cross is overhead.
    // A few always fall, close enough round the trunk that one or two are usually in sight.
    bool sure=n<7;
    float wide=sure ? 2.8f : 4.4f, tall=sure ? 4.2f : 5.6f;
    float drift=.35f+.4f*h.w, fall=.38f+.3f*k.x;
    float2 cell=(h.xz*wide+bearing.xz*(drift*t))/wide;
    float2 flat=(fract(cell)-.5f)*wide;
    // Whether one of the others lets go is settled as it sets out, by the gust there then.
    float age=fract(cell.x)*wide/(bearing.x*drift);
    float4 own=chance(n,7u+uint(floor(cell.x))%4096u);
    float odds=.25f*gustAt(t-age,float3(-wide*.5f,eye.y,flat.y))+.6f*autumn;
    if(!sure && own.x>=odds)return o;
    float low=eye.y-.3f;
    float3 p=float3(flat.x,low+fract((h.y*tall-fall*t-low)/tall)*tall,flat.y);
    float gust=gustAt(t,p);
    float swing=t*(1.6f+1.4f*k.y)+k.z*6.2831853f;
    p+=float3(sin(swing),.35f*sin(2.f*swing),cos(.83f*swing))*.13f+bearing*(.3f*gust);
    float3 d=p-eye;
    float z=dot(d,f.look.xyz), far=length(d), radius=length(p.xz);
    if(z<.15f)return o;
    // Never close across the middle of the view.
    float2 s=onView(d,f)/float2(f.rightX.w,f.upY.w);
    float middle=(1.f-smoothstep(.45f,.8f,abs(s.x)))*(1.f-smoothstep(.3f,.65f,s.y));
    float shown=(1.f-middle*(1.f-smoothstep(1.5f,2.2f,far)))*smoothstep(.6f,.9f,far)
                *smoothstep(.45f,.65f,radius)*(1.f-smoothstep(wide*.5f-.4f,wide*.5f,max(abs(flat.x),abs(flat.y))))
                *smoothstep(0.f,.4f,p.y-low)*(1.f-smoothstep(tall-.4f,tall,p.y-low));
    if(shown<=0.f)return o;
    bool old=own.y<mix(.12f,.85f,autumn);
    uint pick=old ? uint(own.z*8.f) : uint(own.z*6.f);
    o.uv=old ? float2((float(pick%2)+q.y)*.5f,.5f+(float(pick/2)+1.f-q.x)*.125f)
             : (q+float2(pick%3,pick/3))/float2(3,4);
    // Tumble about two axes, quicker in the gust.
    float a=t*(1.1f+2.2f*h.x)+k.w*6.2831853f+1.5f*gust, b=t*(.7f+1.3f*k.y)+h.z*6.2831853f;
    float3 along=float3(cos(a)*cos(b),sin(b),sin(a)*cos(b));
    float3 side=normalize(cross(along,float3(sin(b*1.3f),cos(a*.8f),.4f)));
    float span=(.1f+.07f*own.w)*shown;
    p+=along*((q.y-.5f)*span)+side*((q.x-.5f)*span*(old ? .58f : .7f));
    d=p-eye;
    z=dot(d,f.look.xyz);
    o.clip=seen(onView(d,f),z,f);
    o.normal=normalize(cross(side,along));
    float3 hue=old ? mix(float3(.35f,.28f,.21f),float3(.86f,.67f,.46f),h.y)
                   : mix(float3(.12f,.24f,.10f),float3(.73f,.82f,.34f),h.y);
    if(!old && autumn>0.f)hue=mix(hue,mix(float3(.9f,.33f,.07f),float3(.95f,.66f,.09f),h.y),autumn);
    o.tone=float4(hue,far);
    return o;
}
fragment half4 fallPixel(Mote i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> leaf [[texture(4)]]) {
    float4 albedo=leaf.sample(leafSampler,i.uv);
    if(albedo.a<.46f)discard_fragment();
    float3 base=albedo.rgb*i.tone.rgb, N=normalize(i.normal);
    // Half in the sun on average, with some of it coming through from behind.
    float3 c=base*(mix(f.ground.rgb,f.skylight.rgb,saturate(.55f+.5f*abs(N.y)))
                   +f.sun.rgb*(.12f+.3f*abs(dot(N,f.light.xyz))));
    c=mix(c,mix(float3(.23f,.31f,.39f),float3(.028f,.055f,.105f),f.skylight.w),1.f-exp(-i.tone.a*.005f));
    return half4(half3(finishLight(c,f.ground.w)),1);
}
