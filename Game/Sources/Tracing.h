// Light followed by rays. Wood does not bend much and the squirrel comes to each place on a tree at an hour that
// is known beforehand, so what the sky and the lit wood send there is worked out once, when the tree is made.
// See Tracing.swift.
#pragma once
#include "Common.h"
#include "Bark.h"

// What one corner of the wood gets, in four bytes: open sky, light thrown back by lit bark, light from lit
// leaves, and how much of the sun the limbs a good way off leave it.
inline half4 openLight(uint x) {return half4(half(x&255u),half(x>>8&255u),half(x>>16&255u),half(x>>24))/255.h;}

// No pipeline of the picture traces, so a library for a chip without rays is still whole.
#if __METAL_VERSION__ >= 240 && !defined(CHECK_CULLING) && !defined(CHECK_GRIPS)
#include <metal_raytracing>
using namespace metal::raytracing;

// `count.x` corners in all, `count.y` rays each, `count.z` the first corner, `count.w` where the light is
// written, in words. `sun.w` is how far a ray looks. `grid` thins the trunk out: rows, columns, steps.
struct TraceJob { uint4 count, grid; float4 sun; };
// Where the sun stands when the squirrel is at each whole metre of the tree, from `sun.x` on, `sun.y` of them.
inline float3 sunUpThere(float y,constant TraceJob& job,device const float4* suns) {
    float at=clamp(y-job.sun.x,0.f,job.sun.y-1.001f);
    uint i=uint(at);
    return normalize(mix(suns[i].xyz,suns[i+1].xyz,at-float(i)));
}

