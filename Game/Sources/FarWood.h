// The trees round about, the wood behind them and the forest floor.
//
// Its pictures hold no colour. Red is what the sun gives back, green what the sky does, blue is 1 on
// leaves, and alpha is coverage. The hour, the weather and the season colour them here.
// See Tools/farwood.py. Only the trees of the ring are more than pictures: every leaf, needle and twig of
// theirs is a solid piece of its own, grown by Tools/RingWood.cpp and lit as those of the tree that is climbed.
#pragma once
#include "Common.h"
#include "Clusters.h"
#include "Leaves.h"

// Nothing far off is met at a slant that calls for more than this.
constexpr sampler farSoft(address::repeat,filter::linear,mip_filter::linear,max_anisotropy(2));

struct FarRaster {
    float4 clip [[position]];
    float3 world, normal;
    float2 uv;
    // Metres of the tree still above this point, and its height in the measure of the wood.
    float above, height;
    // Half as thick as the limb is here, and 1 on a trunk.
    float thick;
    // Worked out at the corners, for leaves lie many deep: the sun that gets here, the light of the
    // sky and the air in between, as airAt gives it.
    half3 sun, sky;
    half4 air;
};

// Patches of sun wander through the crowns. `p` is measured from the wood, and all that depends on
// the height comes round with its period, or a leap would end in another light than it began.
inline float2 farWander(float3 p) { float a=p.y*.392699f; return p.xz+float2(3.1f*sin(a)+1.2f*cos(2.f*a),2.8f*cos(a+.7f)); }
inline float farDapple(float3 p,texture2d<float> noise) {
    float2 q=farWander(p);
    return noise.sample(soft,q*.0043f+.31f,level(0)).r*.62f+noise.sample(soft,q*.0117f+.77f,level(0)).r*.38f;
}
struct FarLight { float3 sun, sky; };
inline float4 ringAir(float3 p,constant Frame& f);
// Direct light and light from all round for a place with `above` metres of tree over it.
inline FarLight farLit(float dapple,float above,float up,constant Frame& f) {
    float deep=exp(-.045f*max(0.f,above-3.f));
    float patch=smoothstep(.55f-.12f*deep,.68f-.12f*deep,dapple);
    FarLight l;
    l.sun=f.sun.rgb*mix(.07f+.93f*patch,1.f,.30f*deep*deep);
    l.sky=mix(f.ground.rgb,f.skylight.rgb,saturate(.55f+.45f*up))*(.44f+.36f*deep);
    return l;
}
inline FarLight farLight(float3 p,float above,float up,constant Frame& f,texture2d<float> noise) {
    return farLit(farDapple(p,noise),above,up,f);
}
// Leaves give back a dull green and let a bright yellow one through.
inline float3 farLeaf(float sun,float sky,FarLight l,float through,float hue,float turned,constant Frame& f) {
    float3 back=mix(float3(.40f,.88f,.20f),float3(.60f,.95f,.22f),hue);
    float3 lit=mix(back,mix(float3(.40f,.86f,.045f),float3(.72f,.96f,.055f),hue)*.78f,through);
    if(turned>0.f) {
        float t=turned*smoothstep(.05f,.35f,hue+.35f*turned);
        float3 gold=mix(float3(1.9f,.72f,.12f),float3(1.75f,1.12f,.14f),fract(hue*3.7f));
        back=mix(back,gold*float3(.72f,.80f,.80f),t);
        lit=mix(lit,gold,t);
    }
    return lit*sun*l.sun+back*sky*l.sky;
}
inline float3 farNight(float3 c,float leaf,constant Frame& f) {
    return moonlit(c,mix(.45f,.72f,leaf),f);
}

// An old trunk is never straight. The bends come round with the period of the wood.
inline float3 farBend(float y,uint n) {
    float a=y*.392699f, k=float(n)*1.7f;
    return float3(.30f*sin(a+k)+.11f*sin(2.f*a+2.3f*k),0,.27f*cos(a+1.6f*k)+.12f*sin(2.f*a+k));
}
// How stout a trunk still is with `above` metres of it to go.
inline float farTaper(float above) { return .025f+.975f*pow(saturate(above/15.f),.72f); }
// Nothing may appear at once. High over the eye a trunk begins as a point, a limb as a thread and each leaf
// as nothing, and all of them grow for some seconds at full speed. `from` is where one begins. It differs from
// leaf to leaf, so that no edge of the wood is seen to come down, and the wood is there before its leaves.
// FarView.sight is the largest number here.
inline float farTrunkGrown(float over) { return 1.f-smoothstep(22.f,57.f,over); }
inline float farGrown(float over,float from) { return 1.f-smoothstep(from-16.f,from,over); }
// How far a trunk has gone over to its plain shape, complete before the meshes are exchanged at 15 m.
inline float farPlain(float distance) { return smoothstep(7.f,14.8f,distance); }
inline float3 farTrunk(float angle,float y,float floor,constant Frame& f,constant Place& at) {
    // Broad ribs, and roots that run out into the floor. A birch and a pine stand rounder than an oak.
    float high=y+at.origin.y, ribs=at.part.y>>4==0 ? 1.f : .45f;
    float girth=at.spin.w*farTaper(at.tone.y-y)*farTrunkGrown(high-f.eyeTime.y);
    float toe=.5f+.5f*cos(5.f*angle+float(at.part.x));
    girth*=1.f+ribs*(.05f*sin(3.f*angle+.9f*y)+.035f*sin(5.f*angle-1.7f*y))+ribs*(.35f+1.0f*toe)*exp(-2.1f*max(0.f,high-floor));
    return float3(sin(angle)*girth,y,cos(angle)*girth);
}
// Where a corner of a trunk or of what grows on the floor belongs. `over` is its height above the floor.
struct FarPoint { float3 p, n; float over; };
inline FarPoint farPlace(Vertex a,uint i,constant Frame& f,constant Place& at) {
    FarPoint o;
    float3 p=a.p.xyz, n=a.n.xyz;
    float floor=f.eyeTime.y-f.floor.x;
    if(at.part.z>0) {
        float s=sin(at.spin.x), c=cos(at.spin.x);
        p*=at.spin.y;
        float t=f.eyeTime.w*1.3f+float(at.part.x);
        p+=bearing*(.03f*p.y*p.y*sin(t+p.x*2.f));
        o.p=float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s)+at.origin.xyz;
        o.n=float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
        o.over=1.f;
        return o;
    }
    // Fourteen sides and sixteen joints go over into half as many: every other corner moves on to the
    // line between its neighbours.
    constexpr float side=6.2831853f/14.f, joint=.5f;
    float y=p.y;
    uint k=i%15, j=i/15;
    float angle=float(k)*side, bend=at.part.y&1 ? 0.f : farPlain(at.tone.w);
    p=farTrunk(angle,y,floor,f,at);
    if(bend>0.f && ((k|j)&1)) {
        float da=(k&1) ? side : 0.f, dy=(j&1) ? joint : 0.f;
        p=mix(p,.5f*(farTrunk(angle-da,y+dy,floor,f,at)+farTrunk(angle+da,y-dy,floor,f,at)),bend);
    }
    o.n=n;
    o.p=p+farBend(at.spin.z+y,at.part.x)+at.origin.xyz;
    o.over=o.p.y-floor;
    return o;
}
// What stands under the floor is cut off before it is drawn. To throw it away pixel by pixel would
// make the trunks that are hidden behind others cost as much as those in view.
struct FarCorner {
    FarRaster at;
    float over [[clip_distance]];
};
inline float4 farClip(float3 p,constant Frame& f) {
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    // The depth of the other shaders ends at 40 m, and the sky lies before that at .99998. Tree tops in a leap are
    // further off and would come in all at once as the eye turns. From 25 m on the rest is pressed into what is left.
    float deep=.99988f+.00009f*(z-25.f)/max(1.f,z-18.f);
    return float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z<25.f ? z*1.0002f-.008f : deep*z,z);
}
vertex FarCorner farOakVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                              constant Place& at [[buffer(2)]],uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    Vertex a=v[i];
    FarCorner corner;
    thread FarRaster& o=corner.at;
    FarPoint q=farPlace(a,i,f,at);
    float y=a.p.y;
    bool low=at.part.z>0;
    o.world=q.p;
    o.normal=q.n;
    o.uv=a.uv.xy;
    if(!low) o.uv=float2(a.uv.x*max(1.f,round(at.spin.w*3.6f)),-(at.spin.z+y)/16.f)+float2(float(at.part.x)*.37f,0);
    o.above=low ? 8.f : at.tone.y-y;
    o.height=at.spin.z+y;
    o.thick=1.f;
    float3 own=float3(o.world.x+f.skyShift.x,o.height,o.world.z+f.skyShift.z);
    FarLight l=farLight(own,o.above,q.n.y,f,noise);
    o.sun=half3(l.sun);
    // Under so many crowns a trunk sees little of the sky.
    o.sky=half3(l.sky*(low ? 1.f : .66f));
    o.air=half4(ringAir(o.world,f));
    o.clip=farClip(o.world,f);
    corner.over=q.over;
    return corner;
}

// The same spots of sun as on the tree that is climbed, swaying with the crowns above. `q` is in metres. Where a
// spot is hardly a pixel wide only the mean is left.
inline float farSpots(float2 q,float wide,constant Frame& f,texture3d<float> field) {
    constexpr sampler round(coord::normalized,s_address::repeat,t_address::repeat,r_address::clamp_to_edge,filter::linear);
    float root=field.sample(round,float3((q+1.6f*f.wood.zw)/woodPeriod,(veilSlices-.5f)/veilSlices),level(0)).r;
    return mix(.30f+1.7f*root*root,1.f,smoothstep(.05f,.20f,wide));
}
// MARK: The trees of the ring

