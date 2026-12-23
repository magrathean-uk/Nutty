#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 p, n, uv; };
struct Frame {
    float4 eyeTime, rightX, upY, look, light;
    float4 paw[2];
    float4 focus, feedback, grid, shoulder[2], sunX, sunY, breeze;
};
struct Raster {
    float4 clip [[position]];
    float3 world;
    float4 normal;
    float4 uv;
    float kind [[flat]];
    float rim;
#if defined(CHECK_CULLING)
    float collar [[flat]];
#endif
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
// All rays use the same world basis as the projected wood. The distant
// forest has depth, so climbing changes the outline against the sky. The
// sun stays at infinity. Only the leaves and cloud layer move in the wind.
inline float3 skyRay(float2 screen,constant Frame& f) {
    return normalize(f.look.xyz + screen.x*f.rightX.xyz*f.rightX.w + screen.y*f.upY.xyz*f.upY.w);
}
inline float3 crownRay(float3 d,constant Frame& f) {
    float3 o = f.eyeTime.xyz-float3(0,5,0);
    float along = dot(d,o);
    float distance = sqrt(max(0.f,along*along+36.f*36.f-dot(o,o)))-along;
    float3 p = o+d*distance;
    float wave = dot(p,float3(-.29f,.16f,-.12f));
    float t = f.eyeTime.w*1.13f;
    float sway = sin(t+wave)*.108f+sin(2.f*t+p.z*.44f)*.037f;
    p.xz += float2(sway,.35f*sway+.031f*sin(2.f*t+p.x*.38f));
    return normalize(p);
}
inline float cloudCover(float3 ray, float t, texture2d<float> pattern) {
    // Intersect a high horizontal deck. No texture seam at the zenith.
    float2 q = ray.xz/max(.24f,ray.y)*.043f-float2(.00065f,.00024f)*t;
    float rough = pattern.sample(soft,q,level(0)).r*.56f
                + pattern.sample(soft,q*2.13f+.237f,level(0)).r*.28f
                + pattern.sample(soft,q*5.47f+.53f,level(0)).r*.16f;
    return smoothstep(.46f,.73f,rough);
}
fragment half4 skyPixel(Sky i [[stage_in]],constant Frame& f [[buffer(1)]],
                        texture2d<float> sky [[texture(3)]],texture2d<float> pattern [[texture(9)]]) {
    float3 d=skyRay(i.uv,f), dir=crownRay(d,f);
    float2 uv=float2(atan2(dir.z,dir.x)*0.15915494f+0.5f,acos(clamp(dir.y,-1.f,1.f))*0.31830989f);
    float3 env=sky.sample(soft,uv,level(0.12f)).rgb;
    float sun=saturate(dot(d,f.light.xyz));
    float clouds=cloudCover(d,f.eyeTime.w,pattern);
    float3 blue=mix(float3(.090f,.29f,.75f),float3(.64f,.84f,1.06f),1.f-d.y);
    float3 skyc=mix(blue,float3(.77f,.91f,1.03f),clouds*.82f);
    skyc=mix(skyc,float3(.84f,1.02f,1.35f),pow(sun,22.f));
    float3 c=mix(env*float3(.65f,.82f,.52f),skyc,smoothstep(.53f,.98f,min(env.r,env.b)));
    c+=float3(1,.82f,.49f)*(pow(sun,58.f)*.40f+pow(sun,1200.f)*4.5f);
    return half4(half3(finishLight(c)),1);
}

float3 shadowNdc(float3 p,constant Frame& f) {
    float3 L=f.light.xyz;
    float3 A=normalize(cross(float3(0,1,0),L));
    float3 B=cross(L,A);
    float3 v=p-f.focus.xyz;
    return float3(dot(v,A)/2.05f,dot(v,B)/2.05f,.5f-dot(v,L)*.071f);
}
// At a given height the two actual trunk triangles form a pair of segments.
// Intersect the radial ray with the relevant segment. Interpolating in UV alone
// would leave the claw floating on the chord, most visibly beside a branch.
inline float surfaceRadius(float angle,float height,constant Frame& f,device const float* radii) {
    constexpr float tau=6.28318530718f;
    float x=fract(angle/tau+.5f)*f.grid.x;
    float y=clamp((height-f.grid.z)*f.grid.w,0.f,f.grid.y-.001f);
    uint stride=uint(f.grid.x)+1;
    uint k=uint(y)*stride+uint(x);
    float a=radii[k], b=radii[k+1], c=radii[k+stride], d=radii[k+stride+1];
    float step=tau/f.grid.x, v=fract(y);
    float left=sin(fract(x)*step),right=sin((1.f-fract(x))*step);
    if(right*b*(1-v) >= left*c*v)
        return sin(step)*mix(a,c,v)*b/(left*a+right*b);
    return sin(step)*mix(b,d,v)*c/(left*c+right*d);
}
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

inline float3 bendOak(float4 weights,float4 gust) {
    float a=dot(weights.xy,gust.xy), b=dot(weights.zw,gust.zw);
    return float3(a+.32f*b,-.13f*a+.46f*b,.37f*a+b);
}
inline Vertex moveOak(Vertex v,constant Frame& f,device const float4* weights,uint i) {
    // Only the bough and foliage meshes have a table of ring motions.
    if((v.p.w>=1.f && v.p.w<2.f) || v.p.w>=6.f)
        v.p.xyz+=bendOak(weights[i],f.breeze);
    return v;
}
inline float2 bladeWave(Vertex v,float time) {
    float shift=(v.p.w-6.f)*12.566371f;
    float t=time*1.13f;
    return float2(sin(t+shift)+.4f*sin(3.f*t+2.f*shift),
                  sin(6.f*t+3.f*shift+v.uv.z*5.f));
}
inline float3 bladeTip(float2 wave) {
    return float3(.014f*wave.x,-.006f*wave.x+.008f*wave.y,.009f*wave.x+.004f*wave.y);
}

inline Raster place(Vertex v,constant Frame& f,uint object,device const float* radii) {
    float3 p=v.p.xyz;
    float3 n=v.n.xyz;
    if(object>0) {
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
        p=r*outer + float3(0,height,0);
        n=t*n.x+float3(0,n.y,0)+r*n.z;
    } else if(v.p.w>=6.f && v.p.w<7.f){
        // All four corners share a phase. Displacement is zero exactly at
        // the petiole, even for a scan whose stem is off centre.
        float2 wave=bladeWave(v,f.eyeTime.w);
        p+=bladeTip(wave)*v.uv.w;
        n=normalize(n+float3(.20f*wave.y,.16f*wave.x,-.14f*wave.y));
    }
    Raster o;
    #if defined(CHECK_CULLING)
    o.collar=max(0.f,-v.n.w);
    #endif
    o.world=p;o.normal=float4(n,v.n.w);o.uv=v.uv;o.kind=floor(v.p.w);o.rim=object>0 ? v.p.y : fract(v.p.w)*4.f;
    float3 delta=p-f.eyeTime.xyz;
    float z=dot(delta,f.look.xyz);
    o.clip=float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    return o;
}
vertex Raster sceneVertex(device const Vertex* v [[buffer(0)]], constant Frame& f [[buffer(1)]],
                          constant uint& part [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],
                          uint i [[vertex_id]]) {
    return place(moveOak(v[i],f,weights,i),f,part,radii);
}
vertex float4 depthVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                           constant uint& part [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],
                          uint i [[vertex_id]]) {
    return float4(shadowNdc(place(moveOak(v[i],f,weights,i),f,part,radii).world,f),1);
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

// The distant wood sets the broad shade. The actual oak crown has its
// own transmission at the point where the sun ray crosses the leaves.
// The volume wraps in time and fades beyond the near-trunk receivers.
inline float underCrown(float3 p,constant Frame& f,texture2d<float> sky,texture3d<float> field) {
    float3 L=f.light.xyz;
    float3 planar=p-L*p.y/max(.1f,L.y);
    float2 lightUV=planar.xz*float2(.16f,.104f)+float2(.116f,.125f);
    float mask=sky.sample(soft,lightUV,level(3.7f)).g;
    float broad=.18f+.82f*smoothstep(.07f,.64f,mask);
    float2 uv=float2(dot(p,f.sunX.xyz)+.5f,dot(p,f.sunY.xyz)+f.sunY.w);
    float coverage=1.f-smoothstep(.1764f,.25f,dot(p.xz,p.xz));
    constexpr sampler sun(coord::normalized,s_address::clamp_to_edge,t_address::clamp_to_edge,
                          r_address::repeat,filter::linear);
    float light=field.sample(sun,float3(uv,f.sunX.w),level(0)).r;
    return broad*mix(1.f,light,coverage);
}

// For bark, U grows around the stem and V decreases towards the next fork.
// A collar is sampled in both charts with their own tangents and derivatives.
struct Wood {
    float3 colour, normal;
    float dark, roughness;
};
inline Wood sampleWood(texture2d<float> bark,texture2d<float> grain,texture2d<float> detail,
                       float2 uv,float2 tx,float2 ty,float3 tangent,float3 N,float3 V) {
    float4 g=grain.sample(tile,uv,gradient2d(tx,ty));
    float4 pigment=bark.sample(tile,uv,gradient2d(tx,ty));
    float3 base=pigment.rgb;
    float moss=smoothstep(.51f,.92f,g.a),lichen=1.f-smoothstep(.08f,.49f,g.a);
    tangent-=dot(tangent,N)*N;
    float3 T=normalize(tangent+float3(.0000001,0,0));
    float3 B=cross(N,T);

    // Aperiodic bends slide along the grain. At the back u+1 remains the same bark.
    float2 scale=float2(8.f,62.f);
    float2 fine=uv*scale;
    fine+=float2(.062f,.108f)*sin(float2(uv.y*93.f+sin(uv.x*12.56637f),uv.x*18.84956f+uv.y*55.f));
    fine+=float2(.15f,.063f)*sin(float2(uv.y*19.1f+sin(uv.x*6.28319f),uv.x*6.28319f-uv.y*31.f));
    float2 fx=tx*scale,fy=ty*scale;
    // Height chooses the viewing offset. Use a finer footprint
    // there, then filter the visible colour and normal at screen scale.
    float weight=1-smoothstep(0.0040f,0.0160f,max(length(fx),length(fy)));
    if(weight>.001f) {
        float z=detail.sample(tile,fine,gradient2d(fx*.40f,fy*.40f)).w;
        float2 dir=float2(dot(V,T),-dot(V,B));
        float facing=saturate(dot(V,N));
        float relief=(z-.50f)*(.75f-.48f*moss)/(.46f+.54f*facing);
        fine+=relief*weight*dir*float2(.022f,.012f);
    }
    float4 cut=detail.sample(tile,fine,gradient2d(fx*.79f,fy*.79f));
    float ridge=smoothstep(.23f,.56f,cut.w);
    float plate=(1-moss);
    float lum=dot(base,float3(.24f,.65f,.11f));
    float3 pale=float3(.148f,.115f,.089f)*clamp(.64f+lum*2.8f,.68f,1.46f);
    base=mix(base,pale,.48f*plate*(1-.68f*lichen));
    float white=smoothstep(.58f,.91f,cut.z)*(1-.85f*moss);
    float reflectance=clamp((cut.z-.5f)*2.15f+1.f,.34f,1.94f);
    base=mix(base,float3(.22f,.216f,.185f),.5f*white);
    base*=reflectance*float3(1.08f,1.13f,1.19f);
    float ao=mix(.30f,1.08f,ridge+.21f*(1-ridge)*moss)*mix(.77f,1.12f,smoothstep(.30f,.63f,g.z));
    float2 slopes=(g.xy*2-1)*.61f+(cut.xy*2-1)*(.84f-.23f*moss);
    float3 n=normalize(N*sqrt(max(.12f,1.f-dot(slopes,slopes)))+T*slopes.x+B*slopes.y);
    return Wood{base,n,ao,clamp(pigment.a,.08f,1.f)};
}
float3 surfaceU(float3 dx, float3 dy, float2 tx, float2 ty,float3 fallback) {
    float det=tx.x*ty.y-ty.x*tx.y;
    float3 direction = (dx*ty.y-dy*tx.y)*(det<0?-1.f:1.f);
    return dot(direction,direction)>1e-26f ? normalize(direction) : fallback;
}

fragment half4 scenePixel(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],
    texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
    texture2d<float> detail [[texture(2)]],texture2d<float> sky [[texture(3)]],
    texture2d<float> leaf [[texture(4)]],texture2d<float> coat [[texture(5)]],
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0){
        if(i.kind==6.f && leaf.sample(leafSampler,i.uv.xy).a<.46f)discard_fragment();
        return half4(0,0,0,half(i.collar/255.f));
    }
    #endif
    float3 p=i.world, N=normalize(i.normal.xyz),L=f.light.xyz;
    float3 V=normalize(f.eyeTime.xyz-p);
    float3 base;
    float ao=i.normal.w;
    float rough=.84f, fuzz=0;
    float2 uv=i.uv.xy;
    float transmission=0,coverage=1;
    float3 dx=dfdx(p),dy=dfdy(p);
    float2 tx=dfdx(uv),ty=dfdy(uv);
    float2 rx=dfdx(i.uv.zw),ry=dfdy(i.uv.zw);
    if(i.kind<1.5f){
        float3 around=float3(p.z,0,-p.x);
        float3 tangent=i.kind<.5f ? around : surfaceU(dx,dy,tx,ty,around);
        // A bough uses a smaller circumference. Shorten its plates along
        // the branch as well, fading into the full trunk chart at the lip.
        float2 chart=i.kind>.5f ? float2(1,1.82f) : float2(1);
        Wood w=sampleWood(bark,grain,detail,uv*chart,tx*chart,ty*chart,tangent,N,V);
        if(i.rim>0.f){
            float3 axis=surfaceU(dx,dy,rx,ry,around);
            Wood root=sampleWood(bark,grain,detail,i.uv.zw,rx,ry,axis,N,V);
            float mixIn=saturate(i.rim);
            w.colour=mix(w.colour,root.colour,mixIn);
            w.normal=normalize(mix(w.normal,root.normal,mixIn));
            w.dark=mix(w.dark,root.dark,mixIn);
            w.roughness=mix(w.roughness,root.roughness,mixIn);
        }
        base=w.colour;
        N=w.normal;
        ao*=w.dark;
        rough=w.roughness;
        for(uint j=0;j<2;j++){
            float4 a=f.paw[j];
            float3 r=float3(sin(a.x),0,cos(a.x));
            float3 offset=p-r*a.z-float3(0,a.y,0);
            // Ambient contact along the palm and four groups of pads.
            // Restrict the fine terms to a few centimetres near a grip.
            if(abs(offset.y)<.089f && dot(offset.xz,offset.xz)<.0036f){
                float2 q=float2(dot(offset.xz,float2(r.z,-r.x)),offset.y);
                float sign=j==0 ? 1.f : -1.f;
                q=q*.990268f+float2(-q.y,q.x)*(.139173f*sign);
                float2 palm=(q-float2(0,.004f))*float2(64.f,42.f);
                float2 wrist=(q-float2(-sign*.004f,-.024f))*float2(61.f,37.f);
                float support=max(.8f*exp(-dot(palm,palm)),.46f*exp(-dot(wrist,wrist)));
                float4 x=(q.x+sign*float4(-.0128f,-.0046f,.0049f,.0134f))*215;
                float4 y=(q.y-float4(.023f,.027f,.029f,.021f))*114;
                float4 d=x*x+y*y;
                float pads=.67f*exp(-min(min(d.x,d.y),min(d.z,d.w)));
                ao*=1.f-max(support,pads)*(1.f-saturate(a.w*61));
            }
        }
    } else if(i.kind>6.5f) {
        // Exposed end grain inside the torn bark edge. The splits narrow
        // towards the pith. Keep them off the live collar.
        float phase=i.uv.z;
        float2 cut=float2(cos(phase),sin(phase));
        float2 grainUV=float2(uv.x*cut.y-uv.y*cut.x,dot(uv,cut));
        float4 chip=detail.sample(tile,grainUV*float2(.038f,.344f)+.27f);
        float4 knot=detail.sample(tile,uv*.074f+phase);
        float2 q=uv-float2(.096f,-.117f);
        float r=length(q), t=atan2(q.y,q.x)+phase;
        float rings=smoothstep(.42f,.93f,sin((r+.019f*sin(7.f*t)+.042f*knot.w)*85.f));
        float split=pow(max(0.f,cos(4.f*t+.26f*sin(r*11.f)+.27f*chip.z)),115.f)*smoothstep(.29f,.95f,r);
        float edge=smoothstep(.73f,.94f,length(uv)+.17f*(chip.w-.5f));
        float ridge=grainUV.x-.23f+.12f*sin(grainUV.y*6.f+phase);
        float crack=exp(-abs(ridge)*47.f);
        float fibre=saturate((chip.z-.46f)*2.4f+.48f);
        base=mix(float3(.092f,.046f,.026f),float3(.47f,.31f,.164f),fibre);
        base*=clamp(.55f+1.2f*(knot.z-.3f),.21f,1.25f);
        base*=1.f-.17f*rings;
        base*=1.f-.79f*max(crack,split);
        base=mix(base,float3(.045f,.026f,.016f)*(.46f+fibre),edge);
        float3 face=normalize(cross(dx,dy));
        if(dot(face,N)<0)face=-face;
        float3 T=surfaceU(dx,dy,tx,ty,float3(1,0,0));
        N=normalize(N+face*.79f+(chip.x-.5f)*T*1.12f+(knot.y-.5f)*cross(N,T)*.8f);
        rough=.93f;
        if(dot(N,V)<0)N=-N;
    } else if(i.kind>5.5f) {
        float4 albedo=leaf.sample(leafSampler,uv);
        if(f.feedback.w<0)coverage=smoothstep(.20f,.74f,albedo.a);
        else if(albedo.a<.46f)discard_fragment();
        bool below=dot(N,V)<0;
        bool autumn=uv.y>.5f;
        float3 hue=autumn ? mix(float3(.35f,.28f,.21f),float3(.86f,.67f,.46f),i.uv.z)
                          : mix(float3(.12f,.24f,.10f),float3(.73f,.82f,.34f),i.uv.z);
        base=albedo.rgb*hue;
        if(below){N=-N;base*=float3(1.08f,1.05f,1.17f);}
        rough=autumn ? .82f : mix(.68f,.39f,i.uv.z);
        transmission=autumn ? .29f : mix(.41f,.75f,i.uv.z);
    } else if(i.kind==3) {
        base=mix(float3(.024,.012,.008),float3(.125,.079,.052),i.uv.w);
        rough=.31f;
    } else if(i.kind==4) {
        base=float3(.108,.042,.022);
        rough=.64f;
    } else {
        float3 hairs=coat.sample(tile,uv).rgb;
        float guardHair=i.kind==5 ? 1.f : 0.f;
        float pale=guardHair*smoothstep(.32f,.98f,i.uv.w);
        // Chestnut undercoat, cooler velvet on the digits and a few pale
        // longer fibres. Use the same coordinates along the shaft and tuft.
        float distal=smoothstep(-.006f,.025f,i.rim);
        float variation=saturate((hairs.r-.46f)*1.35f+.70f*i.uv.z+.18f*hairs.b+.04f+pale*.13f);
        base=mix(float3(.045,.018,.012),float3(.306,.129,.056),variation);
        base*=1.f+clamp((hairs.r-.48f)*2.35f,-.6f,.82f);
        float paleBand=.28f*pale+.29f*smoothstep(.66f,.94f,hairs.b);
        base=mix(base,float3(.375,.236,.135),paleBand*(.73f+.4f*variation));
        base=mix(base,base*float3(.86f,1.24f,1.49f)+float3(.018f,.019f,.015f),distal);
        ao=mix(ao,sqrt(ao),.59f);
        float3 axis=normalize(float3(p.z,0,-p.x));
        N=normalize(N+axis*(hairs.y-.5f)*.66f);
        rough=.80f;
        fuzz=.192f;
    }
    float direct=underCrown(p,f,sky,field)*visibility(p+N*.0013f,f,shadows);
    float3 H=normalize(V+L);
    float NoL=saturate(dot(N,L)),NoH=saturate(dot(N,H)),NoV=max(.02f,saturate(dot(N,V)));
    float a=rough*rough,a2=a*a;
    float spec=a2/(3.14159f*pow(NoH*NoH*(a2-1)+1,2.f));
    float k=(rough+1)*(rough+1)*.125f;
    float F=.032f+.968f*pow(1-saturate(dot(H,V)),5.f);
    spec*=F/(4*mix(NoV,1.f,k)*mix(NoL,1.f,k));
    float3 ambient=mix(float3(.24f,.26f,.17f),float3(.75f,.86f,1.04f),saturate(.55f+N.y*.5f));
    float3 sunlight=float3(3.75f,3.13f,2.30f)*direct;
    if(fuzz>0.f) {
        // The long hairs scatter light along the forearm. Spread the wrist
        // highlight so a shallow bend does not read as a narrow stripe.
        float3 radial=normalize(float3(p.x,0,p.z));
        NoL=mix(NoL,saturate(dot(radial,L)),.38f);
        spec*=.38f;
    }
    float3 c=base*ambient*ao + (base+spec)*sunlight*NoL*ao;
    c+=base*(transmission*abs(dot(N,L))+.05f*transmission)*sunlight;
    c+=base*fuzz*pow(1-NoV,2.f)*(1+sunlight);
    float range=length(f.eyeTime.xyz-p);
    c=mix(c,float3(.23,.31,.39),1-exp(-range*.005f));
    c+=float3(.98f,.72f,.35f)*pow(saturate(dot(-V,L)),86.f)*.13f;
    return half4(half3(finishLight(c)),coverage);
}

