#pragma once
#include "Clusters.h"
#include "Fur.h"
#include "Singe.h"

// The red squirrel, seen from behind or waiting beside the trunk. Squirrel.swift poses it: three
// rows for each bone. Its skin is a mesh with a picture of hair on it, lit as hair. Over it lies the
// coat, hair by hair, each laid out here from a root, the way to its tip and an arch. It stands in the
// light of the wood, as the bark beside it does.
// Only the sun's pass comes this way; the eye's has a pipeline of its own.
inline Raster squirrelPlace(Vertex v,constant Frame& f,device const float4* rig,uint i) {
    SquirrelBone m=squirrelBone(v.uv.x,rig);
    float3 p=squirrelMove(m,v.p.xyz);
    Raster o;
    #if defined(CHECK_CULLING)
    o.collar=0;
    #endif
    o.local=p;
    o.lean=0.h;
    o.world=p;
    o.normal=float4(normalize(squirrelTurn(m,v.n.xyz)),v.n.w);
    o.uv=v.uv;
    o.kind=v.p.w;
    o.rim=0;
    o.air=half4(0,0,0,1);
    o.broad=1.h;
    o.clip=squirrelClip(p,f);
    return o;
}

// The materials of the bare parts: 20 skin under the coat, 22 eye, 23 nose, 27 claw. The eye's
// measures, in millimetres, are those of SquirrelRig.swift and Tools/SquirrelBake.swift.
constant float squirrelEyeRadius=4.4f;
struct SquirrelRaster {
    float4 clip [[position]];
    float3 world;
    float3 normal;
    float3 rest;
    float3 restNormal;
    float3 colour;
    // For the coat: the tips of its hair, and the way it lies at rest and as the body stands.
    float3 far, restWay, way;
    float open;
    // For an eye: the way to the viewer in head space, and how far the lid is down.
    float4 gaze;
    // Skin of an ear: light comes through it.
    float ear;
    float direct;
    half3 bark;
    float kind [[flat]];
    float shown [[flat]];
    // Burnt: how sooty, how it glows, its embers, and where the skin shows. All 0 without a fire.
    float4 singe;
    float breath;
};

// How far the lids are down, 0 open to 1 shut: a blink every few seconds, now and then two.
inline float squirrelBlink(float t) {
    float phase=fmod(t+3.5f,5.3f);
    float shut=saturate(1.f-abs(phase-.09f)/.085f);
    float again=fmod(t+3.5f,15.9f);
    shut=max(shut,saturate(1.f-abs(again-.34f)/.08f));
    return shut*shut*(3.f-2.f*shut);
}
// Eye space of Tools/SquirrelBake.swift: across, up and out of the opening, for a way in head space.
inline float3 squirrelEye(float3 d,float side) {
    float3 g=normalize(float3(side*.86f,.12f,.50f)), up=normalize(float3(0,1,0)-g*g.y);
    return float3(dot(d,cross(up,g)),dot(d,up),dot(d,g));
}

// The colour of a coat as it is lit. A low sun or a violet sky must not turn russet into red. Rain darkens it.
// `umber` is 1 for what is brown and not russet: a marten, or a nut.
inline float3 squirrelTint(float3 base,constant Frame& f,float umber=0) {
    float grey=dot(base,float3(.25f,.62f,.13f));
    if(umber>0.f)base=mix(float3(grey),base,.72f)*float3(.80f,.80f,.76f);
    base=mix(base,grey*mix(float3(1.44f,.96f,.55f),float3(1.22f,.98f,.70f),umber),.75f*reddening(f));
    // The winter coat is thicker and greyer. It changes as slowly as the snow comes and goes.
    base=mix(base,grey*float3(1.16f,1.f,.86f),.34f*max(f.bark.y,.6f*f.bark.z));
    return base*(1.f-.17f*f.weather.y);
}
// Another squirrel has a coat of its own. Cream and grey stay as they are.
inline float3 squirrelOwn(float3 base,float3 tone) {
    float most=max(base.x,max(base.y,base.z)), least=min(base.x,min(base.y,base.z));
    return base*mix(float3(1),tone,saturate((most-least)/max(most,1e-4f)*2.4f-.55f));
}
// Under the moon colour goes, and what light there is lies on the fur rather than on the bark.
inline float3 squirrelFinish(float3 c,constant Frame& f) {
    c*=mix(1.f,.95f,f.look.w);
    float night=f.skylight.w;
    if(night>0.f)c=mix(c,dot(c,float3(.21f,.72f,.07f))*float3(1.12f,.98f,.80f),.66f*night)*(1.f-.10f*night*night);
    // Full sun must not bleach the coat: what is brightest is held back and keeps its colour.
    constexpr float knee=.24f;
    float grey=dot(c,float3(.21f,.72f,.07f)), over=max(0.f,grey-knee);
    c*=(min(grey,knee)+over/(1.f+1.6f*over))/max(grey,1e-5f);
    return finishLight(c,f.ground.w);
}

