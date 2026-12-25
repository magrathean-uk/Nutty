#include "Common.h"
#include "Sky.h"
#include "FarWood.h"
#include "Bark.h"
#include "Leaves.h"
#include "Arms.h"
#include "Squirrel.h"
#include "Finds.h"
#include "Moss.h"
#include "Birch.h"
#include "Snow.h"
#include "Crown.h"
#include "Cherry.h"
#include "Rain.h"
#include "Shade.h"
#include "Life.h"
#include "Robin.h"
#include "Bee.h"
#include "Tracing.h"
#include "Pine.h"
#include "Veils.h"
#include "Visitor.h"
#include "Dust.h"
#include "Lens.h"

// The parts of the picture have files of their own. Here they are put into place, and here one
// light falls on all that is drawn as solid things.

inline Vertex moveOak(Vertex v,constant Frame& f,device const float4* weights,uint i) {
    // Only the boughs have a table of ring motions.
    if((v.p.w>=1.f && v.p.w<2.f) || v.p.w>=6.f)
        v.p.xyz+=bendOak(weights[i],f.breeze);
    return v;
}

// Finds rest on the bark and turn with its face. Chips fly out from the break.
inline Vertex carry(Vertex v,constant Place& at,constant Frame& f) {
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
    } else if(v.p.w==11.f) {
        // The winged seeds twirl on their thread, faster when the wind takes them. FindModels has the same line.
        float a=f.breeze.x*2.6f+1.1f*sin(f.breeze.x*.71f+at.spin.z)+at.spin.z*2.f, sa=sin(a), ca=cos(a);
        p.z-=.027f;
        p.xz=float2(p.x*ca+p.z*sa,p.z*ca-p.x*sa);
        n.xz=float2(n.x*ca+n.z*sa,n.z*ca-n.x*sa);
        p.z+=.027f;
    }
    p*=at.spin.y;
    v.p.xyz=at.origin.xyz+float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s);
    v.n.xyz=float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
    return v;
}
inline Raster put(Vertex v,constant Frame& f,constant Place& at,device const float* radii,
                  device const float4* weights,uint i) {
    if(at.part.x==5 || (at.part.x>0 && at.part.x<3)) {
        // Laid out where the trunk is straight, then carried to where the squirrel is.
        constant Frame& straight=frameOf(at,f);
        Raster o=at.part.x==5 ? squirrelPlace(v,straight,weights,i) : armPlace(v,straight,at.part.x,radii,weights);
        if(at.grow.y>0) {
            o.world=outward(o.world,f);
            o.normal.xyz=outwardWay(o.normal.xyz,f);
        }
        return o;
    }
    float2 lean;
    if(at.part.x>2){
        Vertex there=carry(v,at,f);
        float3 on=grown(there.p.xyz,at.grow.x,f,lean);
        Raster o=seenAt(on,leant(lean,there.n.xyz),there,f);
        o.local=v.p.xyz;
        return o;
    }
    float3 lift=snowLift(v,f);
    v=moveOak(v,f,weights,i);
    v.p.xyz+=lift;
    float3 own=v.p.xyz+at.origin.xyz, on=grown(own,at.grow.x,f,lean);
    Raster o=seenAt(on,leant(lean,v.n.xyz),v,f);
    o.local=own;
    o.lean=half2(lean);
    return o;
}
// For wood `part.y` holds two things: its lowest bit is set for the packed corners of a trunk, and from the
// fifth bit on it says which kind of tree it is. See Placement.
inline bool packedTrunk(constant Place& at) {return at.part.x==0 && (at.part.y&1u);}
vertex Raster sceneVertex(device const Vertex* v [[buffer(0)]], constant Frame& f [[buffer(1)]],
                          constant Place& at [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],
                          uint i [[vertex_id]]) {
    // The climbed trunk has a tighter vertex of its own.
    Raster o=put(packedTrunk(at) ? unpacked(((device const TrunkPoint*)v)[i]) : v[i],f,at,radii,weights,i);
    o.light=at.part.x==0 && at.part.z>0 ? openLight(((device const uint*)weights)[at.part.z+i]) : half4(1,0,0,1);
    o.air=half4(airAt(o.world,f));
    o.broad=half(crownBroad(at.part.x==0 ? inCrown(o.local,at) : homeward(o.world,f),f,sky));
    return o;
}
vertex float4 depthVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                           constant Place& at [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],
                          uint i [[vertex_id]]) {
    return float4(shadowNdc(put(packedTrunk(at) ? unpacked(((device const TrunkPoint*)v)[i]) : v[i],f,at,radii,weights,i).world,f),1);
}

