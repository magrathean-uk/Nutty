// What the squirrel's arms and its body share: bones, the light round about, and light in hair.
#pragma once
#include "Common.h"

struct SquirrelBone { float4 x, y, z; };
inline SquirrelBone squirrelBone(uint a,uint b,float w,device const float4* rig) {
    SquirrelBone m;
    m.x=mix(rig[a*3],rig[b*3],w);
    m.y=mix(rig[a*3+1],rig[b*3+1],w);
    m.z=mix(rig[a*3+2],rig[b*3+2],w);
    return m;
}
inline SquirrelBone squirrelBone(float packed,device const float4* rig) {
    float whole=floor(packed);
    return squirrelBone(uint(fmod(whole,32.f)),uint(whole/32.f),saturate((packed-whole)/.9f),rig);
}
inline float3 squirrelTurn(SquirrelBone m,float3 d) {return float3(dot(m.x.xyz,d),dot(m.y.xyz,d),dot(m.z.xyz,d));}
inline float3 squirrelMove(SquirrelBone m,float3 p) {return float3(dot(m.x,float4(p,1)),dot(m.y,float4(p,1)),dot(m.z,float4(p,1)));}
inline float4 squirrelClip(float3 p,constant Frame& f) {
    float3 delta=p-f.eyeTime.xyz;
    float depth=dot(delta,f.look.xyz);
    return float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,depth*1.0002f-.008f,depth);
}
inline float3 squirrelColour(float3 s) {
    return mix(s/12.92f,pow((s+.055f)/1.055f,float3(2.4f)),step(.04045f,s));
}
inline float3 squirrelColour(float packed) {
    uint c=uint(packed);
    return squirrelColour(float3(float(c&255),float((c>>8)&255),float(c>>16))/255.f);
}
// The coat that was chosen: CoatPaint in SquirrelRig.swift, behind the bones of a body or an arm. Only what
// is russet or brown takes it. Cream and grey hair stays as it is, and with the chestnut coat so does all.
// `brush` is 1 on the tail, `flank` where winter turns the coat grey.
constant uint coatRow=87;
inline float3 coatDye(float3 base,float brush,float flank,device const float4* rig) {
    float4 grey=rig[coatRow+2];
    float most=max(base.x,max(base.y,base.z)), least=min(base.x,min(base.y,base.z));
    float russet=saturate((most-least)/max(most,1e-4f)*2.4f-.55f);
    float3 dyed=base*mix(float3(1),mix(rig[coatRow].xyz,rig[coatRow+1].xyz,brush),russet);
    return mix(dyed,dot(dyed,float3(.25f,.62f,.13f))*grey.xyz,grey.w*flank*russet);
}
// How far a place of the body is flank rather than back, belly or head. `n` is its way out at rest.
inline float coatFlank(uint bone,float3 n) {
    float part=bone<3 ? 1.f : bone<5 ? .45f : (bone>=13 && bone<19) ? .8f : .25f;
    return part*mix(.45f,1.f,smoothstep(.15f,.70f,abs(n.x)));
}
inline float3 squirrelWay(float2 e) {
    float z=1.f-abs(e.x)-abs(e.y);
    if(z<0.f)e=(1.f-abs(e.yx))*select(float2(1),float2(-1),e<0.f);
    return normalize(float3(e,z));
}
// The loose skin of the flanks. Where the spine draws together it lies in soft folds across the body, and
// where it stretches it is smooth. `slack` is above zero drawn together and below it stretched. The skin and
// the roots of its hair ask here with the same place, so that they stay on each other.
struct SkinFold { float slack, out, slope; };
inline SkinFold squirrelFold(uint a,uint b,float w,float3 rest,float3 n,SquirrelBone m) {
    SkinFold o={0,0,0};
    if(a>3)return o;
    float body=b>4 ? 1.f-w : 1.f;
    o.slack=clamp((1.f-length(float3(m.x.y,m.y.y,m.z.y)))*4.f,-1.f,1.f)*body;
    float side=smoothstep(.25f,.75f,abs(n.x))*max(0.f,o.slack);
    if(side<=0.f)return o;
    float x=rest.y*520.f+1.6f*sin(rest.z*150.f+rest.x*40.f)+1.1f*sin(rest.y*170.f-rest.z*90.f);
    o.out=.00075f*side*sin(x);
    o.slope=.00075f*520.f*side*cos(x);
    return o;
}
inline float squirrelHash(float3 p) {
    p=fract(p*float3(.1031f,.1030f,.0973f));
    p+=dot(p,p.yxz+33.33f);
    return fract((p.x+p.y)*p.z);
}
inline float squirrelNoise(float3 p) {
    float3 i=floor(p), f=fract(p);
    f=f*f*(3.f-2.f*f);
    float a=mix(squirrelHash(i),squirrelHash(i+float3(1,0,0)),f.x);
    float b=mix(squirrelHash(i+float3(0,1,0)),squirrelHash(i+float3(1,1,0)),f.x);
    float c=mix(squirrelHash(i+float3(0,0,1)),squirrelHash(i+float3(1,0,1)),f.x);
    float d=mix(squirrelHash(i+float3(0,1,1)),squirrelHash(i+float3(1,1,1)),f.x);
    return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
inline void squirrelArrive(float4 clip,float shown) {
    if(shown<1.f && fract(52.9829189f*fract(dot(clip.xy,float2(.00583715f,.06711056f))))>=shown)discard_fragment();
}
// What falls on a place: the sun through the crown, and the wood's own soft light, which is
// pale from the sky, green from the leaves round about and dim towards the trunk.
struct SquirrelLight { float3 sun, sky, side, ground; float wood; float3 bark=0; };
inline float squirrelSun(float3 p,float3 N,constant Frame& f,texture2d<float> sky,
                         depth2d<float> shadows,texture3d<float> field) {
    float direct=underCrown(p,f,sky,field)*visibility(p+N*.0030f+f.light.xyz*.0035f,f,shadows);
    // On the start screen a gap in the leaves lets the morning sun through to it.
    if(f.look.w>0.f) {
        // It is close enough there to see that light creeps round a limb into the fur: its own shade has
        // a wide soft edge.
        float3 q=p+N*.0060f+f.light.xyz*.0050f, A=normalize(cross(f.zenith.xyz,f.light.xyz))*.0075f, B=cross(f.light.xyz,A);
        float own=.2f*(glimpse(q,f,shadows)+glimpse(q+A,f,shadows)+glimpse(q-A,f,shadows)+glimpse(q+B,f,shadows)+glimpse(q-B,f,shadows));
        direct=mix(direct,own*(.72f+.28f*direct),f.look.w*.85f);
    }
    return direct;
}
inline SquirrelLight squirrelLamps(float direct,float3 p,constant Frame& f) {
    SquirrelLight l;
    l.sun=sunlit(f)*(mix(.90f,.44f,saturate(f.look.w))*direct);
    // Violet dusk on russet hair would turn it crimson, so less of the sky's colour reaches it.
    // At night it keeps more of what light there is, as the forepaws do, or it is lost on the bark.
    float grey=dot(f.skylight.xyz,float3(.25f,.62f,.13f));
    l.sky=mix(float3(grey)*float3(1.05f,1.f,.90f),f.skylight.xyz,.20f+.05f*f.skylight.w)*(1.f+.95f*f.skylight.w*f.skylight.w);
    // What the lit wood round about scatters fills its shade as it fills that of the bark, or in autumn and
    // towards evening it sinks into the trunk. Under cloud and late in the day it takes a little more sky.
    float day=(1.f-f.look.w)*(1.f-f.skylight.w);
    l.sky*=1.f+day*(.38f*f.weather.x+.22f*warmth(f.sun.xyz));
    l.sky+=f.sun.xyz*float3(.050f,.043f,.033f)*day;
    l.ground=f.ground.xyz;
    l.side=mix(l.sky*mix(float3(.74f,.70f,.48f),float3(.92f,.76f,.54f),f.look.w)+f.sun.xyz*.03f,l.sky,f.skylight.w);
    // What stands over the tree here keeps the sky from the animal as it does from the bark, and sends its own light.
    l.sky=l.sky*mix(float3(.55f,.52f,.47f),float3(1),saturate(1.18f*f.about.x))+f.sun.xyz*(barkGlow*f.about.y+leafGlow*f.about.z);
    float clear=length(homeward(p,f).xz)-f.feedback.y;
    l.wood=f.look.w>0.f || f.skyShift.w<.5f ? smoothstep(-.02f,.075f,clear) : 1.f;
    return l;
}
// What the sunlit bark right under the animal hands on to its belly and flanks. See warmUnder in Tracing.h.
inline float3 squirrelBark(float3 p,constant Frame& f,texture2d_array<float> under) {
    if(f.laid.z<=0.f)return float3(0);
    float4 lap=f.lap[2];
    float x=atan2(p.x,p.z)-lap.x;
    float2 st=float2((x-6.2831853f*round(x/6.2831853f))/lap.z,(p.y-lap.y)/lap.w)*.5f+.5f;
    float near=1.f-smoothstep(.03f,.12f,length(p.xz)-f.feedback.y);
    return f.sun.xyz*float3(.230f,.165f,.105f)*(under.sample(leafSampler,clamp(st,.02f,.98f)*.5f,3,level(0)).r*near*f.laid.z);
}
// Soft light on a surface that looks towards N.
inline float3 squirrelAmbient(float3 N,float3 p,SquirrelLight l) {
    float3 out=normalize(float3(p.x,0,p.z));
    float up=N.y*.5f+.5f;
    float3 c=mix(l.ground,l.side,smoothstep(0.f,.55f,up));
    c=mix(c,l.sky,smoothstep(.45f,1.f,up));
    // The trunk takes its share of the sky and gives back a little brown.
    float towards=saturate(.5f-.5f*dot(N,out));
    return c*mix(1.f,.30f+.45f*l.wood,towards)+(float3(.055f,.040f,.026f)*l.sky+l.bark)*towards;
}

// How far a low sun, a violet sky or rain would turn russet into red.
inline float reddening(constant Frame& f) {
    float violet=saturate((f.skylight.x/max(1e-4f,f.skylight.y)-1.02f)*4.f);
    // The last light before the night is the worst of all, though the sun itself is no longer golden.
    float night=f.skylight.w, last=min(1.f,4.f*night*(1.f-night));
    return max(max(max(warmth(f.sun.xyz),last),violet),.6f*f.weather.x)*(1.f-night*night);
}

// One hair: Strand in SquirrelRig.swift.
struct Strand { short root[3]; ushort normal; short tip[3]; ushort width; uint bones, near, far; };
inline float3 strandSigned(short x,short y,short z) {return float3(x,y,z)/32767.f;}

// The light in one hair. It takes the sun along its length: a broad glow from the side, a pale
// first shine that sits towards the tip, a second one in the hair's own colour towards the root
// (Kajiya and Kay, with the two shifted lobes of Scheuermann), and what comes through it when the
// sun is behind. `deep` is how much of the light gets down to this part of the hair.
// `guard` is 1 for the long smooth hairs that stand over the wool. They catch the light one by one.
struct FurPlace { float3 way, out, view; float t, deep, open, own, thin; float guard=0; };
inline float3 furLight(FurPlace h,float3 base,float3 p,SquirrelLight l,constant Frame& f) {
    // At the outline a sample lies beside its triangle, and a dark colour runs on below zero there. Its root was a bright
    // blue point.
    base=max(base,0.f);
    float3 L=f.light.xyz, H=normalize(L+h.view);
    float TL=dot(h.way,L), across=sqrt(max(0.f,1.f-TL*TL));
    float facing=saturate((dot(h.out,L)+.30f)/1.30f);
    float a=dot(h.way,H)+(h.own-.5f)*.14f;
    float first=a+.09f, second=a-.15f;
    float one=pow(max(0.f,1.f-first*first),70.f), two=pow(max(0.f,1.f-second*second),14.f);
    float rim=saturate(1.f-abs(dot(h.out,h.view))*1.25f);
    float through=pow(saturate(dot(-h.view,L)*.5f+.5f),5.f)*rim;
    float3 deepened=mix(base*.5f,sqrt(base)*base,.6f);
    float3 c=base*l.sun*(across*facing*mix(.55f,.90f,facing))*h.deep;
    // The first shine is pale but never white: the hair is thin and the next one shows through it.
    c+=l.sun*(one*(sqrt(base)*(.030f+.085f*h.guard))+base*two*(.20f+.14f*h.guard))*(facing*h.deep);
    // Light that has been through its neighbours comes back in a deeper colour.
    c+=deepened*l.sun*((1.f-h.deep)*.16f*facing+through*2.4f*mix(.3f,1.f,h.t)*h.thin);
    float3 soft=normalize(h.out+h.way*(.35f*dot(h.way,h.view)));
    c+=base*squirrelAmbient(soft,p,l)*(h.deep*mix(h.open,1.f,.25f*h.t));
    c+=(base*.5f+.010f)*squirrelAmbient(-h.view,p,l)*(rim*rim*rim*.45f*h.t);
    c+=base*lowSun(soft,f)*(h.deep*h.open);
    if(f.skylight.w>0.f) {
        // The moon: a dim light on the side where it stands, in the coat's own brown, and a cold line along the outline.
        float moon=moonSide(soft,f)*f.skylight.w;
        // Between dark wood the eye takes the moon for white, and russet for a brown that has lost its red.
        float3 pale=mix(f.sun.xyz,float3(dot(f.sun.xyz,float3(.25f,.62f,.13f))),.72f);
        c+=base*pale*(1.75f*moon*h.deep*mix(h.open,1.f,.4f));
        c+=(base*.8f+.026f)*f.sun.xyz*(moon*rim*rim*h.t);
    }
    return c;
}