// A hair is a solid thing about as wide as a pixel, never blended and never cut out, so that the
// nearest one hides the rest before any of them is worked out. Its edge is smoothed by the samples.
struct StrandRaster {
    float4 clip [[position]];
    half3 colour;
};

// All of a hair that is the same along its whole length. `there` is 0 for one that is not drawn.
struct Hair { float3 root, N, tip, bend, dir; SquirrelLight l; CoatDye dye; float tuft, there, arch, own, wet, facing, open, long_, width, apart, tone, dust, flank; bool lone, brush, drawn; SingeHair singe; };
// Where a hair stands and how it lies, and then the light on it.
inline Hair hairOf(Strand s,float there,float wider,bool mine,bool seen,constant Frame& f,device const float4* rig) {
    Hair h={};
    if(there<=0.f || s.width==0)return h;
    h.there=there;
    uint a=s.bones&31, b=(s.bones>>5)&31;
    bool lone=(s.bones>>29)&1, brush=a>=19;
    SquirrelBone m=squirrelBone(a,b,float((s.bones>>10)&127)/127.f,rig);
    float3 own_=squirrelWay(float2(as_type<char2>(s.normal))/127.f), N=normalize(squirrelTurn(m,own_));
    float3 place=strandSigned(s.root[0],s.root[1],s.root[2])*.32f;
    const Singe fire=singeNow(mine,f);
    const float3 full=place;
    if(fire.on)place=singeSlim(place,brush,fire);
    float3 root=squirrelMove(m,place);
    SkinFold fold=squirrelFold(a,b,float((s.bones>>10)&127)/127.f,place,own_,m);
    root+=N*fold.out;
    N=normalize(N-normalize(float3(m.x.y,m.y.y,m.z.y))*fold.slope);
    SquirrelBone end=squirrelBone(a,b,float((s.bones>>17)&127)/127.f,rig);
    float own=float(s.far>>24)/255.f, wet=lone ? 0.f : f.weather.y;
    float3 rest=strandSigned(s.tip[0],s.tip[1],s.tip[2])*.08f;
    float3 tip=squirrelMove(end,place+rest)+N*fold.out-root;
    // Drawn together the coat stands up, stretched it lies down.
    tip+=N*(fold.slack>0.f ? length(rest)*.20f*fold.slack : dot(tip,N)*.35f*fold.slack);
    float whole=length(rest);
    if(fire.on) {
        // In what follows it is a hair as long as the fire has left it.
        float share=1.f;
        // Most of what looks away is not drawn, and the fire is much to work out.
        if(!lone && dot(N,normalize(f.eyeTime.xyz-root))<(brush ? -.80f : -.30f)){h.there=0.f;return h;}
        h.singe=singeHair(s,singePlace(full,brush),full,m,lone,brush,seen,fire,f,root,N,tip,share);
        if(share*whole<.0002f){h.there=0.f;return h;}
        rest*=share;
    }
    // In winter the tufts of the ears are twice as long.
    if(!lone && (a==5 || a==6))tip*=1.f+.55f*max(f.bark.y,f.bark.z)*smoothstep(.006f,.014f,length(rest));
    float long_=length(rest);
    h.arch=float((s.bones>>24)&31)/31.f*.02f*(1.f-.6f*wet);
    h.facing=dot(N,normalize(f.eyeTime.xyz-root));
    // Rain draws the coat on to the skin.
    tip-=N*(dot(tip,N)*(brush ? .35f : .55f)*wet);
    // Loose ends stir in the air.
    float now=f.eyeTime.w, gust=gustAt(now,root);
    float3 air=float3(.83f,.1f,.56f)*(gust*.16f+.03f*sin(now*2.7f+own*40.f+root.y*60.f));
    float free=saturate(long_*28.f)*(1.f-.6f*wet);
    h.bend=(air*free+f.rightX.xyz*(lone ? .030f*sin(now*9.f+own*6.f)*step(fract((now+.6f)/4.3f),.16f) : 0.f))*long_;
    // The long ones sag.
    h.bend.y-=long_*long_*(1.2f+1.2f*wet);
    h.width=float(s.width)/65535.f*.005f*wider*there;
    if(h.singe.on){h.arch*=h.singe.share*(1.f-.5f*h.singe.lit);h.width*=h.singe.wide;}
    h.root=root;h.N=N;h.tip=tip;h.own=own;h.wet=wet;h.long_=long_;h.lone=lone;h.brush=brush;
    h.dir=normalize(tip);
    h.flank=coatFlank(a,b,float((s.bones>>10)&127)/127.f,own_);
    h.open=float(s.near>>24)/255.f;
    // No two hairs are quite the same, and the last third of most is paler. From afar one stands for a
    // few, so there they come closer to each other.
    h.drawn=false;
    h.apart=lone ? 0.f : mix(1.f,.55f,saturate((wider-1.f)*.8f));h.tone=fract(own*7.31f);
    // Flakes that have caught in the ends of the coat, on whatever looks up.
    h.dust=max(f.falls.y,.35f*f.bark.y)*(1.f-f.bark.w)*smoothstep(.05f,.75f,N.y)*step(.80f-.22f*f.falls.y,fract(own*3.71f+root.y*137.f));
    return h;
}
// Hair on the far side is behind the body. The brush is thin, so there one sees some of it. SquirrelModel.choose has
// sorted out whole clumps; this is a little more careful, for each hair alone.
inline bool hairFaces(Hair h) {return h.lone || h.facing>(h.brush ? -.80f : -.30f);}
// Tufts lean together, and between them one looks down into the coat. 0 in a parting, 1 on a tuft.
inline float coatParting(float wave) {return smoothstep(.02f,.20f,abs(wave-.5f));}
// The colours of a hair and what stands round about it. Only for one that is drawn.
inline void hairDye(thread Hair& h,Strand s,float umber,device const float4* rig) {
    if(h.lone || umber>.5f) {
        // Whiskers and the marten have their colours in the file.
        h.dye={squirrelColour(float3(float(s.near&255),float((s.near>>8)&255),float((s.near>>16)&255))/255.f),
               squirrelColour(float3(float(s.far&255),float((s.far>>8)&255),float((s.far>>16)&255))/255.f),0.f,0.f};
        return;
    }
    float3 rest=strandSigned(s.root[0],s.root[1],s.root[2])*.32f, out=squirrelWay(float2(as_type<char2>(s.normal))/127.f);
    uint a=s.bones&31;
    float wave=coatWave(rest);
    h.dye=coatPattern(rest,out,a,(s.bones>>5)&31,float((s.bones>>10)&127)/127.f,h.own,wave);
    h.drawn=true;
    h.open*=coatShade(rest,out,h.root,h.N,a,rig);
    h.tuft=h.brush ? .55f+.45f*coatParting(wave) : coatParting(wave);
}
inline void hairLight(thread Hair& h,constant Frame& f,texture2d<float> sky,depth2d<float> shadows,texture3d<float> field,texture2d_array<float> under) {
    float3 lit=h.root+h.N*min(.006f,h.long_*.3f);
    h.l=squirrelLamps(squirrelSun(lit,h.N,f,sky,shadows,field),lit,f);
    h.l.bark=squirrelBark(lit,f,under);
}
// The middle of a hair at one of its steps. Both of its edges have the colour of the middle.
struct HairStep { float3 p, across; half3 colour; };
inline HairStep hairStep(Hair h,uint step_,uint steps,constant Frame& f,constant Place& at,device const float4* rig) {
    HairStep o;
    float3 N=h.N, tip=h.tip;
    bool lone=h.lone, brush=h.brush;
    float t=float(step_)/float(steps), long_=h.long_, own=h.own, wet=h.wet;
    float3 p=h.root+tip*t+N*(h.arch*4.f*t*(1.f-t))+h.bend*(t*t);
    float3 T=normalize(tip+N*(h.arch*4.f*(1.f-2.f*t))+h.bend*(2.f*t));
    if(h.singe.on)singeKink(h.singe,t,long_,p,T);
    float3 view=normalize(f.eyeTime.xyz-p);
    // Broadest below the middle, and drawn out to a point.
    float taper=lone ? 1.f-.55f*t : t<=0.f ? .72f : 1.f-.42f*smoothstep(.45f,.80f,t);
    o.p=p;o.across=normalize(cross(T,view))*(.5f*h.width*taper);
    // Where hair points at the eye one looks down on its tips, not in at the roots.
    float high=lone ? t : max(t,(brush ? .55f : .80f)*smoothstep(brush ? .70f : .20f,.90f,dot(h.dir,view)));
    float3 base=squirrelTint(squirrelOwn(coatDye((h.drawn ? coatHair(h.dye,high,mix(.5f,h.tone,h.apart)) : mix(h.dye.root,h.dye.end,lone ? t : smoothstep(brush ? .02f : -.15f,.60f,high))),brush,h.flank,rig),at.tone.xyz),f,at.tone.w);
    base*=1.f+h.apart*(.46f*h.tone-.24f);
    if(!h.drawn)base*=1.f+h.apart*(.06f+.40f*h.tone*h.tone)*smoothstep(.45f,.95f,t);
    base=mix(base,float3(.74f,.78f,.83f),lone ? 0.f : h.dust*smoothstep(.55f,.80f,t));
    // White hair swallows next to nothing, so light goes far down in it and comes back.
    if(h.singe.on)base=singeBase(h.singe,base,t,h.tone);
    // Seen from above, roots lie under other hair. At the outline one looks in between them.
    float laid=smoothstep(.15f,.80f,h.facing);
    float deep=lone ? 1.f : h.drawn ? mix(brush ? .38f : mix(.26f,.48f,laid),1.f,smoothstep(0.f,.85f,high))*mix(mix(.34f,.80f,high),1.f,h.tuft) : mix(brush ? .50f : mix(.50f,.72f,laid),1.f,smoothstep(0.f,.66f,high))*mix(.70f,1.f,h.open);
    deep=mix(deep,1.f,.32f*h.dye.white);
    FurPlace place={T,N,view,t,deep,h.open*.95f,own,saturate(long_*60.f),lone || brush ? 0.f : smoothstep(.90f,.92f,own)*smoothstep(.2f,.6f,t)};
    float3 c=furLight(place,base,p,h.l,f);
    float edge=1.f-saturate(abs(h.facing)), edge_=edge*edge*edge;
    // The side in the lee stands in the light of its own flames, the ends of the hair most.
    if(f.flame.w>0.f)c+=fireLeaf(p,N,base,base*.25f,f)*(.35f+.65f*t);
    // Water on the coat holds a cold line of sky, and the moon an edge.
    if(wet>0.f)c+=f.skylight.xyz*(wet*.055f*edge_*t)+f.skylight.xyz*(wet*.08f*pow(saturate(1.f-abs(dot(T,normalize(view+f.upY.xyz)))),18.f)*step(.62f,own)*t);
    if(f.skylight.w>0.f)c+=float3(.018f,.030f,.050f)*(edge*edge*t*(.25f+1.5f*moonSide(N,f))*f.skylight.w);
    c=squirrelFinish(c,f);
    if(h.singe.on)c+=singeLight(singeGlow(h.singe,t,1.f-saturate(abs(h.facing)),own),f);
    o.colour=half3(c);
    return o;
}
// Two corners at each step and one at the tip.
inline StrandRaster hairCorner(HairStep s,uint corner,uint steps,constant Frame& f) {
    float side=corner==2*steps ? 0.f : (corner&1) ? 1.f : -1.f;
    return {squirrelClip(s.p+s.across*side,f),s.colour};
}
// `at.spin.x` is the number of steps along a hair. From `at.part.y` on, `rig` holds a row for each clump
// of 64 hairs that can be seen: which one it is, how many of its hairs to draw, how much wider that
// makes them and how much of the squirrel is there. The last hair grows in, so that none springs up.
vertex StrandRaster strandVertex(device const Strand* strands [[buffer(0)]],constant Frame& wood [[buffer(1)]],
                                 constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                 texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                 texture3d<float> field [[texture(8)]],texture2d_array<float> under [[texture(HIGH(36))]],
                                 uint i [[vertex_id]],uint instance [[instance_id]]) {
    constant Frame& f=frameOf(at,wood);
    StrandRaster o;
    o.clip=float4(0,0,-1,1);
    o.colour=0;
    uint steps=uint(at.spin.x), row=2*steps+1, k=i/row;
    float4 clump=rig[at.part.y+instance];
    float there=saturate(clump.y-float(k));
    if(there<=0.f)return o;
    Hair h=hairOf(strands[uint(clump.x)*64+k],there,clump.z,at.grow.y>0,true,f,rig);
    if(h.there<=0.f || !hairFaces(h))return o;
    hairDye(h,strands[uint(clump.x)*64+k],at.tone.w,rig);
    hairLight(h,f,sky,shadows,field,under);
    return hairCorner(hairStep(h,i%row/2,steps,f,at,rig),i%row,steps,f);
}

