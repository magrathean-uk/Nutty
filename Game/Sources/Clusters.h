// What the object and mesh stages share. A chip that has them asks for each leaf by itself whether it can be seen,
// and works out no corner of one that cannot. Older chips draw the same things with the vertex stage.
#pragma once
#include "Common.h"

// The trunk that is climbed, as a post that is never thinner than it is drawn. Clusters.swift packs it: how thick
// it is and how far above the eye it begins to be drawn, then up to which height it stands. 0 where there is none.
struct Post { float core, low, top; };
inline Post postOf(constant Place& at) {
    float2 a=float2(as_type<half2>(at.grow.z));
    return {a.x,a.y,as_type<float>(at.grow.w)};
}
// Whether the trunk stands before all that lies within `wide` metres of `p`. The line of sight goes to where it
// comes closest to the middle of the trunk, and there it has to be inside of the wood.
inline bool behindPost(float3 p,float wide,Post post,constant Frame& f) {
    if(post.core<=0.f)return false;
    float3 e=f.eyeTime.xyz, d=p-e;
    float along=max(dot(d.xz,d.xz),1e-6f), y=e.y, t=0.f;
    float2 off;
    for(uint k=0;k<3;k++) {
        off=e.xz-f.stem[0].xz-trunkLine(0,y,f).xy;
        t=saturate(-dot(off,d.xz)/along);
        y=e.y+d.y*t;
    }
    off=e.xz+d.xz*t-f.stem[0].xz-trunkLine(0,y,f).xy;
    return t<.96f && y<post.top && y>e.y+post.low && length(off)+wide*t<post.core;
}
// Whether anything within `wide` metres of `p` can lie in the picture.
inline bool inPicture(float3 p,float wide,constant Frame& f) {
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz), x=abs(dot(d,f.rightX.xyz)), y=abs(dot(d,f.upY.xyz));
    // The sides of the picture lean, so a round thing reaches in from a little further off than its width.
    return z>-wide && x<z*f.rightX.w+wide*sqrt(1.f+f.rightX.w*f.rightX.w) && y<z*f.upY.w+wide*sqrt(1.f+f.upY.w*f.upY.w);
}

// For the cost tool: the triangles that the object stage lets through. See SceneCount in Renderer.swift.
#if defined(COUNT_CLUSTERS)
#define COUNTED ,device atomic_uint& counted [[buffer(6)]]
#define count_triangles(N) atomic_fetch_add_explicit(&counted,uint(N),memory_order_relaxed)
#else
#define COUNTED
#define count_triangles(N)
#endif

// What one group of the object stage has to do. ClusterTasks in Clusters.swift packs it: which place it belongs to and
// how many things there are, then the first of them. All that is of one sort goes out in a single draw.
struct Task {
    uint place, many, first;
    Task(uint2 t):place(t.x&65535u),many(t.x>>16),first(t.y) {}
};

// One group of the object stage looks at 64 things. Those that are seen go on in the order in which they lie in the
// list, sorted into three kinds, so that the picture does not hang on which thread was first.
struct Sorted {
    uint first;
    ushort place;
    uchar count[4];
    uchar list[64];
};
struct Marks {
    atomic_uint bits[6];
};
inline void clear(threadgroup Marks& m,uint lane) {
    if(lane<6)atomic_store_explicit(&m.bits[lane],0u,memory_order_relaxed);
}
inline void mark(threadgroup Marks& m,uint kind,uint lane) {
    atomic_fetch_or_explicit(&m.bits[kind*2+(lane>>5)],1u<<(lane&31),memory_order_relaxed);
}
inline uint2 marked(threadgroup Marks& m,uint kind) {
    return uint2(atomic_load_explicit(&m.bits[kind*2],memory_order_relaxed),atomic_load_explicit(&m.bits[kind*2+1],memory_order_relaxed));
}
// Where the thing of this lane goes in the list.
inline uint placeOf(threadgroup Marks& m,uint kind,uint lane) {
    uint n=0;
    for(uint k=0;k<kind;k++){uint2 b=popcount(marked(m,k));n+=b.x+b.y;}
    uint2 b=marked(m,kind);
    uint bit=1u<<(lane&31);
    return n+(lane<32 ? popcount(b.x&(bit-1u)) : popcount(b.x)+popcount(b.y&(bit-1u)));
}
inline uint howMany(threadgroup Marks& m,uint kind) {uint2 b=popcount(marked(m,kind));return b.x+b.y;}
