// How the layers of the crown's shade are drawn. Dapple.h reads them and Dapple.swift says when.
#pragma once
#include "Leaves.h"
#include "Pine.h"
#include "Birch.h"

// `way` is the light, `middle` the height that the layer lies about, the distances it holds and the slice to
// write, `foot` where the trunk stands.
struct VeilJob { float4 way, middle, foot; };
struct VeilPoint { float4 clip [[position]]; float cut [[clip_distance]] [2]; };
struct VeilSeen { float4 clip [[position]]; };
// A place on the layer. Nothing is hidden there: all that stands in the way counts, in any order.
inline float4 onVeil(float3 p,constant VeilJob& job) {
    float2 u=veilSquash(acrossLight(p-float3(0,job.middle.x,0),job.way.xyz)/veilReach);
    return float4(u,.5f,1.f);
}
inline float upTheLight(float3 p,constant VeilJob& job) {
    float3 L=job.way.xyz;
    return dot(p.xz,L.xz)/max(1e-4f,1.f-L.y*L.y);
}

vertex VeilSeen veilLeafVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float4* weights [[buffer(4)]],constant VeilJob& job [[buffer(5)]],uint i [[vertex_id]]) {
    const uint id=i/36, corner=i%36, row=corner/2;
    VeilSeen o{float4(0,0,-1,1)};
    Leaf l=openLeaf(v,id);
    float3 still=l.anchor+at.origin.xyz-job.foot.xyz;
    float3 middle=still+turned(l.turn,float3(0,l.length*.5f,0));
    // The leaf is in one layer and no other. What is nearer than all layers is in the sun's map while it is near the eye.
    float s=upTheLight(middle,job);
    if(s<job.middle.y || s>=job.middle.z)return o;
    float4 weight=weights[id];
    float3 foot=still+bendOak(weight,f.breeze);
    const bool birch=at.part.y>>4==2;
    if(birch)foot+=birchHang(weight,l.age,f);
    float far=length(f.eyeTime.xyz-foot-job.foot.xyz), stays=leafStays(l.slot,far);
    float shown=job.middle.y<1.f ? sqrt(max(0.f,1.f-throws(far)*throws(far))) : 1.f;
    if(stays*shown<=.02f)return o;
    if(l.cell<48)l.length*=leafThere(l,at.dress,birch);
    if(l.length<.004f)return o;
    float t=float(row)/17.f, hand=corner&1 ? 1.f : -1.f;
    float3 p;
    if(l.cell>=48) {
        float3 L=job.way.xyz;
        float up=1.f-t, bow=.3f*l.droop;
        float3 way=normalize(turned(l.turn,float3(0,1,2.f*bow*up)));
        p=foot+turned(l.turn,float3(0,up*l.length,bow*up*up*l.length))+normalize(cross(way,L))*(hand*.0031f*mix(l.ripple,l.fold,up)*shown);
    } else {
        l.length*=stays*leafGain(far)*(birch ? 1.f+.50f*smoothstep(4.f,13.f,far) : 1.f);
        device const float4* shape=reinterpret_cast<device const float4*>(v)+l.cell*6;
        device const float4* line=reinterpret_cast<device const float4*>(v)+288+l.cell*9;
        float4 head=shape[0], pair=line[row/2];
        float u=row&1 ? (hand<0 ? pair.z : pair.w) : (hand<0 ? pair.x : pair.y);
        float along=min(t*4.f,3.999f);
        uint k=uint(along);
        float rib=mix(shape[1+k].y,shape[2+k].y,along-float(k));
        p=bent(l,head,shape[5].y,u,mix(head.x,head.y,t),rib,u<rib ? rib-head.z : head.w-rib,0.f,1.f,foot,weight,f).p;
        p=foot+(p-foot)*shown;
    }
    o.clip=onVeil(p,job);
    return o;
}
vertex VeilPoint veilWoodVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                device const float4* weights [[buffer(4)]],constant VeilJob& job [[buffer(5)]],uint i [[vertex_id]]) {
    Vertex one=v[i];
    if((one.p.w>=1.f && one.p.w<2.f) || one.p.w>=6.f)one.p.xyz+=bendOak(weights[i],f.breeze);
    float3 p=one.p.xyz+at.origin.xyz-job.foot.xyz;
    float s=upTheLight(p,job);
    VeilPoint o;
    o.clip=onVeil(p,job);
    // Two pieces of a limb overlap a little, or light would come through between them.
    o.cut[0]=s-job.middle.y+.03f;
    o.cut[1]=job.middle.z+.03f-s;
    return o;
}
// A shoot of a pine: a few slivers as wide as all its needles together.
vertex VeilSeen veilNeedleVertex(device const Tuft* list [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                 device const float4* weights [[buffer(4)]],constant VeilJob& job [[buffer(5)]],uint id [[vertex_id]]) {
    uint corner=id%4, slot=id/4%at.part.w, n=id/(4*at.part.w);
    VeilSeen o{float4(0,0,-1,1)};
    Tuft t=list[n];
    float3 still=float3(t.root)+at.origin.xyz-job.foot.xyz;
    float s0=upTheLight(still,job);
    if(s0<job.middle.y || s0>=job.middle.z)return o;
    float3 root=still+bendOak(weights[n],f.breeze);
    float4 light=unpack_unorm4x8_to_float(t.light), look=unpack_unorm4x8_to_float(t.look), q=float4(t.turn);
    float3 X=spun(q,float3(1,0,0)), Y=spun(q,float3(0,1,0)), Z=spun(q,float3(0,0,1)), p, way;
    float s=corner==0 ? 0.f : corner<3 ? .52f : 1.f, x=corner==0||corner==3 ? 0.f : corner&1 ? -1.f : 1.f;
    if(slot==0) {p=Y*(s*t.length);way=Y;}
    else {
        Blade2 b=needleOf(slot-1,t,light,look,float(at.part.w-1),1.f,X,Y,Z);
        way=b.way;p=b.foot+(b.way*s+b.bow*(s*s))*(t.needle*b.shown);
    }
    float3 side=cross(way,job.way.xyz);
    p+=side*(x*(slot==0 ? .003f : .0050f)/max(.1f,length(side)));
    o.clip=onVeil(root+p,job);
    return o;
}
// The picture is multiplied by what is left. A blade lets a little through, wood nothing.
fragment float4 veilLeafPixel() {return float4(.07f);}
fragment float4 veilWoodPixel() {return float4(0.f);}

constant uint veilTaps=44;
// The disc of the sun over one layer: a round and even one, for that is what each pinhole throws.
kernel void veilSun(constant VeilJob& job [[buffer(0)]],texture2d<float> raw [[texture(0)]],
                    texture3d<float,access::write> out [[texture(1)]],uint2 at [[thread_position_in_grid]]) {
    float2 size=float2(raw.get_width(),raw.get_height()), st=(float2(at)+.5f)/size;
    // The layer hangs this far off, and the sun with its glow is a little wider than its disc.
    float far=max(.25f,.5f*(job.middle.y+job.middle.z)*(job.middle.z>6.f ? .8f : 1.f)-.25f);
    float2 reach=far*.0050f*veilScale(abs(st*2.f-1.f)), points=reach*size;
    // Never less than its own corner to corner, or the fine middle would show its steps.
    reach=max(reach,.6f/size);
    uint n=uint(clamp(1.7f*max(1.f,points.x)*max(1.f,points.y)+4.f,5.f,float(veilTaps)));
    float sum=0.f;
    for(uint i=0;i<n;i++) {
        float r=sqrt((float(i)+.5f)/float(n)), a=float(i)*2.39996323f;
        sum+=raw.sample(leafSampler,st+reach*r*float2(cos(a),sin(a)),level(0)).r;
    }
    out.write(float4(sqrt(sum/float(n))),uint3(at,uint(job.middle.w)));
}

// MARK: The wood round about

// The crowns of the trees round about, drawn once out of numbers: leaves of a hand's width that stand in
// clumps, on twigs, with open places between. It repeats at its edges.
kernel void woodLeaves(texture2d<float,access::write> out [[texture(0)]],uint2 at [[thread_position_in_grid]]) {
    constexpr int cells=96;
    float2 p=(float2(at)+.5f)/float2(out.get_width(),out.get_height())*float(cells);
    int2 mid=int2(floor(p));
    float left=1.f;
    for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++) {
        int2 cell=mid+int2(x,y), own=((cell%cells)+cells)%cells;
        // How thick the leaves stand here: three sizes of clump, each of whole waves in the tile.
        float2 w=float2(own)*(6.2831853f/float(cells));
        float thick=.5f+.26f*sin(2.f*w.x+1.7f*sin(w.y+1.f))*cos(3.f*w.y+1.3f*sin(2.f*w.x))
                   +.22f*sin(5.f*w.x+2.f*sin(3.f*w.y))*sin(6.f*w.y+1.9f*cos(4.f*w.x))
                   +.18f*sin(11.f*w.x+2.3f*sin(7.f*w.y))*sin(13.f*w.y+2.f*cos(9.f*w.x));
        for(uint k=0;k<3;k++) {
            float4 h=chance(uint(own.y*cells+own.x)*3u+k,77u), g=chance(uint(own.y*cells+own.x)*3u+k,178u);
            if(h.z>.16f+.84f*smoothstep(.12f,.78f,thick))continue;
            float2 q=p-(float2(cell)+h.xy);
            float a=h.w*6.2831853f, c=cos(a), s=sin(a);
            q=float2(q.x*c+q.y*s,q.y*c-q.x*s);
            // Seen from all sides, so some are only slivers. The rim of an oak leaf goes in and out.
            float long0=.52f+.30f*g.x, wide=long0*(.16f+.42f*g.y);
            float2 e=q/float2(long0,wide*(1.f+.22f*sin(q.x*14.f+g.z*9.f)));
            if(dot(e,e)<1.f)left*=.06f;
        }
    }
    out.write(float4(left),at);
}
kernel void woodSun(texture2d<float> raw [[texture(0)]],texture3d<float,access::write> out [[texture(1)]],uint2 at [[thread_position_in_grid]]) {
    constexpr sampler round(coord::normalized,address::repeat,filter::linear);
    float2 size=float2(raw.get_width(),raw.get_height()), st=(float2(at)+.5f)/size;
    // Trees at 6 and at 13 metres. The nearer ones give the smaller and sharper pictures of the sun.
    float near=0.f, far=0.f;
    for(uint i=0;i<200;i++) {
        float r=sqrt((float(i)+.5f)/200.f), a=float(i)*2.39996323f;
        float2 o=r*float2(cos(a),sin(a))/woodPeriod;
        near+=raw.sample(round,st+o*(6.f*.0046f),level(0)).r;
        far+=raw.sample(round,st.yx*float2(1,-1)+.37f+o*(13.f*.0050f),level(0)).r;
    }
    near/=200.f;far/=200.f;
    // The gaps of the one are mostly not those of the other. Where both are open the light is whole.
    out.write(float4(sqrt(saturate(1.7f*(near-.06f)*(.40f+.90f*far)))),uint3(at,uint(veilSlices)-1));
}