// Rays over the half sphere, more of them where they count for more. The same ones for every corner:
// chance would leave blotches, and this only a slow, even error.
inline float3 traceWay(uint i,uint n,float3 N) {
    float u=(float(i)+.5f)/float(n), a=float(i)*2.39996323f;
    float r=sqrt(u), z=sqrt(max(0.f,1.f-u));
    // Axes that do not jump anywhere on a trunk or a limb.
    float3 X=normalize(cross(abs(N.y)<.98f ? float3(0,1,0) : float3(1,0,0),N)), Y=cross(N,X);
    return X*(r*cos(a))+Y*(r*sin(a))+N*z;
}
inline float4 traceAt(float3 p,float3 N,constant TraceJob& job,primitive_acceleration_structure wood,
                      device const Vertex* limbs,device const uint* order,device const float4* suns) {
    intersector<triangle_data> look;
    look.assume_geometry_type(geometry_type::triangle);
    look.force_opacity(forced_opacity::opaque);
    intersector<> shade;
    shade.assume_geometry_type(geometry_type::triangle);
    shade.force_opacity(forced_opacity::opaque);
    shade.accept_any_intersection(true);
    float3 L=sunUpThere(p.y,job,suns), sum=0;
    for(uint i=0;i<job.count.y;i++) {
        ray r;
        r.origin=p;r.direction=traceWay(i,job.count.y,N);
        r.min_distance=0.f;r.max_distance=job.sun.w;
        auto hit=look.intersect(r,wood);
        if(hit.type==intersection_type::none) {sum.x+=1.f;continue;}
        float3 at=p+r.direction*hit.distance;
        float lit;
        if(hit.geometry_id==2) {
            // A leaf keeps out some of the sky, but it lets light through as well.
            sum.x+=.55f;
            lit=.5f;
        } else {
            float3 n;
            if(hit.geometry_id==0) n=normalize(float3(at.x,0,at.z));
            else {
                float3 a=limbs[order[hit.primitive_id*3]].p.xyz, b=limbs[order[hit.primitive_id*3+1]].p.xyz, c=limbs[order[hit.primitive_id*3+2]].p.xyz;
                n=normalize(cross(b-a,c-a)+1e-12f);
                if(dot(n,r.direction)>0.f)n=-n;
            }
            lit=saturate(dot(n,L));
            at+=n*.012f;
        }
        if(lit>0.f) {
            ray s;
            s.origin=at;s.direction=L;s.min_distance=.02f;s.max_distance=job.sun.w;
            if(shade.intersect(s,wood).type!=intersection_type::none)lit=0.f;
        }
        if(hit.geometry_id==2)sum.z+=lit;
        else sum.y+=lit;
    }
    return float4(sum/float(job.count.y),1);
}
inline uint packedLight(float4 v) {
    uint4 b=uint4(round(saturate(v)*255.f));
    return b.x|b.y<<8|b.z<<16|b.w<<24;
}
kernel void traceLimbs(constant TraceJob& job [[buffer(0)]],primitive_acceleration_structure wood [[buffer(1)]],
                       device const Vertex* limbs [[buffer(2)]],device const uint* order [[buffer(3)]],
                       device uint* light [[buffer(4)]],device const float4* suns [[buffer(6)]],uint k [[thread_position_in_grid]]) {
    uint i=job.count.z+k;
    if(i>=job.count.x)return;
    float3 N=normalize(limbs[i].n.xyz+1e-9f);
    light[job.count.w+i]=packedLight(traceAt(limbs[i].p.xyz+N*.004f,N,job,wood,limbs,order,suns));
}
// The trunk is done at every few rows and columns. Its own plates have their shade in the bark already,
// so the rays set out from above them.
kernel void traceTrunk(constant TraceJob& job [[buffer(0)]],primitive_acceleration_structure wood [[buffer(1)]],
                       device const Vertex* limbs [[buffer(2)]],device const uint* order [[buffer(3)]],
                       device float4* some [[buffer(4)]],device const TrunkPoint* places [[buffer(5)]],
                       device const float4* suns [[buffer(6)]],uint k [[thread_position_in_grid]]) {
    uint i=job.count.z+k;
    if(i>=job.count.x)return;
    uint wide=job.grid.y/job.grid.w, row=min(i/wide*job.grid.z,job.grid.x), column=i%wide*job.grid.w;
    float3 p=float3(places[row*(job.grid.y+1)+column].place), N=normalize(float3(p.x,0,p.z)+1e-9f);
    some[i]=traceAt(p+N*.030f,N,job,wood,limbs,order,suns);
}
// How much of the sun the limbs leave each corner of the trunk. It has the soft edge that the width of the
// sun gives, wider the further off the limb. What is nearer than a forearm is left to the sun's map, for
// that is sharper than the corners lie. Leaves are left to the shade of the crown.
kernel void shadeTrunk(constant TraceJob& job [[buffer(0)]],primitive_acceleration_structure limbs [[buffer(1)]],
                       device uint* light [[buffer(4)]],device const TrunkPoint* places [[buffer(5)]],
                       device const float4* suns [[buffer(6)]],uint k [[thread_position_in_grid]]) {
    uint i=job.count.z+k;
    if(i>=job.count.x)return;
    float3 p=float3(places[i].place), N=normalize(float3(p.x,0,p.z)+1e-9f), L=sunUpThere(p.y,job,suns);
    float3 A=normalize(cross(float3(0,1,0),L)), B=cross(L,A);
    float open=1.f;
    if(dot(N,L)>-.1f) {
        intersector<> look;
        look.assume_geometry_type(geometry_type::triangle);
        look.force_opacity(forced_opacity::opaque);
        look.accept_any_intersection(true);
        open=0.f;
        for(uint n=0;n<job.count.y;n++) {
            float d=sqrt((float(n)+.5f)/float(job.count.y))*.011f, a=float(n)*2.39996323f;
            ray s(p+N*.03f,normalize(L+A*(d*cos(a))+B*(d*sin(a))),.45f,30.f);
            open+=look.intersect(s,limbs).type==intersection_type::none ? 1.f : 0.f;
        }
        open/=float(job.count.y);
    }
    light[job.count.w+i]=(light[job.count.w+i]&0x00ffffffu)|uint(round(open*255.f))<<24;
}
kernel void spreadTrunk(constant TraceJob& job [[buffer(0)]],device const float4* some [[buffer(1)]],
                        device uint* light [[buffer(2)]],uint i [[thread_position_in_grid]]) {
    uint row=i/(job.grid.y+1), column=i%(job.grid.y+1)%job.grid.y, wide=job.grid.y/job.grid.w;
    uint last=(job.count.x/wide)-1, a=min(row/job.grid.z,last), b=min(a+1,last);
    uint c=column/job.grid.w, d=(c+1)%wide;
    float v=saturate(float(row)/float(job.grid.z)-float(a)), u=float(column%job.grid.w)/float(job.grid.w);
    light[job.count.w+i]=packedLight(mix(mix(some[a*wide+c],some[a*wide+d],u),mix(some[b*wide+c],some[b*wide+d],u),v));
}

// MARK: Under the animal

