// The squirrel's own arms, seen through its eyes: where they are put and what they are made of.
#pragma once
#include "Common.h"

// Signed displacement across the bark in radians. A rounded boundary
// keeps the elbow from snapping at a tangent to a branch. Reserve
// 18.5 mm for the coat and ease the last 13.5 mm of travel.
inline float archOffset(float angle,float height,float overlap,constant Frame& f) {
    float total=0.f;
    for(uint i=0;i<2;i++){
        float4 b=f.shoulder[i];
        if(b.z<=0.f)continue;
        float x=angle-b.x;
        float y=max(0.f,abs((height-b.y)*b.w)-overlap);
        float reach=1.f-smoothstep(.38f,1.45f,y);
        float edge=b.z*max(0.f,1.f-.42f*y*y);
        float push=edge+.0185f*f.feedback.z-abs(x);
        constexpr float band=.045f;
        float u=saturate((push+band)*(.5f/band));
        total+=reach*(band*u*u+max(0.f,push-band))*clamp(x*5.f,-1.f,1.f);
    }
    return total;
}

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
// `object` is 1 for the left arm and 2 for the right one.
inline Raster armPlace(Vertex v,constant Frame& f,uint object,device const float* radii) {
    float3 p=v.p.xyz;
    float3 n=v.n.xyz;
    float parting=0;
    float4 a=f.paw[object-1];
    // The digits draw in on recovery. Use the same deformation in the
    // shadow pass so the claws and their shadows meet on contact.
    // The metacarpals turn slightly inwards as a group. Leave the
    // elbows alone. The bend stays fixed while the palm carries weight.
    float swivel = smoothstep(-.036f,.001f,p.y);
    float gain = object==1 ? .139173f : -.139173f;
    p.xy=mix(p.xy,p.xy*.990268f+float2(p.y,-p.x)*gain,swivel);
    n.xy=mix(n.xy,n.xy*.990268f+float2(n.y,-n.x)*gain,swivel);
    float curl=saturate(a.w/0.012f);
    float digit=smoothstep(0.006f,0.028f,p.y)*curl;
    p.x*=1.f-.19f*digit;
    p.z+=.0038f*digit + .002f*curl*smoothstep(.002f,.035f,-p.y);
    p.y-=.002f*digit;
    // Guard hairs bend from their roots, which stay put, and claws never
    // move. The air is the gust beside the squirrel and the paw's own
    // reach, which parts the coat towards the elbow.
    if(v.p.w==2.f || v.p.w==5.f) {
        float3 near=float3(sin(f.feedback.x)*.32f,a.y,cos(f.feedback.x)*.32f);
        float3 wind=bearing*gustAt(f.eyeTime.w,near);
        float reach=saturate(a.w/.012f);
        float own=fract(v.uv.z*37.3f);
        float flick=.8f+.2f*sin(f.eyeTime.w*(8.3f+3.1f*own)+own*6.2831853f);
        float3 air=float3(wind.x*cos(a.x)-wind.z*sin(a.x),0,wind.x*sin(a.x)+wind.z*cos(a.x))*flick;
        air.y-=reach;
        float wrist=1.f-.7f*smoothstep(-.012f,.012f,p.y);
        parting=saturate(length(air))*wrist;
        if(v.p.w==5.f) {
            float bend=v.uv.w*v.uv.w;
            // Against bark the outer hairs lie down. They are up again at the
            // top of the swing, a little over 0.1 s after the paw leaves.
            float flat=(1.f-smoothstep(0.f,.012f,a.w))*(1.f-smoothstep(.004f,.018f,p.z));
            float3 move=air*(.0021f*wrist*(.65f+.7f*own))+float3(0,-.0008f,-.0012f)*flat;
            float floor=min(p.z,.00005f);
            p+=move*bend;
            p.z=max(p.z,floor);
        }
    }
    // The loaded paw is anchored to a specific piece of bark. Move the
    // proximal end with the squirrel so it cannot swing through the eye.
    float shoulder=smoothstep(.017f,.137f,-p.y);
    float side=object==1 ? -1.f : 1.f;
    float home=f.feedback.x+side*.145f;
    // The elbow sits 90 mm behind the paw. Shift the upper arm
    // first so the wrist does not have to clear the root by itself.
    bool nearBranch=f.shoulder[0].z+f.shoulder[1].z>0.f;
    if(nearBranch)home+=.52f*archOffset(home+side*.010f*f.feedback.z,a.y-.090f,0.f,f);
    float axis=mix(a.x,home,shoulder);
    float height=p.y+a.y;
    if(nearBranch && p.y<.001f){
        float centre=side*.010f*smoothstep(0.f,.09f,-p.y);
        // Spread any remaining clearance along the whole forearm.
        // Keep the loaded palm, digits and tips fixed on the bark.
        float push=archOffset(axis+centre*f.feedback.z,height,.070f,f);
        axis+=smoothstep(-.001f,.095f,-p.y)*push;
    }
    float angle=axis+p.x*f.feedback.z;
    float3 r=float3(sin(angle),0,cos(angle));
    float3 t=float3(r.z,0,-r.x);
    float radius=mix(a.z,f.feedback.y,shoulder);
    float surface=surfaceRadius(angle,height,f,radii);
    if(p.y>-.037f){
        float follow=smoothstep(-.037f,-.009f,p.y)*(1-.78f*smoothstep(.0025f,.016f,p.z));
        radius=mix(radius,surface,follow);
        // A claw enters the surface by a quarter of a millimetre at full load.
        if(v.p.w==3.f) p.z-=.00025f*(1.f-curl);
    }
    float lift=a.w*(1.f-.45f*saturate(-p.y*9.f));
    float outer=radius+p.z+lift;
    if(p.y<-.010f) {
        // Fur compresses against a high ridge under the wrist.
        float rest=outer-surface-.00009f;
        float u=saturate((.00075f-rest)/.0015f);
        outer+=.00075f*u*u+max(0.f,-rest-.00075f);
    }
    float3 rest=v.p.xyz, facing=n;
    p=r*outer + float3(0,height,0);
    n=t*n.x+float3(0,n.y,0)+r*n.z;
    if(f.skyShift.w>0.f) {
        // In the air the arms belong to the squirrel, not to the bark.
        // Stretch them out ahead, a little apart, with the fingers spread.
        float open=smoothstep(.004f,.03f,rest.y), back=max(0.f,-rest.y);
        float3 q=f.eyeTime.xyz+f.rightX.xyz*(side*(.050f+.55f*back)+rest.x*(1.f+.16f*open))
                +f.look.xyz*(.250f+rest.y*.86f)+f.upY.xyz*(-.085f+rest.z-.62f*back-.008f*open);
        float3 m=f.rightX.xyz*facing.x+f.look.xyz*facing.y+f.upY.xyz*facing.z;
        p=mix(p,q,f.skyShift.w);
        n=normalize(mix(n,m,f.skyShift.w));
    }
    Raster o=seenAt(p,n,v,f);
    o.parting=parting;
    o.rim=v.p.y;
    return o;
}