// The air between here and a tree of the ring. At noon in clear weather a dozen metres of it hide nothing. In
// mist, in rain and when the sun is low it is that of the whole wood.
inline float4 ringAir(float3 p,constant Frame& f) {
    float4 a=airAt(p,f);
    float clear=(1.f-f.skylight.w)*(1.f-f.weather.x)*(1.f-saturate(f.air.z*2.f))*(1.f-warmth(f.sun.xyz));
    float less=.80f*clear*(1.f-smoothstep(22.f,70.f,length(p-f.eyeTime.xyz)));
    return mix(a,float4(0,0,0,1),less);
}

// One joint of a limb or twig and one leaf, as Tools/RingWood.cpp writes them. Of the eight shares of `light` the
// first five are the sun that comes through from above and slanting from four sides, then the open sky, where
// on its storey the limb leaves the trunk, and how free it swings.
struct RingJoint { packed_float3 p; float r; packed_float4 q; float along; uchar light[8]; uint mark; };
struct RingLeaf { ushort p[3], size; short q[4]; uchar light[8]; };
struct RingShare { float lit, open, attach, sway; };
// The share of the sun that the crown lets through to here, from where the sun stands now.
inline RingShare ringShare(device const uchar* b,constant Frame& f) {
    float3 L=f.light.xyz;
    float2 w=normalize(L.xz+1e-5f), q=w*w;
    float slant=q.y*float(w.y>0.f ? b[1] : b[3])+q.x*float(w.x>0.f ? b[2] : b[4]);
    float high=asin(clamp(L.y,-1.f,1.f))*1.2732395f-1.f;
    RingShare s;
    s.lit=high>=0.f ? mix(slant,float(b[0]),high)/255.f : pow(slant/255.f,.707f/max(.2f,L.y));
    s.open=float(b[5])/255.f;s.attach=float(b[6])/255.f*8.f;s.sway=float(b[7])/255.f;
    return s;
}
// How a limb and all that hangs on it moves. It depends on the place alone, so leaf and twig go together.
// `own` is measured from the wood, for that is what stays in a leap.
inline float3 ringSway(float3 own,float attach,float sway,constant Frame& f,constant Place& at) {
    float time=f.breeze.x/1.13f, late=time-.9f*sway;
    float t=late-dot(own.xz,bearing.xz)/3.2f, phase=attach*1.9f+float(at.part.x)*2.3f;
    float gust=smoothstep(-.3f,1.5f,sin(t*.47f+5.3f)+.7f*sin(t*.761f+4.23f)+.45f*sin(t*.2113f+.23f));
    float main=.07f*gust+(.02f+.07f*gust)*sin(1.13f*late+phase);
    float fine=sway*(.15f+.85f*gust)*.035f;
    float3 q=own*2.1f;
    return bearing*(main*sway)+float3(sin(2.9f*time+q.y+q.z),.8f*sin(2.3f*time+q.x+phase),sin(3.3f*time+q.x+q.y))*fine;
}
// A limb is not there at all if it would leave the trunk under the floor or close above it.
inline bool ringThere(float attach,constant Frame& f,constant Place& at) { return attach+at.origin.y-f.eyeTime.y+f.floor.x>=2.6f; }

// How far a limb has grown at `out` metres from the middle of the trunk. It goes by where it leaves the trunk and not
// by the height of each piece, or its end would hang in the air before its root is there. It grows outwards, and
// `from` falls from limb to twig to leaf, so that nothing is there before the wood that carries it.
inline float ringGrown(float attach,float out,float from,constant Frame& f,constant Place& at) {
    return farGrown(attach+at.origin.y-f.eyeTime.y+.35f*out,from);
}

// Limbs and stout branches: six sides round every joint. What is the same all round a joint comes first.
struct RingLimb { float3 X, Z, p, middle; float r, thick, above, height, reach, u, v, foot, lit, open; };
inline RingLimb ringLimb(device const RingJoint& j,RingShare s,constant Frame& f,constant Place& at) {
    RingLimb l;
    float4 q=float4(j.q);
    float3 p=float3(j.p);
    l.X=turned(q,float3(1,0,0));l.Z=turned(q,float3(0,0,1));
    // It swells where it leaves the trunk, by as much as the trunk is stout there.
    float stout=at.spin.w*farTaper(at.tone.y-s.attach);
    float3 bend=farBend(at.spin.z+s.attach,at.part.x), away=p-bend;
    float out=length(away.xz);
    l.r=j.r*(1.f+.65f*exp(-max(0.f,out-stout*.8f)*4.5f))*min(1.f,stout/.16f);
    l.r*=ringGrown(s.attach,length(p.xz),53.f,f,at);
    float3 own=float3(p.x+at.origin.x+f.skyShift.x,at.spin.z+p.y,p.z+at.origin.z+f.skyShift.z);
    l.p=own;l.middle=p+at.origin.xyz+ringSway(own,s.attach,s.sway,f,at);
    l.thick=j.r;l.above=at.tone.y-p.y;l.height=own.y;
    l.reach=max(1.f,round(j.r*14.f));l.u=s.attach*3.7f;l.v=j.along*.5f;
    // The trunk keeps light from the foot of a limb, and a limb is darkest underneath.
    l.foot=smoothstep(stout*.8f,stout+.7f,out);
    l.lit=s.lit;l.open=s.open;
    return l;
}
inline FarRaster ringRound(RingLimb l,uint k,float dapple,constant Frame& f) {
    FarRaster o;
    float turn=float(k)/6.f, a=6.2831853f*turn;
    float3 n=l.X*cos(a)+l.Z*sin(a);
    o.world=l.middle+n*l.r;
    o.normal=n;
    o.uv=float2(turn*l.reach+l.u,l.v);
    o.above=l.above;
    o.height=l.height;
    o.thick=l.thick;
    FarLight light=farLit(dapple,l.above,n.y,f);
    o.sun=half3(light.sun*smoothstep(.05f,.6f,l.lit)*(.25f+.75f*l.foot));
    o.sky=half3(light.sky*(.30f+.85f*l.open)*(.80f+.24f*n.y)*(.55f+.45f*l.foot));
    o.air=half4(ringAir(o.world,f));
    o.clip=farClip(o.world,f);
    return o;
}
vertex FarCorner ringLimbVertex(device const RingJoint* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                constant Place& at [[buffer(2)]],uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    device const RingJoint& j=v[i/7];
    FarCorner corner={};
    RingShare s=ringShare(j.light,f);
    corner.at.clip=float4(0,0,-1,1);
    corner.over=1.f;
    if(!ringThere(s.attach,f,at))return corner;
    RingLimb l=ringLimb(j,s,f,at);
    corner.at=ringRound(l,i%7,farDapple(l.p,noise),f);
    return corner;
}

struct RingRaster {
    float4 clip [[position]];
    half3 colour;
    // How much of its pixels a twig covers.
    half cover;
};
// How much of all there is still stands `far` metres off, and how large one is that goes with the first or last of
// them. What is left grows by as much as the others leave open. RingThinning in FarWoodModel.swift counts by it.
inline float ringKeep(float far,float near,float power,float least) { return clamp(pow(near/max(far,1.f),power),least,1.f); }
inline float ringStays(float rank,float keep) { return keep>=1.f ? 1.f : saturate((keep*1.06f-rank)/(.12f*keep)); }
// The colours of a leaf of each kind, plain, as many of them as fit into a few pixels show it.
inline float3 ringFinish(float3 c,float3 p,float night,constant Frame& f) {
    if(f.skylight.w>0.f)c=moonlit(c,night,f);
    float4 air=ringAir(p,f);
    return finishLight(c*air.a+air.rgb,f.ground.w);
}
// Sun on one of many leaves: it lies in the light or it does not. How many do is what was worked out for the
// place, less what the taller trees round about keep back.
inline float ringLit(float share,float patch,float own) {
    float t=share*(.35f+.65f*patch);
    return smoothstep(own*.80f,own*.80f+.16f,t);
}
inline float ringPatch(float3 own,float above,texture2d<float> noise) {
    float deep=exp(-.045f*max(0.f,above-3.f));
    return max(smoothstep(.50f-.12f*deep,.62f-.12f*deep,farDapple(own,noise)),.4f*deep*deep);
}

