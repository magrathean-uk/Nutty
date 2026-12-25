// What the bark gives off where the squirrel leaps from it and where it catches hold: a breath of dust that hangs
// in the light, and crumbs that fall. Everything follows from the seconds since then, so a replay shows the same.
#pragma once
#include "Common.h"

// Renderer.puff has the same numbers.
constant uint dustPuffs=16, dustCrumbs=22;
// `at.origin` is the place on the bark, `spin` holds the angle round the trunk, the seconds, a number of its own
// and how hard it was. With `part.y` 1 it is the edge of a broken top, from which everything flies up and off.
vertex Mote dustVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                       uint v [[vertex_id]],uint n [[instance_id]]) {
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    float t=at.spin.y, hard=at.spin.w;
    float3 out=float3(sin(at.spin.x),0,cos(at.spin.x)), across=float3(out.z,0,-out.x), up=float3(0,1,0), L=f.light.xyz;
    uint salt=21u+uint(at.spin.z);
    float4 h=chance(n,salt), k=chance(n,salt+7u);
    bool edge=at.part.y==1;
    float side=n&1 ? 1.f : -1.f;
    Mote o={};
    o.clip=float4(0,0,-1,1);
    o.uv=q;
    // Half of it comes from each paw.
    float3 from=at.origin.xyz+across*(side*(.030f+.012f*h.x))+up*(.02f*(h.y-.5f))+out*.004f;
    if(n<dustPuffs) {
        // Air stops dust at once. What is left is a slow roll outwards that opens and thins.
        float life=.55f+.55f*h.w;
        if(t<=0.f || t>=life)return o;
        float gone=(1.f-exp(-t*9.f))/9.f;
        float3 throw_=out*(.45f+.9f*h.x)+across*(side*(.25f+.7f*h.y))+up*(edge ? .9f*h.z : 1.1f*h.z-.75f);
        float3 p=from+throw_*gone+bearing*(.10f*t)-up*(.05f*t);
        float size=.007f+.055f*sqrt(t)*(.6f+.7f*k.x);
        float3 d=p-f.eyeTime.xyz;
        float z=dot(d,f.look.xyz);
        if(z<.12f)return o;
        float back=pow(saturate(dot(normalize(d),L)),3.f);
        float thin=smoothstep(0.f,.035f,t)*pow(1.f-t/life,1.6f)*smoothstep(.12f,.35f,z);
        float turn=6.28f*k.y+t*(k.z-.5f)*2.f, c=cos(turn), s=sin(turn);
        o.clip=seen(onView(d,f)+float2(q.x*c-q.y*s,q.x*s+q.y*c)*(size/z),max(.1f,z-.02f),f);
        o.kind=0;
        o.normal=float3(k.w,h.z,t);
        o.tone=float4(finishLight(float3(.62f,.50f,.37f)*(f.skylight.rgb*.50f+f.ground.rgb*.25f+f.sun.rgb*(.10f+.30f*back)),f.ground.w),
                      .15f*hard*thin*(1.f-.8f*f.weather.y));
    } else {
        float life=.45f+.5f*h.w;
        if(t<=0.f || t>=life)return o;
        float3 throw_=out*(.35f+1.1f*h.x*h.x)+across*(side*(.1f+.9f*h.y))+up*(edge ? .5f+1.9f*h.z : 1.2f*h.z-.5f);
        float3 p=from+throw_*t-up*(4.6f*t*t), speed=throw_-up*(9.2f*t);
        float3 d=p-f.eyeTime.xyz;
        float z=dot(d,f.look.xyz);
        if(z<.12f)return o;
        // One right before the lens would be a pale lump, so there is none.
        float size=.0008f+.0021f*k.x*k.x;
        // As long as an eye would blur it.
        float2 a=onView(d,f), way=onView(d+speed*.007f,f)-a;
        float far=length(way), pixel=.0011f;
        float2 along=way/max(1e-6f,far), over=float2(along.y,-along.x);
        float r=size/z, drawn=max(r,pixel*.5f);
        o.clip=seen(a+along*(q.y*(drawn+far*.5f))+over*(q.x*drawn),z,f);
        o.kind=1;
        o.normal=float3(k.w,0,t);
        float light=.35f+.65f*k.y;
        o.tone=float4(finishLight(float3(.17f,.115f,.072f)*light*(f.skylight.rgb*.9f+f.sun.rgb*.30f),f.ground.w),
                      saturate(.95f*r/drawn)*hard*(1.f-smoothstep(.7f*life,life,t))*smoothstep(.16f,.34f,z));
    }
    return o;
}
fragment half4 dustPixel(Mote i [[stage_in]]) {
    float r=dot(i.uv,i.uv), alpha=i.tone.a;
    if(i.kind<.5f) {
        // No round smoke ring: folds that differ from puff to puff.
        float2 p=i.uv*2.3f+i.normal.xy*17.f;
        float fold=sin(p.x*1.7f+2.1f*sin(p.y*1.3f))*sin(p.y*2.1f-1.6f*sin(p.x*1.1f));
        float rest=saturate(1.f-r);
        alpha*=rest*rest*(.75f+.45f*fold);
    } else alpha*=1.f-smoothstep(.45f,1.f,r);
    return half4(half3(i.tone.rgb*alpha),half(alpha));
}
