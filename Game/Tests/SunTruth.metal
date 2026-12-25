// The shade of the crown followed with many rays, to hold the layers of Dapple.h against. See SunTruth.swift.
// All shaders of the game come with it, so this is the whole library.
#include "../Sources/Forest.metal"

// Every leaf and shoot as six triangles, bent and blown as in the shadow of the picture.
kernel void truthLeaves(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],device const float4* weights [[buffer(4)]],
                        device packed_float3* out [[buffer(5)]],uint k [[thread_position_in_grid]]) {
    constexpr uint rows[4]={0,5,11,17}, order[6]={0,1,2,2,1,3};
    uint id=k/18, c=order[k%6], row=rows[(k%18)/6+c/2];
    float hand=c&1 ? 1.f : -1.f, t=float(row)/17.f;
    Leaf l=openLeaf(v,id);
    float4 weight=weights[id];
    float3 foot=l.anchor+bendOak(weight,f.breeze), p;
    float far=length(f.eyeTime.xyz-foot), stays=leafStays(l.slot,far);
    if(l.cell>=48) {
        float up=1.f-t, bow=.3f*l.droop;
        float3 way=normalize(turned(l.turn,float3(0,1,2.f*bow*up)));
        p=foot+turned(l.turn,float3(0,up*l.length,bow*up*up*l.length))+normalize(cross(way,f.light.xyz))*(hand*.0031f*mix(l.ripple,l.fold,up));
    } else {
        l.length*=max(1e-3f,stays*leafGain(far));
        device const float4* shape=reinterpret_cast<device const float4*>(v)+l.cell*6;
        float4 head=shape[0], pair=(reinterpret_cast<device const float4*>(v)+288+l.cell*9)[row/2];
        float u=row&1 ? (hand<0 ? pair.z : pair.w) : (hand<0 ? pair.x : pair.y), along=min(t*4.f,3.999f);
        uint j=uint(along);
        float rib=mix(shape[1+j].y,shape[2+j].y,along-float(j));
        p=bent(l,head,shape[5].y,u,mix(head.x,head.y,t),rib,u<rib ? rib-head.z : head.w-rib,0.f,1.f,foot,weight,f).p;
    }
    out[k]=p;
}
kernel void truthWood(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],device const float4* weights [[buffer(4)]],
                      device packed_float3* out [[buffer(5)]],uint k [[thread_position_in_grid]]) {
    out[k]=v[k].p.xyz+bendOak(weights[k],f.breeze);
}
// A sheet round the sunny side of the bark: x what the rays find, y what the layers say. `job` holds its size
// and the rays of one point, `lie` its middle and half its size as angle and height.
kernel void truthSun(constant Frame& f [[buffer(1)]],constant uint4& job [[buffer(2)]],constant float4& lie [[buffer(3)]],
                     primitive_acceleration_structure crown [[buffer(4)]],device float2* out [[buffer(5)]],
                     texture3d<float> field [[texture(8)]],uint2 at [[thread_position_in_grid]]) {
    float2 q=(float2(at)+.5f)/float2(job.xy)*2.f-1.f;
    float angle=lie.x+q.x*lie.z;
    float3 p=float3(sin(angle),0,cos(angle))*.31f+float3(0,lie.y-q.y*lie.w,0), L=f.light.xyz;
    float3 A=f.sunX.xyz, B=f.sunY.xyz;
    float from=veilFrom[1]-alongLight(p.xz,f), open=0.f;
    intersector<triangle_data> look;
    look.assume_geometry_type(geometry_type::triangle);
    look.force_opacity(forced_opacity::opaque);
    look.accept_any_intersection(true);
    for(uint i=0;i<job.z;i++) {
        float r=sqrt((float(i)+.5f)/float(job.z))*.0050f, a=float(i)*2.39996323f;
        ray s(p,normalize(L+A*(r*cos(a))+B*(r*sin(a))),from,12.f);
        open+=look.intersect(s,crown).type==intersection_type::none ? 1.f : .07f;
    }
    out[at.y*job.x+at.x]=float2(open/float(job.z),job.w ? crownVeils(p,f,field,1).x : 0.f);
}
