#include "Common.h"
#include "Sky.h"
#include "FarWood.h"
#include "Bark.h"
#include "Leaves.h"
#include "Arms.h"
#include "Squirrel.h"
#include "Finds.h"
#include "Moss.h"
#include "Rain.h"
#include "Life.h"

// The parts of the picture have files of their own. Here they are put into place, and here one
// light falls on all that is drawn as solid things.

inline Vertex moveOak(Vertex v,constant Frame& f,device const float4* weights,uint i) {
    // Only the bough and foliage meshes have a table of ring motions.
    if(v.p.w>=6.f && v.p.w<7.f)
        v=bladeSway(v,f.breeze.x/1.13f,weights[i]);
    if((v.p.w>=1.f && v.p.w<2.f) || v.p.w>=6.f)
        v.p.xyz+=bendOak(weights[i],f.breeze);
    return v;
}

// Finds rest on the bark and turn with its face. Chips fly out from the break.
inline Vertex carry(Vertex v,constant Place& at) {
    float3 p=v.p.xyz, n=v.n.xyz;
    float s=sin(at.spin.x),c=cos(at.spin.x);
    if(at.part.x==4) {
        float t=at.spin.w, own=v.uv.w*6.2831853f, k=v.uv.z*6.2831853f;
        float a=t*(5.f+9.f*v.uv.w), sa=sin(a),ca=cos(a);
        p.yz=float2(p.y*ca-p.z*sa,p.y*sa+p.z*ca);
        n.yz=float2(n.y*ca-n.z*sa,n.y*sa+n.z*ca);
        // Up the trunk with the squirrel's push, outwards, then down.
        p+=float3(sin(k*3.f+own)*.9f,2.7f+1.3f*cos(own),.42f+.36f*sin(own))*t*(1.f-.22f*t);
        p.y-=4.9f*t*t;
    }
    p*=at.spin.y;
    v.p.xyz=at.origin.xyz+float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s);
    v.n.xyz=float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
    return v;
}
inline Raster put(Vertex v,constant Frame& f,constant Place& at,device const float* radii,
                  device const float4* weights,uint i) {
    if(at.part.x==5) return squirrelPlace(v,f,weights,i);
    if(at.part.x>2){
        Vertex there=carry(v,at);
        Raster o=seenAt(there.p.xyz,there.n.xyz,there,f);
        o.local=v.p.xyz;
        return o;
    }
    if(at.part.x>0) return armPlace(v,f,at.part.x,radii,weights);
    v=moveOak(v,f,weights,i);
    return seenAt(v.p.xyz+at.origin.xyz,v.n.xyz,v,f);
}
vertex Raster sceneVertex(device const Vertex* v [[buffer(0)]], constant Frame& f [[buffer(1)]],
                          constant Place& at [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],
                          uint i [[vertex_id]]) {
    return put(v[i],f,at,radii,weights,i);
}
vertex float4 depthVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                           constant Place& at [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],
                          uint i [[vertex_id]]) {
    return float4(shadowNdc(put(v[i],f,at,radii,weights,i).world,f),1);
}