// The same in clusters: a group of the object stage is one clump, and every hair of it is asked for by itself.
inline uint hairPack(uint steps) {return min(32u,250u/(2*steps+1));}
[[object,max_total_threadgroups_per_mesh_grid(8)]]
void strandObject(object_data Sorted& out [[payload]],mesh_grid_properties grid,device const Strand* strands [[buffer(0)]],
                  constant Frame& wood [[buffer(1)]],constant Place* places [[buffer(2)]],device const float4* rig [[buffer(4)]],
                  device const uint2* tasks [[buffer(5)]],uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]] COUNTED) {
    const Task task(tasks[group]);
    constant Place& at=places[task.place];
    threadgroup Marks marks;
    constant Frame& f=frameOf(at,wood);
    clear(marks,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float4 clump=rig[task.first];
    bool seen=false;
    float there=saturate(clump.y-float(lane));
    if(there>0.f) {
        Hair h=hairOf(strands[uint(clump.x)*64+lane],there,clump.z,at.grow.y>0,false,f,rig);
        seen=h.there>0.f && hairFaces(h) && inPicture(h.root,h.long_*2.2f+.005f,f);
    }
    if(seen)mark(marks,0,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(seen)out.list[placeOf(marks,0,lane)]=uchar(lane);
    if(lane==0) {
        uint n=howMany(marks,0), pack=hairPack(uint(at.spin.x));
        out.first=task.first;out.place=ushort(task.place);
        out.count[0]=uchar(n);
        count_triangles(n*(2*uint(at.spin.x)-1));
        grid.set_threadgroups_per_grid(uint3((n+pack-1)/pack,1,1));
    }
}
using StrandMesh=metal::mesh<StrandRaster,void,250,256,topology::triangle>;
[[mesh]] void strandMesh(StrandMesh out,object_data const Sorted& in [[payload]],device const Strand* strands [[buffer(0)]],
                         constant Frame& wood [[buffer(1)]],constant Place* places [[buffer(2)]],device const float4* rig [[buffer(4)]],
                         texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]],
                         texture2d_array<float> under [[texture(HIGH(36))]],uint group [[threadgroup_position_in_grid]],
                         uint lane [[thread_index_in_threadgroup]]) {
    constant Place& at=places[in.place];
    constant Frame& f=frameOf(at,wood);
    uint steps=uint(at.spin.x), row=2*steps+1, faces=2*steps-1, pack=hairPack(steps), first=group*pack, count=min(pack,in.count[0]-first);
    if(lane==0)out.set_primitive_count(count*faces);
    if(lane>=count)return;
    float4 clump=rig[in.first];
    uint k=in.list[first+lane], base=lane*row;
    Hair h=hairOf(strands[uint(clump.x)*64+k],saturate(clump.y-float(k)),clump.z,at.grow.y>0,true,f,rig);
    hairDye(h,strands[uint(clump.x)*64+k],at.tone.w,rig);
    hairLight(h,f,sky,shadows,field,under);
    for(uint k=0;k<=steps;k++) {
        HairStep s=hairStep(h,k,steps,f,at,rig);
        for(uint c=2*k;c<min(2*k+2,row);c++)out.set_vertex(base+c,hairCorner(s,c,steps,f));
    }
    for(uint n=0;n<faces;n++) {
        // As SquirrelModel lays its ribbons.
        uint a=base+(n&~1u), i=(lane*faces+n)*3;
        out.set_index(i,uchar(a));out.set_index(i+1,uchar(n&1 ? a+3 : a+1));
        out.set_index(i+2,uchar(n==faces-1 ? a+2 : n&1 ? a+2 : a+3));
    }
}
fragment half4 strandPixel(StrandRaster i [[stage_in]]) {return half4(i.colour,1);}

