// Needles of a Scots pine: every one is a sliver of its own at every distance.
#pragma once
#include "Common.h"

// The end of a shoot, as Tuft in Pine.swift packs it.
struct Tuft { packed_float3 root; float length; packed_float4 turn; float needle; uint light, look, limb; };
struct Needle {
    float4 clip [[position]];
    half3 colour, shine;
    half4 air;
    // From one rim to the other, -1 to 1, and how far the groove of the flat side shows.
    half across, groove;
};
inline float3 spun(float4 q,float3 v) {
    float3 t=2.f*cross(q.xyz,v);
    return v+q.w*t+cross(q.xyz,t);
}
// The full width of a needle at `far` metres, never less than about a pixel of a phone, and how many of
// them then cover as much as all of them do close by. NeedleModel has the numbers of its levels from here.
constant float needleWide=.0016f, needleFull=112.f;
inline float needleWidth(float far) { return max(needleWide,.00078f*far); }
// Far off so many slivers cost more than they show, and the longer needles there close the gaps.
inline float needlesAt(float far) { return needleFull*needleWide/needleWidth(far)*(1.f-.32f*smoothstep(4.f,15.f,far)); }

// Where on the shoot and which way each needle grows. Any first few of them stand as evenly as all do.
struct Blade2 { float3 foot, way, bow; float along, own, shown; };
// `apart` opens the pairs. Far off two needles side by side would look like one broad leaf.
inline Blade2 needleOf(uint k,Tuft t,float4 light,float4 look,float count,float apart,float3 X,float3 Y,float3 Z) {
    // Two needles come out of one sheath.
    uint pair=k>>1;
    float even=float(reverse_bits(pair))/4294967296.f;
    float3 h=fract(float3(.7548777f,.5698403f,.3819660f)*float(pair+1)+light.w*float3(7.3f,3.1f,5.7f));
    float along=mix(.10f,1.f,1.f-even*even*.55f-even*.45f);
    float a=2.39996f*float(pair)+6.2831853f*light.w+.5f*h.x;
    float lean=mix(1.22f,.42f,along*along)+.34f*(h.y-.5f);
    float3 out=X*cos(a)+Z*sin(a), side=X*-sin(a)+Z*cos(a);
    // The pair opens a little, each time in another plane.
    float open=apart*(k&1 ? .13f : -.13f)*(.6f+.9f*h.z), roll=6.2831853f*fract(h.x*5.f+h.z);
    lean+=open*cos(roll);
    Blade2 b;
    b.along=along;
    b.own=fract(h.z*3.7f+float(k&1)*.37f);
    b.way=normalize(Y*cos(lean)+out*sin(lean)+side*(open*sin(roll)));
    b.bow=(Y*.5f-out*.55f)*(.10f+.16f*h.x)+float3(0,-.05f,0);
    b.foot=Y*(along*t.length)+Z*(.45f*look.x*along*along*t.length);
    b.shown=saturate((count-float(k))*.5f)*(.78f+.40f*h.y);
    return b;
}

