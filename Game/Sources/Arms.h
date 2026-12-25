// The squirrel's own arms, seen through its eyes: where they are put and what they are made of.
// ArmsModel.swift bends the bones, Paws.swift grew the skin and the hair.
#pragma once
#include "Fur.h"
#include "Singe.h"

inline Raster seenAt(float3 p,float3 n,Vertex v,constant Frame& f) {
    Raster o;
    #if defined(CHECK_CULLING)
    o.collar=max(0.f,-v.n.w);
    #endif
    o.local=p;o.lean=0.h;
    o.world=p;o.air=half4(0,0,0,1);o.broad=1.h;o.normal=float4(n,v.n.w);o.uv=v.uv;o.kind=floor(v.p.w);o.rim=fract(v.p.w)*4.f;
    float3 delta=p-f.eyeTime.xyz;
    float z=dot(delta,f.look.xyz);
    o.clip=float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    return o;
}

// The rows after the bones of ArmPose in ArmsModel.swift.
constant uint armBones=16, armStir=armBones*3, armSolids=19;
static_assert(armStir+1+armSolids*2==coatRow,"The coat stands behind the rows of an arm");

// Nothing of an arm goes into a branch or into the bark. Around each branch lies the oval that
// the climb itself steers by, drawn outwards. What comes near it eases aside over `band` of its
// size and never crosses. On the bark `sunk` metres may go in, which only claws do.
inline float3 armClear(float3 p,float band,float sunk,constant Frame& f,device const float* radii) {
    float angle=atan2(p.x,p.z), r=length(p.xz);
    for(uint i=0;i<2;i++) {
        float4 b=f.shoulder[i];
        if(b.z<=0.f)continue;
        constexpr float tau=6.28318530718f;
        float x=angle-b.x;
        float2 q=float2((x-tau*round(x/tau))/b.z,(p.y-b.y)*b.w);
        float far=length(q), edge=1.004f+band;
        if(far>=edge)continue;
        q*=(1.004f+(band>0.f ? band*exp((far-edge)/band) : 0.f))/max(far,.05f);
        angle=b.x+q.x*b.z;
        p.y=b.y+q.y/b.w;
    }
    // Over the rim of a broken tree there is no bark to keep out of. The wall draws back there.
    r=max(r,surfaceRadius(angle,p.y,f,radii)-sunk-1.5f*max(0.f,p.y-f.grid.z-f.grid.y/f.grid.w));
    return float3(sin(angle)*r,p.y,cos(angle)*r);
}
// `object` is 1 for the left arm and 2 for the right one.
inline Raster armPlace(Vertex v,constant Frame& f,uint object,device const float* radii,device const float4* rig) {
    SquirrelBone m=squirrelBone(v.uv.x,rig);
    float3 rest=v.p.xyz, p=squirrelMove(m,rest), n=normalize(squirrelTurn(m,v.n.xyz));
    float along=v.uv.y;
    if(f.skyShift.w<1.f) {
        float4 a=f.paw[object-1];
        bool claw=v.p.w==3.f;
        if(claw && f.skyShift.w<=0.f) {
            // The point of a loaded claw is a quarter of a millimetre deep in the wood.
            float surface=surfaceRadius(atan2(p.x,p.z),p.y,f,radii)-.00025f, r=length(p.xz);
            float t=v.uv.w*v.uv.w;
            p.xz*=mix(1.f,surface/r,t*t*(1.f-smoothstep(0.f,.002f,a.w)));
        }
        p=armClear(p,.12f*smoothstep(2.f,1.2f,along),claw ? .00025f : -.00002f,f,radii);
    }
    Raster o=seenAt(p,n,v,f);
    o.local=rest;
    o.rim=along;
    return o;
}