constexpr sampler squirrelHair(filter::linear,mip_filter::linear,address::repeat);
// Coat.ktx laid so that its hair runs the way the coat lies here. The picture is turned in steps of a
// sixteenth, and of the two nearest the hair that stands higher is seen, so nothing is smeared.
inline float4 squirrelFibre(texture2d<float> coat,float2 p,float2 way,float2 dx,float2 dy,bool close) {
    constexpr float2 size=1.f/float2(36.f,54.f);
    float turn=atan2(way.x,-way.y)*(16.f/6.28318531f), low=floor(turn);
    // From afar single hairs are too fine to show where one step meets the next.
    if(!close) {
        float a=(low+step(.5f,turn-low))*(6.28318531f/16.f), s=sin(a), c=cos(a);
        float2 along=float2(s,-c), across=float2(c,s);
        return coat.sample(squirrelHair,float2(dot(p,across),dot(p,along))*size,
                           gradient2d(float2(dot(dx,across),dot(dx,along))*size,float2(dot(dy,across),dot(dy,along))*size));
    }
    float4 sum=0;
    float all=0;
    for(int k=0;k<2;k++) {
        // One that hardly counts is not looked up. It has faded out by then, so no line shows.
        float w=saturate((k==0 ? 1.f-(turn-low) : turn-low)*2.f-.5f);
        if(w<=0.f)continue;
        float a=(low+k)*(6.28318531f/16.f), s=sin(a), c=cos(a);
        float2 along=float2(s,-c), across=float2(c,s), shift=float2(.37f,.61f)*(low+k);
        float4 one=coat.sample(squirrelHair,float2(dot(p,across),dot(p,along))*size+shift,
                               gradient2d(float2(dot(dx,across),dot(dx,along))*size,float2(dot(dy,across),dot(dy,along))*size));
        w=w*w*exp(5.f*(one.a+.5f*one.r));
        sum+=one*w;
        all+=w;
    }
    return sum/max(all,1e-4f);
}
// The same on all sides: a picture for each way the skin can face.
inline float4 squirrelCoat(texture2d<float> coat,float3 rest,float3 n,float3 way,bool close) {
    float3 q=rest*1000.f, dx=dfdx(q), dy=dfdy(q), w=n*n;
    // Where the hair runs straight at a picture, that one cannot say which way it lies.
    w*=.03f+1.f-way*way;
    if(!close) {
        if(w.z>=max(w.x,w.y))return squirrelFibre(coat,q.xy,way.xy,dx.xy,dy.xy,false);
        if(w.x>=w.y)return squirrelFibre(coat,q.zy+5.3f,way.zy,dx.zy,dy.zy,false);
        return squirrelFibre(coat,q.xz+3.1f,way.xz,dx.xz,dy.xz,false);
    }
    w*=w;
    w/=w.x+w.y+w.z;
    float4 sum=0;
    float all=0;
    if(w.z>.20f) {float4 one=squirrelFibre(coat,q.xy,way.xy,dx.xy,dy.xy,true);float k=(w.z-.20f)*exp(4.f*one.a);sum+=one*k;all+=k;}
    if(w.x>.20f) {float4 one=squirrelFibre(coat,q.zy+5.3f,way.zy,dx.zy,dy.zy,true);float k=(w.x-.20f)*exp(4.f*one.a);sum+=one*k;all+=k;}
    if(w.y>.20f) {float4 one=squirrelFibre(coat,q.xz+3.1f,way.xz,dx.xz,dy.xz,true);float k=(w.y-.20f)*exp(4.f*one.a);sum+=one*k;all+=k;}
    return sum/max(all,1e-4f);
}

