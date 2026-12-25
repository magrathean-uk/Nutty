// Weather: a passing shower and leaves that let go. Every drop and leaf is worked out from its
// number, the forest clock and the eye, so a pause or a replay holds the same picture.
#pragma once
#include "Fire.h"
#include "Stage.h"

// As Showers in Weather.swift has them.
constant uint rainDrops=1500, splashes=28;
vertex Mote rainVertex(constant Frame& f [[buffer(1)]],device const float* radii [[buffer(3)]],
                       uint v [[vertex_id]],uint n [[instance_id]]) {
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    float t=f.eyeTime.w, rain=f.weather.x;
    float3 eye=f.eyeTime.xyz, L=f.light.xyz;
    Mote o={};
    o.clip=float4(0,0,-1,1);
    o.uv=q;
    if(n<rainDrops) {
        // A box of falling water that travels with the eye. The drops keep their places in the wood.
        float amount=saturate(rain*float(rainDrops)-float(n));
        if(amount<=0.f)return o;
        // Every third one is kept close: the bark is near, and only drops in front of it show.
        float4 h=chance(n,1);
        bool close=n%3==0;
        float3 box=close ? float3(1.3f,1.7f,1.3f) : float3(4.4f,5.2f,4.4f);
        float3 centre=eye+f.look.xyz*(close ? .4f : 1.6f)+float3(0,close ? .1f : .5f,0);
        float3 fall=(float3(0,-6.2f,0)+bearing*1.2f)*(.85f+.3f*h.w);
        float3 rel=(fract((h.xyz*box+fall*t-centre)/box)-.5f)*box;
        float3 head=centre+rel, tail=head-fall*(close ? .012f : .024f);
        float za=dot(head-eye,f.look.xyz), zb=dot(tail-eye,f.look.xyz);
        if(min(za,zb)<.1f)return o;
        // The trunk keeps most of it off its lee.
        float3 own=homeward(head,f);
        float radius=length(own.xz);
        float lee=smoothstep(-.2f,.75f,dot(own.xz,bearing.xz)/max(.01f,radius))*(1.f-smoothstep(.6f,2.2f,radius));
        float3 edge=1.f-smoothstep(.36f,.5f,abs(rel)/box);
        float back=pow(saturate(dot(normalize(head-eye),L)),5.f);
        float alpha=(.46f+.4f*back)*amount*edge.x*edge.y*edge.z*(1.f-.85f*lee)
                    *smoothstep(.34f,.4f,radius)*smoothstep(.1f,.3f,min(za,zb));
        if(alpha<=0.f)return o;
        float2 a=onView(head-eye,f), b=onView(tail-eye,f);
        float2 along=normalize(a-b+float2(0,1e-6f));
        float z=q.y>0.f ? za : zb;
        float width=clamp(.0019f/z,.0012f,.0042f);
        // On the start screen the lens is wide open: a drop before or behind the squirrel is wide and faint.
        float wide=length(float2(width,.8f*stageSpread(f)*abs(1.f-stageFocus/z)));
        alpha*=width/wide;
        width=wide;
        o.clip=seen((q.y>0.f ? a : b)+float2(along.y,-along.x)*(q.x*width),z,f);
        o.tone=float4(finishLight(f.skylight.rgb*.5f+f.sun.rgb*(.03f+.3f*back)+fireAir(head,f)*.4f,f.ground.w),alpha);
    } else if(n<rainDrops+splashes) {
        // A drop bursts on the bark: a few crumbs of water that jump off it and fall back, gone in a
        // twelfth of a second. Each lands somewhere new.
        float4 h=chance(n,2);
        float beat=t/(.22f+.16f*h.x)+h.y, age=fract(beat)*(.22f+.16f*h.x)/.085f;
        if(age>=1.f)return o;
        float4 at=chance(n,3u+uint(floor(beat))%4096u);
        // On the bark about the squirrel, so in its straight space.
        eye=nearFrame(f).eyeTime.xyz;
        float low=eye.y-.22f, turn=f.feedback.x;
        float height=low+fract(at.x-low/.62f)*.62f;
        float angle=turn+(fract(at.y-turn/1.3f)-.5f)*1.3f;
        float3 R=float3(sin(angle),0,cos(angle));
        float3 centre=R*(surfaceRadius(angle,height,f,radii)+.003f)+float3(0,height,0);
        // Then back into the picture of the wood.
        float3 d=outwardWay(centre-eye,f);
        R=outwardWay(R,f);
        float z=dot(d,f.look.xyz);
        if(z<.1f || dot(d,R)>0.f)return o;
        // The picture stands on the bark, with its foot in the middle of the lower half.
        float size=.0055f+.0045f*at.z;
        float2 out=onView(d+R*.01f,f)-onView(d,f);
        out=normalize(out+float2(0,1e-6f));
        float2 across=float2(out.y,-out.x);
        o.clip=seen(onView(d,f)+(across*q.x+out*(q.y+.7f))*(size/z),z-.004f,f);
        o.kind=1;
        o.normal=float3(age,at.w,0);
        o.tone=float4(finishLight(f.skylight.rgb*.75f+f.sun.rgb*.05f,f.ground.w),.46f*saturate(rain*1.6f));
    } else {
        // A drop on the lens, one to each side and never over the way ahead.
        float side=(n-rainDrops-splashes)==0 ? -1.f : 1.f;
        float beat=t/(side<0.f ? 5.3f : 6.7f)+(side<0.f ? .17f : .64f), age=fract(beat);
        float4 h=chance(n,4u+uint(floor(beat))%4096u);
        float2 at=float2(side*(.52f+.36f*h.x),.08f+.76f*h.y-.05f*age*age);
        float size=(.011f+.012f*h.z)*f.upY.w;
        float alpha=smoothstep(.35f,.7f,rain)*smoothstep(0.f,.04f,age)*(1.f-smoothstep(.3f,.75f,age))*step(h.w,.7f)*(1.f-f.look.w);
        if(alpha<=0.f)return o;
        o.clip=float4(at+q*size/float2(f.rightX.w,f.upY.w),0,1);
        o.kind=2;
        o.tone=float4(finishLight(f.skylight.rgb*.85f,f.ground.w),alpha);
    }
    return o;
}
fragment half4 rainPixel(Mote i [[stage_in]]) {
    float3 colour=i.tone.rgb;
    float alpha=i.tone.a, r=length(i.uv);
    if(i.kind<.5f) {
        alpha*=(1.f-i.uv.x*i.uv.x)*(1.f-smoothstep(.2f,1.f,abs(i.uv.y)));
    } else if(i.kind<1.5f) {
        // Five crumbs of water on their way, each on a path of its own, and the wet spot they left.
        float age=i.normal.x, wet=0.f, soft=max(fwidth(i.uv.x),.02f);
        for(uint k=0;k<6;k++) {
            float4 h=chance(uint(i.normal.y*60000.f)+k*7919u,11);
            // They do not all leave at once, and each flies as far as it is thrown.
            float a=max(0.f,age*(.75f+.5f*h.x)-.12f*h.y), side=h.z*2.f-1.f;
            float2 at=float2(side*(.15f+.75f*a),-.7f+(.7f+1.9f*h.w*(1.f-.5f*abs(side)))*a-1.5f*a*a);
            float size=.030f+.055f*h.y*h.y;
            wet=max(wet,(1.f-smoothstep(size-soft*.5f,size+soft,length((i.uv-at)*float2(1.f,.75f))))*saturate(size/soft)*(.5f+.5f*h.x));
        }
        float spot=(1.f-smoothstep(.0f,.34f,length((i.uv-float2(0,-.7f))*float2(1.f,2.4f))))*(1.f-age);
        alpha*=max(wet*(1.f-age*age),.45f*spot);
    } else {
        // Clear in the middle, a dim rim below and one bright point towards the sky.
        float body=1.f-smoothstep(.82f,1.f,r);
        float rim=body*smoothstep(.55f,.9f,r);
        float spark=1.f-smoothstep(.08f,.3f,length(i.uv-float2(-.25f,.42f)));
        colour=mix(colour*mix(1.f,.45f,rim*saturate(.5f-i.uv.y)),float3(1),spark);
        alpha*=body*(.08f+.11f*rim)+.45f*spark;
    }
    return half4(half3(colour*alpha),half(alpha));
}