fragment half4 scenePixel(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
    texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
    texture2d<float> detail [[texture(2)]],texture2d<float> sky [[texture(3)]],
    texture2d<float> leaf [[texture(4)]],texture2d<float> coat [[texture(5)]],
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]],
    texture2d<float> plates [[texture(13)]],texture2d<float> form [[texture(14)]],texture2d<float> cushion [[texture(15)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0){
        if(i.kind==6.f && leaf.sample(leafSampler,i.uv.xy).a<.46f)discard_fragment();
        return half4(0,0,0,half(i.collar/255.f));
    }
    #endif
    // A tree that comes into view behind the trunk arrives grain by grain.
    if(at.origin.w<1.f && fract(52.9829189f*fract(dot(i.clip.xy,float2(.06711056f,.00583715f))))>=at.origin.w)
        discard_fragment();
    float3 p=i.world, N=normalize(i.normal.xyz),L=f.light.xyz;
    // On the start screen the far trees are lost in the blur of the lens. They come in as the
    // camera swings up.
    if(f.look.w>0.f && dot(p-f.eyeTime.xyz,p-f.eyeTime.xyz)>2.2f
       && fract(52.9829189f*fract(dot(i.clip.xy,float2(.06711056f,.00583715f))))<f.look.w*1.6f)discard_fragment();
    // Nothing is seen through the forest floor.
    if(p.y<f.eyeTime.y-f.floor.x)discard_fragment();
    float3 V=normalize(f.eyeTime.xyz-p);
    float3 dx=dfdx(p),dy=dfdy(p);
    float2 tx=dfdx(i.uv.xy),ty=dfdy(i.uv.xy);
    float2 rx=dfdx(i.uv.zw),ry=dfdy(i.uv.zw);
    // The bark's own frame: the charts and the shade of the crown belong to one tree.
    float3 own=at.part.x==0 ? p-at.origin.xyz : p;
    Spot spot{own,V,dx,dy,tx,ty,rx,ry};
    Surface s;
    s.base=0;
    s.normal=N;
    s.ao=i.normal.w;
    bool wood=i.kind<1.5f, arm=i.kind>1.5f && i.kind<5.5f, blade=i.kind>5.5f && i.kind<6.5f, find=i.kind>7.5f;
    if(find){
        float3 axis=surfaceU(dx,dy,tx,ty,normalize(float3(p.z,0,-p.x)));
        FindLook look=findLook(i.kind,i.uv,i.local,N,axis,V,f.eyeTime.w,detail);
        s.base=look.base;
        s.normal=look.normal;
        s.rough=look.rough;
        s.transmission=look.transmission;
        s.glow=look.glow;
    } else if(wood) barkSurface(s,i,spot,f,at.tone.xyz,bark,grain,DenseBark{plates,form,cushion,detail});
    else if(blade) leafSurface(s,i,spot,f,leaf,at.tone.w);
    else if(arm) armSurface(s,i,f,coat);
    else tornSurface(s,i,spot,detail);
    // Rain soaks what it reaches: deeper colour, a tighter shine and water held in the furrows.
    if(f.weather.y>0.f) {
        float wet=f.weather.y;
        Wetness w;
        if(wood) barkWet(s,w,i,spot,f,grain,detail);
        else if(i.kind==2.f || i.kind==5.f) armWet(s,w,i,f,coat);
        else if(find) w=Wetness{.12f,.1f,1.4f};
        s.base=max(mix(float3(dot(s.base,float3(.24f,.65f,.11f))),s.base,1.f+.3f*wet),0.f)*(1.f-w.dim*wet);
        s.rough=mix(s.rough,w.gloss,wet);
        float3 R=reflect(-V,s.normal);
        float fresnel=.03f+.2f*pow(1.f-saturate(dot(s.normal,V)),5.f);
        s.glow+=f.skylight.rgb*(fresnel*w.shine*wet*s.ao*(.2f+.8f*saturate(.6f*R.y+.4f)));
    }
    N=s.normal;
    // A thin blade takes its shadow from the sunward face, or it would
    // shade its own underside and let no light through.
    float3 lift=blade ? (dot(N,L)<0 ? -N : N)*.0013f+L*.002f : N*.0013f;
    float direct=underCrown(own,f,sky,field)*visibility(p+lift,f,shadows)*s.furrow;
    float3 H=normalize(V+L);
    float NoL=saturate(dot(N,L)),NoH=saturate(dot(N,H)),NoV=max(.02f,saturate(dot(N,V)));
    float a=s.rough*s.rough,a2=a*a;
    float spec=a2/(3.14159f*pow(NoH*NoH*(a2-1)+1,2.f));
    float k=(s.rough+1)*(s.rough+1)*.125f;
    float F=.032f+.968f*pow(1-saturate(dot(H,V)),5.f);
    spec*=F/(4*mix(NoV,1.f,k)*mix(NoL,1.f,k));
    float3 ambient=mix(f.ground.xyz,f.skylight.xyz,saturate(.55f+N.y*.5f));
    float3 sunlight=f.sun.xyz*direct;
    // The squirrel's own arms keep more of the light at night, or they are lost on the bark.
    ambient*=1.f+(arm ? 2.5f+9.f*s.fuzz : 0.f)*f.skylight.w*f.skylight.w;
    if(s.fuzz>0.f) {
        // The long hairs scatter light along the forearm. Spread the wrist
        // highlight so a shallow bend does not read as a narrow stripe.
        float3 radial=normalize(float3(p.x,0,p.z));
        NoL=mix(NoL,saturate(dot(radial,L)),.38f);
        spec*=.38f;
    }
    float3 c=s.base*ambient*s.ao + (s.base+spec)*sunlight*NoL*s.ao;
    if(wood) c+=barkBounce(s,i,f,direct,NoL);
    c+=s.base*(s.transmission*abs(dot(N,L))+.05f*s.transmission)*sunlight;
    if(blade) c=leafLight(c,s,V,L,sunlight);
    c+=s.base*s.fuzz*pow(1-NoV,2.f)*(1-.5f*f.skylight.w+sunlight);
    c+=s.glow;
    // Everything that only the night does, behind one branch: by day it costs a test.
    if(f.skylight.w>0.f) {
        float3 night=c;
        if(find) {
            // Finds catch the moon: a hard point on the shell and a pale rim, over a little of
            // their own colour.
            float h2=NoH*NoH, h8=h2*h2*h2*h2, rim=(1-NoV)*(1-NoV);
            night+=(f.sun.xyz*(h8*h8*h8*h8*h8*.6f+rim*.10f)+s.base*.12f)*f.skylight.w;
        } else {
            if(wood) night+=barkMoon(s,f,direct,NoH,NoV);
            // Under the moon colour all but goes: leaves and bark turn slate, the paws keep some
            // of their chestnut.
            float drain=blade ? .72f : arm ? .3f : .45f;
            night=mix(night,dot(night,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),drain*f.skylight.w);
        }
        c=night;
    }
    float range=length(f.eyeTime.xyz-p);
    float3 haze=max(float3(.23,.31,.39)+(f.skylight.xyz-noonSky)*.30f+(f.sun.xyz-noonSun)*.02f, 0.f);
    haze=mix(haze,float3(.30f,.20f,.14f),warmth(f.sun.xyz)*.6f);
    haze=mix(haze,float3(.028f,.055f,.105f),f.skylight.w*(1.f-.5f*warmth(f.sun.xyz)));
    c=mix(c,haze,1-exp(-range*.005f));
    // Lower down it is darker and damper, darkest where a trunk enters the floor.
    float above=p.y-f.eyeTime.y+f.floor.x;
    if(above<3.f) {
        c*=1.f-.55f*exp(-1.9f*max(0.f,above));
        c=mix(c,deepMist(f),(1.f-exp(-.007f*range))*smoothstep(3.f,10.f,f.floor.x)*(1.f-above/3.f));
    }
    float3 halo=mix(float3(.98f,.72f,.35f),float3(.40f,.56f,.90f),f.skylight.w);
    // The glow lies in the air towards the sun, not on the bark in front of the nose.
    c+=halo*pow(saturate(dot(-V,L)),86.f)*.13f*f.sun.w*smoothstep(1.f,7.f,range);
    return half4(half3(finishLight(c,f.ground.w)),s.coverage);
}

// MetalFX writes perceptual BGRA8 into private storage. Read its sRGB view
// at exact pixel centres. The display target performs the final sRGB encode.
fragment half4 presentScaled(Sky i [[stage_in]], texture2d<half, access::read> image [[texture(0)]]) {
    return image.read(uint2(i.p.xy));
}