// Twigs are ribbons that face the eye.
// One joint of a twig with its light. `there` is how much of its width it has here.
struct RingTwig { float3 p, side, along, own, toEye; float far, r, wide; RingShare s; };
inline RingTwig ringTwig(device const RingJoint& j,constant Frame& f,constant Place& at) {
    RingTwig w={};
    RingShare s=ringShare(j.light,f);
    w.s=s;
    if(!ringThere(s.attach,f,at))return w;
    float3 p=float3(j.p)+at.origin.xyz;
    float3 own=float3(p.x+f.skyShift.x,at.spin.z+j.p[1],p.z+f.skyShift.z);
    p+=ringSway(own,s.attach,s.sway,f,at);
    float3 toEye=f.eyeTime.xyz-p;
    float far=length(toEye), rank=float(j.mark>>16)/65535.f;
    float keep=ringKeep(far,at.spin.x,at.spin.y,as_type<float>(at.part.w));
    float there=ringStays(rank,keep)*ringGrown(s.attach,length(float2(j.p[0],j.p[2])),51.f-rank,f,at);
    // A twig never gets finer than a pixel, so it has to come more gently than its leaves, or crowns stand bare up there.
    there*=there;
    // One end of a piece may be gone while the other is still there, so it stays in its place without a width.
    float3 along=turned(float4(j.q),float3(0,1,0)), side=cross(along,toEye);
    side/=max(length(side),.04f*far);
    // Finer than a pixel of a phone, it covers only its share of one.
    w.r=j.r*(1.f+.7f*(1.f-smoothstep(.003f,.010f,j.r)))*there*min(1.5f,1.f/sqrt(keep));
    w.wide=there>0.f ? max(w.r,.00028f*far) : 0.f;
    w.p=p;w.side=side;w.along=along;w.own=own;w.toEye=toEye;w.far=far;
    return w;
}
inline RingRaster ringTwigSide(RingTwig w,device const RingJoint& j,float hand,float patch,constant Frame& f,constant Place& at) {
    RingRaster o;
    RingShare s=w.s;
    float3 side=w.side, along=w.along, toEye=w.toEye;
    uint kind=at.part.y>>4&15;
    float3 bark=kind==0 ? float3(.080f,.067f,.050f) : kind==1 ? float3(.150f,.088f,.050f) : float3(.082f,.046f,.034f);
    // The stouter wood of a birch is white, and that of a pine orange.
    if(kind==2)bark=mix(bark,float3(.40f,.37f,.33f),smoothstep(.006f,.016f,j.r));
    if(kind==0)bark=mix(bark,float3(.115f,.100f,.080f),smoothstep(.004f,.014f,j.r));
    if(kind==1)bark=mix(bark,float3(.235f,.120f,.055f),smoothstep(.005f,.013f,j.r));
    bark*=1.f-.35f*f.weather.y;
    float3 n=normalize(side*(hand*.8f)+normalize(cross(side,along))*.6f+float3(0,.02f,0));
    if(dot(n,toEye)<0.f)n=normalize(n-toEye*(2.f*dot(n,toEye)/(w.far*w.far)));
    // Snow and rime on every twig. From below one sees less of it.
    if(f.bark.y+f.bark.z>0.f)bark=mix(bark,float3(.62f,.66f,.70f),saturate(.80f*f.bark.y*(.55f+.45f*n.y)+.32f*f.bark.z*(1.f-.8f*f.bark.w)));
    float lit=smoothstep(.1f,.7f,s.lit)*mix(.10f,1.f,patch);
    float3 sky=mix(f.ground.rgb,f.skylight.rgb,saturate(.5f+.5f*n.y))*(.18f+.72f*s.open);
    float3 c=bark*(f.sun.rgb*(lit*saturate(dot(n,f.light.xyz)))+sky);
    float3 p=w.p+side*(hand*w.wide);
    o.colour=half3(ringFinish(c,p,.45f,f));
    o.cover=half(w.wide>0.f ? saturate(w.r/w.wide) : 0.f);
    o.clip=farClip(p,f);
    return o;
}
vertex RingRaster ringTwigVertex(device const RingJoint* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                 constant Place& at [[buffer(2)]],uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    device const RingJoint& j=v[i/2];
    RingRaster o={};
    o.clip=float4(0,0,-1,1);
    if(!ringThere(float(j.light[6])/255.f*8.f,f,at))return o;
    RingTwig w=ringTwig(j,f,at);
    return ringTwigSide(w,j,i&1 ? 1.f : -1.f,ringPatch(w.own,at.tone.y-j.p[1],noise),f,at);
}

// The outline of a leaf in rows from the stalk to the tip: how far along, and half as wide as long there. The first
// two shapes of a kind have the same area, and the corners of the fuller one go over into the line of the plainer.
constant float2 ringOak[6]={float2(0,.018f),float2(.34f,.215f),float2(.46f,.145f),float2(.67f,.320f),float2(.82f,.185f),float2(1.f,.075f)};
constant float2 ringBirch[6]={float2(0,.020f),float2(.13f,.260f),float2(.33f,.400f),float2(.55f,.290f),float2(.80f,.105f),float2(1.f,.0f)};
constant float2 ringOakPlain[3]={float2(0,.03f),float2(.62f,.275f),float2(1.f,.09f)};
constant float2 ringBirchPlain[3]={float2(0,.05f),float2(.30f,.385f),float2(1.f,.03f)};
inline float2 ringPlain(bool birch,float t) {
    float2 a=birch ? ringBirchPlain[0] : ringOakPlain[0], m=birch ? ringBirchPlain[1] : ringOakPlain[1], z=birch ? ringBirchPlain[2] : ringOakPlain[2];
    return float2(t,t<m.x ? mix(a.y,m.y,t/m.x) : mix(m.y,z.y,(t-m.x)/(1.f-m.x)));
}
struct RingHold { float3 p, own; float4 q; float size, chance, far, there; RingShare s; };
// Where a leaf or a shoot of needles holds on, and how large it is from here. `there` is 0 for one that is not drawn.
inline RingHold ringHold(device const RingLeaf& l,uint id,constant Frame& f,constant Place& at,float near,float power) {
    RingHold h;
    h.there=0.f;
    h.s=ringShare(l.light,f);
    if(!ringThere(h.s.attach,f,at))return h;
    float3 p=float3(l.p[0],l.p[1],l.p[2])/65535.f*float3(16.f,20.f,16.f)-float3(8.f,4.f,8.f);
    h.own=float3(p.x+at.origin.x+f.skyShift.x,at.spin.z+p.y,p.z+at.origin.z+f.skyShift.z);
    h.p=p+at.origin.xyz+ringSway(h.own,h.s.attach,h.s.sway,f,at);
    h.chance=float(l.size>>8)/255.f;
    // A limb is drawn whole. What of it lies beside the picture needs no light.
    float4 at0=farClip(h.p,f);
    if(at0.w<-.5f || abs(at0.x)>at0.w+.55f/f.rightX.w || abs(at0.y)>at0.w+.55f/f.upY.w)return h;
    h.far=length(f.eyeTime.xyz-h.p);
    float rank=(float(id)+.5f)/float(at.part.z), keep=ringKeep(h.far,near,power,as_type<float>(at.part.w));
    h.there=ringStays(rank,keep)*ringGrown(h.s.attach,length(p.xz),50.f-3.f*fract(h.chance*7.7f+rank*61.7f),f,at);
    // As the leaves fall each goes in its own time, first those out in the wind. A place that has its girth
    // in `spin` when a trunk is drawn has here the share of leaves that still hang.
    h.there*=smoothstep(0.f,.08f,at.spin.w*1.08f-.75f*fract(h.chance*31.7f+rank*17.3f)-.25f*(1.f-h.s.sway));
    h.size=float(l.size&255)/255.f*.24f*h.there/sqrt(keep);
    h.q=normalize(float4(l.q[0],l.q[1],l.q[2],l.q[3]));
    return h;
}
// All of a leaf that is the same at each of its corners.
struct RingBlade { float3 p, own, X, Y, Z; float size, chance, far, fold, droop, broad, calm, autumn, patch, lit, open, dim; bool birch; };
inline RingBlade ringBlade(RingHold h,uint id,constant Frame& f,constant Place& at,texture2d<float> noise) {
    RingBlade b;
    b.birch=(at.part.y>>4&15)==2;
    b.p=h.p;b.own=h.own;b.size=h.size;b.chance=h.chance;b.far=h.far;
    float3 X=turned(h.q,float3(1,0,0)), Y=turned(h.q,float3(0,1,0)), Z=turned(h.q,float3(0,0,1));
    // Each blade trembles on its stalk, more in a gust, and a birch most of all.
    float time=f.breeze.x/1.13f, phase=h.chance*40.f+h.own.x*3.f, loose=(b.birch ? .20f : .11f)*(1.f-.6f*smoothstep(15.f,30.f,h.far));
    float gust=smoothstep(-.6f,1.4f,sin((time-dot(h.own.xz,bearing.xz)/3.2f)*.47f+5.3f));
    float nod=loose*(.25f+.75f*gust)*sin((2.6f+1.7f*h.chance)*time+phase), roll=loose*1.3f*(.25f+.75f*gust)*sin((3.1f+1.3f*h.chance)*time+1.7f*phase);
    b.Y=normalize(Y+Z*nod);b.X=normalize(X+Z*roll);b.Z=normalize(cross(b.X,b.Y));
    // The halves rise from the midrib and the tip hangs.
    b.fold=.18f+.45f*fract(h.chance*3.3f);b.droop=.05f+.30f*fract(h.chance*9.1f);
    b.broad=.85f+.3f*fract(h.chance*5.7f);
    // From far off the crown is seen and no longer each blade.
    b.calm=smoothstep(12.f,45.f,h.far);b.autumn=turning(at.tone.z,h.chance,fract(h.chance*17.3f+.1f));
    b.patch=ringPatch(h.own,at.tone.y-(h.own.y-at.spin.z),noise);
    // Under the moon and a low sun no single blade lights up either, or the wood would glitter.
    float even=max(.35f*b.calm,max(f.skylight.w,.6f*warmth(f.sun.xyz)));
    b.lit=mix(ringLit(h.s.lit,b.patch,fract(h.chance*11.3f+float(id)*.618f)),h.s.lit*(.35f+.65f*b.patch),even)*(1.f-.45f*f.skylight.w);
    b.open=.15f+.78f*h.s.open;
    b.dim=h.s.lit;
    return b;
}
// What it is made of `t` of the way to its tip.
inline Tissue ringTissue(RingBlade b,float t,constant Place& at) {
    return b.birch ? birchTissue(float3(.36f),.12f,.5f,b.chance,b.autumn,float2(b.chance,t))
                   : tissue(float3(.36f),.12f,.5f,false,mix(.30f+.55f*fract(b.chance*2.9f+at.tone.x),.55f,.5f*b.calm),b.chance,b.autumn,float2(b.chance,t));
}
constant uint ringCorners[3]={12,6,4};
// How far along a corner lies and how far to the side, with the side in z.
inline float3 ringRow(uint stage,uint corner,bool birch,float far) {
    float hand=corner&1 ? 1.f : -1.f;
    float2 row;
    if(stage==0) {
        uint k=corner/2;
        row=birch ? ringBirch[k] : ringOak[k];
        row=mix(row,ringPlain(birch,row.x),smoothstep(11.8f,15.8f,far));
    } else {
        // Three rows go over into a kite. Its four corners are the stalk, the two sides and the tip.
        uint k=stage==1 ? corner/2 : (corner+1)/2;
        row=birch ? ringBirchPlain[k] : ringOakPlain[k];
        if(k!=1)row.y*=stage==2 ? 0.f : 1.f-smoothstep(17.f,21.8f,far);
        else row.y*=1.f+.10f*smoothstep(17.f,21.8f,far);
        if(stage==2)hand=corner==1 ? -1.f : 1.f;
    }
    return float3(row,hand);
}
inline RingRaster ringCorner(RingBlade b,Tissue m,float3 row,constant Frame& f) {
    RingRaster o;
    float t=row.x, w=row.y*b.broad, hand=row.z;
    float3 p=b.p+(b.Y*t+b.X*(hand*w)+b.Z*(w*b.fold-b.droop*t*t))*b.size;
    float3 N=normalize(b.Z-b.X*(hand*b.fold*1.3f)+b.Y*(2.f*b.droop*t));
    float3 V=normalize(f.eyeTime.xyz-p);
    // Darker at the stalk, where the next blades lie over it, and no two alike.
    float tint=mix(.74f,1.14f,t)*mix(.84f+.32f*fract(b.chance*23.7f),1.f,.6f*f.skylight.w);
    // By night both halves of a blade are one grey.
    N=normalize(mix(N,b.Z,.7f*f.skylight.w));
    // A blade in the shade of others still gets what comes through them: after one leaf a warm green, after three
    // or four a deep one. How many there are follows from the share of the sun that finds a way between them.
    float over=clamp(-log(max(b.dim,.01f))*1.4f,.7f,5.f);
    float3 passed=exp(-float3(1.8f,1.1f,3.0f)*over)*((1.f-b.lit)*(.3f+.7f*b.patch)*(.15f+.85f*abs(dot(N,f.light.xyz))));
    float3 c=leafLit(m,N,V,b.lit,b.open,f.weather.y,f)+(dot(N,f.light.xyz)*dot(N,V)>0.f ? (dot(N,V)>0.f ? m.top : m.under) : m.through)*f.sun.rgb*passed;
    o.colour=half3(ringFinish(c*tint,p,.72f,f));
    o.cover=1;
    o.clip=farClip(p,f);
    return o;
}
vertex RingRaster ringLeafVertex(device const RingLeaf* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                 constant Place& at [[buffer(2)]],uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    uint stage=at.part.y>>8&3, corners=ringCorners[stage], id=i/corners;
    RingRaster o={};
    o.clip=float4(0,0,-1,1);
    RingHold h=ringHold(v[id],id,f,at,at.spin.x,at.spin.y);
    if(h.there<=0.f)return o;
    RingBlade b=ringBlade(h,id,f,at,noise);
    float3 row=ringRow(stage,i%corners,b.birch,h.far);
    return ringCorner(b,ringTissue(b,row.x,at),row,f);
}