// Claws, pads and coat: kinds 2 to 5.
inline void armSurface(thread Surface& s,Raster i,constant Frame& f,texture2d<float> coat) {
    if(i.kind==3) {
        s.base=mix(float3(.024,.012,.008),float3(.125,.079,.052),i.uv.w);
        s.rough=.31f;
        return;
    }
    if(i.kind==4) {
        s.base=float3(.130,.052,.024);
        s.rough=.64f;
        return;
    }
    float3 p=i.world, base, N=s.normal;
    float2 uv=i.uv.xy;
    float ao=s.ao;
    float3 hairs=coat.sample(tile,uv).rgb;
    float guardHair=i.kind==5 ? 1.f : 0.f;
    float pale=guardHair*smoothstep(.32f,.98f,i.uv.w);
    // The coat of the squirrel seen whole: russet over a dark root, browner on the digits, with
    // a few pale longer fibres. Use the same coordinates along the shaft and tuft.
    float distal=smoothstep(-.006f,.025f,i.rim);
    float variation=saturate((hairs.r-.46f)*1.35f+.70f*i.uv.z+.18f*hairs.b+.04f+pale*.13f);
    base=mix(float3(.055,.022,.012),float3(.335,.118,.040),variation);
    // Without the warm sun on it, in rain and at dusk, orange must not turn to red.
    float cool=saturate(f.skylight.w+.6f*f.weather.x);
    base=mix(base,dot(base,float3(.35f,.55f,.10f))*float3(1.50f,.84f,.52f),.45f*cool);
    base*=1.f+clamp((hairs.r-.48f)*2.35f,-.6f,.82f);
    float paleBand=.28f*pale+.29f*smoothstep(.66f,.94f,hairs.b);
    base=mix(base,float3(.47,.250,.115),paleBand*(.73f+.4f*variation));
    base=mix(base,base*float3(.80f,1.02f,1.22f)+float3(.010f,.010f,.008f),distal);
    ao=mix(ao,sqrt(ao),.59f);
    float3 axis=normalize(float3(p.z,0,-p.x));
    N=normalize(N+axis*(hairs.y-.5f)*.66f);
    s.rough=.80f;
    s.fuzz=.192f;
    // Where the hairs open, the paler undercoat shows between them, in
    // short furrows that run with the grain.
    float open=smoothstep(.52f,.72f,coat.sample(tile,uv*float2(1.7f,.45f)+.31f).r);
    base=mix(base,float3(.46f,.28f,.15f),.45f*i.parting*open*(1.f-guardHair*i.uv.w));
    s.base=base;
    s.normal=N;
    s.ao=ao;
}
// The coat clumps into darker streaks in the rain, with a bead of light here and there.
inline void armWet(thread Surface& s,thread Wetness& w,Raster i,constant Frame& f,texture2d<float> coat) {
    float wet=f.weather.y;
    float2 uv=i.uv.xy;
    float clump=smoothstep(.44f,.66f,coat.sample(tile,uv*float2(2.6f,.3f)).r);
    w.dim=mix(.44f,.04f,clump);
    w.gloss=.36f;
    s.fuzz*=1.f-.7f*wet;
    float bead=smoothstep(.68f,.8f,coat.sample(tile,uv*3.3f+.17f).r);
    s.glow+=f.skylight.rgb*(.16f*bead*clump*wet);
    w.shine=.25f;
}

