// The wood of the climb: bark of the trunk and the limbs, and torn wood.
#pragma once
#include "Common.h"

// For bark, U grows around the stem and V decreases towards the next fork.
// A collar is sampled in both charts with their own tangents and derivatives.
struct Wood {
    float3 colour, normal;
    float dark, roughness, sun;
};
// How much the scanned plates toward the sun cover this point. Three taps over
// 15 mm give each furrow a soft edge of its own, finer than the shadow map.
inline float plateShadow(texture2d<float> grain,float2 uv,float2 toSun,float rise,float height,float2 metres) {
    float along=length(toSun);
    if(rise<=0.f || along<.001f)return 0.f;
    float cover=0.f;
    float3 reach=float3(.0035f,.0075f,.0145f);
    for(uint k=0;k<3;k++){
        float2 at=uv+toSun/along*reach[k]/metres;
        float over=(grain.sample(soft,at,level(1.f)).z-height)*.045f-reach[k]*rise/along;
        cover=max(cover,over);
    }
    return saturate(cover/.0032f);
}
inline Wood sampleWood(texture2d<float> bark,texture2d<float> grain,texture2d<float> detail,
                       float2 uv,float2 tx,float2 ty,float3 tangent,float3 N,float3 V,
                       float3 L,float2 metres) {
    tangent-=dot(tangent,N)*N;
    float3 T=normalize(tangent+float3(.0000001,0,0));
    float3 B=cross(N,T);
    // Within reach of the paws the plates get a depth of their own. It fades
    // out by the footprint, before a furrow is too narrow for the pixels.
    float near=1-smoothstep(.0008f,.0032f,max(length(tx*metres),length(ty*metres)));
    float4 g=grain.sample(tile,uv,gradient2d(tx,ty));
    if(near>.02f) {
        // Read the offset from a softer level. Sharp height at a grazing
        // angle folds the plates over themselves into swirls.
        float broad=grain.sample(soft,uv,level(3.f)).z;
        float facing=saturate(dot(V,N));
        float2 dir=float2(dot(V,T),-dot(V,B))/max(.6f,facing);
        float moist=1-.6f*smoothstep(.51f,.92f,g.a);
        uv+=(broad-.51f)*.022f*near*smoothstep(.12f,.5f,facing)*moist*dir/metres;
        g=grain.sample(tile,uv,gradient2d(tx,ty));
    }
    float4 pigment=bark.sample(tile,uv,gradient2d(tx,ty));
    float3 base=pigment.rgb;
    float moss=smoothstep(.51f,.92f,g.a),lichen=1.f-smoothstep(.08f,.49f,g.a);

    // Aperiodic bends slide along the grain. At the back u+1 remains the same bark.
    float2 scale=float2(8.f,62.f);
    float2 fine=uv*scale;
    fine+=float2(.062f,.108f)*sin(float2(uv.y*93.f+sin(uv.x*12.56637f),uv.x*18.84956f+uv.y*55.f));
    fine+=float2(.15f,.063f)*sin(float2(uv.y*19.1f+sin(uv.x*6.28319f),uv.x*6.28319f-uv.y*31.f));
    float2 fx=tx*scale,fy=ty*scale;
    // Height chooses the viewing offset. Use a finer footprint
    // there, then filter the visible colour and normal at screen scale.
    float weight=1-smoothstep(0.0040f,0.0160f,max(length(fx),length(fy)));
    if(weight>.001f) {
        float z=detail.sample(tile,fine,gradient2d(fx*.40f,fy*.40f)).w;
        float2 dir=float2(dot(V,T),-dot(V,B));
        float facing=saturate(dot(V,N));
        float relief=(z-.50f)*(.75f-.48f*moss)/(.46f+.54f*facing);
        fine+=relief*weight*dir*float2(.022f,.012f);
    }
    float4 cut=detail.sample(tile,fine,gradient2d(fx*.79f,fy*.79f));
    float ridge=smoothstep(.23f,.56f,cut.w);
    float plate=(1-moss);
    float lum=dot(base,float3(.24f,.65f,.11f));
    float3 pale=float3(.148f,.115f,.089f)*clamp(.64f+lum*2.8f,.68f,1.46f);
    base=mix(base,pale,.48f*plate*(1-.68f*lichen));
    float white=smoothstep(.58f,.91f,cut.z)*(1-.85f*moss);
    float reflectance=clamp((cut.z-.5f)*2.15f+1.f,.34f,1.94f);
    // Quieter faces on the high plates, so that the furrows carry the picture.
    float face=near*plate*smoothstep(.51f,.62f,g.z);
    float crevice=near*(1-smoothstep(.36f,.51f,g.z))*(1-.55f*moss);
    reflectance=mix(reflectance,1.f,.34f*face);
    base=mix(base,float3(.22f,.216f,.185f),.5f*white);
    base*=reflectance*float3(1.08f,1.13f,1.19f);
    float ao=mix(.30f,1.08f,ridge+.21f*(1-ridge)*moss)*mix(.77f,1.12f,smoothstep(.30f,.63f,g.z));
    ao*=1-.50f*crevice;
    base*=mix(float3(1),float3(.80f,.75f,.70f),crevice);
    float2 slopes=(g.xy*2-1)*(.61f+.30f*near)+(cut.xy*2-1)*(.84f-.23f*moss)*(1-.30f*face);
    float3 n=normalize(N*sqrt(max(.12f,1.f-dot(slopes,slopes)))+T*slopes.x+B*slopes.y);
    float sun=1.f;
    if(near>.02f) {
        float2 toSun=float2(dot(L,T),-dot(L,B));
        sun-=.72f*near*plateShadow(grain,uv,toSun,dot(L,N),g.z,metres);
    }
    return Wood{base,n,ao,clamp(pigment.a,.08f,1.f),sun};
}