// MARK: The ring in clusters

// A piece of a twig runs from one joint to the next. A group looks at 64 joints and the pieces that end there.
[[object,max_total_threadgroups_per_mesh_grid(2)]]
void ringTwigObject(object_data Sorted& out [[payload]],mesh_grid_properties grid,device const RingJoint* v [[buffer(0)]],
                    constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const uint2* tasks [[buffer(5)]],uint group [[threadgroup_position_in_grid]],
                    uint lane [[thread_index_in_threadgroup]] COUNTED) {
    const Task task(tasks[group]);
    constant Place& at=places[task.place];
    threadgroup Marks marks;
    clear(marks,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint id=task.first+lane;
    bool seen=false;
    if(lane<task.many && !(v[at.grow.x+id].mark&1) && ringThere(float(v[at.grow.x+id].light[6])/255.f*8.f,f,at)) {
        RingTwig a=ringTwig(v[at.grow.x+id-1],f,at), b=ringTwig(v[at.grow.x+id],f,at);
        float3 middle=(a.p+b.p)*.5f;
        float reach=length(a.p-b.p)*.5f+max(a.wide,b.wide);
        seen=max(a.wide,b.wide)>0.f && inPicture(middle,reach,f) && !behindPost(middle,reach,postOf(at),f);
    }
    if(seen)mark(marks,0,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(seen)out.list[placeOf(marks,0,lane)]=uchar(lane);
    if(lane==0) {
        uint n=howMany(marks,0);
        out.first=task.first;out.place=ushort(task.place);
        out.count[0]=uchar(n);
        count_triangles(n*2);
        grid.set_threadgroups_per_grid(uint3((n+31)/32,1,1));
    }
}
using RingTwigMesh=metal::mesh<RingRaster,void,128,64,topology::triangle>;
[[mesh]] void ringTwigMesh(RingTwigMesh out,object_data const Sorted& in [[payload]],device const RingJoint* v [[buffer(0)]],
                           constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],texture2d<float> noise [[texture(9)]],
                           uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]]) {
    constant Place& at=places[in.place];
    uint count=min(32u,in.count[0]-group*32);
    if(lane==0)out.set_primitive_count(count*2);
    if(lane>=count*2)return;
    // Two threads to a piece, one for each end.
    uint piece=lane/2, end=lane&1, id=in.first+in.list[group*32+piece]-1+end;
    RingTwig w=ringTwig(v[at.grow.x+id],f,at);
    float patch=ringPatch(w.own,at.tone.y-v[at.grow.x+id].p[1],noise);
    out.set_vertex(lane*2,ringTwigSide(w,v[at.grow.x+id],-1.f,patch,f,at));
    out.set_vertex(lane*2+1,ringTwigSide(w,v[at.grow.x+id],1.f,patch,f,at));
    uint a=piece*4, i=lane*3;
    uchar3 t=end==0 ? uchar3(a,a+2,a+1) : uchar3(a+2,a+3,a+1);
    out.set_index(i,t.x);out.set_index(i+1,t.y);out.set_index(i+2,t.z);
}

// A piece of a limb runs from one joint to the next as well. Of its six sides no more than three are ever turned to
// the eye, and four that lie next to each other always hold those, so the other two are not made.
struct RingBark {
    float4 clip [[position]];
    float3 world, normal;
    float2 uv;
    float above, height, thick;
    half3 sun, sky;
    half4 air;
    // All limbs go out in one draw, so each tells the pixels which tree it is of.
    ushort place [[flat]];
};
[[object,max_total_threadgroups_per_mesh_grid(4)]]
void ringLimbObject(object_data Sorted& out [[payload]],mesh_grid_properties grid,device const RingJoint* v [[buffer(0)]],
                    constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const uint2* tasks [[buffer(5)]],uint group [[threadgroup_position_in_grid]],
                    uint lane [[thread_index_in_threadgroup]] COUNTED) {
    const Task task(tasks[group]);
    constant Place& at=places[task.place];
    threadgroup Marks marks;
    clear(marks,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint id=task.first+lane;
    bool seen=false;
    if(lane<task.many && !(v[at.grow.x+id].mark&1)) {
        device const RingJoint& j=v[at.grow.x+id];
        device const RingJoint& i=v[at.grow.x+id-1];
        RingShare s=ringShare(j.light,f), t=ringShare(i.light,f);
        if(ringThere(s.attach,f,at) && ringThere(t.attach,f,at)) {
            RingLimb a=ringLimb(i,t,f,at), b=ringLimb(j,s,f,at);
            float3 middle=(a.middle+b.middle)*.5f;
            float reach=length(a.middle-b.middle)*.5f+max(a.r,b.r);
            seen=max(a.r,b.r)>0.f && inPicture(middle,reach,f) && !behindPost(middle,reach,postOf(at),f);
        }
    }
    if(seen)mark(marks,0,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(seen)out.list[placeOf(marks,0,lane)]=uchar(lane);
    if(lane==0) {
        uint n=howMany(marks,0);
        out.first=task.first;out.place=ushort(task.place);
        out.count[0]=uchar(n);
        count_triangles(n*8);
        grid.set_threadgroups_per_grid(uint3((n+15)/16,1,1));
    }
}
using RingLimbMesh=metal::mesh<RingBark,void,192,128,topology::triangle>;
[[mesh]] void ringLimbMesh(RingLimbMesh out,object_data const Sorted& in [[payload]],device const RingJoint* v [[buffer(0)]],
                           constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],texture2d<float> noise [[texture(9)]],
                           uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]]) {
    constant Place& at=places[in.place];
    uint count=min(16u,in.count[0]-group*16);
    if(lane==0)out.set_primitive_count(count*8);
    if(lane>=count*2)return;
    // Two threads to a piece, one for each end. Both have to begin at the same side, so the lower one decides.
    uint piece=lane/2, end=lane&1, id=at.grow.x+in.first+in.list[group*16+piece]-1;
    RingLimb low=ringLimb(v[id],ringShare(v[id].light,f),f,at), l=low;
    if(end==1)l=ringLimb(v[id+1],ringShare(v[id+1].light,f),f,at);
    float3 eye=f.eyeTime.xyz-low.middle;
    int side=int(round(atan2(dot(eye,low.Z),dot(eye,low.X))*.95492966f-2.f));
    side=(side+12)%6;
    // The bark's picture is joined at one side. A row of corners that crosses it has two there, the last of the round
    // and the first: `side` to 6, then 0 and on. Any other row has its last corner twice.
    int before=min(4,6-side);
    float dapple=farDapple(l.p,noise);
    uint base=piece*12+end*6;
    for(int k=0;k<6;k++) {
        int corner=k<=before ? side+k : before==4 ? side+4 : k-before-1;
        FarRaster r=ringRound(l,uint(corner),dapple,f);
        out.set_vertex(base+k,RingBark{r.clip,r.world,r.normal,r.uv,r.above,r.height,r.thick,r.sun,r.sky,r.air,in.place});
    }
    for(uint k=0;k<4;k++) {
        uint a=piece*12+k+(int(k)>=before ? 1 : 0), i=(piece*8+end*4+k)*3;
        // As FarWoodModel lays them: below, here, below and one on; then here, here and one on, below and one on.
        uchar3 t=end==0 ? uchar3(a,a+6,a+1) : uchar3(a+6,a+7,a+1);
        out.set_index(i,t.x);out.set_index(i+1,t.y);out.set_index(i+2,t.z);
    }
}

