// The squirrel's own arms, seen through its eyes: where they are put and what they are made of.
// ArmsModel.swift bends the bones, Paws.swift grew the skin and the hair.
#pragma once
#include "Fur.h"

inline Raster seenAt(float3 p,float3 n,Vertex v,constant Frame& f) {
    Raster o;
    #if defined(CHECK_CULLING)
    o.collar=max(0.f,-v.n.w);
    #endif
    o.local=p;
    o.world=p;o.parting=0;o.normal=float4(n,v.n.w);o.uv=v.uv;o.kind=floor(v.p.w);o.rim=fract(v.p.w)*4.f;
    float3 delta=p-f.eyeTime.xyz;
    float z=dot(delta,f.look.xyz);
    o.clip=float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    return o;
}

// The rows after the bones of ArmPose in ArmsModel.swift.
constant uint armBones=16, armStir=armBones*3, armSolids=19;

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
    r=max(r,surfaceRadius(angle,p.y,f,radii)-sunk);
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

// Claws, pads and the skin under the coat: kinds 2 to 4.
inline void armSurface(thread Surface& s,Raster i,constant Frame& f,texture2d<float> coat) {
    if(i.kind==3) {
        // Horn: brown and a little clear at the root, all but black along the hook.
        float t=i.uv.w, fine=squirrelNoise(i.local*float3(9000,2500,9000));
        s.base=mix(float3(.060f,.036f,.022f),float3(.016f,.011f,.009f),smoothstep(.02f,.42f,t))*(.75f+.5f*fine);
        s.base=mix(s.base,float3(.085f,.055f,.034f),.5f*smoothstep(.80f,1.f,t));
        s.rough=.36f;
        return;
    }
    if(i.kind==4) {
        float grain=squirrelNoise(i.local*3800.f);
        s.base=mix(float3(.085f,.040f,.030f),float3(.150f,.078f,.060f),grain);
        s.rough=.62f;
        return;
    }
    // Hair below hair: the roots of the coat, in shade.
    float fine=squirrelNoise(i.local*float3(5200.f,900.f,5200.f))*.6f+squirrelNoise(i.local*float3(2100.f,420.f,2100.f))*.4f;
    float3 base=mix(float3(.064f,.038f,.024f),float3(.050f,.030f,.020f),smoothstep(1.9f,3.6f,i.rim));
    base=mix(base,dot(base,float3(.25f,.62f,.13f))*float3(1.15f,1.02f,.72f),.7f*reddening(f));
    s.base=base*(.60f+.80f*fine);
    s.ao*=.62f;
    s.rough=.9f;
}
// Rain gets under the coat last.
inline void armWet(thread Surface& s,thread Wetness& w,Raster i,constant Frame& f,texture2d<float> coat) {
    w.dim=.30f;
    w.gloss=.5f;
    w.shine=.15f;
}

// MARK: Hair

// One lock as it stands in the world: a place on its middle line, `t` from root to tip.
struct ArmLock { float3 p, way, out, root; float long_, own; };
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
    o.p=p;
    return o;
}
// A lock is a ribbon that faces the eye. This is one of its corners; `half_` and `drawn` are half
// its width as it is and with the soft edge, in pixels.
struct ArmCorner { ArmLock lock; float3 p, view; float half_, drawn; };
inline ArmCorner armCorner(Strand s,float t,float side,float wider,float pixels,constant Frame& f,uint object,
                           device const float* radii,device const float4* rig) {
    ArmCorner c;
    c.lock=armLock(s,t,f,object,radii,rig);
    c.view=normalize(f.eyeTime.xyz-c.lock.p);
    float scale=pixels*.5f/(f.upY.w*max(.02f,dot(c.lock.p-f.eyeTime.xyz,f.look.xyz)));
    float width=float(s.width)/65535.f*.0005f*wider*(1.f-.30f*f.weather.y);
    c.half_=width*.5f*scale*mix(.72f,1.f,smoothstep(0.f,.3f,t))*(1.f-.45f*smoothstep(.45f,1.f,t));
    c.drawn=c.half_+.75f;
    float3 p=c.lock.p+normalize(cross(c.lock.way,c.view))*(side*c.drawn/scale);
    if(f.skyShift.w<1.f) {
        uint a=s.bones&31;
        p=armClear(p,a==0 || a==15 ? .12f : a==1 ? .12f*smoothstep(.012f,.040f,-strandSigned(0,s.root[1],0).y*.32f) : 0.f,-.00002f,f,radii);
    }
    c.p=p;
    return c;
}