vertex SquirrelRaster squirrelVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& wood [[buffer(1)]],
                                     constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                     texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                      texture3d<float> field [[texture(8)]],texture2d_array<float> under [[texture(HIGH(36))]],
                                      uint i [[vertex_id]]) {
    constant Frame& f=frameOf(at,wood);
    Vertex v=vertices[i];
    SquirrelBone m=squirrelBone(v.uv.x,rig);
    const Singe fire=singeNow(at.grow.y>0,f);
    float3 rest=v.p.xyz, stands=fire.on ? singeSlim(rest,fmod(floor(v.uv.x),32.f)>=19.f,fire) : rest, p=squirrelMove(m,stands), n=normalize(squirrelTurn(m,v.n.xyz));
    SquirrelRaster o;
    if(v.p.w<21.f) {
        float whole=floor(v.uv.x);
        SkinFold fold=squirrelFold(uint(fmod(whole,32.f)),uint(whole/32.f),saturate((v.uv.x-whole)/.9f),rest,v.n.xyz,m);
        p+=n*fold.out;
        n=normalize(n-normalize(float3(m.x.y,m.y.y,m.z.y))*fold.slope);
    } else if(v.p.w==23.f && f.look.w>0.f) {
        // It sniffs, in short bouts.
        float now=f.eyeTime.w, bout=fract((now+.6f)/4.3f);
        p+=f.upY.xyz*(.00022f*sin(now*41.f)*smoothstep(0.f,.03f,bout)*smoothstep(.22f,.16f,bout)*f.look.w);
    }
    o.kind=v.p.w;
    o.shown=at.origin.w;
    o.singe=fire.on ? singeSkinAt(singePlace(rest,fmod(floor(v.uv.x),32.f)>=19.f),fire) : 0.f;
    o.breath=max(o.singe.y,o.singe.z)>0.f ? singeBreath(rest,fire.now,fire.rush) : 0.f;
    o.rest=rest;
    o.restNormal=v.n.xyz;
    o.colour=squirrelColour(v.uv.y);
    o.far=o.restWay=o.way=0;
    o.open=v.n.w;
    if(o.kind<21.f) {
        float q=floor(v.uv.z/4096.f);
        o.restWay=squirrelWay(float2(v.uv.z-q*4096.f,q)/4095.f*2.f-1.f);
        o.way=squirrelTurn(m,o.restWay);
        uint bone=uint(fmod(floor(v.uv.x),32.f));
        float whole=floor(v.uv.x), shared=saturate((v.uv.x-whole)/.9f), flank=coatFlank(bone,uint(whole/32.f),shared,v.n.xyz);
        float3 near=o.colour, far=squirrelColour(v.uv.w);
        // Lids, lips and nostrils are bare, and keep what lies in the file.
        // What looks away is behind the body.
        if(at.tone.w<=.5f && far.x>.046f && dot(n,f.eyeTime.xyz-p)>-.3f*distance(f.eyeTime.xyz,p)) {
            CoatDye dye=coatPattern(rest,v.n.xyz,bone,uint(whole/32.f),shared,.5f,coatWave(rest));
            // It lies below the hair that is drawn one by one, and is as deep and dark as that is there.
            near=dye.root*.8f;far=dye.end*mix(.62f,.80f,dye.white);
            o.open*=coatShade(rest,v.n.xyz,p,n,bone,rig);
        }
        o.colour=squirrelTint(squirrelOwn(coatDye(near,bone>=19,flank,rig),at.tone.xyz),f,at.tone.w);
        o.far=squirrelTint(squirrelOwn(coatDye(far,bone>=19,flank,rig),at.tone.xyz),f,at.tone.w);
    }
    o.gaze=0;
    float bones=floor(v.uv.x), first=fmod(bones,32.f), second=floor(bones/32.f);
    o.ear=(first==5.f || first==6.f) ? 1.f : (second==5.f || second==6.f) ? saturate((v.uv.x-bones)/.9f) : 0.f;
    if(o.kind==22.f) {
        float3 centre=p-n*(squirrelEyeRadius*.001f), g=normalize(f.eyeTime.xyz-centre);
        float3 d=m.x.xyz*g.x+m.y.xyz*g.y+m.z.xyz*g.z;
        o.gaze=float4(normalize(float3(-d.x,d.z,d.y)),squirrelBlink(f.eyeTime.w));
    }
    o.normal=n;
    o.world=p;
    // The corners lie so close together that the sun need not be asked for at every pixel.
    o.direct=dot(n,f.eyeTime.xyz-p)>-.3f*distance(f.eyeTime.xyz,p) ? squirrelSun(p,n,f,sky,shadows,field) : 0.f;
    o.bark=half3(squirrelBark(p,f,under));
    o.clip=squirrelClip(p,f);
    return o;
}