// Whether anything of a leaf or of a shoot can be seen.
inline bool ringSeen(RingHold h,float reach,constant Frame& f,constant Place& at) {
    return h.there>0.f && inPicture(h.p,reach,f) && !behindPost(h.p,reach,postOf(at),f);
}
// How many leaves of each shape one group of the mesh stage takes: always 192 corners at the most.
constant uint ringPack[3]={16,32,48};
[[object,max_total_threadgroups_per_mesh_grid(8)]]
void ringLeafObject(object_data Sorted& out [[payload]],mesh_grid_properties grid,device const RingLeaf* v [[buffer(0)]],
                    constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const uint2* tasks [[buffer(5)]],uint group [[threadgroup_position_in_grid]],
                    uint lane [[thread_index_in_threadgroup]] COUNTED) {
    const Task task(tasks[group]);
    constant Place& at=places[task.place];
    threadgroup Marks marks;
    clear(marks,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint id=task.first+lane, kind=3;
    if(lane<task.many) {
        RingHold h=ringHold(v[at.grow.x+id],id,f,at,at.spin.x,at.spin.y);
        // Each shape goes over into the next before that takes its place, so every leaf can change by itself.
        if(ringSeen(h,h.size*1.1f,f,at))kind=h.far<15.8f ? 0 : h.far<21.8f ? 1 : 2;
    }
    if(kind<3)mark(marks,kind,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(kind<3)out.list[placeOf(marks,kind,lane)]=uchar(lane);
    if(lane==0) {
        uint all=0;
        out.first=task.first;out.place=ushort(task.place);
        for(uint k=0;k<3;k++){uint n=howMany(marks,k);out.count[k]=uchar(n);all+=(n+ringPack[k]-1)/ringPack[k];count_triangles(n*(ringCorners[k]-2));}
        grid.set_threadgroups_per_grid(uint3(all,1,1));
    }
}
using RingMesh=metal::mesh<RingRaster,void,192,160,topology::triangle>;
[[mesh]] void ringLeafMesh(RingMesh out,object_data const Sorted& in [[payload]],device const RingLeaf* v [[buffer(0)]],
                           constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],texture2d<float> noise [[texture(9)]],
                           uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]]) {
    constant Place& at=places[in.place];
    uint stage=0, from=0;
    for(;stage<2;stage++) {
        uint n=in.count[stage], packs=(n+ringPack[stage]-1)/ringPack[stage];
        if(group<packs)break;
        group-=packs;from+=n;
    }
    uint first=group*ringPack[stage], count=min(ringPack[stage],in.count[stage]-first);
    uint corners=ringCorners[stage], faces=corners-2;
    if(lane==0)out.set_primitive_count(count*faces);
    if(lane>=count)return;
    uint id=in.first+in.list[from+first+lane], base=lane*corners;
    RingBlade b=ringBlade(ringHold(v[at.grow.x+id],id,f,at,at.spin.x,at.spin.y),id,f,at,noise);
    Tissue m;
    for(uint k=0;k<corners;k++) {
        float3 row=ringRow(stage,k,b.birch,b.far);
        // Only a leaf that turns is not the same all along.
        if(k==0 || (b.autumn>0.f && !(k&1)) || (b.autumn>0.f && stage==2))m=ringTissue(b,row.x,at);
        out.set_vertex(base+k,ringCorner(b,m,row,f));
    }
    for(uint k=0;k<faces;k++) {
        uint i=(lane*faces+k)*3;
        // Two triangles between two rows, as FarWoodModel lays them.
        uint a=base+(k&~1u);
        uchar3 t=stage==2 ? (k==0 ? uchar3(base,base+2,base+1) : uchar3(base+1,base+2,base+3))
                          : (k&1 ? uchar3(a+1,a+3,a+2) : uchar3(a,a+1,a+2));
        out.set_index(i,t.x);out.set_index(i+1,t.y);out.set_index(i+2,t.z);
    }
}

// A shoot of a pine: slivers all round it, fewer and wider with the distance. Pine.h has the needles close by.
inline float ringSpikes(float far) {return clamp(210.f/far,4.f,16.f);}
inline RingRaster ringSpike(RingHold h,uint id,uint k,uint corner,float shown,float patch,constant Frame& f,constant Place& at) {
    RingRaster o;
    float3 X=turned(h.q,float3(1,0,0)), Y=turned(h.q,float3(0,1,0)), Z=turned(h.q,float3(0,0,1));
    float2 own=fract(float2(.7548777f,.5698403f)*float(k+1)+h.chance*float2(7.3f,3.1f));
    float even=float(reverse_bits(k))/4294967296.f, along=1.f-even*.85f, a=2.39996f*float(k)+6.2831853f*h.chance;
    float lean=mix(1.10f,.26f,along*along)+.35f*(own.y-.5f);
    float3 out=X*cos(a)+Z*sin(a), way=normalize(Y*cos(lean)+out*sin(lean));
    float3 foot=h.p+Y*(along*h.size), V=normalize(f.eyeTime.xyz-foot);
    float needle=(.066f+.026f*own.x)*(h.size/.145f)*shown;
    float3 side=cross(way,V);
    side/=max(length(side),.05f);
    float wide=max(.0066f,.00066f*h.far)*min(1.6f,max(1.f,h.size/.145f));
    float3 p=corner==2 ? foot+way*needle : foot+side*((corner==0 ? -.5f : .5f)*wide);
    float tip=corner==2 ? 1.f : 0.f, shift=h.chance-.5f+.6f*(own.x-.5f);
    float3 N=normalize(normalize(p-h.p-Y*(.5f*h.size)+Y*.004f)+V*.45f+float3(0,.35f,0));
    float3 base=mix(float3(.066f,.116f,.070f),float3(.046f,.090f,.070f),fract(h.chance*2.9f))*float3(1.f+.40f*shift,1.f+.24f*shift,1.f-.12f*shift);
    base*=mix(float3(.80f,.62f,.50f),float3(1.f),max(tip,.35f))*(1.f-.25f*f.weather.y);
    base=mix(base,float3(.60f,.64f,.68f),saturate(.60f*f.bark.y*saturate(.45f+.55f*N.y)+.20f*f.bark.z)*tip);
    float lit=ringLit(h.s.lit,patch,fract(h.chance*11.3f+float(id)*.618f));
    lit=mix(lit,h.s.lit*(.35f+.65f*patch),max(f.skylight.w,.6f*warmth(f.sun.xyz)))*mix(.45f,1.f,tip)*(1.f-.45f*f.skylight.w);
    float open=(.34f+.66f*h.s.open)*mix(.7f,1.f,tip), against=saturate(dot(-V,f.light.xyz)), a2=against*against;
    float3 c=base*(mix(f.ground.rgb*float3(.80f,1.f,.66f),f.skylight.rgb,saturate(.5f+.5f*N.y))*open
                   +f.sun.rgb*(lit*saturate(dot(N,f.light.xyz)*.62f+.38f)*.95f)+lowSun(N,f)*open);
    c+=base*float3(1.35f,1.45f,.75f)*f.sun.rgb*(lit*(.16f+1.3f*a2*a2));
    o.colour=half3(ringFinish(c,p,.72f,f));
    o.cover=1;
    o.clip=farClip(p,f);
    return o;
}
vertex RingRaster ringNeedleVertex(device const RingLeaf* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                   constant Place& at [[buffer(2)]],uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    uint spikes=at.part.y>>8, id=i/(spikes*3), k=i/3%spikes, corner=i%3;
    RingRaster o={};
    o.clip=float4(0,0,-1,1);
    RingHold h=ringHold(v[id],id,f,at,at.spin.x,at.spin.y);
    if(h.there<=0.f)return o;
    float shown=saturate(ringSpikes(h.far)-float(k));
    if(shown<=0.f)return o;
    return ringSpike(h,id,k,corner,shown,ringPatch(h.own,at.tone.y-(h.own.y-at.spin.z),noise),f,at);
}
// The needles of a shoot: 16 of them close by, 8 and then 4 further off. A group of the mesh stage takes 64 needles.
constant uint ringTuft[3]={16,8,4};
[[object,max_total_threadgroups_per_mesh_grid(20)]]
void ringNeedleObject(object_data Sorted& out [[payload]],mesh_grid_properties grid,device const RingLeaf* v [[buffer(0)]],
                      constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const uint2* tasks [[buffer(5)]],uint group [[threadgroup_position_in_grid]],
                      uint lane [[thread_index_in_threadgroup]] COUNTED) {
    const Task task(tasks[group]);
    constant Place& at=places[task.place];
    threadgroup Marks marks;
    clear(marks,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint id=task.first+lane, kind=3;
    if(lane<task.many) {
        RingHold h=ringHold(v[at.grow.x+id],id,f,at,at.spin.x,at.spin.y);
        // A shoot is as long as `size`, and its needles stand out by two thirds of that.
        if(ringSeen(h,h.size*1.7f,f,at)) {
            float n=ringSpikes(h.far);
            kind=n>8.f ? 0 : n>4.f ? 1 : 2;
        }
    }
    if(kind<3)mark(marks,kind,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(kind<3)out.list[placeOf(marks,kind,lane)]=uchar(lane);
    if(lane==0) {
        uint all=0;
        out.first=task.first;out.place=ushort(task.place);
        for(uint k=0;k<3;k++){uint n=howMany(marks,k);out.count[k]=uchar(n);all+=(n*ringTuft[k]+63)/64;count_triangles(n*ringTuft[k]);}
        grid.set_threadgroups_per_grid(uint3(all,1,1));
    }
}
using RingTuftMesh=metal::mesh<RingRaster,void,192,64,topology::triangle>;
[[mesh]] void ringNeedleMesh(RingTuftMesh out,object_data const Sorted& in [[payload]],device const RingLeaf* v [[buffer(0)]],
                             constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],texture2d<float> noise [[texture(9)]],
                             uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]]) {
    constant Place& at=places[in.place];
    uint stage=0, from=0;
    for(;stage<2;stage++) {
        uint n=in.count[stage], packs=(n*ringTuft[stage]+63)/64;
        if(group<packs)break;
        group-=packs;from+=n;
    }
    uint count=min(64u,in.count[stage]*ringTuft[stage]-group*64);
    if(lane==0)out.set_primitive_count(count);
    if(lane>=count)return;
    uint needle=group*64+lane, k=needle%ringTuft[stage], id=in.first+in.list[from+needle/ringTuft[stage]];
    RingHold h=ringHold(v[at.grow.x+id],id,f,at,at.spin.x,at.spin.y);
    float shown=saturate(ringSpikes(h.far)-float(k)), patch=ringPatch(h.own,at.tone.y-(h.own.y-at.spin.z),noise);
    for(uint corner=0;corner<3;corner++) {
        RingRaster o={};
        o.clip=float4(0,0,-1,1);
        if(shown>0.f)o=ringSpike(h,id,k,corner,shown,patch,f,at);
        out.set_vertex(lane*3+corner,o);
        out.set_index(lane*3+corner,uchar(lane*3+corner));
    }
}
fragment half4 ringSolidPixel(RingRaster i [[stage_in]]) { return half4(i.colour,1); }
// With one sample a pixel is covered or it is not, and the picture keeps no alpha.
fragment half4 ringTwigPixel(RingRaster i [[stage_in]],constant Frame& f [[buffer(1)]]) { return half4(i.colour,f.feedback.w<0.f ? i.cover : 1.h); }
fragment half4 ringFadingPixel(RingRaster i [[stage_in]],constant Place& at [[buffer(2)]]) { return half4(i.colour,i.cover*half(at.origin.w)); }