// Soot on what is bare, and the glow of the hair round about in it.
inline void armSoot(thread Surface& s,Raster i,constant Frame& f) {
    const Singe fire=singeNow(true,f);
    if(!fire.on)return;
    float4 burnt=singeSkinAt(singeArm(i.local),fire);
    s.base*=1.f-.55f*burnt.x;
    s.glow+=singeColour(i.kind==3 ? mix(.52f,.12f,i.uv.w) : .50f)*(burnt.y*(.15f+1.05f*singeBreath(i.local,fire.now,fire.rush))*mix(singeDay,singeNight,f.skylight.w)/max(.1f,f.ground.w));
}
// Claws and pads, kinds 3 and 4. The skin with its coat has a pipeline of its own below.
inline void armSurface(thread Surface& s,Raster i,constant Frame& f,texture2d<float> coat) {
    if(i.kind==3) {
        // Horn: brown and a little clear at the root, all but black along the hook.
        float t=i.uv.w, fine=squirrelNoise(i.local*float3(9000,2500,9000));
        s.base=mix(float3(.060f,.036f,.022f),float3(.016f,.011f,.009f),smoothstep(.02f,.42f,t))*(.75f+.5f*fine);
        s.base=mix(s.base,float3(.085f,.055f,.034f),.5f*smoothstep(.80f,1.f,t));
        s.rough=.36f;
        armSoot(s,i,f);
        return;
    }
    if(i.kind==4) {
        float grain=squirrelNoise(i.local*3800.f);
        s.base=mix(float3(.085f,.040f,.030f),float3(.150f,.078f,.060f),grain);
        s.rough=.62f;
        armSoot(s,i,f);
        return;
    }
}
// Rain gets under the coat last.
inline void armWet(thread Surface& s,thread Wetness& w,Raster i,constant Frame& f,texture2d<float> coat) {
    w.dim=.30f;
    w.gloss=.5f;
    w.shine=.15f;
}

// MARK: Hair

// One lock as it stands in the world: a place on its middle line, `t` from root to tip.
struct ArmLock { float3 p, way, out, root; float long_, own; SingeHair singe; };
inline ArmLock armLock(Strand s,float t,constant Frame& f,uint object,device const float* radii,device const float4* rig) {
    ArmLock o;
    uint a=s.bones&31, b=(s.bones>>5)&31;
    SquirrelBone m=squirrelBone(a,b,float((s.bones>>10)&127)/127.f,rig);
    SquirrelBone end=squirrelBone(a,b,float((s.bones>>17)&127)/127.f,rig);
    o.own=float(s.far>>24)/255.f;
    o.out=normalize(squirrelTurn(m,squirrelWay(float2(as_type<char2>(s.normal))/127.f)));
    float3 place=strandSigned(s.root[0],s.root[1],s.root[2])*.32f, rest=strandSigned(s.tip[0],s.tip[1],s.tip[2])*.08f;
    o.root=squirrelMove(m,place);
    float3 tip=squirrelMove(end,place+rest)-o.root;
    o.long_=length(rest);
    float arch=float((s.bones>>24)&31)/31.f*.02f;
    const Singe fire=singeNow(true,f);
    o.singe.on=fire.on;
    if(fire.on) {
        float share=1.f;
        o.singe=singeHair(s,singeArm(place),place,m,false,false,true,fire,f,o.root,o.out,tip,share);
        o.long_*=share;arch*=share;
    }
    // Only long hair is loose enough to follow the arm late and to stir in the wind.
    float loose=smoothstep(.0022f,.0095f,o.long_)*(.65f+.7f*o.own), now=f.eyeTime.w;
    float gust=gustAt(now,o.root);
    float3 push=rig[armStir].xyz+bearing*(gust*(.22f+.10f*sin(now*(8.3f+3.f*o.own)+o.own*40.f+o.root.y*90.f)));
    // Rain weighs the coat down and draws it on to the skin.
    float wet=f.weather.y;
    tip-=o.out*(dot(tip,o.out)*.55f*wet);
    arch*=1.f-.6f*wet;
    float3 bend=push*(loose*o.long_*(1.f-.7f*wet));
    float3 p=o.root+tip*t+o.out*(arch*4.f*t*(1.f-t))+bend*(t*t);
    o.way=normalize(tip+o.out*(arch*4.f*(1.f-2.f*t))+bend*(2.f*t));
    if(fire.on)singeKink(o.singe,t,o.long_,p,o.way);
    o.p=p;
    return o;
}
// A tuft is a strip that faces the eye. This is one of its corners; `drawn` is half its width in
// pixels.
struct ArmCorner { ArmLock lock; float3 p, view; float drawn; };
inline ArmCorner armCorner(Strand s,float t,float side,float wider,float pixels,constant Frame& f,uint object,
                           device const float* radii,device const float4* rig) {
    ArmCorner c;
    c.lock=armLock(s,t,f,object,radii,rig);
    c.view=normalize(f.eyeTime.xyz-c.lock.p);
    float scale=pixels*.5f/(f.upY.w*max(.02f,dot(c.lock.p-f.eyeTime.xyz,f.look.xyz)));
    float width=float(s.width)/65535.f*.0016f*wider*(1.f-.30f*f.weather.y);
    c.drawn=width*.5f*scale;
    float3 p=c.lock.p+normalize(cross(c.lock.way,c.view))*(side*c.drawn/scale);
    if(f.skyShift.w<1.f) {
        uint a=s.bones&31;
        p=armClear(p,a==0 || a==15 ? .12f : a==1 ? .12f*smoothstep(.012f,.040f,-strandSigned(0,s.root[1],0).y*.32f) : 0.f,-.00002f,f,radii);
    }
    c.p=p;
    return c;
}