// The air of a fast run: dust, pollen and crumbs of bark that hang in the wood. They stay where they
// are and the eye goes by, so each is drawn out as long as an eye would blur it. Few, faint and close,
// at the rim of the view rather than in the way ahead. As Showers in Weather.swift counts them.
constant uint airMotes=64;
vertex Mote airVertex(constant Frame& f [[buffer(1)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    float t=f.eyeTime.w, rush=f.focus.w;
    float3 eye=f.eyeTime.xyz, L=f.light.xyz;
    Mote o={};
    o.clip=float4(0,0,-1,1);
    o.uv=q;
    float4 h=chance(n,8), k=chance(n,9);
    float3 box=float3(1.5f,2.6f,1.5f), centre=eye+f.look.xyz*.8f;
    float3 drift=bearing*(.18f+.2f*h.w)-float3(0,.05f+.08f*k.x,0);
    float3 rel=(fract((h.xyz*box+drift*t-centre)/box)-.5f)*box;
    float3 head=centre+rel;
    head.xz+=.02f*float2(sin(t*(1.1f+k.y)+6.f*k.z),cos(t*(.9f+k.z)+6.f*k.y));
    // An eightieth of a second of the way up the trunk.
    float3 tail=head+float3(0,(1.5f+3.5f*rush)/80.f,0);
    float za=dot(head-eye,f.look.xyz), zb=dot(tail-eye,f.look.xyz);
    if(min(za,zb)<.16f)return o;
    float2 a=onView(head-eye,f), b=onView(tail-eye,f), at=(a+b)*.5f/float2(f.rightX.w,f.upY.w);
    float3 rim=1.f-smoothstep(.38f,.5f,abs(rel)/box);
    float aside=mix(.25f,1.f,smoothstep(.3f,.85f,length(at)));
    float back=pow(saturate(dot(normalize(head-eye),L)),4.f);
    float alpha=(.10f+.10f*k.w+.22f*back)*smoothstep(.15f,1.f,rush)*rim.x*rim.y*rim.z*aside
                *smoothstep(.16f,.34f,min(za,zb))*smoothstep(.32f,.36f,length(homeward(head,f).xz))*(1.f-.7f*f.weather.y);
    if(alpha<=0.f)return o;
    float2 along=normalize(b-a+float2(0,1e-6f));
    float z=q.y>0.f ? zb : za, width=clamp(.0011f*(.6f+.8f*k.x)/z,.0010f,.0034f);
    // Rounded: a mote seen end on is a dot, not a dash.
    a-=along*width; b+=along*width;
    o.clip=seen((q.y>0.f ? b : a)+float2(along.y,-along.x)*(q.x*width),z,f);
    o.tone=float4(finishLight(f.skylight.rgb*.55f+f.sun.rgb*(.10f+.35f*back),f.ground.w),alpha);
    return o;
}
