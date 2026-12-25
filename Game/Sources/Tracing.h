// Light followed by rays. The sun never moves and wood does not bend much, so what the sky and the lit
// wood send to each place on a tree is worked out once, when the tree is made. See Tracing.swift.
#pragma once
#include "Common.h"

// What one corner of the wood gets, in four bytes: open sky, light thrown back by lit bark, light from lit
// leaves. The last byte is free.
inline half3 openLight(uint x) {return half3(half(x&255u),half(x>>8&255u),half(x>>16&255u))/255.h;}
// Lit bark warms what faces it, lit leaves turn it green. In shares of the sun's light.
constant float3 barkGlow=float3(.150f,.108f,.070f), leafGlow=float3(.060f,.098f,.026f);

// No pipeline of the picture traces, so a library for a chip without rays is still whole.
#if __METAL_VERSION__ >= 240 && !defined(CHECK_CULLING) && !defined(CHECK_GRIPS)
#include <metal_raytracing>
using namespace metal::raytracing;

// `count.x` corners in all, `count.y` rays each, `count.z` the first corner, `count.w` where the light is
// written, in words. `sun.w` is how far a ray looks. `grid` thins the trunk out: rows, columns, steps.
struct TraceJob { uint4 count, grid; float4 sun; };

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
                      device const Vertex* limbs,device const uint* order) {
    intersector<triangle_data> look;
    look.assume_geometry_type(geometry_type::triangle);
    look.force_opacity(forced_opacity::opaque);
    intersector<> shade;
    shade.assume_geometry_type(geometry_type::triangle);
    shade.force_opacity(forced_opacity::opaque);
    shade.accept_any_intersection(true);
    float3 L=job.sun.xyz, sum=0;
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
    return float4(sum/float(job.count.y),0);
}
inline uint packedLight(float4 v) {
    uint4 b=uint4(round(saturate(v)*255.f));
    return b.x|b.y<<8|b.z<<16|b.w<<24;
}
kernel void traceLimbs(constant TraceJob& job [[buffer(0)]],primitive_acceleration_structure wood [[buffer(1)]],
                       device const Vertex* limbs [[buffer(2)]],device const uint* order [[buffer(3)]],
                       device uint* light [[buffer(4)]],uint k [[thread_position_in_grid]]) {
    uint i=job.count.z+k;
    if(i>=job.count.x)return;
    float3 N=normalize(limbs[i].n.xyz+1e-9f);
    light[job.count.w+i]=packedLight(traceAt(limbs[i].p.xyz+N*.004f,N,job,wood,limbs,order));
}
// The trunk is done at every few rows and columns. Its own plates have their shade in the bark already,
// so the rays set out from above them.
kernel void traceTrunk(constant TraceJob& job [[buffer(0)]],primitive_acceleration_structure wood [[buffer(1)]],
                       device const Vertex* limbs [[buffer(2)]],device const uint* order [[buffer(3)]],
                       device float4* some [[buffer(4)]],device const float* places [[buffer(5)]],
                       uint k [[thread_position_in_grid]]) {
    uint i=job.count.z+k;
    if(i>=job.count.x)return;
    uint wide=job.grid.y/job.grid.w, row=min(i/wide*job.grid.z,job.grid.x), column=i%wide*job.grid.w;
    // A corner of the packed trunk takes eight words.
    device const float* at=places+(row*(job.grid.y+1)+column)*8;
    float3 p=float3(at[0],at[1],at[2]), N=normalize(float3(p.x,0,p.z)+1e-9f);
    some[i]=traceAt(p+N*.030f,N,job,wood,limbs,order);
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
        p+=normalize(squirrelTurn(m,v.n.xyz))*(brush ? .004f : .0025f);
    } else {
        Raster o=armPlace(v,f,part.x,radii,rig);
        p=o.world+o.normal.xyz*(v.p.w==2.f ? .0006f : 0.f);
    }
    skin[part.z+k]=p;
}
// A small map of the bark round each hand and under the body: how much sky the animal leaves it, and how
// much of the sun. `job.x` is the layer, `job.y` the number of rays, `job.z` 1 for the sun.
kernel void traceUnder(constant Frame& f [[buffer(1)]],constant uint4& job [[buffer(2)]],device const float* radii [[buffer(3)]],
                       primitive_acceleration_structure skin [[buffer(4)]],
                       texture2d_array<float,access::write> map [[texture(0)]],uint2 at [[thread_position_in_grid]]) {
    float2 q=(float2(at)+.5f)/float2(map.get_width(),map.get_height())*2.f-1.f;
    float4 lap=f.lap[job.x];
    float angle=lap.x+q.x*lap.z, height=lap.y+q.y*lap.w;
    float r=surfaceRadius(angle,height,f,radii);
    float3 N=float3(sin(angle),0,cos(angle)), p=N*(r+.0005f)+float3(0,height,0), L=f.light.xyz;
    intersector<> look;
    look.assume_geometry_type(geometry_type::triangle);
    look.force_opacity(forced_opacity::opaque);
    look.accept_any_intersection(true);
    float open=0.f;
    if(job.z==1) {
        // The sun is a disc, a little wider here than in the sky for what leaves and air strew round it.
        float3 A=normalize(cross(float3(0,1,0),L)), B=cross(L,A);
        if(dot(N,L)<=0.f) {map.write(float4(1),at,job.x);return;}
        for(uint i=0;i<job.y;i++) {
            float u=sqrt((float(i)+.5f)/float(job.y))*.011f, a=float(i)*2.39996323f;
            ray s(p,normalize(L+A*(u*cos(a))+B*(u*sin(a))),0.f,.40f);
            open+=look.intersect(s,skin).type==intersection_type::none ? 1.f : 0.f;
        }
    } else for(uint i=0;i<job.y;i++) {
        ray s(p,traceWay(i,job.y,N),0.f,.22f);
        open+=look.intersect(s,skin).type==intersection_type::none ? 1.f : 0.f;
    }
    map.write(float4(open/float(job.y)),at,job.x);
}
#endif