// Open sky and open sun, as far as the animal goes.
inline float2 underAnimal(float3 p,constant Frame& f,texture2d_array<float> sky,texture2d_array<float> sun) {
    float2 left=1.f;
    for(uint k=0;k<3;k++) {
        float4 lap=f.lap[k];
        float y=(p.y-lap.y)/max(lap.w,1e-4f);
        if(f.laid[k]<=0.f || abs(y)>=1.f)continue;
        float x=atan2(p.x,p.z)-lap.x;
        x=(x-6.2831853f*round(x/6.2831853f))/lap.z;
        if(abs(x)>=1.f)continue;
        float2 st=float2(x,y)*.5f+.5f;
        // The map fades out before its edge.
        float there=f.laid[k]*smoothstep(1.f,.86f,max(abs(x),abs(y)));
        // Each of four neighbours holds a quarter of the rays to the sky. Their mean holds them all.
        float2 o=.5f/float2(sky.get_width(),sky.get_height());
        float open=.25f*(sky.sample(leafSampler,st+o,k,level(0)).r+sky.sample(leafSampler,st-o,k,level(0)).r
                         +sky.sample(leafSampler,st+float2(o.x,-o.y),k,level(0)).r+sky.sample(leafSampler,st+float2(-o.x,o.y),k,level(0)).r);
        left*=mix(float2(1),float2(open,sun.sample(leafSampler,st,k,level(0)).r),there);
    }
    return left;
}