inline Needle growNeedle(bool bent,uint slots,uint id,device const Tuft* list,constant Frame& f,constant Place& at,
                         device const float4* weights,texture2d<float> sky,depth2d<float> shadows) {
    uint each=bent ? 6 : 4, corner=id%each, slot=id/each%slots, n=id/(each*slots);
    Tuft t=list[n];
    float4 weight=weights[n], light=unpack_unorm4x8_to_float(t.light), look=unpack_unorm4x8_to_float(t.look);
    Needle o={};
    o.clip=float4(0,0,-1,1);
    float2 lean;
    float3 root=grown(float3(t.root)+at.origin.xyz,at.grow.x,f,lean)+bendOak(weight,f.breeze);
    float3 toEye=f.eyeTime.xyz-root;
    float far=length(toEye), count=needlesAt(far)*look.z;
    if(slot>uint(count)+1u)return o;
    if(root.y<f.eyeTime.y-f.floor.x)return o;
    // None on the lens, and none between the eye and the squirrel.
    float left=at.origin.w*smoothstep(.16f,.42f,far);
    if(left<=.02f)return o;
    float4 q=float4(t.turn);
    if(at.grow.x>0)q=turnedBy(leaning(lean),q);
    float3 X=spun(q,float3(1,0,0)), Y=spun(q,float3(0,1,0)), Z=spun(q,float3(0,0,1));
    // The shoot nods on its branch, and the needles tremble at their ends, more in a gust.
    float time=f.breeze.x/1.13f, gust=gustAt(time-.45f*weight.x,float3(t.root)), phase=light.w*6.2831853f;
    float nod=(.25f+.75f*gust)*(.020f*sin(2.3f*time*(.8f+.4f*light.w)+phase)+.012f*sin(4.1f*time+2.f*phase));
    float3 push=(X*nod+Z*(nod*.6f*sin(1.7f*time+phase)))+bearing*(.03f*gust);
    Y=normalize(Y+push);
    X=normalize(X-Y*dot(X,Y));Z=cross(X,Y);

    float width=needleWidth(far), s, x, halfWide;
    if(bent) {
        s=corner==0 ? 0.f : corner<3 ? .30f : corner<5 ? .74f : 1.f;
        x=corner==0||corner==5 ? 0.f : corner&1 ? -1.f : 1.f;
        halfWide=corner==0||corner==5 ? 0.f : corner<3 ? .5f : .46f;
    } else {
        s=corner==0 ? 0.f : corner<3 ? .52f : 1.f;
        x=corner==0||corner==3 ? 0.f : corner&1 ? -1.f : 1.f;
        // The simple shape is a lozenge and covers less than the bent one. It makes up for it here.
        halfWide=corner==0||corner==3 ? 0.f : .5f*mix(1.f,1.36f,smoothstep(1.4f,3.f,far));
    }
    float3 p, tangent, N, base;
    float open, sheen;
    float3 L=f.light.xyz, V=toEye/max(far,1e-4f);
    float3 middle=Y*(t.length*.55f);
    float radius=t.length*.5f+t.needle*.8f;
    float autumn=at.tone.w;
    if(slot==0) {
        // The shoot itself, with its bud of brown scales at the end.
        float bud=bent ? step(.7f,s) : 0.f;
        p=Y*(s*t.length*1.06f)+Z*(.45f*look.x*s*s*t.length);
        tangent=Y;N=V;
        width=max(.0036f,.0009f*far);
        halfWide=corner==0 ? 0.f : max(halfWide,.35f);
        base=mix(float3(.105f,.066f,.034f),float3(.20f,.095f,.045f),bud);
        open=.55f;sheen=.2f;
        o.groove=0;
        base=mix(base,float3(.76f,.80f,.85f),.8f*f.bark.y);
    } else {
        Blade2 b=needleOf(slot-1,t,light,look,count,1.f+3.2f*smoothstep(1.8f,7.f,far),X,Y,Z);
        if(b.shown<=0.f)return o;
        // From far away a crown closes up, as the oak's does.
        float len=t.needle*b.shown*left*(1.f+.38f*smoothstep(4.f,15.f,far));
        float flutter=(.10f+.9f*gust)*.045f*sin(11.f*time*(.8f+.5f*b.own)+40.f*b.own+phase);
        float3 tremble=(X*flutter+Z*(flutter*.7f))*len*s*s;
        p=b.foot+b.way*(len*s)+b.bow*(len*s*s)+tremble;
        tangent=normalize(b.way+b.bow*(2.f*s));
        // Round, but where many stand together the light falls on the tuft as a whole.
        float3 round=normalize(p-middle+Y*.004f);
        N=normalize(round+V*.45f+float3(0,.25f,0));
        float old=light.z, brown=step(1.f-look.y*(1.f-.75f*b.along)-.07f*autumn*old,b.own);
        float shift=light.w-.5f+.6f*(b.own-.5f);
        base=mix(float3(.047f,.084f,.043f),float3(.024f,.050f,.035f),old);
        base*=float3(1.f+.40f*shift,1.f+.24f*shift,1.f-.12f*shift);
        base=mix(base,float3(.185f,.088f,.030f),brown);
        // The foot sits in a brown sheath, deep in the tuft.
        base=mix(base*float3(1.25f,.85f,.62f),base,smoothstep(.02f,.22f,s));
        open=mix(.26f,1.f,smoothstep(0.f,1.f,s*.75f+.25f*b.along))*mix(.75f,1.f,b.along);
        sheen=1.f-.7f*brown;
        // Snow lies on the upper needles of a tuft and rime on the ends of all of them.
        float load=f.bark.y*smoothstep(.22f,.62f,(p-middle).y/radius+.35f*(b.own-.5f)-.35f*(1.f-f.bark.y)+.20f*b.way.y);
        base=mix(base,float3(.60f,.65f,.68f),.28f*f.bark.z*(1.f-.8f*f.bark.w)*smoothstep(.35f,1.f,s));
        base=mix(base,float3(.66f,.70f,.74f),load);
        width*=1.f+1.1f*load;
        sheen*=1.f-.8f*load;
        o.groove=half((1.f-smoothstep(1.2f,3.f,far))*sheen);
    }
    float3 side=cross(tangent,V);
    side*=1.f/max(.05f,length(side));
    p=root+p+side*(x*halfWide*width*mix(left,1.f,.4f));

    // Light. What stands in the middle of the tuft or on the side away from the sun lies in its shade.
    float3 inTuft=(p-root-middle)/radius;
    float self=mix(.22f,1.f,smoothstep(-.75f,.55f,dot(inTuft,L)));
    float3 own=float3(t.root), planar=own-L*own.y/max(.1f,L.y);
    float wood=.18f+.82f*smoothstep(.07f,.64f,sky.sample(soft,planar.xz*float2(.16f,.104f)+float2(.116f,.125f),level(2.7f)).g);
    float lit=light.x*wood*self;
    if(far<7.f) {
        float3 sh=shadowNdc(root+middle+L*.13f,f);
        float seen=shadows.sample_compare(cmp,sh.xy*float2(.5f,-.5f)+.5f,sh.z-.0003f,level(0));
        lit*=mix(1.f,seen,shadowEdge(sh.xy)*(1.f-smoothstep(5.f,7.f,far)));
    }
    float sky1=light.y*open*mix(.62f,1.f,saturate(.5f+.5f*inTuft.y));
    float wet=f.weather.y;
    base*=1.f-.25f*wet;
    float NoL=saturate(dot(N,L)*.62f+.38f);
    float3 green=float3(.80f,1.f,.66f);
    float3 ambient=mix(f.ground.rgb*green,f.skylight.rgb,saturate(.5f+.5f*N.y));
    float3 c=base*(ambient*sky1+f.sun.rgb*(lit*NoL*.95f)+lowSun(N,f)*open);
    // Against the sun a tuft glows: thin green rims, brightest at the ends.
    float against=saturate(dot(-V,L)), a2=against*against;
    c+=base*float3(1.5f,1.45f,.60f)*f.sun.rgb*(lit*open*(.16f+1.5f*a2*a2));
    // A needle shines along its whole length wherever the light meets it square.
    float3 H=normalize(L+V);
    float TH=dot(tangent,H), hair=pow(max(0.f,1.f-TH*TH),28.f);
    float3 R=f.sun.rgb*(hair*lit*open*(.030f+.035f*wet)*sheen);
    float edge=1.f-abs(dot(tangent,V));
    R+=f.skylight.rgb*(sheen*sky1*(.010f+.022f*edge*saturate(.5f+.5f*N.y))*(1.f+wet));
    o.colour=half3(c);
    o.shine=half3(R);
    o.across=half(x);
    o.air=half4(airAt(p,f));
    float3 d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
#define NEEDLE_VERTEX(NAME,BENT) \
vertex Needle NAME(device const Tuft* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
                   device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]], \
                   depth2d<float> shadows [[texture(6)]],uint i [[vertex_id]]) { \
    return growNeedle(BENT,at.part.w,i,v,f,at,weights,sky,shadows); \
}
NEEDLE_VERTEX(needleNearVertex,true)
NEEDLE_VERTEX(needleFarVertex,false)
#undef NEEDLE_VERTEX