// MARK: Light and colour, the same for the coat on the skin and the tufts that stand out of it

// squirrelLamps with the sun already worked out at the corner.
inline SquirrelLight armLight(float direct,float3 p,constant Frame& f) {
    SquirrelLight l;
    l.sun=sunlit(f)*(.88f*direct);
    float grey=dot(f.skylight.xyz,float3(.25f,.62f,.13f));
    // So near the eye they lie in the shade of the head. A little more of the sky keeps them off the bark.
    l.sky=mix(float3(grey)*float3(1.05f,1.f,.90f),f.skylight.xyz,.20f+.05f*f.skylight.w)*(1.f+.50f*(1.f-f.skylight.w)+1.1f*f.skylight.w*f.skylight.w);
    l.ground=f.ground.xyz;
    l.side=mix(l.sky*float3(.74f,.70f,.48f)+f.sun.xyz*.03f,l.sky,f.skylight.w);
    l.wood=f.skyShift.w<.5f ? .45f+.55f*smoothstep(-.02f,.075f,length(p.xz)-f.feedback.y) : 1.f;
    return l;
}
// A low sun or a violet sky must not turn russet into red. Rain darkens it.
inline float3 armTint(float3 base,constant Frame& f) {
    float grey=dot(base,float3(.25f,.62f,.13f));
    base=mix(float3(grey),base,.92f)*.86f;
    base=mix(base,grey*float3(1.40f,.98f,.55f),.70f*reddening(f));
    return base*(1.f-.36f*f.weather.y);
}
inline float3 armFinish(float3 lit,constant Frame& f) {
    float grey=dot(lit,float3(.21f,.72f,.07f));
    if(f.skylight.w>0.f)
        lit=mix(lit,grey*float3(1.10f,.97f,.80f),.62f*f.skylight.w)*(1.f+.12f*f.skylight.w*f.skylight.w);
    // Full sun on fur this close must not bleach it: what is brightest is held back and keeps its colour.
    constexpr float knee=.13f;
    float over=max(0.f,grey-knee);
    lit*=(min(grey,knee)+over/(1.f+3.2f*over))/max(grey,1e-5f);
    return finishLight(lit,f.ground.w);
}
// The moon alone gives an arm no shape. What looks up takes more of the night sky than what looks down,
// and the outline catches a cold edge.
inline float3 armNight(float3 lit,float3 N,float3 V,constant Frame& f) {
    float night=f.skylight.w;
    if(night<=0.f)return lit;
    float up=saturate(.5f+.5f*dot(N,normalize(f.upY.xyz-f.look.xyz*.25f))), edge=1.f-saturate(abs(dot(N,V)));
    return lit*mix(1.f,.38f+1.05f*up*up,night)+float3(.010f,.016f,.024f)*(edge*edge*edge*night);
}
// `Paws.dye` in Paws.swift. `inner` is 1 on the pale inner side.
// Soft lighter and darker places, a few millimetres wide, by the place in the resting arm. Coat and tufts
// ask the same, or the tufts would stand out as spots.
inline float armMottle(float3 rest) {
    return .58f+.62f*squirrelNoise(rest*float3(300.f,170.f,300.f)+3.f)+.30f*squirrelNoise(rest*float3(900.f,420.f,900.f)+11.f);
}
struct ArmDye { float3 root, far; };
inline ArmDye armDye(float along,float inner) {
    float hand=smoothstep(1.75f,3.3f,along);
    ArmDye d;
    d.root=mix(float3(66,47,38),float3(48,38,33),hand)/255.f;
    // As the arms of the whole body in coatPattern: red above, darker to the fingers.
    d.far=mix(float3(142,80,52),float3(96,62,45),hand)/255.f;
    d.far=mix(d.far,float3(214,198,172)/255.f,.85f*inner*smoothstep(2.f,.9f,along));
    return d;
}
// The way the hair lies in the resting arm, from the shoulder to the claws. Chart in Paws.swift.
inline float3 armFlow(uint bone,float along,float side) {
    constexpr float3 upper=float3(.551f,.742f,-.382f), fore=float3(-.202f,.949f,-.242f), hand=float3(-.036f,.983f,-.184f);
    constexpr float heading[4]={-.42f,-.12f,.15f,.47f};
    float3 way=mix(mix(upper,fore,smoothstep(.8f,1.2f,along)),hand,smoothstep(1.8f,2.2f,along));
    if(bone>2 && bone<15) {float a=heading[(bone-3)/3];way=float3(sin(a),cos(a),-.12f);}
    return normalize(way*float3(side,1,1));
}