// `solid` is for whole wood in play. It throws no pixel away, so the chip can settle what lies in front
// before it works out any light.
template<int KIND=0> inline half4 sceneLight(Raster i,constant Frame& f,constant Place& at,texture2d<float> bark,texture2d<float> grain,
    texture2d<float> detail,texture2d<float> coat,depth2d<float> shadows,texture3d<float> field,
    texture2d<float> plates,texture2d<float> form,texture2d<float> cushion,texture2d<float> bare,
    texture2d_array<float> lapSky,texture2d_array<float> lapSun,texture2d<float> crown,
    texture2d_array<float> rinds,texture2d_array<float> rindForms,texture2d<float> growths,bool solid) {
    constexpr bool birch=KIND==2;
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0){
        return half4(0,0,0,half(i.collar/255.f));
    }
    #endif
    float3 p=i.world, N=normalize(i.normal.xyz),L=f.light.xyz, face=N;
    // A tree that comes into view behind the trunk arrives grain by grain. On the start screen the far
    // trees are lost in the blur of the lens, and come in as the camera swings up.
    float there=1.f;
    if(!solid) {
        there=at.origin.w;
        if(f.look.w>0.f && dot(p-f.eyeTime.xyz,p-f.eyeTime.xyz)>2.2f)there=min(there,1.f-f.look.w*1.6f);
        there=grained(i.clip.xy,there,f);
        if(there<=0.f)discard_fragment();
    }
    // Nothing is seen through the forest floor.
    if(!solid && p.y<f.eyeTime.y-f.floor.x)discard_fragment();
    float3 V=normalize(f.eyeTime.xyz-p);
    float3 dx=dfdx(p),dy=dfdy(p);
    float2 tx=dfdx(i.uv.xy),ty=dfdy(i.uv.xy);
    float2 rx=dfdx(i.uv.zw),ry=dfdy(i.uv.zw);
    // The bark's own frame: the charts and the shade of the crown belong to one tree.
    float3 own=at.part.x==0 ? i.local-at.origin.xyz : homeward(p,f);
    bool wood=i.kind<1.5f;
    float2 lean=float2(i.lean);
    Spot spot{own,V,dx,dy,L,tx,ty,rx,ry};
    Surface s;
    s.base=0;
    s.normal=N;
    s.ao=i.normal.w;
    if(wood) {
        // Bark is made on the straight tree. Only what comes out of it, the way it looks, leans with the trunk.
        spot.view=upright(lean,V);
        spot.light=upright(lean,L);
        spot.dx=dfdx(i.local);
        spot.dy=dfdy(i.local);
        s.normal=upright(lean,N);
    }
    // Nearly a third of the bark lies in the deepest shade of the crown. What little sun the map leaves
    // there is part of the soft light, and all that follows from the sun can be left out.
    // What the animal itself keeps from the bark round it.
    float2 under=wood ? underAnimal(i.local,f,lapSky,lapSun) : float2(1);
    float3 crowned=at.part.x==0 ? inCrown(i.local,at) : own;
    float2 veils=float2(0,1);
    float direct=0.f;
    // Bark that looks away from the sun gets none, whatever hangs before it. The moon's light is spread wider.
    if(!wood || f.skylight.w>0.f || dot(face,L)>-.10f) {
        direct=under.y*float(i.broad)*woodSpots(crowned,f,field);
        if(direct>.035f) {
            veils=crownVeils(crowned,f,field);
            direct*=veils.x*mix(.62f,1.f,veils.y);
        }
        direct=saturate((direct-.035f)*1.036f);
    }
    s.furrow=direct>0.f ? 1.f : 0.f;
    bool arm=i.kind>1.5f && i.kind<5.5f, find=i.kind>7.5f;
    if(find){
        float3 axis=surfaceU(dx,dy,tx,ty,normalize(float3(p.z,0,-p.x)));
        FindLook look=findLook(i.kind,i.uv,i.local,N,axis,V,L,f.eyeTime.w,detail);
        s.base=look.base;
        s.normal=look.normal;
        s.rough=look.rough;
        s.transmission=look.transmission;
        s.glow=look.glow;
    } else if(wood && birch) birchSurface(s,i,spot,f,at.spin,DenseBark{plates,form,cushion,detail,bare,rinds,rindForms,growths},PaperBark{bare,cushion,bark});
    else if(wood && KIND==3) cherrySurface(s,i,spot,f,at.spin,bark,DenseBark{plates,form,cushion,detail,bare,rinds,rindForms,growths});
    else if(wood) barkSurface<(KIND==1 ? 1 : 0)>(s,i,spot,f,at.tone.xyz,at.spin,bark,grain,DenseBark{plates,form,cushion,detail,bare,rinds,rindForms,growths});
    else if(arm) armSurface(s,i,f,coat);
    else tornSurface(s,i,spot,detail);
    if(wood)s.normal=leant(lean,s.normal);
    // Rain soaks what it reaches: deeper colour, a tighter shine and water held in the furrows.
    if(f.weather.y>0.f) {
        float wet=f.weather.y;
        Wetness w;
        if(wood && (birch || KIND==3)) birchWet(w,s);
        else if(wood) barkWet(s,w,i,spot,f,grain,detail);
        else if(i.kind==2.f || i.kind==5.f) armWet(s,w,i,f,coat);
        else if(find) w=Wetness{.12f,.1f,1.4f};
        s.base=max(mix(float3(dot(s.base,float3(.24f,.65f,.11f))),s.base,1.f+.3f*wet),0.f)*(1.f-w.dim*wet);
        s.rough=mix(s.rough,w.gloss,wet);
        float3 R=reflect(-V,s.normal);
        float fresnel=.03f+.2f*pow(1.f-saturate(dot(s.normal,V)),5.f);
        // Water mirrors what is really overhead: dark leaves, and the bright gaps between them. The
        // rougher it lies, the more they run into each other. Where wood or the animal stands over it, it is dark.
        float gaps=crown.sample(soft,panorama(R),level(1.5f+5.f*s.rough)).b;
        float mirrored=mix(.10f,2.6f,smoothstep(.22f,.80f,gaps))*saturate(.8f*R.y+.35f);
        float clear=wood ? float(i.light.x)*under.x : 1.f;
        s.glow+=f.skylight.rgb*(fresnel*w.shine*wet*s.ao*mirrored*clear);
    }
    if(wood)snowOnBark(s,i,spot,f,detail,direct);
    N=s.normal;
    float3 lift=N*.0013f;
    if(direct>0.f) {
        direct*=s.furrow;
        float map=1.f;
        if(wood)map=dot(face,L)>-.10f ? (dot(p-f.eyeTime.xyz,p-f.eyeTime.xyz)<20.f ? softVisibility(p+face*.0013f,face,f,shadows) : visibility(p+face*.006f,f,shadows))*smoothstep(-.10f,.05f,dot(face,L)) : 0.f;
        else map=visibility(p+lift,f,shadows);
        // Beyond the layers of the crown's shade the rays know the shade of the limbs, as it is with no wind.
        direct*=map*mix(1.f,float(i.light.w),f.about.w*(1.f-veils.y));
    }
    float3 H=normalize(V+L);
    float NoL=saturate(dot(N,L)),NoH=saturate(dot(N,H)),NoV=max(.02f,saturate(dot(N,V)));
    float a=s.rough*s.rough,a2=a*a;
    float spec=a2/(3.14159f*pow(NoH*NoH*(a2-1)+1,2.f));
    float k=(s.rough+1)*(s.rough+1)*.125f;
    float F=.032f+.968f*pow(1-saturate(dot(H,V)),5.f);
    spec*=F/(4*mix(NoV,1.f,k)*mix(NoL,1.f,k));
    float3 ambient=mix(f.ground.xyz,f.skylight.xyz,saturate(.55f+N.y*.5f));
    // What the crown and the lit trunks round about scatter fills the shade: warm, and from all sides.
    // Skylight alone, as in the open, would leave bark in the shade blue and flat. A little of its blue stays,
    // for that is what makes the sun beside it warm.
    // Between so many leaves a low sun loses much of its red. More of it comes from the sunny side, which
    // keeps a trunk round in the shade.
    if(!arm) {
        float3 strewn=mix(float3(dot(f.sun.xyz,float3(.25f,.62f,.13f))),f.sun.xyz,.62f);
        ambient=ambient*float3(.92f,.95f,.96f)+strewn*float3(.033f,.032f,.022f)*((1.f-.6f*f.weather.x)*(.50f+.68f*saturate(.5f+.5f*dot(N,L))));
    }
    ambient+=lowSun(N,f);
    float below=0.f;
    if(wood) {
        // What stands over this place keeps the sky from it and sends its own light instead.
        float3 light=float3(i.light.xyz);
        // What looks down sees the dark floor of the wood and not the sky. The old guess at the light from
        // below goes where the rays have found the true one.
        below=saturate(-1.2f*normalize(i.normal.xyz).y)*(1.f-f.skylight.w);
        ambient*=1.f-.42f*below;
        // The relief of the bark has shaded its furrows already, so a trunk in the open counts as open. Wood
        // in the way is itself lit by the sky, and hands on a good quarter of that.
        ambient=ambient*mix(float3(.30f,.27f,.22f),float3(1),saturate(1.18f*light.x))+f.sun.xyz*(barkGlow*light.y+leafGlow*light.z);
        // Under the animal the little light that is left comes back from its fur. Most light in a wood comes
        // from high up and not evenly from all round, so what covers a place takes more than its share.
        // From behind one sees the bark beside the animal, where the shade is thin, so it is drawn deeper there.
        under.x*=under.x*mix(1.f,under.x,f.laid.z);
        ambient*=mix(float3(.085f,.055f,.038f),float3(1),under.x);
    }
    float3 sunlight=sunlit(f)*direct;
    // What is left behind a leaf came through it, and is green.
    if(wood)sunlight*=mix(float3(1),float3(1.05f,2.1f,.50f),smoothstep(.20f,.05f,veils.x)*(1.f-f.skylight.w));
    // What hangs over keeps all of it, or a burr right above the eye would be a black hole.
    if(wood)ambient*=mix(mix(shadeSky,2.4f,below),1.f,f.skylight.w);
    // The squirrel's own arms keep more of the light at night, or they are lost on the bark.
    // By day too they lie in the shade of the head, and a little more of the sky draws them on the bark.
    if(arm)ambient*=1.f+.35f*(1.f-f.skylight.w);
    ambient*=1.f+(arm ? 2.5f+9.f*s.fuzz : 0.f)*f.skylight.w*f.skylight.w;
    if(s.fuzz>0.f) {
        // The long hairs scatter light along the forearm. Spread the wrist
        // highlight so a shallow bend does not read as a narrow stripe.
        float3 radial=normalize(float3(own.x,0,own.z));
        NoL=mix(NoL,saturate(dot(radial,L)),.38f);
        spec*=.38f;
    }
    float3 c=s.base*ambient*s.ao + (s.base+spec)*sunlight*NoL*s.ao;
    if(wood) c+=barkBounce(s,i,f,direct,NoL)*(mix(.30f,1.f,float(i.light.x))*mix(.06f,1.f,under.x)*(1.f-.55f*below));
    c+=s.base*(s.transmission*abs(dot(N,L))+.05f*s.transmission)*sunlight;
    c+=s.base*s.fuzz*pow(1-NoV,2.f)*(1-.5f*f.skylight.w+sunlight);
    c+=s.glow;
    // Everything that only the night does, behind one branch: by day it costs a test.
    if(f.skylight.w>0.f) {
        float3 night=c;
        if(find) {
            // Finds catch the moon: a hard point on the shell and a pale rim, over a little of
            // their own colour.
            float h2=NoH*NoH, h8=h2*h2*h2*h2, rim=(1-NoV)*(1-NoV);
            night+=(f.sun.xyz*(h8*h8*h8*h8*h8*.6f+rim*.10f)+s.base*(i.kind<11.5f ? .10f : .02f))*f.skylight.w;
            if(i.kind>14.5f)night=mix(night,dot(night,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.3f),.55f*f.skylight.w);
        } else {
            if(wood) night+=barkMoon(s,f,direct,NoH,NoV);
            // A limb stands out from the trunk behind it: that is what the squirrel must dodge.
            if(i.kind>=1.f && wood) night+=(s.base*.95f+.010f)*f.sun.xyz*(moonSide(N,f)*(.25f+.75f*s.ao)*f.skylight.w);
            // Under the moon colour all but goes: leaves and bark turn slate, the paws keep some
            // of their chestnut.
            float drain=arm ? .3f : .45f;
            night=moonlit(night,drain,f);
        }
        c=night;
    }
    c=c*float(i.air.w)+float3(i.air.rgb);
    return half4(half3(finishLight(c,f.ground.w)),s.coverage*there);
}
fragment half4 scenePixel(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
    texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
    texture2d<float> detail [[texture(2)]],
    texture2d<float> coat [[texture(5)]],
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]],
    texture2d<float> plates [[texture(13)]],texture2d<float> form [[texture(14)]],texture2d<float> cushion [[texture(15)]],
    texture2d<float> bare [[texture(12)]],
    texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]],
    texture2d<float> crown [[texture(3)]],
    texture2d_array<float> rinds [[texture(HIGH(38))]],texture2d_array<float> rindForms [[texture(HIGH(39))]],texture2d<float> growths [[texture(HIGH(40))]]) {
    return sceneLight(i,f,at,bark,grain,detail,coat,shadows,field,plates,form,cushion,bare,lapSky,lapSun,crown,rinds,rindForms,growths,false);
}
fragment half4 solidPixel(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
    texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
    texture2d<float> detail [[texture(2)]],
    texture2d<float> coat [[texture(5)]],
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]],
    texture2d<float> plates [[texture(13)]],texture2d<float> form [[texture(14)]],texture2d<float> cushion [[texture(15)]],
    texture2d<float> bare [[texture(12)]],
    texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]],
    texture2d<float> crown [[texture(3)]],
    texture2d_array<float> rinds [[texture(HIGH(38))]],texture2d_array<float> rindForms [[texture(HIGH(39))]],texture2d<float> growths [[texture(HIGH(40))]]) {
    return sceneLight(i,f,at,bark,grain,detail,coat,shadows,field,plates,form,cushion,bare,lapSky,lapSun,crown,rinds,rindForms,growths,true);
}

#include "Kinds.h"

// MetalFX writes perceptual BGRA8 into private storage. Read its sRGB view
// at exact pixel centres. The display target performs the final sRGB encode.
fragment half4 presentScaled(Sky i [[stage_in]], texture2d<half, access::read> image [[texture(0)]]) {
    return image.read(uint2(i.p.xy));
}
