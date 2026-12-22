#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 p, n, uv; };
struct Frame {
    float4 eyeTime, rightX, upY, look, light;
    float4 paw[2];
    float4 focus, feedback;
};
struct Raster {
    float4 clip [[position]];
    float3 world;
    float4 normal;
    float4 uv;
    float kind [[flat]];
};
struct Sky { float4 p [[position]]; float2 uv; };
constexpr sampler tile(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
constexpr sampler soft(filter::linear, mip_filter::linear, address::repeat);
constexpr sampler leafSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler cmp(coord::normalized, address::clamp_to_edge, filter::linear, compare_func::less_equal);

float3 finishLight(float3 c) {
    c=max(c,0.0f);
    return saturate(c*(2.51f*c+0.03f)/(c*(2.43f*c+0.59f)+0.14f));
}

vertex Sky skyVertex(uint i [[vertex_id]]) {
    float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1);
    return {float4(p,0.99999,1),p};
}
fragment half4 skyPixel(Sky i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> sky [[texture(3)]]) {
    float3 d=normalize(f.look.xyz + i.uv.x*f.rightX.xyz*f.rightX.w + i.uv.y*f.upY.xyz*f.upY.w);
    float2 uv=float2(atan2(d.z,d.x)*0.15915494f+0.5f,acos(clamp(d.y,-1.f,1.f))*0.31830989f);
    float3 env=sky.sample(soft,uv,level(0.05f)).rgb;
    float sun=saturate(dot(d,f.light.xyz));
    float3 skyc=mix(float3(0.24f,0.54f,1.28f),float3(1.8f,1.66f,1.20f),pow(sun,17.f));
    float3 c=mix(env*float3(.65f,.82f,.52f),skyc,smoothstep(.53f,.98f,min(env.r,env.b)));
    c+=float3(1,.82f,.49f)*(pow(sun,30.f)*.18f+pow(sun,1100.f)*4);
    return half4(half3(finishLight(c)),1);
}

float3 shadowNdc(float3 p,constant Frame& f) {
    float3 L=f.light.xyz;
    float3 A=normalize(cross(float3(0,1,0),L));
    float3 B=cross(L,A);
    float3 v=p-f.focus.xyz;
    return float3(dot(v,A)/2.05f,dot(v,B)/2.05f,.5f-dot(v,L)*.071f);
}
inline Raster place(Vertex v,constant Frame& f,uint object) {
    float3 p=v.p.xyz;
    float3 n=v.n.xyz;
    if(object>0) {
        float4 a=f.paw[object-1];
        float turn=a.x+p.x/.30f;
        float3 r=float3(sin(turn),0,cos(turn));
        float3 t=float3(r.z,0,-r.x);
        float extension=saturate(-p.y*9.f);
        p=r*(a.z+p.z+a.w*(1.f-.45f*extension)) + float3(0,p.y+a.y,0);
        n=t*n.x+float3(0,n.y,0)+r*n.z;
    } else if(v.p.w==6.f){
        float w=sin(f.eyeTime.w*1.13f+p.x*4.f+p.z*2.8f);
        p.xz+=float2(.009f,.004f)*w*v.uv.w;
    }
    Raster o;
    o.world=p;o.normal=float4(n,v.n.w);o.uv=v.uv;o.kind=v.p.w;
    float3 delta=p-f.eyeTime.xyz;
    float z=dot(delta,f.look.xyz);
    o.clip=float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    return o;
}
vertex Raster sceneVertex(device const Vertex* v [[buffer(0)]], constant Frame& f [[buffer(1)]],
                          constant uint& part [[buffer(2)]],uint i [[vertex_id]]) {
    return place(v[i],f,part);
}
vertex float4 depthVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                           constant uint& part [[buffer(2)]],uint i [[vertex_id]]) {
    return float4(shadowNdc(place(v[i],f,part).world,f),1);
}
inline float visibility(float3 p,constant Frame& f,depth2d<float> map) {
    float3 q=shadowNdc(p,f);
    float2 st=q.xy*float2(.5,-.5)+.5;
    float2 o=float2(.00039,.00020);
    float bias=.00012;
    float s=map.sample_compare(cmp,st+o,q.z-bias)+map.sample_compare(cmp,st-o,q.z-bias);
    s+=map.sample_compare(cmp,st+float2(-o.y,o.x),q.z-bias)+map.sample_compare(cmp,st+float2(o.y,-o.x),q.z-bias);
    return mix(1.f,.25f*s,1.f-smoothstep(.82f,.98f,max(abs(q.x),abs(q.y))));
}