// MARK: The coat on the skin

struct ArmFurRaster {
    float4 clip [[position]];
    float3 world;
    float3 normal;
    float3 way;
    // The arm laid out straight, in millimetres: across, out of its back, along.
    float3 chart;
    half3 root, far;
    // How far the skin faces sideways on the chart, how open the place is, and the sun on it.
    half turned, open, direct;
    float shown [[flat]];
    // Its place at rest and how burnt it is there, see Singe.h.
    float3 rest;
    float4 singe;
    float breath;
};
vertex ArmFurRaster armFurVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& wood [[buffer(1)]],
                                 constant Place& at [[buffer(2)]],device const float* radii [[buffer(3)]],
                                 device const float4* rig [[buffer(4)]],
                                 texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                 texture3d<float> field [[texture(8)]],uint i [[vertex_id]]) {
    // All of the arms and their light is worked out in the straight space of the squirrel.
    constant Frame& f=nearFrame(wood);
    Vertex v=vertices[i];
    Raster r=armPlace(v,f,at.part.x,radii,rig);
    ArmFurRaster o;
    float side=at.part.x==1 ? -1.f : 1.f, along=v.uv.y;
    float packed=floor(v.uv.x);
    uint bone=uint(fmod(packed,32.f));
    o.clip=r.clip;
    o.world=r.world;
    o.normal=r.normal.xyz;
    o.way=squirrelTurn(squirrelBone(v.uv.x,rig),armFlow(bone,along,side));
    float high=floor(v.uv.z/4096.f);
    o.chart=float3(v.uv.z-high*4096.f,high,0)*.0125f-float3(25.6f,25.6f,0);
    o.chart.z=v.uv.w*1.25f;
    // The chart's sideways axis turns with the upper arm.
    float3 beside=normalize(mix(float3(.80f*side,-.60f,0),float3(side,0,0),smoothstep(.8f,1.2f,along)));
    o.turned=half(abs(dot(v.n.xyz,beside)));
    float shade=armMottle(v.p.xyz);
    ArmDye d=armDye(along,smoothstep(-.15f,-.8f,v.n.z));
    o.root=half3(armTint(coatDye(squirrelColour(d.root),0,0,rig)*shade,f));
    o.far=half3(armTint(coatDye(squirrelColour(d.far),0,0,rig)*shade,f));
    o.open=half(v.n.w);
    o.direct=half(underCrown(o.world,f,sky,field)*visibility(o.world+o.normal*.0045f+f.light.xyz*.0035f,f,shadows));
    o.shown=at.origin.w;
    o.rest=v.p.xyz;
    const Singe fire=singeNow(true,f);
    o.singe=fire.on ? singeSkinAt(singeArm(o.rest),fire) : 0.f;
    o.breath=max(o.singe.y,o.singe.z)>0.f ? singeBreath(o.rest,fire.now,fire.rush) : 0.f;
    return o;
}
fragment half4 armFurPixel(ArmFurRaster i [[stage_in]],constant Frame& wood [[buffer(1)]],
                           texture2d<float> coat [[texture(5)]]) {
    constant Frame& f=nearFrame(wood);
    squirrelArrive(i.clip,i.shown);
    float3 N=normalize(i.normal), V=normalize(f.eyeTime.xyz-i.world);
    // One picture for the back of the arm and one for its sides. Where they meet, the hair that lies
    // higher is seen, so that neither is smeared into the other.
    constexpr float2 size=1.f/float2(16.f,24.f);
    float4 a=coat.sample(tile,i.chart.xz*size), b=coat.sample(tile,(i.chart.yz+float2(5.3f,9.1f))*size);
    float w=smoothstep(-.22f,.22f,float(i.turned)-.707f+(b.a+.5f*b.r-a.a-.5f*a.r)*.16f);
    float4 hair=mix(a,b,w);
    float t=hair.a, tone=hair.r, own=hair.b;
    float3 T=normalize(i.way-N*dot(i.way,N)), B=cross(N,T);
    // Its tip stands up a little from the skin; its round side leans the light to left and right.
    T=normalize(T+N*(.10f+.22f*t)+B*((own-.5f)*.16f));
    float3 out=normalize(N+B*((hair.g-.5f)*.9f));
    float3 base=mix(float3(i.root),float3(i.far),smoothstep(.12f,.72f,t));
    // Some hairs are ticked with a pale tip and some are nearly black, as in every wild coat.
    base=mix(base,base*1.7f+float3(.030f,.023f,.015f),smoothstep(.62f,.88f,own)*smoothstep(.40f,.80f,t));
    base*=mix(.66f,1.f,smoothstep(.02f,.22f,own))*(.78f+.44f*fract(own*7.3f));
    const bool burnt=SINGED && max3(i.singe.x,i.singe.y,i.singe.z)>0.f;
    if(burnt)base=singeHide(base,i.singe,i.rest,t,own,tone);
    float wet=f.weather.y;
    SquirrelLight l=armLight(float(i.direct),i.world,f);
    float deep=saturate(1.65f*tone-.08f)*mix(.70f,1.f,smoothstep(0.f,.6f,t));
    FurPlace h={T,out,V,t,deep*mix(.62f,1.f,float(i.open)),float(i.open)*mix(.60f,1.f,tone),own,.45f};
    float3 lit=furLight(h,base,i.world,l,f);
    if(f.flame.w>0.f)lit+=fireLeaf(i.world,N,base,base*.2f,f)*deep;
    if(wet>0.f)lit+=f.skylight.xyz*(wet*.030f*pow(saturate(1.f-abs(dot(T,normalize(V+f.upY.xyz)))),18.f)*t*tone);
    lit=armFinish(armNight(lit,N,V,f),f);
    if(burnt)lit+=singeLight(singeCoal(i.singe,i.breath,i.rest,t,tone),f);
    return half4(half3(lit),1);
}