#if defined(CHECK_GRIPS)
// Test the actual vertex placement on Metal, independent of raster coverage.
kernel void inspectGrips(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                         device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                         uint2 i [[thread_position_in_grid]]) {
    uint part=i.x/4+1;
    float3 p=place(v[i.x],frames[i.y],part,radii).world;
    result[i.y*8+i.x]=float4(p,frames[i.y].paw[part-1].w);
}

// Follow the centre of the forearm in eight-millimetre steps.
// Use the live placement, including the elbow and the surface.
kernel void inspectForearms(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                             device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                             uint2 i [[thread_position_in_grid]]) {
    uint part=i.x<22?1:2;
    float3 p=place(v[i.x],frames[i.y],part,radii).world;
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
    float3 p=place(v,pose,part,radii).world;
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

// Measured crop origins and stem bases in the 2048-square moss atlas.
struct Sprig { float4 root, axis, across; };
constant float4 patches[] = {
    {98,178,227,354}, {555,125,167,996}, {871,110,178,968},
    {1292,325,317,623}, {1694,349,227,354}, {112,1316,311,400},
    {537,1331,341,495}, {995,1275,251,549}, {1440,1318,341,495}
};
constant float bases[] = {224,626,1011,1327,1820,278,679,1152,1582};
struct MossPoint {
    float4 clip [[position]];
    float3 p;
    half3 normal;
    float2 uv;
    half3 tone;
};

inline float loadAt(float3 root,constant Frame& f) {
    float press=0;
    for(uint k=0;k<2;k++){
        float4 a=f.paw[k];
        float3 delta=(root-float3(sin(a.x)*a.z,a.y+.008f,cos(a.x)*a.z))*float3(51,32,51);
        float distance=dot(delta,delta);
        press=max(press,(1-smoothstep(.36f,1.42f,distance))*(1-smoothstep(.0005f,.0065f,a.w)));
    }
    return press;
}

vertex MossPoint sprigVertex(device const Sprig* data [[buffer(0)]],constant Frame& f [[buffer(1)]],
                             uint v [[vertex_id]],uint n [[instance_id]]) {
    Sprig s=data[n];
    float3 delta=s.root.xyz-f.eyeTime.xyz;
    float3 R=normalize(float3(s.root.x,0,s.root.z));
    float distance2=dot(delta,delta);
    MossPoint out={};
    if(distance2>.7f || dot(delta,R)>.023f){
        out.clip=float4(0,0,-1,1);
        return out;
    }
    uint id=uint(s.root.w);
    float4 chart=patches[id];
    float2 q=float2(v&1,v>>1);
    float2 pixel=chart.xy+float2(q.x,1-q.y)*chart.zw;
    float u=(pixel.x-bases[id])/chart.w;
    float wind=.025f*sin(3.1f*f.eyeTime.w+s.root.x*8.f+s.root.y*5.f);
    float3 stem=s.axis.xyz;
    float pressure=loadAt(s.root.xyz,f);
    // Leave the stem base pinned and fold the tip against the grain.
    stem-=R*dot(stem,R)*pressure*.91f;
    stem.y-=pressure*length(s.axis.xyz)*.58f;
    float fade=1-smoothstep(.21f,.69f,distance2);
    float3 p=s.root.xyz+fade*(stem*q.y+s.across.xyz*(u+wind*q.y));
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    out.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    out.p=p;
    out.normal=half3(normalize(R+.59f*normalize(cross(s.axis.xyz,s.across.xyz))));
    out.uv=pixel/2048.f;
    out.tone=half3(q.y,s.across.w,pressure);
    return out;
}

fragment half4 sprigPixel(MossPoint i [[stage_in]],constant Frame& f [[buffer(1)]],
                          texture2d<float> sky [[texture(3)]],depth2d<float> shadow [[texture(6)]],
                          texture2d<float> atlas [[texture(7)]],texture3d<float> field [[texture(8)]]) {
    float4 v=atlas.sample(leafSampler,i.uv);
    float coverage=1.f;
    if(f.feedback.w<0)coverage=smoothstep(.10f,.65f,v.a);
    else if(v.a<.35f)discard_fragment();
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0) return half4(0);
    #endif
    float3 N=float3(i.normal),L=f.light.xyz;
    // Muted roots and translucent, lighter tips.
    float3 c=v.rgb*float3(.60f,.68f,.53f)+float3(.014f,.023f,.004f);
    float3 base=c*mix(.47f,1.16f,float(i.tone.y))*(.36f+.64f*float(i.tone.x));
    float sun=underCrown(i.p,f,sky,field)*visibility(i.p+N*.0009f,f,shadow)*(.08f+.92f*abs(dot(N,L)));
    float3 lit=base*(float3(.50,.57,.50)+float3(1.38,1.15,.76)*sun);
    lit*=1.f-.68f*float(i.tone.z);
    return half4(half3(finishLight(lit)),coverage);
}

// MetalFX writes perceptual BGRA8 into private storage. Read its sRGB view
// at exact pixel centres. The display target performs the final sRGB encode.
fragment half4 presentScaled(Sky i [[stage_in]], texture2d<half, access::read> image [[texture(0)]]) {
    return image.read(uint2(i.p.xy));
}