// Where the rays count height from: the whole metre below the eye. A tree is up to 190 m tall, and up there
// numbers are coarse beside triangles of a few millimetres. The rays took three times as long.
inline float3 nearby(constant Frame& f) {return float3(0,floor(f.eyeTime.y),0);}
// Its skin as it stands in this picture, three corners to a triangle. `part.x` is 1 or 2 for an arm and 5
// for the body, `part.y` the first index and `part.z` the first corner to write.
kernel void poseSkin(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],
                     constant uint4& part [[buffer(2)]],device const float* radii [[buffer(3)]],
                     device const float4* rig [[buffer(4)]],device const uint* order [[buffer(5)]],
                     device packed_float3* skin [[buffer(6)]],uint k [[thread_position_in_grid]]) {
    Vertex v=vertices[order[part.y+k]];
    float3 p;
    if(part.x==5) {
        SquirrelBone m=squirrelBone(v.uv.x,rig);
        p=squirrelMove(m,v.p.xyz);
        // The coat stands out from the skin, and the brush is nearly all coat.
        bool brush=fmod(floor(v.uv.x),32.f)>=19.f;
        p+=normalize(squirrelTurn(m,v.n.xyz))*(brush ? .007f : .0035f);
    } else {
        Raster o=armPlace(v,f,part.x,radii,rig);
        p=o.world+o.normal.xyz*(v.p.w==2.f ? .0006f : 0.f);
    }
    skin[part.z+k]=p-nearby(f);
}
// Where a point of a map lies on the bark, as the rays count it. `lap` is as in Frame.
struct Under { float3 p, N; };
inline Under underAt(uint2 at,uint2 size,float4 lap,constant Frame& f,device const float* radii) {
    float2 q=(float2(at)+.5f)/float2(size)*2.f-1.f;
    float angle=lap.x+q.x*lap.z, height=lap.y+q.y*lap.w;
    float3 N=float3(sin(angle),0,cos(angle));
    return {N*(surfaceRadius(angle,height,f,radii)+.0005f)+float3(0,height-nearby(f).y,0),N};
}
inline intersector<> anySkin() {
    intersector<> look;
    look.assume_geometry_type(geometry_type::triangle);
    look.force_opacity(forced_opacity::opaque);
    look.accept_any_intersection(true);
    return look;
}
// How much sky the animal leaves the bark. `job.x` is the layer and `job.y` the number of rays of one point.
// Four neighbours share one set of rays, a quarter each, and the picture reads the mean of the four. Which
// quarter a point gets goes by its place on the bark, so nothing moves over the bark with the animal.
kernel void traceSky(constant Frame& f [[buffer(1)]],constant uint4& job [[buffer(2)]],device const float* radii [[buffer(3)]],
                     primitive_acceleration_structure skin [[buffer(4)]],
                     texture2d_array<float,access::write> map [[texture(0)]],uint2 at [[thread_position_in_grid]]) {
    uint2 size=uint2(map.get_width(),map.get_height());
    float4 lap=f.lap[job.x];
    Under u=underAt(at,size,lap,f,radii);
    int2 place=int2(at)+int2(round(lap.xy/(2.f*lap.zw/float2(size))));
    uint mine=uint(place.x&1)+2u*uint(place.y&1);
    intersector<> look=anySkin();
    float open=0.f, all=0.f;
    for(uint i=0;i<job.y;i++) {
        float3 way=traceWay(4*i+mine,4*job.y,u.N);
        // On an upright trunk most light comes from above, so what stands over a place darkens it most. That
        // is why the shade of an animal lies below it, with no sun at all.
        float much=.10f+saturate(.30f+.85f*way.y);
        ray s(u.p,way,0.f,.30f);
        all+=much;
        if(look.intersect(s,skin).type==intersection_type::none)open+=much;
    }
    map.write(float4(open/all),at,job.x);
}
// Some fifty rays are fifty hard outlines of the animal, one beside the other, each with the teeth of the map. On rough
// bark nobody sees them, on snow and on a beech they were a flight of steps. This takes a mean over about
// a centimetre, which is no more than the sky itself would soften.
kernel void calmSky(constant uint4& job [[buffer(2)]],texture2d_array<float,access::write> map [[texture(0)]],
                    texture2d_array<float,access::read> rough [[texture(1)]],uint2 at [[thread_position_in_grid]]) {
    constexpr float share[4]={.383f,.242f,.061f,.006f};
    int2 last=int2(rough.get_width(),rough.get_height())-1;
    float sum=0.f, all=0.f;
    for(int y=-3;y<=3;y++)for(int x=-3;x<=3;x++) {
        float w=share[abs(x)]*share[abs(y)];
        sum+=w*rough.read(uint2(clamp(int2(at)+int2(x,y),int2(0),last)),job.x).r;
        all+=w;
    }
    map.write(float4(sum/all),at,job.x);
}
// The middle of the sun alone, at every other point each way. Where this is the same all round, so is the
// whole disc, and the finer map needs no rays there.
kernel void traceSunFirst(constant Frame& f [[buffer(1)]],constant uint4& job [[buffer(2)]],device const float* radii [[buffer(3)]],
                          primitive_acceleration_structure skin [[buffer(4)]],
                          texture2d_array<float,access::write> map [[texture(0)]],uint2 at [[thread_position_in_grid]]) {
    Under u=underAt(at,uint2(map.get_width(),map.get_height()),f.lap[job.x],f,radii);
    float open=1.f;
    if(dot(u.N,f.light.xyz)>0.f && anySkin().intersect(ray(u.p,f.light.xyz,0.f,.40f),skin).type!=intersection_type::none)open=0.f;
    map.write(float4(open),at,job.x);
}
kernel void traceSun(constant Frame& f [[buffer(1)]],constant uint4& job [[buffer(2)]],device const float* radii [[buffer(3)]],
                     primitive_acceleration_structure skin [[buffer(4)]],
                     texture2d_array<float,access::write> map [[texture(0)]],
                     texture2d_array<float,access::read> first [[texture(1)]],uint2 at [[thread_position_in_grid]]) {
    int2 middle=int2(at/2), last=int2(first.get_width(),first.get_height())-1;
    float sum=0.f;
    for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++)sum+=first.read(uint2(clamp(middle+int2(x,y),int2(0),last)),job.x).r;
    if(sum<.5f || sum>8.5f) {map.write(float4(sum<.5f ? 0.f : 1.f),at,job.x);return;}
    Under u=underAt(at,uint2(map.get_width(),map.get_height()),f.lap[job.x],f,radii);
    float3 L=f.light.xyz;
    if(dot(u.N,L)<=0.f) {map.write(float4(1),at,job.x);return;}
    // The sun is a disc, a little wider here than in the sky for what leaves and air strew round it.
    float3 A=normalize(cross(float3(0,1,0),L)), B=cross(L,A);
    intersector<> look=anySkin();
    float open=0.f;
    for(uint i=0;i<job.y;i++) {
        float d=sqrt((float(i)+.5f)/float(job.y))*.011f, a=float(i)*2.39996323f;
        ray s(u.p,normalize(L+A*(d*cos(a))+B*(d*sin(a))),0.f,.40f);
        open+=look.intersect(s,skin).type==intersection_type::none ? 1.f : 0.f;
    }
    map.write(float4(open/float(job.y)),at,job.x);
}
// How brightly the sun lies on the bark round each place under the body: what the bark hands on to belly
// and flanks. It goes into the first quarter of a layer of its own, at half as many points. No rays.
kernel void warmUnder(constant Frame& f [[buffer(1)]],constant uint4& job [[buffer(2)]],device const float* radii [[buffer(3)]],
                      texture2d_array<float,access::write> map [[texture(0)]],
                      texture2d_array<float> sun [[texture(1)]],texture2d<float> sky [[texture(3)]],
                      texture3d<float> field [[texture(8)]],uint2 at [[thread_position_in_grid]]) {
    uint2 size=uint2(map.get_width(),map.get_height())/2;
    float4 lap=f.lap[2];
    float2 middle=(float2(at)+.5f)/float2(size);
    float sum=0.f;
    for(uint i=0;i<12;i++) {
        // Six centimetres round about, more from close by.
        float d=(float(i)+.5f)/12.f*.060f, a=float(i)*2.39996323f;
        float2 st=middle+float2(d*cos(a)*f.feedback.z,d*sin(a))/(2.f*lap.zw);
        float angle=lap.x+(st.x*2.f-1.f)*lap.z;
        float3 N=float3(sin(angle),0,cos(angle)), p=N*f.feedback.y+float3(0,lap.y+(st.y*2.f-1.f)*lap.w,0);
        sum+=saturate((crownBroad(p,f,sky)*crownField(p,f,field)-.08f)*1.087f)*saturate(dot(N,f.light.xyz))
            *sun.sample(leafSampler,st,2,level(0)).r;
    }
    map.write(float4(sum/12.f),at,3);
}
#endif