// MARK: Tufts

struct ArmHairRaster {
    float4 clip [[position]];
    half3 colour, glow;
    float2 uv;
    half t;
    half away;
    float shown [[flat]];
};
// `at.spin` is the number of steps along a tuft, how many to pass over for each one drawn, how much
// wider that makes it, and the height of the picture in pixels. `at.part.z` is how many there are.
vertex ArmHairRaster armHairVertex(device const Strand* strands [[buffer(0)]],constant Frame& wood [[buffer(1)]],
                                   constant Place& at [[buffer(2)]],device const float* radii [[buffer(3)]],
                                   device const float4* rig [[buffer(4)]],
                                   texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                   texture3d<float> field [[texture(8)]],
                                   uint i [[vertex_id]],uint instance [[instance_id]]) {
    constant Frame& f=nearFrame(wood);
    ArmHairRaster o;
    o.clip=float4(0,0,-1,1);
    o.colour=o.glow=0;
    o.uv=0;
    o.t=o.away=0;
    o.shown=at.origin.w;
    uint steps=uint(at.spin.x), row=2*(steps+1), number=(instance*64+i/row)*uint(at.spin.y);
    if(number>=at.part.z)return o;
    Strand s=strands[number];
    // Hair on the far side is behind the arm, and most of the upper arm is out of the picture.
    SquirrelBone m=squirrelBone(s.bones&31,(s.bones>>5)&31,float((s.bones>>10)&127)/127.f,rig);
    float3 root=squirrelMove(m,strandSigned(s.root[0],s.root[1],s.root[2])*.32f);
    float3 out=normalize(squirrelTurn(m,squirrelWay(float2(as_type<char2>(s.normal))/127.f)));
    float4 where=squirrelClip(root,f);
    float facing=dot(out,normalize(f.eyeTime.xyz-root));
    if(where.w<.012f || abs(where.x)>where.w*1.12f || where.y<-where.w*1.12f || facing<-.30f)return o;
    float t=float((i%row)/2)/float(steps), side=(i&1) ? 1.f : -1.f;
    ArmCorner c=armCorner(s,t,side,at.spin.z,at.spin.w,f,at.part.x,radii,rig);
    if(c.lock.singe.on && c.lock.long_<.0002f)return o;
    o.clip=squirrelClip(c.p,f);
    o.uv=float2((floor(c.lock.own*7.99f)+.5f+side*.46f)*.125f,t);
    o.t=half(t);
    // Seen from above a tuft is one with the coat. Seen from the side it is the outline.
    o.away=half(smoothstep(.85f,.35f,facing));

    float3 N=c.lock.out;
    float direct=underCrown(root,f,sky,field)*visibility(root+N*.0045f+f.light.xyz*.0035f,f,shadows);
    SquirrelLight l=armLight(direct,root,f);
    float3 near=squirrelColour(float3(float(s.near&255),float((s.near>>8)&255),float((s.near>>16)&255))/255.f);
    float3 far=squirrelColour(float3(float(s.far&255),float((s.far>>8)&255),float((s.far>>16)&255))/255.f);
    float open=float(s.near>>24)/255.f;
    // It leaves the coat in the coat's own mean colour.
    float3 base=armTint(coatDye(mix(near,far,.55f+.45f*smoothstep(.1f,.7f,t)),0,0,rig),f)*armMottle(strandSigned(s.root[0],s.root[1],s.root[2])*.32f);
    if(c.lock.singe.on) {
        base=singeBase(c.lock.singe,base,t,c.lock.own);
        o.glow=half3(singeLight(singeGlow(c.lock.singe,t,1.f-saturate(abs(facing)),c.lock.own),f));
    }
    FurPlace h={c.lock.way,N,c.view,t,mix(.74f,1.f,smoothstep(.1f,.7f,t))*mix(.62f,1.f,open),open*.85f,c.lock.own,.8f};
    float3 lit=furLight(h,base,c.p,l,f);
    if(f.flame.w>0.f)lit+=fireLeaf(c.p,N,base,base*.3f,f)*(.35f+.65f*t);
    // Water on the coat holds a cold line of sky.
    if(f.weather.y>0.f)lit+=f.skylight.xyz*(f.weather.y*.07f*pow(saturate(1.f-abs(dot(c.lock.way,normalize(c.view+f.upY.xyz)))),18.f)*step(.62f,c.lock.own)*t);
    o.colour=half3(armNight(lit,N,c.view,f));
    return o;
}
fragment half4 armHairPixel(ArmHairRaster i [[stage_in]],constant Frame& f [[buffer(1)]],
                            texture2d<float> locks [[texture(19)]]) {
    squirrelArrive(i.clip,i.shown);
    float4 hair=locks.sample(leafSampler,i.uv);
    // It grows out of the coat without a seam.
    float cover=hair.a*smoothstep(.02f,.42f,float(i.t)+.30f*float(i.away));
    // Coverage goes to the samples of the pixel, not into a blend: what is drawn behind it later still
    // shows between the hairs.
    if(cover<(f.feedback.w<0.f ? .10f : .5f))discard_fragment();
    float3 c=float3(i.colour)*(.14f+1.62f*hair.r)*(.72f+.50f*fract(hair.b*7.3f)+.35f*smoothstep(.75f,.95f,hair.b));
    // With one sample there is nothing to share out, and the picture must stay solid.
    return half4(half3(armFinish(c,f))+i.glow*half(.30f+2.3f*hair.r*hair.r),f.feedback.w<0.f ? half(cover) : 1.h);
}