// Bark, kinds 0 and 1. `tone` is the colour of this tree.
inline void barkSurface(thread Surface& s,Raster i,Spot at,constant Frame& f,float3 tone,
                        texture2d<float> bark,texture2d<float> grain,texture2d<float> detail) {
    float3 p=i.world, own=at.own, V=at.view, L=f.light.xyz, N=s.normal;
    float2 uv=i.uv.xy, tx=at.tx, ty=at.ty;
    float ao=s.ao;
    float3 around=float3(own.z,0,-own.x);
    float3 tangent=i.kind<.5f ? around : surfaceU(at.dx,at.dy,tx,ty,around);
    // A bough uses a smaller circumference. Shorten its plates along
    // the branch as well, fading into the full trunk chart at the lip.
    float2 chart=i.kind>.5f ? float2(1,1.82f) : float2(1);
    // Metres across one unit of the trunk chart, and of a bough's finer one.
    float2 trunkMetres=float2(1.885f,18.f);
    float2 metres=i.kind>.5f ? float2(.94f,9.9f) : trunkMetres;
    Wood w=sampleWood(bark,grain,detail,uv*chart,tx*chart,ty*chart,tangent,N,V,L,metres);
    if(i.rim>0.f){
        float3 axis=surfaceU(at.dx,at.dy,at.rx,at.ry,around);
        Wood root=sampleWood(bark,grain,detail,i.uv.zw,at.rx,at.ry,axis,N,V,L,trunkMetres);
        float mixIn=saturate(i.rim);
        w.colour=mix(w.colour,root.colour,mixIn);
        w.normal=normalize(mix(w.normal,root.normal,mixIn));
        w.dark=mix(w.dark,root.dark,mixIn);
        w.roughness=mix(w.roughness,root.roughness,mixIn);
        w.sun=mix(w.sun,root.sun,mixIn);
    }
    ao*=w.dark;
    if(f.floor.w>0.f && abs(p.y-f.floor.z)<.24f) {
        // What light the squirrel's own body keeps from the bark under it.
        float2 q=float2(dot(p.xz,float2(cos(f.feedback.x),-sin(f.feedback.x))),p.y-f.floor.z);
        q=(q-float2(.012f*f.look.w,.004f))/float2(.042f,.074f);
        ao*=1.f-.62f*f.floor.w*exp(-dot(q,q))*step(0.f,dot(p.xz,float2(sin(f.feedback.x),cos(f.feedback.x))));
    }
    for(uint j=0;j<2;j++){
        float4 a=f.paw[j];
        float3 r=float3(sin(a.x),0,cos(a.x));
        float3 offset=p-r*a.z-float3(0,a.y,0);
        // Ambient contact along the palm and four groups of pads.
        // Restrict the fine terms to a few centimetres near a grip.
        if(abs(offset.y)<.089f && dot(offset.xz,offset.xz)<.0036f){
            float2 q=float2(dot(offset.xz,float2(r.z,-r.x)),offset.y);
            float sign=j==0 ? 1.f : -1.f;
            q=q*.990268f+float2(-q.y,q.x)*(.139173f*sign);
            float2 palm=(q-float2(0,.004f))*float2(76.f,50.f);
            float2 wrist=(q-float2(-sign*.004f,-.024f))*float2(74.f,44.f);
            float support=max(.89f*exp(-dot(palm,palm)),.64f*exp(-dot(wrist,wrist)));
            float4 x=(q.x+sign*float4(-.0128f,-.0046f,.0049f,.0134f))*235;
            float4 y=(q.y-float4(.023f,.027f,.029f,.021f))*128;
            float4 d=x*x+y*y;
            float nearest=min(min(d.x,d.y),min(d.z,d.w));
            // A dark seat under each pad, inside a fainter skirt.
            float pads=max(.84f*exp(-nearest),.36f*exp(-.3f*nearest));
            ao*=1.f-max(support,pads)*(1.f-saturate(a.w*61));
        }
    }
    s.base=w.colour*tone;
    s.normal=w.normal;
    s.ao=ao;
    s.rough=w.roughness;
    s.furrow=w.sun;
}
// Exposed end grain inside the torn bark edge, kind 7. The splits narrow
// towards the pith. Keep them off the live collar.
inline void tornSurface(thread Surface& s,Raster i,Spot at,texture2d<float> detail) {
    float3 N=s.normal, base;
    float2 uv=i.uv.xy;
    float phase=i.uv.z;
    float2 cut=float2(cos(phase),sin(phase));
    float2 grainUV=float2(uv.x*cut.y-uv.y*cut.x,dot(uv,cut));
    float4 chip=detail.sample(tile,grainUV*float2(.038f,.344f)+.27f);
    float4 knot=detail.sample(tile,uv*.074f+phase);
    float2 q=uv-float2(.096f,-.117f);
    float r=length(q), t=atan2(q.y,q.x)+phase;
    float rings=smoothstep(.42f,.93f,sin((r+.019f*sin(7.f*t)+.042f*knot.w)*85.f));
    float split=pow(max(0.f,cos(4.f*t+.26f*sin(r*11.f)+.27f*chip.z)),115.f)*smoothstep(.29f,.95f,r);
    float edge=smoothstep(.73f,.94f,length(uv)+.17f*(chip.w-.5f));
    float ridge=grainUV.x-.23f+.12f*sin(grainUV.y*6.f+phase);
    float crack=exp(-abs(ridge)*47.f);
    float fibre=saturate((chip.z-.46f)*2.4f+.48f);
    base=mix(float3(.092f,.046f,.026f),float3(.47f,.31f,.164f),fibre);
    base*=clamp(.55f+1.2f*(knot.z-.3f),.21f,1.25f);
    base*=1.f-.17f*rings;
    base*=1.f-.79f*max(crack,split);
    base=mix(base,float3(.045f,.026f,.016f)*(.46f+fibre),edge);
    float3 face=normalize(cross(at.dx,at.dy));
    if(dot(face,N)<0)face=-face;
    float3 T=surfaceU(at.dx,at.dy,at.tx,at.ty,float3(1,0,0));
    N=normalize(N+face*.79f+(chip.x-.5f)*T*1.12f+(knot.y-.5f)*cross(N,T)*.8f);
    s.rough=.93f;
    if(dot(N,at.view)<0)N=-N;
    s.base=base;
    s.normal=N;
}
// Rain soaks the bark, holds in its furrows and runs down the grain in a thin film.
inline void barkWet(thread Surface& s,thread Wetness& w,Raster i,Spot at,constant Frame& f,
                    texture2d<float> grain,texture2d<float> detail) {
    float wet=f.weather.y;
    float2 uv=i.uv.xy, chart=i.kind>.5f ? float2(1,1.82f) : float2(1);
    float4 g=grain.sample(tile,uv*chart,gradient2d(at.tx*chart,at.ty*chart));
    float moss=smoothstep(.51f,.92f,g.a), pool=(1.f-smoothstep(.40f,.53f,g.z))*(1.f-moss);
    float2 run=uv*chart*float2(9.f,11.f)-float2(0,f.eyeTime.w*.13f);
    float film=smoothstep(.58f,.72f,detail.sample(tile,run,gradient2d(at.tx*chart*9.f,at.ty*chart*9.f)).z)
               *smoothstep(.45f,.8f,f.weather.x);
    w.dim=mix(.42f+.2f*pool,-.1f,moss);
    s.base*=mix(float3(1),float3(.96f,1.12f,.86f),moss*wet);
    w.gloss=mix(mix(.44f,.24f,pool),.17f,film);
    w.gloss=mix(w.gloss,s.rough,.8f*moss);
    s.normal=normalize(mix(s.normal,normalize(i.normal.xyz),(.5f*pool+.3f*film)*wet));
    w.shine=(.5f+.4f*pool+.9f*film)*(1.f-.8f*moss);
}
// Light thrown back by the lit trunk and the leaves reaches under the limbs. It comes
// warm and green from below, so the plates and moss keep their form in the shade.
inline float3 barkBounce(Surface s,Raster i,constant Frame& f,float direct,float NoL) {
    float3 G=normalize(i.normal.xyz);
    float under=saturate(max(-1.1f*G.y,2.4f*(1.f-i.normal.w)-.2f))*(1.f-.8f*direct*NoL);
    float turned=saturate(.55f+1.3f*dot(s.normal,normalize(float3(G.x,-1.3f,G.z))));
    return s.base*float3(.30f,.37f,.14f)*(f.ground.xyz/float3(.24f,.26f,.17f))*under*turned*sqrt(s.ao);
}
// The ridges of the bark look wet under the moon: small hard points of light, and a thin cold
// edge where the wood turns away, which draws each limb against the dark.
inline float3 barkMoon(Surface s,constant Frame& f,float direct,float NoH,float NoV) {
    float h2=NoH*NoH, h8=h2*h2*h2*h2, h32=h8*h8*h8*h8;
    float gloss=h32*h32*h8*saturate(s.ao*2.2f-1.2f);
    float edge=(1-NoV)*(1-NoV)*(1-NoV)*saturate(.6f+.6f*s.normal.y);
    return f.sun.xyz*(gloss*(.25f+direct)*.55f+edge*.035f)*f.skylight.w;
}