// MARK: Bark

// Colour, slope and height of the bark of each kind, from the pictures of the trees that are climbed.
struct FarSkin { float3 base; float2 slope; float dark; };
inline FarSkin farSkin(uint kind,FarRaster i,bool trunk,constant Frame& f,constant Place& at,texture2d<float> bark,texture2d<float> grain,
                       texture2d<float> plates,texture2d<float> platesForm,texture2d<float> flakes,texture2d<float> flakesForm,
                       texture2d<float> paper,texture2d<float> paperForm,texture2d<float> marks) {
    FarSkin k;
    float2 uv=i.uv, dx=dfdx(uv), dy=dfdy(uv);
    if(kind==0) {
        float4 g=grain.sample(farSoft,uv);
        k.base=bark.sample(farSoft,uv).rgb*mix(float3(.90f,.88f,.86f),float3(1.55f,1.45f,1.34f),at.tone.x);
        k.base*=mix(.28f,1.25f,smoothstep(.34f,.60f,g.z));
        k.slope=(g.xy*2.f-1.f)*2.3f;k.dark=1.f;
        return k;
    }
    // Sixteen metres of trunk hold a whole number of tiles, so that nothing changes in a leap.
    float2 tall=trunk ? float2(1.f,24.f) : float2(1.f,.8f);
    if(kind==2) {
        float4 c=paper.sample(farSoft,uv*tall,gradient2d(dx*tall,dy*tall)), g=paperForm.sample(farSoft,uv*tall,gradient2d(dx*tall,dy*tall));
        k.base=c.rgb*float3(.885f,.840f,.785f);k.slope=(g.xy*2.f-1.f);k.dark=.4f+.6f*g.w;
        float4 m=marks.sample(farSoft,uv,gradient2d(dx,dy));
        if(trunk) {
            // Black where the paper has cracked open, more of it down by the foot.
            float low=exp(-.5f*max(0.f,i.world.y-f.eyeTime.y+f.floor.x));
            float open=smoothstep(-.06f,.06f,m.r*2.f-1.f+.9f*low+.25f*(.6f-g.z));
            k.base*=1.f-.42f*m.g*m.g;
            k.base=mix(k.base,float3(.050f,.043f,.037f)*(.5f+g.z),open);
        } else {
            float young=1.f-smoothstep(.012f,.040f,i.thick+.012f*(m.b-.5f));
            k.base=mix(k.base,float3(.082f,.050f,.038f),young);
        }
        return k;
    }
    float papered=1.f;
    if(trunk) {
        // Grey plates at the foot, orange paper from a few metres on, in tongues.
        float x=uv.x*2.f, up=(i.world.y-f.eyeTime.y+f.floor.x-6.f)/2.4f;
        papered=smoothstep(-.4f,.4f,up+.8f*sin(6.2831853f*x+i.height*.785398f)+.5f*sin(12.566371f*x-i.height*1.570796f));
    }
    k.base=0;k.slope=0;k.dark=0;
    if(papered>0.f) {
        float2 fine=tall*float2(2.f,1.f);
        float4 g=flakesForm.sample(farSoft,uv*fine,gradient2d(dx*fine,dy*fine));
        k.base=flakes.sample(farSoft,uv*fine,gradient2d(dx*fine,dy*fine)).rgb*float3(.80f,.70f,.66f)*papered;
        k.slope=(g.xy*2.f-1.f)*1.2f*papered;k.dark=(.35f+.65f*g.w)*papered;
    }
    if(papered<1.f) {
        float left=1.f-papered;
        float4 g=platesForm.sample(farSoft,uv*tall,gradient2d(dx*tall,dy*tall));
        float3 c=plates.sample(farSoft,uv*tall,gradient2d(dx*tall,dy*tall)).rgb;
        k.base+=mix(c,dot(c,float3(.24f,.65f,.11f))*float3(1.24f,.955f,.80f),.5f)*left;
        k.slope+=(g.xy*2.f-1.f)*1.6f*left;k.dark+=(.25f+.75f*g.w)*left;
    }
    return k;
}
// A simulator has no pictures of the other kinds. See HIGH in Common.h.
#ifdef __APPLE_EMBEDDED_SIMULATOR__
#define FAR_BARK texture3d<float> field [[texture(8)]],texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],texture2d<float> noise [[texture(9)]], \
    texture2d<float> plates [[texture(13)]],texture2d<float> platesForm [[texture(14)]],texture2d<float> flakes [[texture(15)]], \
    texture2d<float> flakesForm [[texture(12)]],texture2d<float> paper [[texture(2)]],texture2d<float> paperForm [[texture(10)]], \
    texture2d<float> marks [[texture(11)]]
#else
#define FAR_BARK texture3d<float> field [[texture(8)]],texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],texture2d<float> noise [[texture(9)]], \
    texture2d<float> plates [[texture(22)]],texture2d<float> platesForm [[texture(23)]],texture2d<float> flakes [[texture(24)]], \
    texture2d<float> flakesForm [[texture(25)]],texture2d<float> paper [[texture(26)]],texture2d<float> paperForm [[texture(27)]], \
    texture2d<float> marks [[texture(28)]]
#endif
#define FAR_BARKS field,bark,grain,noise,plates,platesForm,flakes,flakesForm,paper,paperForm,marks
inline half4 farBark(FarRaster i,constant Frame& f,constant Place& at,texture3d<float> field,texture2d<float> bark,texture2d<float> grain,texture2d<float> noise,
                     texture2d<float> plates,texture2d<float> platesForm,texture2d<float> flakes,texture2d<float> flakesForm,
                     texture2d<float> paper,texture2d<float> paperForm,texture2d<float> marks) {
    float3 p=i.world;
    float3 N=normalize(i.normal);
    // The height comes round with the period of the wood, sixteen metres, so eight of them count as one round here.
    float spots=dot(N,f.light.xyz)<-.5f ? 1.f : farSpots(float2(.4f*dot(N.xz,normalize(float2(f.light.z,-f.light.x)))+7.3f*at.tone.x,i.height*(woodPeriod*.125f)),
                         max(length(dfdx(p)),length(dfdy(p))),f,field);
    float3 T=surfaceU(dfdx(p),dfdy(p),dfdx(i.uv),dfdy(i.uv),float3(N.z,0,-N.x)), B=cross(N,T);
    uint kind=at.part.y>>4&15;
    bool trunk=i.thick>.9f;
    FarSkin k=farSkin(kind,i,trunk,f,at,bark,grain,plates,platesForm,flakes,flakesForm,paper,paperForm,marks);
    N=normalize(N+T*k.slope.x+B*k.slope.y);
    float3 base=k.base;
    // Moss keeps to the damp side and to the lower trunk, and lies on the backs of an oak's limbs.
    float patch=noise.sample(soft,farWander(float3(i.uv.x*4.f,i.height,at.tone.x*40.f))*.021f,level(0)).r;
    float low=exp(-.35f*max(0.f,p.y-f.eyeTime.y+f.floor.x));
    float moss=smoothstep(.42f,.75f,patch*.7f+.35f*low+.25f*dot(N,float3(-.4f,.5f,-.75f))-(kind==0 ? 0.f : .35f));
    base=mix(base,float3(.075f,.105f,.025f)*(.5f+k.dark*.6f),.75f*moss);
    base=mix(base,base*float3(.52f,.5f,.5f),.55f*f.weather.y);
    if(f.bark.y+f.bark.z>0.f) {
        // Snow on the backs of limbs, and driven against the weather side of the trunks.
        float side=smoothstep(-.1f,.9f,-dot(normalize(i.normal),float3(f.blowing.x,0,f.blowing.y)));
        float lies=1.35f*N.y+.40f*side+.9f*side*(patch-.5f)+1.5f*(k.dark-.5f)-1.10f+.72f*f.bark.y;
        base=mix(base,float3(.42f,.45f,.48f),.16f*f.bark.z*(1.f-.8f*f.bark.w)*smoothstep(.50f,.75f,k.dark)*saturate(.5f+N.y));
        base=mix(base,float3(.66f,.69f,.73f),f.bark.y*smoothstep(-.30f,.40f,lies));
    }
    float3 c=base*(float3(i.sun)*(spots*saturate(dot(N,f.light.xyz)))+float3(i.sky)*((.8f+.3f*N.y)*k.dark));
    c=farNight(c,0,f);
    c=c*float(i.air.a)+float3(i.air.rgb);
    return half4(half3(finishLight(c,f.ground.w)),1);
}
fragment half4 farBarkPixel(FarRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],FAR_BARK) {
    return farBark(i,f,at,FAR_BARKS);
}
fragment half4 ringBarkPixel(RingBark i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],FAR_BARK) {
    FarRaster r={i.clip,i.world,i.normal,i.uv,i.above,i.height,i.thick,i.sun,i.sky,i.air};
    return farBark(r,f,places[i.place],FAR_BARKS);
}
// Only for a tree that comes or goes. It is laid over the wood behind it, without its far side.
fragment half4 farFadingPixel(FarRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],FAR_BARK) {
    half4 c=farBark(i,f,at,FAR_BARKS);
    c.a=half(at.origin.w*smoothstep(-.02f,.10f,dot(normalize(i.normal),normalize(f.eyeTime.xyz-i.world))));
    return c;
}
#undef FAR_BARK
#undef FAR_BARKS