fragment half4 scenePixel(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],
    texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
    texture2d<float> detail [[texture(2)]],texture2d<float> sky [[texture(3)]],
    texture2d<float> leaf [[texture(4)]],depth2d<float> shadows [[texture(5)]]) {
    float3 p=i.world, N=normalize(i.normal.xyz),L=f.light.xyz;
    float3 V=normalize(f.eyeTime.xyz-p);
    float3 base;
    float ao=i.normal.w;
    float rough=.84f, fuzz=0;
    float2 uv=i.uv.xy;
    float transmission=0;
    float3 dx=dfdx(p),dy=dfdy(p);
    float2 tx=dfdx(uv),ty=dfdy(uv);
    if(i.kind<1.5f){
        float3 wmap=grain.sample(tile,uv).rgb;
        base=bark.sample(tile,uv).rgb;
        float3 tangent = i.kind<.5f ? float3(p.z,0,-p.x) : (dx*ty.y-dy*tx.y)*(tx.x*ty.y<ty.x*tx.y?-1.f:1.f);
        tangent-=dot(tangent,N)*N;
        float3 T=normalize(tangent+float3(.0000001,0,0));
        float3 B=cross(N,T);
        float3 micro = detail.sample(tile,uv*float2(8.f,36.f)).rgb;
        float2 d=micro.xy*2-1;
        float contrast = clamp((micro.z - .5f)*1.64f,-.59f,.70f);
        base *= 1.f + contrast;
        ao *= .94f + min(0.f, contrast)*.32f;
        float2 slopes=(wmap.xy*2-1)*.95f+d*.68f;
        N=normalize(N*sqrt(max(.14f,1.f-dot(slopes,slopes)))+T*slopes.x+B*slopes.y);
        ao*=mix(.66f,1.10f,smoothstep(.21f,.60f,wmap.b));
        base*=float3(1.08f,1.01f,.91f);
        rough=.86f;
        for(uint j=0;j<2;j++){
            float4 a=f.paw[j];
            float3 r=float3(sin(a.x),0,cos(a.x));
            float3 offset=p-r*a.z-float3(0,a.y,0);
            float3 s=offset*float3(52,28,52);
            ao*=1-.65f*exp(-dot(s,s))*(1.f-saturate(a.w*32));
        }
    } else if(i.kind>5.5f) {
        float4 albedo=leaf.sample(leafSampler,uv);
        if(albedo.a<.46f)discard_fragment();
        base=albedo.rgb*mix(float3(.28,.38,.15),float3(.71,.79,.30),i.uv.z);
        transmission=.65f;
        if(dot(N,V)<0)N=-N;
    } else if(i.kind==3) {
        base=mix(float3(.024,.012,.008),float3(.125,.079,.052),i.uv.w);
        rough=.31f;
    } else if(i.kind==4) {
        base=float3(.108,.042,.022);
        rough=.64f;
    } else {
        float hair=detail.sample(soft,float2(uv.x*1.8f,uv.y*.32f)).r;
        float var=saturate(i.uv.z*.53f+i.uv.w*.35f+hair*.32f);
        base=mix(float3(.065,.015,.006),float3(.36,.097,.028),var);
        base*=.68f+.46f*hair;
        if(i.kind==5)base=mix(base,float3(.61,.245,.074),.50f*i.uv.w);
        rough=.72f;
        fuzz=.24f;
    }
    // Static, world-anchored canopy occlusion. Never sticks to the eye on a turn.
    float3 planar=p-L*p.y/max(.1f,L.y);
    float2 lightUV=planar.xz*float2(.16f,.104f)+float2(.116f,.125f);
    float mask=sky.sample(soft,lightUV,level(3.7f)).g;
    float direct=(.27f+.73f*smoothstep(.12f,.75f,mask))*visibility(p+N*.0013f,f,shadows);
    float3 H=normalize(V+L);
    float NoL=saturate(dot(N,L)),NoH=saturate(dot(N,H)),NoV=max(.02f,saturate(dot(N,V)));
    float a=rough*rough,a2=a*a;
    float spec=a2/(3.14159f*pow(NoH*NoH*(a2-1)+1,2.f));
    float k=(rough+1)*(rough+1)*.125f;
    float F=.032f+.968f*pow(1-saturate(dot(H,V)),5.f);
    spec*=F/(4*mix(NoV,1.f,k)*mix(NoL,1.f,k));
    float3 ambient=mix(float3(.30f,.33f,.19f),float3(.67f,.77f,.93f),saturate(.55f+N.y*.5f));
    float3 sunlight=float3(3.1f,2.48f,1.64f)*direct;
    float3 c=base*ambient*ao + (base+spec)*sunlight*NoL*ao;
    c+=base*(transmission*abs(dot(N,L))+.05f*transmission)*sunlight;
    c+=base*fuzz*pow(1-NoV,2.f)*(1+sunlight);
    float range=length(f.eyeTime.xyz-p);
    c=mix(c,float3(.30,.43,.46),1-exp(-range*.006f));
    c+=float3(.98f,.72f,.35f)*pow(saturate(dot(-V,L)),38.f)*.065f;
    return half4(half3(finishLight(c)),1);
}