fragment half4 squirrelSkin(SquirrelRaster i [[stage_in]],constant Frame& wood [[buffer(1)]],constant Place& at [[buffer(2)]],
                            texture2d<float> coat [[texture(5)]]) {
    constant Frame& f=frameOf(at,wood);
    squirrelArrive(i.clip,i.shown);
    float3 p=i.world, N=normalize(i.normal), V=normalize(f.eyeTime.xyz-p), L=f.light.xyz, H=normalize(L+V);
    if(i.kind<21.f && dot(N,V)<.2f)N=normalize(N+V*(.25f-dot(N,V)));
    SquirrelLight l=squirrelLamps(i.direct,p,f);
    l.bark=float3(i.bark);
    float kind=i.kind;
    const bool burnt=SINGED && max3(i.singe.x,i.singe.y,i.singe.z)>0.f;
    float3 c;
    if(kind<21.f) {
        float4 hair=squirrelCoat(coat,i.rest,normalize(i.restNormal),i.restWay,f.look.w>0.f);
        float t=max(hair.a,.62f*smoothstep(.20f,.90f,dot(normalize(i.way),V))), tone=mix(clamp(.62f+1.2f*(hair.r-.60f),.30f,1.f),clamp(.66f+.9f*(hair.r-.60f),.42f,1.f),f.look.w), own=hair.b;
        float3 T=normalize(i.way-N*dot(i.way,N)+1e-5f), B=cross(N,T);
        // Its tip stands up a little from the skin; its round side leans the light to left and right.
        T=normalize(T+N*(.10f+.22f*t)+B*((own-.5f)*.16f));
        float3 out=normalize(N+B*((hair.g-.5f)*.8f));
        float3 base=mix(i.colour,i.far,smoothstep(.05f,.62f,t));
        base*=mix(.62f,1.16f,smoothstep(.02f,.45f,own));
        if(burnt)base=singeHide(base,i.singe,i.rest,t,own,tone);
        // The tufts above keep some of the light from it.
        float deep=saturate(1.55f*tone-.06f)*mix(.62f,.92f,smoothstep(0.f,.6f,t));
        FurPlace h={T,out,V,t,deep*mix(.62f,1.f,i.open),i.open*mix(.52f,.88f,tone),own,.40f};
        c=furLight(h,base,p,l,f);
        c*=1.f-.30f*i.ear;
        if(f.flame.w>0.f)c+=fireLeaf(p,N,base,base*(.10f+.8f*i.ear),f)*deep;
        // The ear is thin: against the light the blood in it glows.
        c+=float3(.20f,.066f,.034f)*(l.sun*(.12f*saturate(dot(-N,L)*.6f+.4f)+.30f*pow(saturate(dot(-V,L)),4.f))+l.side*.05f)*(.6f*i.ear*(.6f+.6f*tone));
        c=squirrelFinish(c,f);
        if(burnt)c+=singeLight(singeCoal(i.singe,i.breath,i.rest,t,tone),f);
        return half4(half3(c),1);
    } else if(kind<22.5f) {
        // The eye: one dark bead. What one sees is the wood mirrored in it.
        float side=i.rest.x>0.f ? -1.f : 1.f;
        float3 e=normalize(float3(-i.restNormal.x,i.restNormal.z,i.restNormal.y));
        float3 q=squirrelEye(e,side);
        // Iris and pupil are all but one brown-black.
        float rho=acos(clamp(q.z,-1.f,1.f));
        float iris=smoothstep(.40f,.52f,rho)*(1.f-smoothstep(.74f,.86f,rho));
        float around=atan2(q.y,q.x);
        float3 base=mix(float3(.0030f,.0022f,.0018f),float3(.014f,.0065f,.0035f)*(.6f+.8f*squirrelNoise(float3(around*9.f,rho*6.f,3.f))),iris);
        c=base*(l.sun*saturate(dot(N,L))+squirrelAmbient(N,p,l)*2.f);
        float3 R=reflect(-V,N);
        float fresnel=.035f+.965f*pow(1.f-saturate(dot(N,V)),5.f);
        // Sky through gaps in the leaves above, trees round about, the dark floor below.
        float gaps=squirrelNoise(R*float3(5.f,4.f,5.f)+7.f)*.65f+squirrelNoise(R*13.f)*.35f;
        float3 above=l.sky*mix(float3(.16f,.24f,.10f),float3(2.4f,2.5f,2.5f),smoothstep(.62f,.86f,gaps*.7f+.55f*R.y));
        float3 world=mix(l.ground*.25f,above,smoothstep(-.05f,.45f,R.y));
        c+=world*(fresnel*.55f);
        // The sun itself, small and sharp, and its wider bloom on the wet skin.
        float glint=saturate(dot(R,L));
        c+=f.sun.xyz*(smoothstep(.9955f,.9985f,glint)*1.6f+pow(glint,90.f)*.05f)*(.35f+.65f*saturate(l.sun.x/f.sun.x));
        // One soft catchlight where the wood is open, high on the side of the sky.
        float3 window=normalize(V+f.upY.xyz*.80f-f.rightX.xyz*.38f);
        c+=l.sky*float3(.80f,.92f,1.05f)*(smoothstep(.980f,.997f,dot(N,window))*.50f+smoothstep(.90f,.99f,dot(N,window))*.05f);
        // The bare dark rim, wet where it meets the ball, and the lids in a blink.
        float tip=.20f, x=q.x*cos(tip)-q.y*sin(tip)*side, y=q.x*sin(tip)*side+q.y*cos(tip);
        float egg=length(float2(x/3.85f,y/3.30f))*squirrelEyeRadius;
        float rim=smoothstep(.90f,.985f,egg);
        c=mix(c,float3(.010f,.0065f,.005f)*squirrelAmbient(N,p,l)*2.f,rim*.85f);
        float lid=mix(1.2f,-.30f,i.gaze.w), low=mix(-1.2f,-.34f,i.gaze.w);
        float shut=max(smoothstep(lid-.02f,lid+.02f,y),smoothstep(low+.02f,low-.02f,y))*step(.001f,i.gaze.w);
        if(shut>0.f) {
            float3 hair=mix(float3(.12f,.055f,.026f),float3(.24f,.125f,.066f),squirrelNoise(float3(x*60.f,y*16.f,side)));
            hair*=mix(.18f,1.f,smoothstep(.0f,.10f,min(abs(y-lid),abs(y-low))));
            c=mix(c,hair*(l.sun*saturate(dot(N,L))*.9f+squirrelAmbient(N,p,l)),shut);
        }
    } else if(kind<25.f) {
        // The nose: fine leather, satin rather than wet.
        float3 q=i.rest*4300.f;
        float3 bump=float3(squirrelNoise(q),squirrelNoise(q+11.f),squirrelNoise(q+23.f))-.5f;
        float3 n=normalize(N+bump*.55f);
        float3 base=i.colour*(.80f+.40f*squirrelNoise(i.rest*2100.f));
        c=base*(l.sun*saturate(dot(n,L))+squirrelAmbient(n,p,l))*i.open;
        float shine=pow(saturate(dot(n,H)),26.f), edge=pow(1.f-saturate(dot(n,V)),4.f);
        c+=(l.sun*shine*.035f+squirrelAmbient(reflect(-V,n),p,l)*(.012f+.05f*edge))*i.open;
    } else {
        // Claws: brown horn, paler where light gets through the tip.
        c=i.colour*(l.sun*saturate(dot(N,L)*.8f+.2f)+squirrelAmbient(N,p,l));
        c+=l.sun*pow(saturate(dot(N,H)),70.f)*.45f+squirrelAmbient(reflect(-V,N),p,l)*.045f;
    }
    if(f.skylight.w>0.f)c=moonlit(c,.45f,f);
    c=finishLight(c,f.ground.w);
    if(burnt)c=singeBare(c,kind,i.singe,reflect(-V,N),saturate(dot(N,V)),f);
    return half4(half3(c),1);
}