// What grows on the floor. Its leaves lie many deep, so all their light is worked out at the corners. A pixel only looks up what
// share of the sun and of the sky is given back, once for a blade lit from this side and once for one
// that the light comes through.
struct SprayRaster {
    float4 clip [[position]];
    float2 uv;
    half3 sun, sky, sunThrough, skyThrough;
    half4 air;
    // How squarely the card is met, and how sharp its edges are drawn.
    half2 edge;
    // Where its picture lies, and 1 where the light comes through it.
    float3 cell [[flat]];
};
struct SprayCorner {
    SprayRaster at;
    float over [[clip_distance]];
};
vertex SprayCorner farSprayVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                  constant Place& at [[buffer(2)]],uint i [[vertex_id]],texture2d<float> noise [[texture(9)]]) {
    Vertex a=v[i];
    SprayCorner corner;
    thread SprayRaster& o=corner.at;
    o={};
    FarPoint q=farPlace(a,i,f,at);
    o.clip=float4(0,0,-1,1);
    corner.over=q.over;
    if(q.over<0.f)return corner;
    // How squarely the whole card is met. On edge its leaves would be drawn out to streaks.
    float3 face;
    face.x=fmod(a.n.w,1024.f)/511.5f-1.f;
    face.z=floor(a.n.w/1024.f)/511.5f-1.f;
    face.y=sqrt(max(0.f,1.f-face.x*face.x-face.z*face.z));
    float turnS=sin(at.spin.x), turnC=cos(at.spin.x);
    face=float3(face.x*turnC+face.z*turnS,face.y,face.z*turnC-face.x*turnS);
    float3 d=q.p-f.eyeTime.xyz;
    float range=length(d), cell=a.uv.w;
    float3 way=d/range;
    float met=dot(face,way);
    if(abs(met)<.24f)return corner;
    float3 own=float3(q.p.x+f.skyShift.x,at.spin.z+a.p.y,q.p.z+f.skyShift.z);
    bool low=at.part.z>0;
    FarLight l=farLight(own,low ? 9.f : at.tone.y-a.p.y,.25f,f,noise);
    float lit=.35f+.75f*abs(dot(q.n,f.light.xyz));
    l.sun*=lit;
    float hue=fract(cell*.37f+noise.sample(soft,farWander(own)*.013f+at.tone.x,level(0)).r*.8f)*.999f;
    if(low) {
        // Ferns and brambles are darker towards their middle, and stay green for longer than the oaks.
        float open=smoothstep(-.1f,.9f,a.p.y);
        l.sun*=open*(cell<18.f ? 1.f : .8f);
        l.sky*=.35f+.75f*open;
        hue*=cell<18.f ? .75f : .35f;
    }
    float turned=at.tone.z*(low ? .35f : 1.f);
    if(!low) {
        // The crowns of the other kinds: dark and blue, light and yellow, and red in autumn.
        const uint kind=at.part.y>>4;
        float3 tint=kind==1u ? float3(.52f,.66f,.86f) : kind==2u ? float3(1.16f,1.12f,.92f) : kind==3u ? mix(float3(.92f,.98f,1.05f),float3(1.12f,.48f,.60f),turned) : float3(1.f);
        l.sun*=tint;l.sky*=tint;
    }
    float glow=1.f+.9f*pow(saturate(dot(way,sunWay(f))),6.f)*f.sun.w*(1.f-f.skylight.w);
    FarLight sun{l.sun,float3(0)}, sky{float3(0),l.sky};
    o.sun=half3(farNight(farLeaf(1.f,0.f,sun,0.f,hue,turned,f),1.f,f)*f.ground.w);
    o.sky=half3(farNight(farLeaf(0.f,1.f,sky,0.f,hue,turned,f),1.f,f)*f.ground.w);
    o.sunThrough=half3(farNight(farLeaf(1.f,0.f,sun,1.f,hue,turned,f),1.f,f)*f.ground.w*glow);
    o.skyThrough=half3(farNight(farLeaf(0.f,1.f,sky,1.f,hue,turned,f),1.f,f)*f.ground.w*glow);
    float4 air=airAt(q.p,f);
    o.air=half4(half3(air.rgb*f.ground.w),half(air.a));
    o.uv=a.uv.xy;
    bool through=met*dot(face,f.light.xyz)>0.f;
    o.cell=float3(fmod(cell,4.f),0.f,through);
    o.edge=half2(half(smoothstep(.24f,.52f,abs(met))),half(clamp(2.1f-.055f*range,1.f,1.6f)));
    float z=dot(d,f.look.xyz);
    o.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    return corner;
}
// finishLight in half precision. The exposure is in the light already.
inline half3 farFinish(half3 c) {
    c=max(mix(half3(dot(c,half3(.25h,.65h,.10h))),c,1.10h),0.h);
    return saturate(c*(2.51h*c+.052h)/(c*(2.50h*c+.62h)+.142h));
}
constexpr sampler spraySampler(filter::linear,mip_filter::linear,address::clamp_to_edge,lod_clamp(0.f,5.f));
fragment half4 farLeafPixel(SprayRaster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            texture2d<half> sprays [[texture(16)]]) {
    bool through=i.cell.z>0.f;
    half4 s=sprays.sample(spraySampler,(i.cell.xy+i.uv)*float2(.25f,1.f),bias(-.6f));
    half leaf=s.b*half(1.f-f.trees.x);
    // As the leaves go, the twigs that held them are left.
    half a=saturate((s.a-.5h)*i.edge.y+.5h)*i.edge.x*half(at.origin.w)*(1.h-leaf);
    // A twig finer than a pixel still takes its share of the light.
    a=max(a,saturate(s.a*2.2h)*i.edge.x*half(at.origin.w)*half(1.f-f.trees.x)*(1.h-s.b));
    if(a<.004h)discard_fragment();
    half sun=s.r*s.r*.6h, sky=s.g*s.g*.6h;
    half3 c=through ? sun*i.sunThrough+sky*i.skyThrough : sun*i.sun+sky*i.sky;
    // Twigs are grey-brown, whether the blades are green or gold.
    c*=mix(mix(half3(1.5h,.80h,2.2h),half3(.60h,1.05h,2.4h),half(at.tone.z)),half3(1),s.b);
    if(f.bark.y+f.bark.z>0.f) {
        half white=half(max(.75f*f.bark.y,.30f*f.bark.z))*smoothstep(.10h,.42h,s.g)*(1.h-s.b);
        c=mix(c,half3((f.skylight.rgb*.48f+f.sun.rgb*.09f)*f.ground.w),white);
    }
    c=c*i.air.a+i.air.rgb;
    return half4(f.laid.w<0.f ? max(c,0.h) : farFinish(c),a);
}