#if defined(CHECK_GRIPS)
// Test the actual vertex placement on Metal, independent of raster coverage.
kernel void inspectGrips(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                         device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                         uint2 i [[thread_position_in_grid]]) {
    uint part=i.x/4+1;
    float3 p=armPlace(v[i.x],frames[i.y],part,radii).world;
    result[i.y*8+i.x]=float4(p,frames[i.y].paw[part-1].w);
}

// Follow the centre of the forearm in eight-millimetre steps.
// Use the live placement, including the elbow and the surface.
kernel void inspectForearms(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                             device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                             uint2 i [[thread_position_in_grid]]) {
    uint part=i.x<22?1:2;
    float3 p=armPlace(v[i.x],frames[i.y],part,radii).world;
    result[i.y*44+i.x]=float4(p,1);
}

// Every vertex of both paws, including guard hairs and whiskers. The
// collision ellipse extruded outwards is a conservative check at the
// flared root. It is not a triangle test against the whole curving limb.
kernel void inspectPawVolume(device const Vertex* vertices [[buffer(0)]],
                             constant Frame* poses [[buffer(1)]],
                             device atomic_uint* counts [[buffer(2)]],
                             device const float* radii [[buffer(3)]],
                             constant float4* limbs [[buffer(4)]],
                             constant uint4& batch [[buffer(5)]],
                             device atomic_uint* sections [[buffer(6)]],
                             uint2 i [[thread_position_in_grid]]) {
    constant Frame &pose=poses[i.y];
    Vertex v=vertices[i.x];
    uint part=batch.x, index=batch.y+i.y;
    uint material=uint(v.p.w)-2;
    if(material>3)return;
    device atomic_uint* record=counts+((index*2+part-1)*4+material)*6;
    float3 p=armPlace(v,pose,part,radii).world;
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
    if(v.p.w==3 && v.uv.y==1 && pose.paw[part-1].w==0 && bark>.00024f)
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
#endif