fragment half4 needlePixel(Needle i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    float x=i.across;
    // The rims are rounded off, and pale lines run down the flat side.
    float3 c=float3(i.colour)*(1.08f-.34f*x*x+float(i.groove)*.30f*smoothstep(.16f,.0f,abs(abs(x)-.34f)))+float3(i.shine)*(1.15f-x*x);
    if(f.skylight.w>0.f)c=moonlit(c,.72f,f);
    c=c*float(i.air.w)+float3(i.air.rgb);
    return half4(half3(finishLight(c,f.ground.w)),1);
}

// The same for the sun, with fewer and wider needles: a point of its map is wider than a needle.
vertex float4 needleShadowVertex(device const Tuft* list [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                 device const float4* weights [[buffer(4)]],uint id [[vertex_id]]) {
    uint corner=id%4, slot=id/4%at.part.w, n=id/(4*at.part.w);
    Tuft t=list[n];
    float2 lean;
    float3 root=grown(float3(t.root)+at.origin.xyz,at.grow.x,f,lean)+bendOak(weights[n],f.breeze);
    float shown=1.f-smoothstep(1.9f,2.6f,length(f.eyeTime.xyz-root));
    if(shown<=0.f)return float4(0,0,-1,1);
    float4 light=unpack_unorm4x8_to_float(t.light), look=unpack_unorm4x8_to_float(t.look), q=float4(t.turn);
    if(at.grow.x>0)q=turnedBy(leaning(lean),q);
    float3 X=spun(q,float3(1,0,0)), Y=spun(q,float3(0,1,0)), Z=spun(q,float3(0,0,1)), p, way;
    float s=corner==0 ? 0.f : corner<3 ? .52f : 1.f, x=corner==0||corner==3 ? 0.f : corner&1 ? -1.f : 1.f;
    if(slot==0) {p=Y*(s*t.length);way=Y;}
    else {
        Blade2 b=needleOf(slot-1,t,light,look,34.f*look.z,1.f,X,Y,Z);
        way=b.way;p=b.foot+(b.way*s+b.bow*(s*s))*(t.needle*b.shown);
    }
    float3 side=cross(way,f.light.xyz);
    p+=side*(x*.0021f/max(.1f,length(side)));
    return float4(shadowNdc(root+p*shown,f),1);
}