// The wood behind the ring: one long picture on three rounds of trees, each further off and paler,
// with the forest floor in front of them.
vertex Sky farLayersVertex(uint i [[vertex_id]]) {
    float2 p=float2(i==1 ? 3 : -1,i==2 ? 3 : -1);
    return {float4(p,.99998f,1),p};
}
inline float3 floorLook(float2 at,float2 dx,float2 dy,constant Frame& f,float turned,texture2d<float> litter,texture2d<float> noise,
                        texture3d<float> field) {
    // Two lays of the same tile, one turned, so that no pattern shows from high up.
    float2 q=float2(at.x*.809f-at.y*.588f,at.x*.588f+at.y*.809f);
    float broad=noise.sample(soft,at*.0021f+.2f,level(0)).r, mid=noise.sample(soft,at*.0083f+.6f,level(0)).r;
    float other=smoothstep(.42f,.58f,mid);
    float3 c=0;
    if(other<1.f) c+=(1.f-other)*litter.sample(farSoft,at*.25f,gradient2d(dx*.25f,dy*.25f)).rgb;
    if(other>0.f) c+=other*litter.sample(farSoft,q*.183f+.4f,gradient2d(dx*.183f,dy*.183f)).rgb;
    float wild=smoothstep(.40f,.62f,.6f*broad+.4f*mid);
    float lum=dot(c,float3(.3f,.6f,.1f));
    // Last year's leaves are a dull brown in summer. Only fresh ones are orange.
    c=mix(float3(1.34f,.92f,.54f)*lum,c,.15f+.85f*turned);
    c=mix(c,float3(.30f,.46f,.11f)*(lum*1.6f),.62f*wild);
    float patch=smoothstep(.50f,.66f,farDapple(float3(at.x,0,at.y),noise))
        *farSpots(at,max(length(dx),length(dy)),f,field);
    patch=mix(1.f,patch,.45f+.55f*f.trees.x);
    // Bluebells and wood anemones have their weeks while the light still falls to the floor.
    float spring=f.trees.y*(1.f-smoothstep(.55f,1.f,f.trees.x))*(1.f-f.bark.y);
    if(spring>0.f) {
        float sheet=noise.sample(soft,at*.031f+.11f,level(0)).r, tuft=noise.sample(soft,at*.37f+.7f,level(0)).r, star=noise.sample(soft,at*1.7f,level(0)).r;
        c=mix(c,float3(.105f,.185f,.045f)*(.5f+lum),.55f*spring*smoothstep(.35f,.6f,tuft));
        c=mix(c,float3(.150f,.135f,.46f)*(.55f+.9f*tuft),.62f*spring*smoothstep(.47f,.60f,sheet)*smoothstep(.34f,.62f,tuft+.25f*(star-.5f)));
        c=mix(c,float3(.66f,.68f,.64f),.75f*spring*smoothstep(.56f,.44f,sheet)*smoothstep(.72f,.80f,star));
    }
    if(f.bark.y>0.f) {
        // Snow, with what stands up out of the litter still showing through where it is thin.
        float drift=noise.sample(soft,at*.11f+.3f,level(0)).r, stands=smoothstep(.16f,.42f,lum);
        float lies=smoothstep(.0f,.35f,1.25f*f.bark.y-.45f*drift-.35f*stands);
        c=mix(c,float3(.64f,.68f,.72f)*(.80f+.30f*drift),lies);
    }
    return c*(f.sun.rgb*(.03f+.68f*patch)+f.skylight.rgb*.30f);
}
fragment half4 farLayersPixel(Sky i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              texture2d<float> noise [[texture(9)]],texture2d<float> strip [[texture(17)]],
                              texture2d<float> litter [[texture(18)]],texture3d<float> heavens [[texture(4)]],
                              texture3d<float> field [[texture(8)]]) {
    float3 d=normalize(f.look.xyz+i.uv.x*f.rightX.xyz*f.rightX.w+i.uv.y*f.upY.xyz*f.upY.w);
    float pixel=max(length(dfdx(d)),length(dfdy(d)));
    // Steeply up there is only sky.
    float tops=at.spin.x-f.eyeTime.y-at.origin.y;
    float edge=clamp(tops/70.f,-.1f,.62f);
    if(d.y>max(.82f,edge+.28f))return half4(0);
    float2 o=f.eyeTime.xz+at.origin.xz;
    float high=f.eyeTime.y+at.origin.y, flat=max(length(d.xz),.02f);
    float ground=d.y<-.001f ? f.floor.x/-d.y : 1e6f;
    float3 air=airColour(d,46.f,f), close=airColour(d,14.f,f), sum=0, S=sunWay(f);
    // Far haze is lit by the sky that stands behind it, and goes over into it without a seam.
    float4 behind=airGlow(float3(d.x,max(d.y,.035f),d.z),S,skyHour(f.air.x),heavens);
    float3 rim=behind.rgb+f.sun.rgb*(behind.a*ahead(dot(d,S),.62f)*.30f*min(1.f,f.sun.w));
    rim=mix(rim,float3(dot(rim,float3(.3f,.6f,.1f)))*float3(.92f,1.f,1.06f),.8f*f.air.y);
    air=mix(air,rim*.46f,.55f);
    // Soft shafts between the crowns. They all point to the sun, and pass slowly as the eye moves.
    float3 side=normalize(cross(S,float3(0,0,1))), fore=cross(side,S);
    float2 fan=float2(dot(d,side),dot(d,fore));
    float spread=length(fan), clear=f.sun.w*(1.f-f.skylight.w)*(1.f-f.weather.x);
    if(clear>.05f && spread>.2f) {
        float2 ring=fan/spread;
        float ray=noise.sample(soft,ring*.085f+float2(.13f,.57f)+.0021f*o,level(0)).r;
        ray=smoothstep(.46f,.72f,ray)*smoothstep(.2f,.5f,spread)*clear*(1.f-smoothstep(.35f,.8f,d.y))*smoothstep(-.75f,-.1f,d.y);
        air+=f.sun.rgb*float3(.110f,.112f,.066f)*ray;
        close+=f.sun.rgb*float3(.075f,.078f,.042f)*ray;
    }
    float open=1.f;
    float3 mist=0;
    float4 seen=0;
    float3 where=0;
    // How the place on the floor changes is worked out for every pixel, or it would break at the edges.
    // The floor itself is only looked up where no tree hides it.
    float2 lies=o+d.xz*min(ground,400.f), dx=dfdx(lies), dy=dfdy(lies);
    bool floor=ground<1e5f;
    // One look at the patches of sun does for all rounds. They only differ far off.
    float patch=farDapple(float3(o.x,high,o.y)+d*(24.f/flat),noise);
    const float3 radius=float3(23.f,42.f,60.f), repeats=float3(5.f,9.f,12.f);
    float along=dot(o,d.xz/flat), back=saturate(dot(d,S));
    back*=back;
    back*=back;
    // Where the ray meets a round is its own bearing and a little more, by how far it passes the middle.
    float bearingOf=atan2(d.z,d.x), aside=(o.y*d.x-o.x*d.z)/flat;
    // The tree tops are even in the measure of the wood, but for the few metres of their ragged line.
    // High up the round is met at a slant and its leaves would be drawn as lines.
    float slant=1.f-smoothstep(.62f,.82f,d.y);
    for(uint k=0;k<2 && slant>0.f;k++) {
        float R=radius[k], t=(sqrt(max(0.f,along*along+R*R-dot(o,o)))-along)/flat;
        if(ground<t)break;
        float3 p=float3(o.x,high,o.y)+d*t;
        // Above the highest tops there is nothing to look up.
        if(p.y>at.spin.x+9.6f)continue;
        float x=aside/R, turn=(bearingOf+x+.1666667f*x*x*x)*.15915494f;
        float2 uv=float2(turn*repeats[k]+float(k)*.37f,-(p.y+float(k)*5.3f)/16.f);
        if(k==1)uv.x=-uv.x;
        float2 step=float2(pixel*t*repeats[k]/(6.2831853f*R),pixel*t/(16.f*flat));
        float4 s=strip.sample(soft,uv,level(max(0.f,log2(max(step.x*4096.f,step.y*2048.f))-.15f)));
        // Between the trees there is nothing to light.
        if(s.a<.01f)continue;
        // Leaves low down are lost in the low growth, and not cut off along a line. Trunks stand on the ground.
        float foot=p.y-high+f.floor.x;
        // The tops of the trees make an uneven line, ragged with leaves. It closes after a full turn.
        float line=0, stands=1.f;
        if(p.y>at.spin.x-10.f) {
            line=2.4f*sin(turn*31.415927f+float(k)*2.f)+1.6f*sin(turn*75.398224f+1.3f)+1.1f*sin(turn*163.36282f+float(k));
            float end=at.spin.x+line, reach=p.y-6.f*(s.a-.5f);
            stands=1.f-smoothstep(end-3.f,end+1.5f,reach);
        }
        float a=s.a*stands*slant*smoothstep(-.3f,mix(.35f,2.6f,smoothstep(.25f,.6f,s.b)),foot+mix(.3f,1.4f,smoothstep(.25f,.6f,s.b))*(s.r+s.g-.8f));
        // In winter one looks in between the twigs, less so far off, where they lie many deep.
        a*=1.f-s.b*(1.f-f.trees.x)*(k==0 ? .72f : .58f);
        if(a<.01f)continue;
        // Down by the floor it is dark and damp.
        // Without leaves in front the stems would stand there as dark scraps. Twigs veil them.
        float low=mistShare(t,foot,f), haze=mix(hazeShare(t,foot,f),1.f,.60f*(1.f-f.trees.x))*(1.f-low);
        float share=open*a*(1.f-haze-low), damp=1.f-.6f*exp(-.8f*max(0.f,foot));
        mist+=open*a*float3(haze*(k==0 ? float2(.5f,.5f) : float2(0,1)),low);
        seen+=share*float4(s.r*s.r*.6f*damp,s.g*s.g*.6f*damp,s.b,1.f);
        where+=share*float3(min(30.f,max(0.f,at.spin.x+line-p.y)),float(k),uv.x);
        open*=1.f-a;
        if(open<.01f)break;
    }
    if(seen.w>0.f) {
        // All rounds are lit in one go. Three times over it would cost as much as the whole ring.
        float3 way=where/seen.w, got=seen.xyz/seen.w;
        FarLight l=farLit(fract(patch+way.y*.09f),way.x,0.f,f);
        float hue=abs(fract(patch*3.f+way.y*.3f+.5f*way.z)*2.f-1.f);
        float3 c=farLeaf(got.x*(1.f+1.4f*back),got.y,l,.7f,hue,at.tone.z*smoothstep(.25f,.6f,hue+.3f*at.tone.z),f);
        float bare=1.f-f.trees.x;
        c=mix(float3(1.25f,1.f,.78f)*(got.x*l.sun+got.y*l.sky),c,got.z*(1.f-bare));
        // What is left of a far crown is a web of twigs, white after snow.
        c=mix(c,f.skylight.rgb*.46f+f.sun.rgb*.075f,bare*max(.62f*f.bark.y,.28f*f.bark.z)*smoothstep(.05f,.5f,got.y+.3f*got.z));
        sum+=seen.w*farNight(c,got.z,f);
    }
    sum+=mist.x*close+mist.y*air+mist.z*mistColour(f);
    if(open>.01f && floor) {
        // A white floor would end in a line against the mist. It goes over into it.
        float dim=max(f.bark.y,f.falls.z)*smoothstep(22.f,70.f,ground);
        float3 under=farNight(floorLook(lies,dx,dy,f,at.tone.z,litter,noise,field),.3f,f);
        under=mix(under,mix(close,air,smoothstep(10.f,45.f,ground))*mix(1.f,.86f,dim),mix(.8f,1.f,dim)*hazeShare(ground,0.f,f));
        // Far out it takes on the colour of the air behind the last round, or it would end in a line where the wood begins.
        float3 beyond=mix(air*.86f,mistColour(f),mistShare(70.f,f.floor.x,f));
        sum+=open*mix(mix(under,mistColour(f),mistShare(ground,0.f,f)),beyond,smoothstep(24.f,80.f,ground));
        open=0;
    }
    if(open>0.f) {
        // Behind the last round nothing is made out any more. Low down there is only wood and mist.
        float a=1.f-smoothstep(edge-.05f,edge+.28f,d.y);
        sum+=open*a*mix(air*.86f,mistColour(f),mistShare(70.f,f.floor.x+70.f*d.y,f));
        open*=1.f-a;
    }
    float a=1.f-open;
    return half4(half3(finishLight(sum/max(a,.001f),f.ground.w)),half(a*at.origin.w));
}
