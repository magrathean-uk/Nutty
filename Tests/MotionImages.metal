#include <metal_stdlib>
using namespace metal;

// Both Metal source textures decode sRGB to linear RGB. Integrate there,
// then compare the final encoded picture in units of one display code.
inline float3 codes(float3 v) {
    return 255.f*select(12.92f*v,1.055f*pow(max(v,0.f),1.f/2.4f)-.055f,v>.0031308f);
}

kernel void boxReference(texture2d<float,access::read> high [[texture(0)]],
                         texture2d<float,access::write> small [[texture(1)]],
                         constant uint &scale [[buffer(0)]],
                         uint2 p [[thread_position_in_grid]]) {
    if(p.x>=small.get_width() || p.y>=small.get_height())return;
    float3 light=0;
    for(uint y=0;y<scale;y++)for(uint x=0;x<scale;x++)
        light+=high.read(scale*p+uint2(x,y)).rgb;
    small.write(float4(codes(light/float(scale*scale)),1),p);
}

// Keep the previous signed error separately for each sampling mode.
// Delta error measures how much the candidate's frame-to-frame change
// differs from the reference's change at the same display coordinate.
kernel void motionError(texture2d<float,access::read> native [[texture(0)]],
                        texture2d<float,access::read> small [[texture(1)]],
                        device float4 *previous [[buffer(0)]],
                        device float4 *partials [[buffer(1)]],
                        constant uint &reset [[buffer(2)]],
                        uint2 p [[thread_position_in_grid]], uint lane [[thread_index_in_threadgroup]],
                        uint2 group [[threadgroup_position_in_grid]]) {
    threadgroup float4 sum[128];
    uint w=native.get_width();
    float4 value=0;
    if(p.x<w && p.y<native.get_height()) {
        uint pos=p.y*w+p.x;
        float3 difference=codes(native.read(p).rgb)-small.read(p).rgb;
        float3 change=reset ? float3(0) : difference-previous[pos].rgb;
        previous[pos]=float4(difference,0);
        value=float4(dot(abs(difference),float3(1)), dot(difference,difference),dot(change,change),3);
    }
    sum[lane]=value;
    for(uint n=64;n>0;n>>=1) {
        threadgroup_barrier(mem_flags::mem_threadgroup);
        if(lane<n)sum[lane]+=sum[lane+n];
    }
    if(lane==0)partials[group.x+group.y*((w+15)/16)]=sum[0];
}