struct ArmHairRaster {
    float4 clip [[position]];
    half3 colour;
    float across;
    float half_;
    float t;
    float own [[flat]];
    float shown [[flat]];
};
// `at.spin` is the number of steps along a lock, how many to pass over for each one drawn, how much
// wider that makes it, and the height of the picture in pixels. `at.part.z` is how many there are.
vertex ArmHairRaster armHairVertex(device const Strand* strands [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                   constant Place& at [[buffer(2)]],device const float* radii [[buffer(3)]],
                                   device const float4* rig [[buffer(4)]],
                                   texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                   texture3d<float> field [[texture(8)]],
                                   uint i [[vertex_id]],uint instance [[instance_id]]) {
    ArmHairRaster o;
    o.clip=float4(0,0,-1,1);
    o.colour=0;
    o.across=o.half_=o.t=o.own=0;
    o.shown=at.origin.w;
    uint steps=uint(at.spin.x), row=2*(steps+1), number=(instance*64+i/row)*uint(at.spin.y);
    if(number>=at.part.z)return o;
    Strand s=strands[number];
    // Hair on the far side is behind the arm, and most of the upper arm is out of the picture.
    SquirrelBone m=squirrelBone(s.bones&31,(s.bones>>5)&31,float((s.bones>>10)&127)/127.f,rig);
    float3 root=squirrelMove(m,strandSigned(s.root[0],s.root[1],s.root[2])*.32f);
    float3 out=normalize(squirrelTurn(m,squirrelWay(float2(as_type<char2>(s.normal))/127.f)));
    float4 where=squirrelClip(root,f);
    if(where.w<.012f || abs(where.x)>where.w*1.25f || where.y<-where.w*1.3f || dot(out,normalize(f.eyeTime.xyz-root))<-.26f)return o;
    float t=float((i%row)/2)/float(steps), side=(i&1) ? 1.f : -1.f;
    ArmCorner c=armCorner(s,t,side,at.spin.z,at.spin.w,f,at.part.x,radii,rig);
    o.clip=squirrelClip(c.p,f);
    o.across=side*c.drawn;
    o.half_=c.half_;
    o.t=t;
    o.own=c.lock.own;

    float3 N=c.lock.out;
    SquirrelLight l=squirrelLamps(root+N*.003f,N,f,sky,shadows,field);
    float3 near=squirrelColour(float3(float(s.near&255),float((s.near>>8)&255),float((s.near>>16)&255))/255.f);
    float3 far=squirrelColour(float3(float(s.far&255),float((s.far>>8)&255),float((s.far>>16)&255))/255.f);
    float open=float(s.near>>24)/255.f;
    float3 base=mix(near,far,smoothstep(.08f,.62f,t));
    // A low sun or a violet sky must not turn russet into red.
    float grey=dot(base,float3(.25f,.62f,.13f));
    base=mix(float3(grey),base,.86f);
    base=mix(base,grey*float3(1.40f,.98f,.55f),.80f*reddening(f));
    base*=1.f-.36f*f.weather.y;
    FurPlace h={c.lock.way,N,c.view,t,mix(.30f,1.f,smoothstep(0.f,.70f,t))*mix(.55f,1.f,open),open,c.lock.own,saturate(c.lock.long_*160.f)};
    float3 lit=furLight(h,base,c.p,l,f);
    // Water on the coat holds a cold line of sky.
    if(f.weather.y>0.f)lit+=f.skylight.xyz*(f.weather.y*.10f*pow(saturate(1.f-abs(dot(c.lock.way,normalize(c.view+f.upY.xyz)))),6.f)*step(.62f,c.lock.own)*t);
    if(f.skylight.w>0.f) {
        lit*=1.f+.7f*f.skylight.w*f.skylight.w;
        lit=mix(lit,dot(lit,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),.55f*f.skylight.w);
    }
    o.colour=half3(finishLight(lit,f.ground.w));
    return o;
}
fragment half4 armHairPixel(ArmHairRaster i [[stage_in]]) {
    squirrelArrive(i.clip,i.shown);
    // Hairs that part at the root and lean together at the tip, each with an end of its own: three,
    // or five or seven where the lock is so near that three would be blades of grass.
    float cover=0, tone=1;
    int count=i.half_>4.4f ? 7 : i.half_>2.6f ? 5 : 3;
    float pitch=count==7 ? .29f : count==5 ? .40f : .64f, fine=count==7 ? .135f : count==5 ? .185f : .30f;
    for(int k=0;k<count;k++) {
        float own=fract(i.own*(7.13f+3.71f*float(k))+.37f*float(k)), end=.70f+.30f*own;
        float middle=(float(k-count/2)*pitch+(own-.5f)*pitch*.5f)*(1.f-.45f*i.t)+(own-.5f)*.35f*i.t*i.t;
        float left=saturate((end-i.t)/end);
        float thick=fine*sqrt(left)*i.half_;
        float here=saturate(thick+.5f-abs(i.across-middle*i.half_))*saturate(thick*2.f+.25f)*step(.001f,left);
        if(here>cover) {cover=here;tone=.66f+.62f*fract(own*13.7f);}
    }
    if(cover<.12f)discard_fragment();
    return half4(i.colour*half(tone),half(cover));
}

// MARK: Shade on the bark

// The sun's map is too coarse for a finger. Round each hand the bark takes its shade from the solid
// parts of the arm themselves: how much of the sky they hide, and where they stand in the sun.
struct ArmShade { float4 clip [[position]]; float dark; float shown [[flat]]; };
vertex ArmShade armShadeVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float* radii [[buffer(3)]],device const float4* rig [[buffer(4)]],
                               texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                               texture3d<float> field [[texture(8)]],uint i [[vertex_id]]) {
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