// MARK: Shade on the bark

// The sun's map is too coarse for a finger. Round each hand the bark takes its shade from the solid
// parts of the arm themselves: how much of the sky they hide, and where they stand in the sun.
struct ArmShade { float4 clip [[position]]; float dark; float shown [[flat]]; };
vertex ArmShade armShadeVertex(constant Frame& wood [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float* radii [[buffer(3)]],device const float4* rig [[buffer(4)]],
                               texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                               texture3d<float> field [[texture(8)]],uint i [[vertex_id]]) {
    constant Frame& f=nearFrame(wood);
    ArmShade o;
    uint wide=uint(at.spin.x), high=uint(at.spin.y);
    float u=float(i%wide)/float(wide-1)*2.f-1.f, v=float(i/wide)/float(high-1);
    float4 a=f.paw[at.part.x-1];
    // Closest together where the fingers are.
    float y=.042f-.060f*v-.050f*v*v*v;
    float angle=a.x+u*(.034f+.006f*v)/a.z, height=a.y+y;
    float r=surfaceRadius(angle,height,f,radii);
    float3 N=float3(sin(angle),0,cos(angle)), p=N*r+float3(0,height,0), L=f.light.xyz;
    float open=1.f, lit=1.f;
    device const float4* solid=rig+armStir+1;
    for(uint k=0;k<armSolids;k++) {
        float4 one=solid[k*2], two=solid[k*2+1];
        float3 line=two.xyz-one.xyz, to=p-one.xyz;
        float ll=max(1e-9f,dot(line,line)), s=saturate(dot(to,line)/ll);
        float3 gap=one.xyz+line*s-p;
        float d=length(gap), rad=mix(one.w,two.w,s), near=saturate(rad/max(d,rad*.8f));
        open*=1.f-.62f*near*sqrt(near)*saturate(dot(gap,N)/max(d,1e-5f)+.25f);
        // Where the way to the sun passes closest to this part.
        float lb=dot(L,line), lt=dot(L,to), den=max(1e-9f,ll-lb*lb);
        s=saturate((dot(to,line)-lb*lt)/den);
        float3 q=one.xyz+line*s-p;
        float up=max(0.f,dot(q,L));
        float miss=length(q-L*up)-mix(one.w,two.w,s), soft_=.00035f+.035f*up;
        lit*=smoothstep(-soft_,soft_,miss);
    }
    float3 lift=N*.0013f;
    float direct=underCrown(p,f,sky,field)*visibility(p+lift,f,shadows);
    float sun=dot(f.sun.xyz,float3(.3f,.6f,.1f))*direct*saturate(dot(N,L)+.12f), soft_=dot(f.skylight.xyz,float3(.3f,.6f,.1f))*.75f+.01f;
    float edge=smoothstep(1.f,.80f,abs(u))*smoothstep(0.f,.06f,v)*smoothstep(1.f,.80f,v);
    o.dark=(1.f-(soft_*mix(.12f,1.f,open)+sun*lit*mix(.6f,1.f,open))/(soft_+sun))*edge*(1.f-f.skyShift.w);
    o.shown=at.origin.w;
    o.clip=squirrelClip(p,f);
    // A little nearer than the bark it lies on, without moving in the picture.
    o.clip.z-=.00012f;
    return o;
}
fragment half4 armShadePixel(ArmShade i [[stage_in]]) {
    squirrelArrive(i.clip,i.shown);
    if(i.dark<.012f)discard_fragment();
    return half4(half3(.008h,.006h,.004h),half(min(.94f,i.dark)));
}

#if defined(CHECK_GRIPS)
constant uint armRows=armStir+1+armSolids*2;
// Test the actual vertex placement on Metal, independent of raster coverage. `rigs` holds the rows
// of ArmPose for the left arm of the first pose, then its right arm, then the next pose.
kernel void inspectGrips(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                         device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                         device const float4* rigs [[buffer(4)]],
                         uint2 i [[thread_position_in_grid]]) {
    uint part=i.x/4+1;
    float3 p=armPlace(v[i.x],frames[i.y],part,radii,rigs+(i.y*2+part-1)*armRows).world;
    result[i.y*8+i.x]=float4(p,frames[i.y].paw[part-1].w);
}

// Follow the middle of the arm from the shoulder to the knuckles, with the live placement.
kernel void inspectForearms(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                             device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                             device const float4* rigs [[buffer(4)]],
                             uint2 i [[thread_position_in_grid]]) {
    uint part=i.x<22?1:2;
    float3 p=armPlace(v[i.x],frames[i.y],part,radii,rigs+(i.y*2+part-1)*armRows).world;
    result[i.y*44+i.x]=float4(p,1);
}

// The collision ellipse extruded outwards is a conservative check at the flared root. It is not a
// triangle test against the whole curving limb.
inline void armRecord(float3 p,uint part,uint material,uint index,bool seated,constant Frame& pose,
                      device atomic_uint* counts,device const float* radii,constant float4* limbs,uint4 batch,
                      device atomic_uint* sections) {
    device atomic_uint* record=counts+((index*2+part-1)*4+material)*6;
    // Per 8 mm slice, compare the rightmost left-arm point with
    // the leftmost right-arm point. Ignore neither hair nor claws.
    uint h=uint(clamp(floor((p.y-pose.eyeTime.y)*125.f)+32.f,0.f,63.f));
    float x=dot(p,pose.rightX.xyz)*(part==1?1.f:-1.f);
    uint row=(index*2+part-1)*66;
    atomic_fetch_max_explicit(sections+row+h,uint(round((.5f+x)*1e6f)),memory_order_relaxed);
    atomic_fetch_max_explicit(sections+row+64,uint(round((1.f-distance(p,pose.eyeTime.xyz))*1e6f)),memory_order_relaxed);
    float angle=atan2(p.x,p.z);
    float bark=surfaceRadius(angle,p.y,pose,radii)-length(p.xz);
    if(bark>.00001f){
        atomic_fetch_add_explicit(record,1u,memory_order_relaxed);
        atomic_fetch_max_explicit(record+1,uint(round(bark*1e6f)),memory_order_relaxed);
        if(bark>.0005f)atomic_fetch_add_explicit(record+4,1u,memory_order_relaxed);
    }
    if(seated && pose.paw[part-1].w==0 && bark>.00024f)
        atomic_fetch_add_explicit(record+5,1u,memory_order_relaxed);
    if(index<batch.w)return; // free rotations deliberately ignore branches
    constexpr float tau=6.28318530718f;
    for(uint k=0;k<batch.z;k++){
        float4 b=limbs[k];
        float y=(p.y-b.y)/b.w;
        if(abs(y)>=1.10f)continue;
        float a=angle-b.x;
        float x=(a-tau*round(a/tau))/b.z;
        float overlap=1.f-length(float2(x,y));
        float distance=overlap*min(b.w,b.z/pose.feedback.z);
        // For an ellipse, the radial gap times the smaller axis
        // bounds the Euclidean clearance on the unrolled trunk below.
        if(distance>-.005f)
            atomic_fetch_max_explicit(sections+row+65,uint(round((.005f+distance)*1e6f)),memory_order_relaxed);
        if(overlap>0) {
            atomic_fetch_add_explicit(record+2,1u,memory_order_relaxed);
            atomic_fetch_max_explicit(record+3,uint(round(1e6f*distance)),memory_order_relaxed);
        }
    }
}
// Every vertex of both arms: skin, claws and pads.
kernel void inspectPawVolume(device const Vertex* vertices [[buffer(0)]],
                             constant Frame* poses [[buffer(1)]],
                             device atomic_uint* counts [[buffer(2)]],
                             device const float* radii [[buffer(3)]],
                             constant float4* limbs [[buffer(4)]],
                             constant uint4& batch [[buffer(5)]],
                             device atomic_uint* sections [[buffer(6)]],
                             device const float4* rigs [[buffer(7)]],
                             uint2 i [[thread_position_in_grid]]) {
    Vertex v=vertices[i.x];
    uint material=uint(v.p.w)-2;
    if(material>3)return;
    float3 p=armPlace(v,poses[i.y],batch.x,radii,rigs+(i.y*2+batch.x-1)*armRows).world;
    armRecord(p,batch.x,material,batch.y+i.y,v.p.w==3 && v.uv.w==1,poses[i.y],counts,radii,limbs,batch,sections);
}
// The coat as it is drawn at the phone's size: both edges of a lock, half way along it and at its
// tip. Each pose takes every fifth lock, and the next pose the ones beside them.
kernel void inspectCoat(device const Strand* strands [[buffer(0)]],
                        constant Frame* poses [[buffer(1)]],
                        device atomic_uint* counts [[buffer(2)]],
                        device const float* radii [[buffer(3)]],
                        constant float4* limbs [[buffer(4)]],
                        constant uint4& batch [[buffer(5)]],
                        device atomic_uint* sections [[buffer(6)]],
                        device const float4* rigs [[buffer(7)]],
                        uint2 i [[thread_position_in_grid]]) {
    Strand s=strands[i.x*5+(batch.y+i.y)%5];
    for(uint k=0;k<4;k++) {
        ArmCorner c=armCorner(s,k<2 ? .5f : 1.f,(k&1) ? 1.f : -1.f,1.f,2622.f,poses[i.y],batch.x,radii,rigs+(i.y*2+batch.x-1)*armRows);
        armRecord(c.p,batch.x,3,batch.y+i.y,false,poses[i.y],counts,radii,limbs,batch,sections);
    }
}
#endif
