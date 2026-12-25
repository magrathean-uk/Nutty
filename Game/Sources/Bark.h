// The wood of the climb: bark of the trunk and the limbs, and torn wood.
#pragma once
#include "Common.h"

// Close bark, laid over the broad chart of the whole trunk. `plates` is colour and, in its fourth
// channel, where pale crusts sit. `form` is slopes, height and open sky. `cushion` is a carpet of
// moss: slopes, height and tint. See Tools/Plates.cpp and Tools/Cushion.cpp.
struct DenseBark { texture2d<float> plates, form, cushion, grain; };
constexpr sampler close(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
// Heights along a ray need no more than the nearest level.
constexpr sampler step1(filter::linear, mip_filter::nearest, address::repeat);
// One tile in metres on the trunk, and the depth from the highest plate to the deepest furrow.
constant float tileWidth=.9425f, furrowDepth=.015f;
// The height at which the drawn mesh, and so the claws, meet the plates.
constant float gripLevel=.74f;

struct Wood {
    float3 colour, normal;
    float dark, roughness, sun;
};
// Two pieces of the same tile, each from another place, meet along a wandering line. The higher
// plate wins there, so no straight join and no repeat shows.
struct Patch { float2 a, b; float share; };
inline Patch patchAt(float turn,float y) {
    float x=turn*6.2831853f;
    float slow=sin(1.3f*y);
    float f=3.2f+1.25f*sin(x+1.9f*y+.8f*slow)+.85f*sin(2.f*x-3.1f*y+1.7f)+.6f*sin(3.f*x+4.7f*y+slow);
    float i=floor(f), k=f-i;
    return {fract(i*float2(.3719f,.6180f)),fract((i+1.f)*float2(.3719f,.6180f)),smoothstep(.465f,.535f,k)};
}
inline float winner(float share,float a,float b) {
    return smoothstep(.3f,.7f,share+(b-a)*2.2f*share*(1.f-share));
}
// Where a piece of bark lies. `q` counts tiles, `T` and `B` point along its two axes, `size` is
// the length of one tile along each in metres.
struct Lie {
    float2 q, qx, qy;
    float3 T, B;
    float2 size;
    Patch pick;
    // The broad chart of the 18 m scan.
    float2 uv, ux, uy;
    // The step in space from one pixel to the next.
    float3 px, py;
    // Radius of the stem in metres, and how far moss likes to sit on it.
    float thick, damp;
};
inline Wood sampleWood(texture2d<float> bark,texture2d<float> grain,DenseBark dense,Lie at,
                       float3 N,float3 V,float3 L,float range) {
    float3 T=normalize(at.T-dot(at.T,N)*N), B=normalize(at.B-dot(at.B,N)*N-dot(at.B,T)*T);
    // Young wood has shallow fissures. They get deeper as the stem thickens.
    float old=smoothstep(.012f,.12f,at.thick);
    float scale=min(at.size.x,at.size.y)/tileWidth;
    float depth=furrowDepth*scale*(.35f+.65f*old);
    float near=1.f-smoothstep(.55f,1.05f,range/max(.4f,scale));
    float facing=max(dot(V,N),.24f);
    float2 eye=float2(dot(V,T),dot(V,B))/at.size;
    // The ray and the shadows keep to the piece that wins here. Only what is seen is mixed.
    float2 piece=at.pick.share>.5f ? at.pick.b : at.pick.a;
    float2 q=at.q;
    float stood=gripLevel;
    float fine=max(min(length(at.qx),length(at.qy)),.35f*max(length(at.qx),length(at.qy)))*4096.f;
    float lod=max(0.f,log2(fine));
    if(near>.01f) {
        // Follow the line of sight down through the plates to the first bark that it meets. The
        // grain is left out: at a low angle it would fold the picture into waves.
        float2 whole=eye*depth*near/facing;
        int steps=max(3,int(mix(7.f,4.f,saturate(dot(V,N)*1.6f))*(.4f+.6f*near)));
        // Hardly a plate stands higher than this, and few furrows are open to the floor.
        float pace=.86f/float(steps), upper=.96f, lower=upper, seen=max(lod,4.2f);
        // How far the ray is above the bark at `upper`, and below it at `lower`.
        float above=0.f, below=0.f;
        for(int i=0;i<steps;i++) {
            lower=upper-pace;
            below=dense.form.sample(step1,piece+at.q+whole*(lower-gripLevel),level(seen)).z-lower;
            if(below>=0.f)break;
            upper=lower;
            above=-below;
        }
        // Then close in between the two along straight lines, which leaves no steps.
        float met=mix(upper,lower,saturate(above/max(1e-5f,above+max(0.f,below))));
        float gap=dense.form.sample(step1,piece+at.q+whole*(met-gripLevel),level(seen)).z-met;
        if(gap>=0.f) {lower=met;below=gap;} else {upper=met;above=-gap;}
        met=mix(upper,lower,saturate(above/max(1e-5f,above+max(0.f,below))));
        q+=whole*(met-gripLevel);
        stood=mix(gripLevel,met,near);
    }
    float2 uv=at.uv+(q-at.q)*(at.size.x>0.f ? float2(length(at.ux)/max(1e-7f,length(at.qx)),length(at.uy)/max(1e-7f,length(at.qy))) : 0.f);
    float2 qx=at.qx, qy=at.qy;
    float4 g=dense.form.sample(close,q+at.pick.a,gradient2d(qx,qy)), g2=g;
    if(at.pick.share>0.f)g2=dense.form.sample(close,q+at.pick.b,gradient2d(qx,qy));
    float w=at.pick.share>0.f ? winner(at.pick.share,g.z,g2.z) : 0.f;
    g=mix(g,g2,w);
    // Laid flat on the trunk, the picture would be drawn out into streaks on every steep face.
    // Let it run on down the face with the height, and see it as squarely as the face is seen.
    float2 skin=q-float2(.28f,.55f)*(stood-gripLevel)*depth/at.size;
    float2 tilt=g.xy*2.f-1.f;
    float turned=dot(V,N)*sqrt(max(.05f,1.f-dot(tilt,tilt)))+dot(V,T)*tilt.x+dot(V,B)*tilt.y;
    float square=mix(1.f,clamp(max(dot(V,N),.05f)/max(turned,.05f),.22f,1.f),near);
    qx.y*=square;qy.y*=square;
    float4 c=dense.plates.sample(close,skin+at.pick.a,gradient2d(qx,qy));
    if(w>.01f)c=mix(c,dense.plates.sample(close,skin+at.pick.b,gradient2d(qx,qy)),w);
    float h=g.z;
    // The dark growth in the scan is patchier than weathered bark. Seen at a low angle its spots
    // would close up into waves.
    c.rgb=mix(c.rgb,float3(.110f,.088f,.060f),.24f+.26f*(1.f-smoothstep(.2f,.55f,dot(V,N))));
    float4 broad=grain.sample(soft,uv,level(max(0.f,lod-1.5f)));
    float4 wide=bark.sample(soft,uv,level(5.f));
    float3 base=c.rgb*mix(float3(1),clamp(wide.rgb/float3(.085f,.062f,.036f),.45f,1.9f),float3(.55f,.5f,.4f));
    base/=1.f+2.6f*max(0.f,dot(base,float3(.24f,.65f,.11f))-.09f);
    // Lichen: its place comes from the broad chart, its outline from the crust of the scan.
    float lichen=1.f-smoothstep(.10f,.47f,broad.a);
    float crust=smoothstep(.62f,.80f,c.a+.30f*lichen-.10f)*smoothstep(.45f,.7f,h);
    base=mix(base,float3(.165f,.172f,.130f)*(.5f+.8f*c.a),crust*(.18f+.42f*lichen));
    // Thin limbs are greyer and smoother.
    float lum=dot(base,float3(.24f,.65f,.11f));
    base=mix(mix(float3(lum),float3(.105f,.094f,.074f),.55f),base,.35f+.65f*old);
    float2 slope=(g.xy*2.f-1.f)*(.45f+.55f*old);
    float ao=mix(1.f,g.w,.55f+.45f*old);
    // Moss fills the furrows first and climbs over the plates where it is dampest.
    float grown=smoothstep(.50f,.86f,broad.a)+at.damp;
    float bed=grown*1.75f-.62f*smoothstep(.25f,.95f,h)-.42f+.25f*(1.f-g.w)+.45f*(c.a-.5f);
    // Grain and dust below the reach of the plates, at 17 pixels per mm, for the last hand's width.
    float speck=1.f-smoothstep(.55f,1.05f,fine);
    if(speck>.01f && bed<.35f) {
        float2 own=float2(skin.x*4.f+.05f*sin(skin.y*25.13f),skin.y*4.f);
        float4 d=dense.grain.sample(close,own,gradient2d(qx*4.f,qy*4.f));
        base*=mix(1.f,clamp(1.f+1.9f*(d.z-.5f),.35f,1.8f),.8f*speck);
        slope+=(d.xy*2.f-1.f)*.38f*speck;
        ao*=mix(1.f,smoothstep(.1f,.5f,d.w)*.35f+.65f,speck);
    }
    float3 n=normalize(N*sqrt(max(.05f,1.f-dot(slope,slope)))+T*slope.x+B*slope.y);
    float rough=.80f+.12f*(1.f-g.w)+.05f*saturate(lod*.2f);

    float sun=1.f;
    if(near>.08f && dot(L,N)>-.1f) {
        // Each plate throws its own small shadow. The sun stands high, so it falls down the trunk.
        float rise=dot(L,N);
        float2 way=float2(dot(L,T),dot(L,B))/at.size;
        float cover=0.f;
                for(uint k=0;k<2;k++) {
            float s=(.0032f+.0085f*float(k))*scale;
            float over=dense.form.sample(step1,piece+q+way*s,level(max(lod,1.f+.4f*float(k)))).z-h-max(rise,.10f)*s/depth;
            cover=max(cover,over/(.05f+4.2f*s/scale));
        }
        sun=1.f-.92f*near*saturate(cover*1.5f);
    }
    if(bed>-.34f) {
        // A carpet lies level with the plates, so it does not follow the furrows down.
        float4 tuft=dense.cushion.sample(close,at.q*4.f,gradient2d(at.qx*4.f,at.qy*4.f));
        float edge=bed+.75f*(tuft.z-.42f);
        float cover=smoothstep(0.f,.16f,edge), body=smoothstep(-.05f,.65f,bed);
        // The bark beside a cushion lies in its shade.
        ao*=1.f-.68f*smoothstep(-.30f,.02f,edge)*(1.f-cover);
        float3 green=mix(float3(.010f,.016f,.004f),float3(.048f,.070f,.018f),saturate(tuft.z*1.2f-.15f));
        green=mix(green,green*float3(1.45f,1.10f,.75f),smoothstep(.45f,.95f,tuft.w));
        green*=.62f+.5f*body;
        // The rim of a cushion turns over towards the bark.
        float swell=grown*1.75f;
        float2 fall=float2(dfdx(swell),dfdy(swell));
        float3 over=(at.px*fall.x/max(1e-9f,dot(at.px,at.px))+at.py*fall.y/max(1e-9f,dot(at.py,at.py)))*.006f;
        over*=1.f/max(1.f,length(over)*1.4f);
        float2 lean=(tuft.xy*2.f-1.f)*.8f+(broad.xy*2.f-1.f)*.7f+slope*.35f*(1.f-body);
        float3 soft3=normalize(N*sqrt(max(.12f,1.f-dot(lean,lean)))+T*lean.x+B*lean.y);
        base=mix(base,green,cover);
        soft3=normalize(soft3-over*(1.f-body));
        n=normalize(mix(n,soft3,cover));
        ao=mix(ao,mix(.30f,1.f,smoothstep(.05f,.7f,tuft.z))*mix(.7f,1.f,body),cover);
        rough=mix(rough,.96f,cover);
        sun=mix(sun,1.f-.5f*(1.f-tuft.z),cover);
    }
    return Wood{base,n,ao,rough,sun};
}
// The height on the tree that a mirrored coordinate of the 18 m scan stands for, near `y`.
inline float unfolded(float v,float y) {
    float s=18.f*(1.f-v);
    float a=s+36.f*round((y-s)/36.f), b=-s+36.f*round((y+s)/36.f);
    return abs(a-y)<abs(b-y) ? a : b;
}

// Bark, kinds 0 and 1. `tone` is the colour of this tree.
inline void barkSurface(thread Surface& s,Raster i,Spot at,constant Frame& f,float3 tone,
                        texture2d<float> bark,texture2d<float> grain,DenseBark dense) {
    float3 p=i.world, own=at.own, V=at.view, L=f.light.xyz, N=s.normal;
    float ao=s.ao, range=length(f.eyeTime.xyz-p);
    // Where the crown keeps out the sun, the plates throw no shadows of their own.
    float3 lamp=s.furrow>0.f ? L : -N;
    float3 around=normalize(float3(own.z,0,-own.x)), up=float3(0,1,0);
    float shaded=.12f*smoothstep(.1f,.9f,-dot(normalize(float3(own.x,0,own.z)+1e-5f),normalize(float3(L.x,0,L.z))));
    // At its foot a limb wears the bark of the trunk. Only the seam between needs both.
    float foot=i.kind<.5f ? 0.f : smoothstep(.40f,.62f,i.rim);
    Wood w{};
    if(i.kind<.5f) {
        Lie lie;
        // The height itself is the chart, so nothing turns round where the scan does.
        lie.q=float2(i.uv.x*2.f,-own.y/tileWidth);
        lie.qx=float2(at.tx.x*2.f,-at.dx.y/tileWidth);
        lie.qy=float2(at.ty.x*2.f,-at.dy.y/tileWidth);
        lie.T=around; lie.B=-up;
        lie.size=float2(3.14159f*length(own.xz),tileWidth);
        lie.pick=patchAt(i.uv.x,own.y);
        lie.uv=i.uv.xy; lie.ux=at.tx; lie.uy=at.ty;
        lie.px=at.dx; lie.py=at.dy;
        lie.thick=.3f; lie.damp=shaded;
        w=sampleWood(bark,grain,dense,lie,N,V,lamp,range);
    } else if(foot<1.f) {
        float det=at.tx.x*at.ty.y-at.ty.x*at.tx.y;
        float over=abs(det)>1e-14f ? 1.f/det : 0.f;
        float3 pu=(at.dx*at.ty.y-at.dy*at.tx.y)*over, pv=(at.dy*at.tx.x-at.dx*at.ty.x)*over;
        constexpr float turns=18.f/tileWidth;
        Lie lie;
        lie.q=float2(i.uv.x,i.uv.y*turns);
        lie.qx=float2(at.tx.x,at.tx.y*turns);
        lie.qy=float2(at.ty.x,at.ty.y*turns);
        float3 anyway=normalize(cross(N,abs(N.y)<.9f ? up : around));
        lie.T=dot(pu,pu)>1e-12f ? normalize(pu) : anyway;
        lie.B=dot(pv,pv)>1e-12f ? normalize(pv) : cross(N,anyway);
        lie.size=clamp(float2(length(pu),length(pv)/turns),.02f,2.f);
        lie.pick=Patch{float2(0),float2(0),0.f};
        lie.uv=i.uv.xy; lie.ux=at.tx; lie.uy=at.ty;
        lie.px=at.dx; lie.py=at.dy;
        lie.thick=i.rim>0.f ? .13f : clamp(i.uv.z,.002f,.3f);
        // Rain and dust stay on the upper side of a limb.
        lie.damp=.42f*smoothstep(.35f,1.f,N.y)*smoothstep(.02f,.07f,lie.thick)-.95f*smoothstep(0.f,.55f,i.rim);
        w=sampleWood(bark,grain,dense,lie,N,V,lamp,range);
    }
    if(foot>0.f){
        float y=unfolded(i.uv.w,own.y), way=abs(unfolded(i.uv.w+.0001f,own.y)-y-.0018f)<.0009f ? 18.f : -18.f;
        Lie lie;
        lie.q=float2(i.uv.z*2.f,-y/tileWidth);
        lie.qx=float2(at.rx.x*2.f,-at.rx.y*way/tileWidth);
        lie.qy=float2(at.ry.x*2.f,-at.ry.y*way/tileWidth);
        lie.T=surfaceU(at.dx,at.dy,lie.qx,lie.qy,around);
        lie.B=surfaceU(at.dx,at.dy,lie.qx.yx,lie.qy.yx,-up);
        lie.size=float2(tileWidth);
        lie.pick=patchAt(i.uv.z,y);
        lie.uv=i.uv.zw; lie.ux=at.rx; lie.uy=at.ry;
        lie.px=at.dx; lie.py=at.dy;
        // Moss thins out before the seam, or it would end there in a line.
        lie.thick=.3f; lie.damp=shaded-.95f*(1.f-smoothstep(.45f,1.f,i.rim));
        Wood root=sampleWood(bark,grain,dense,lie,N,V,lamp,range);
        // The plates that stand more open win the seam, so that it follows the furrows.
        float mixIn=foot>=1.f ? 1.f : smoothstep(.25f,.75f,foot+(root.dark-w.dark)*1.2f*foot*(1.f-foot));
        w.colour=mix(w.colour,root.colour,mixIn);
        w.normal=normalize(mix(w.normal,root.normal,mixIn));
        w.dark=mix(w.dark,root.dark,mixIn);
        w.roughness=mix(w.roughness,root.roughness,mixIn);
        w.sun=mix(w.sun,root.sun,mixIn);
    }
    ao*=w.dark;
    if(f.floor.w>0.f && abs(p.y-f.floor.z)<.24f) {
        // What light the squirrel's own body keeps from the bark under it.
        float2 q=float2(dot(p.xz,float2(cos(f.feedback.x),-sin(f.feedback.x))),p.y-f.floor.z);
        q=(q-float2(.012f*f.look.w,.004f))/float2(.042f,.074f);
        ao*=1.f-.62f*f.floor.w*exp(-dot(q,q))*step(0.f,dot(p.xz,float2(sin(f.feedback.x),cos(f.feedback.x))));
    }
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
            float2 palm=(q-float2(0,.004f))*float2(76.f,50.f);
            float2 wrist=(q-float2(-sign*.004f,-.024f))*float2(74.f,44.f);
            float support=max(.89f*exp(-dot(palm,palm)),.64f*exp(-dot(wrist,wrist)));
            float4 x=(q.x+sign*float4(-.0128f,-.0046f,.0049f,.0134f))*235;
            float4 y=(q.y-float4(.023f,.027f,.029f,.021f))*128;
            float4 d=x*x+y*y;
            float nearest=min(min(d.x,d.y),min(d.z,d.w));
            // A dark seat under each pad, inside a fainter skirt.
            float pads=max(.84f*exp(-nearest),.36f*exp(-.3f*nearest));
            ao*=1.f-max(support,pads)*(1.f-saturate(a.w*61));
        }
    }
    s.base=w.colour*tone;
    s.normal=w.normal;
    s.ao=ao;
    s.rough=w.roughness;
    s.furrow=w.sun;
}
// Exposed end grain inside the torn bark edge, kind 7. The splits narrow
// towards the pith. Keep them off the live collar.
inline void tornSurface(thread Surface& s,Raster i,Spot at,texture2d<float> detail) {
    float3 N=s.normal, base;
    float2 uv=i.uv.xy;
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
    float3 face=normalize(cross(at.dx,at.dy));
    if(dot(face,N)<0)face=-face;
    float3 T=surfaceU(at.dx,at.dy,at.tx,at.ty,float3(1,0,0));
    N=normalize(N+face*.79f+(chip.x-.5f)*T*1.12f+(knot.y-.5f)*cross(N,T)*.8f);
    s.rough=.93f;
    if(dot(N,at.view)<0)N=-N;
    s.base=base;
    s.normal=N;
}
// Rain soaks the bark, holds in its furrows and runs down the grain in a thin film.
inline void barkWet(thread Surface& s,thread Wetness& w,Raster i,Spot at,constant Frame& f,
                    texture2d<float> grain,texture2d<float> detail) {
    float wet=f.weather.y;
    float2 uv=i.uv.xy, chart=float2(1);
    float4 g=grain.sample(tile,uv,gradient2d(at.tx,at.ty));
    // What the open sky hardly reaches is a furrow, and there the water stands.
    float moss=smoothstep(.51f,.92f,g.a), pool=(1.f-smoothstep(.25f,.6f,s.ao))*(1.f-moss);
    float2 run=uv*chart*float2(9.f,11.f)-float2(0,f.eyeTime.w*.13f);
    float film=smoothstep(.58f,.72f,detail.sample(tile,run,gradient2d(at.tx*chart*9.f,at.ty*chart*9.f)).z)
               *smoothstep(.45f,.8f,f.weather.x);
    w.dim=mix(.42f+.2f*pool,-.1f,moss);
    s.base*=mix(float3(1),float3(.96f,1.12f,.86f),moss*wet);
    w.gloss=mix(mix(.44f,.24f,pool),.17f,film);
    w.gloss=mix(w.gloss,s.rough,.8f*moss);
    s.normal=normalize(mix(s.normal,normalize(i.normal.xyz),(.5f*pool+.45f*film)*wet));
    w.shine=(.5f+.4f*pool+.45f*film)*(1.f-.8f*moss);
}
// Light thrown back by the lit trunk and the leaves reaches under the limbs. It comes
// warm and green from below, so the plates and moss keep their form in the shade.
inline float3 barkBounce(Surface s,Raster i,constant Frame& f,float direct,float NoL) {
    float3 G=normalize(i.normal.xyz);
    float under=saturate(max(-1.1f*G.y,2.4f*(1.f-i.normal.w)-.2f))*(1.f-.8f*direct*NoL);
    float turned=saturate(.55f+1.3f*dot(s.normal,normalize(float3(G.x,-1.3f,G.z))));
    return s.base*float3(.33f,.35f,.19f)*(f.ground.xyz/float3(.24f,.26f,.17f))*under*turned*sqrt(s.ao);
}
// The ridges of the bark look wet under the moon: small hard points of light, and a thin cold
// edge where the wood turns away, which draws each limb against the dark.
inline float3 barkMoon(Surface s,constant Frame& f,float direct,float NoH,float NoV) {
    float h2=NoH*NoH, h8=h2*h2*h2*h2, h32=h8*h8*h8*h8;
    float gloss=h32*h32*h8*saturate(s.ao*2.2f-1.2f);
    float edge=(1-NoV)*(1-NoV)*(1-NoV)*saturate(.6f+.6f*s.normal.y);
    return f.sun.xyz*(gloss*(.25f+direct)*.55f+edge*.035f)*f.skylight.w;
}
