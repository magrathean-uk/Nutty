// The wood of the climb: bark of the trunk and the limbs, and torn wood.
#pragma once
#include "Common.h"

// Close bark, laid over the broad chart of the whole trunk. `plates` is colour and, in its fourth
// channel, where pale crusts sit. `form` is slopes, height and open sky. `cushion` is a carpet of
// moss: slopes, height and tint. See Tools/Plates.cpp and Tools/Cushion.cpp.
struct DenseBark { texture2d<float> plates, form, cushion, grain; };
constexpr sampler close(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(2));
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
// The trunk wears pieces of one tile, each from another place, so that no repeat shows. Only in the
// finger's breadth where two of them meet are both read. The higher plate wins there, so the join
// follows the furrows. `share` is the part of the other piece, one half on the line itself.
struct Patch { float2 from, other; float share; };
inline Patch patchAt(float turn,float y,float3 px,float3 py) {
    float x=turn*6.2831853f;
    float slow=sin(1.3f*y);
    float f=3.2f+.62f*sin(x+1.9f*y+.8f*slow)+.42f*sin(2.f*x-3.1f*y+1.7f)+.3f*sin(3.f*x+4.7f*y+slow)+.035f*sin(9.f*x+31.f*y);
    // How fast that changes in a metre, so that a join is as wide wherever it runs.
    float pace=max(abs(dfdx(f))/max(1e-6f,length(px)),abs(dfdy(f))/max(1e-6f,length(py)));
    float i=round(f), wide=clamp(.016f*pace,.0004f,.2f), next=f<i ? i-1.f : i+1.f;
    float2 stride=float2(.3719f,.6180f);
    return {fract(i*stride),fract(next*stride),.5f*saturate(1.f-(.5f-abs(f-i))/wide)};
}
inline float winner(float share,float a,float b) {
    return smoothstep(.3f,.7f,share+(b-a)*2.4f*share*(1.f-share));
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
    // Radius of the stem in metres, and how far moss likes to sit on it.
    float thick, damp;
    // How much moss this tree carries.
    float moss;
};
inline float plateAt(DenseBark dense,Patch pick,float2 q,float seen) {
    float a=dense.form.sample(step1,pick.from+q,level(seen)).z;
    if(pick.share<=0.f)return a;
    float b=dense.form.sample(step1,pick.other+q,level(seen)).z;
    return mix(a,b,winner(pick.share,a,b));
}
// How much moss a tree carries, 0 to 1. The pale dry oaks have almost none, the green ones most.
// MossBeds in Oak.swift has the same sum. Change both together.
inline float mossy(float3 tone) {
    return saturate(.42f+1.6f*(tone.g-.5f*(tone.r+tone.b))-.9f*(tone.g-1.f));
}
inline Wood sampleWood(texture2d<float> bark,texture2d<float> grain,DenseBark dense,Lie at,
                       float3 N,float3 V,float3 L,float range) {
    float3 T=normalize(at.T-dot(at.T,N)*N), B=normalize(at.B-dot(at.B,N)*N-dot(at.B,T)*T);
    // Young wood has shallow fissures. They get deeper as the stem thickens.
    float old=smoothstep(.012f,.12f,at.thick);
    float scale=min(at.size.x,at.size.y)/tileWidth;
    float depth=furrowDepth*scale*(.35f+.65f*old);
    float near=1.f-smoothstep(.65f,1.5f,range/max(.4f,scale));
    float NoV=dot(V,N), facing=max(NoV,.24f);
    // Where the stem turns away, one step down the line of sight would leap over whole plates.
    near*=smoothstep(.10f,.40f,NoV);
    float2 q=at.q, qx=at.qx, qy=at.qy;
    float stood=gripLevel;
    float fine=max(min(length(qx),length(qy)),.35f*max(length(qx),length(qy)))*4096.f;
    float lod=max(0.f,log2(fine));
    if(near>.01f) {
        // Follow the line of sight down through the plates to the first bark that it meets. The
        // grain is left out: at a low angle it would fold the picture into waves.
        float2 whole=float2(dot(V,T),dot(V,B))/at.size*(depth*near/facing);
        float seen=max(lod,4.2f);
        // One reading for every texel and a half that the ray crosses. More would show nothing new.
        // Their spacing changes smoothly, or a line would show wherever one more is added.
        float steps=clamp(length(whole)*.86f*4096.f*.67f*exp2(-seen),2.f,5.f);
        // Hardly a plate stands higher than this, and few furrows are open to the floor.
        float pace=.86f/steps, upper=.96f, lower=upper;
        // How far the ray is above the bark at `upper`, and below it at `lower`.
        float above=0.f, below=0.f;
        for(float i=0.f;i<steps;i+=1.f) {
            lower=upper-pace;
            below=plateAt(dense,at.pick,at.q+whole*(lower-gripLevel),seen)-lower;
            if(below>=0.f)break;
            upper=lower;
            above=-below;
        }
        // Then close in between the two along straight lines, which leaves no steps.
        float met=mix(upper,lower,saturate(above/max(1e-5f,above+max(0.f,below))));
        // The last look is a closer one, or the edge of a plate would be as soft as putty.
        float gap=plateAt(dense,at.pick,at.q+whole*(met-gripLevel),max(lod,2.6f))-met;
        if(gap>=0.f) {lower=met;below=gap;} else {upper=met;above=-gap;}
        met=mix(upper,lower,saturate(above/max(1e-5f,above+max(0.f,below))));
        q+=whole*(met-gripLevel);
        stood=mix(gripLevel,met,near);
    }
    float2 uv=at.uv+(q-at.q)*(at.size.x>0.f ? float2(length(at.ux)/max(1e-7f,length(at.qx)),length(at.uy)/max(1e-7f,length(at.qy))) : 0.f);
    // Close by, slopes are read a little coarser than the pixel. What is smaller comes from the
    // grain, and this scan would only add soft spots there.
    float ease=clamp(1.1f/max(fine,.2f),1.f,1.8f);
    qx*=ease;qy*=ease;
    float4 g=dense.form.sample(close,q+at.pick.from,gradient2d(qx,qy));
    float won=0.f;
    if(at.pick.share>0.f) {
        float4 g2=dense.form.sample(close,q+at.pick.other,gradient2d(qx,qy));
        won=winner(at.pick.share,g.z,g2.z);
        g=mix(g,g2,won);
    }
    // Laid flat on the trunk, the picture would be drawn out into streaks on every steep face.
    // Let it run on down the face with the height, and see it as squarely as the face is seen.
    // Only along the trunk: across it, one wall of each furrow would be drawn out still further.
    float2 tilt=g.xy*2.f-1.f;
    float2 skin=q-float2(0.f,.95f)*(stood-gripLevel)*depth/at.size;
    float turned=NoV*sqrt(max(.05f,1.f-dot(tilt,tilt)))+dot(V,T)*tilt.x+dot(V,B)*tilt.y;
    float square=mix(1.f,clamp(max(NoV,.05f)/max(turned,.05f),.22f,1.f),near);
    qx=at.qx;qy=at.qy;
    // The same holds for colour, and more so: laid flat, its marks shrink to dashes from a low angle.
    // Where the grain ends the scan has to take over at once, or a smooth band lies between them.
    float speck=1.f-smoothstep(1.f,2.f,fine);
    float broadly=mix(1.f,clamp(1.f/max(fine,.3f),1.f,1.8f),speck);
    float2 cx=float2(qx.x,qx.y*square)*broadly, cy=float2(qy.x,qy.y*square)*broadly;
    bool blurred=broadly>2.f;
    // So coarse a level needs no more than one reading.
    float2 there=skin+at.pick.from;
    float4 c=blurred ? dense.plates.sample(soft,there,level(log2(max(1.f,fine*broadly)))) : dense.plates.sample(close,there,gradient2d(cx,cy));
    if(won>.01f)c=mix(c,dense.plates.sample(close,skin+at.pick.other,gradient2d(cx,cy)),won);
    // Close by, compression shows as pink and blue specks. Hold the hue nearer to that of wood there.
    c.rgb=mix(c.rgb,dot(c.rgb,float3(.24f,.65f,.11f))*float3(1.12f,.98f,.86f),.55f*speck);
    float h=g.z;
    float4 broad=grain.sample(soft,uv,level(max(2.f,lod-1.f)));
    float3 base=c.rgb*mix(float3(1.12f,1.09f,1.05f),float3(.86f,.86f,.80f),smoothstep(.3f,.75f,broad.a));
    // Thin limbs are greyer and smoother.
    float lum=dot(base,float3(.24f,.65f,.11f));
    base=mix(mix(float3(lum),float3(.105f,.097f,.085f),.55f),base,.35f+.65f*old);
    float2 slope=tilt*(.45f+.55f*old);
    float ao=mix(1.f,g.w,.55f+.45f*old);
    float grit=.5f;
    // How many times longer than wide a pixel lies on the bark, in doublings.
    float low=log2(max(1e-9f,length(float2(qx.y,qy.y))*at.size.y)/max(1e-9f,length(float2(qx.x,qy.x))*at.size.x));
    // Grain, crumbs and small cracks at 17 pixels per mm for the last hand's width.
    if(speck>.01f) {
        // A crumb stands up from the bark, so from a low angle it still looks round. A picture of
        // it laid flat would shrink to a dash. So the grain is drawn out along the line of sight
        // by whole doublings, one melting into the next, until it looks as long as it is wide.
        float2 gx=qx*2.9f, gy=qy*2.9f;
        float draw=clamp(low+.6f*log2(square),0.f,3.f);
        float fold=floor(draw), blend=smoothstep(.32f,.68f,draw-fold), shrink=exp2(-fold);
        float2 own=skin*4.f;
        float2 dx1=float2(gx.x,gx.y*square*shrink), dy1=float2(gy.x,gy.y*square*shrink);
        float4 d=dense.grain.sample(soft,float2(own.x+.37f*fold,own.y*shrink),gradient2d(dx1,dy1));
        if(blend>.02f) {
            float4 e=dense.grain.sample(soft,float2(own.x+.37f*fold+.37f,own.y*shrink*.5f),
                                        gradient2d(float2(dx1.x,dx1.y*.5f),float2(dy1.x,dy1.y*.5f)));
            // Two pictures at half strength each would look washed out.
            d=.5f+(mix(d,e,blend)-.5f)/sqrt(blend*blend+(1.f-blend)*(1.f-blend));
        }
        grit=mix(.5f,d.z,speck);
        // Its dark specks are held back, or they would lie on the bark like pepper.
        base*=1.f+1.05f*max(grit-.5f,-.16f);
        slope+=(d.xy*2.f-1.f)*.45f*speck;
        ao*=mix(1.f,.55f+.45f*smoothstep(.16f,.50f,d.w),speck);
    }
    // Lichen: its place comes from the broad chart, its outline from the crust of the scan.
    float lichen=1.f-smoothstep(.10f,.47f,broad.a);
    float crust=smoothstep(.60f,.76f,c.a+.34f*lichen-.12f+.7f*(grit-.5f))*smoothstep(.45f,.7f,h);
    base=mix(base,float3(.178f,.192f,.160f)*(.45f+1.1f*grit),crust*.62f*lichen);
    // Moss starts in the furrows on the damp side and climbs over the plates only where it is
    // dampest. Beyond it a green dust of algae lies on the bark.
    float grown=smoothstep(.50f,.86f,broad.a)+at.damp;
    float bed=grown*1.75f-.80f*smoothstep(.25f,.95f,h)-1.53f+1.05f*at.moss+.30f*(1.f-g.w)+.7f*(c.a-.5f)+.5f*(grit-.5f);
    float dust=saturate(grown*.9f-.12f)*smoothstep(.05f,.6f,at.moss)*(.35f+1.3f*grit);
    base=mix(base,lum*float3(.80f,1.04f,.60f),.26f*saturate(dust));
    float3 n=normalize(N*sqrt(max(.05f,1.f-dot(slope,slope)))+T*slope.x+B*slope.y);
    float rough=.80f+.12f*(1.f-g.w)+.05f*saturate(lod*.2f);

    float sun=1.f;
    if(near>.4f && dot(L,N)>-.05f) {
        // Each plate throws its own small shadow. The sun stands high, so it falls down the trunk.
        // Only whole plates count. The crust on them would break into dark spots like camouflage.
        float rise=dot(L,N);
        float2 way=float2(dot(L,T),dot(L,B))/at.size;
        float s=.0075f*scale;
        float over=plateAt(dense,at.pick,q+way*s,max(lod,3.7f))-stood-max(rise,.14f)*s/depth;
        float cover=over*(1.f/.075f);
        sun=1.f-.88f*smoothstep(.4f,.8f,near)*smoothstep(0.f,.9f,cover);
    }
    if(bed>-.24f) {
        // A cushion lies level with the plates, so it does not follow the furrows down.
        // Its shoots stand up as the crumbs do, so they are drawn out in the same way.
        float draw=clamp(low,0.f,3.f), fold=floor(draw), blend=smoothstep(.32f,.68f,draw-fold);
        float2 tall=float2(4.f,4.f*exp2(-fold)), taller=float2(4.f,2.f*exp2(-fold));
        float4 tuft=blend<.98f ? dense.cushion.sample(soft,at.q*tall+.37f*fold,gradient2d(at.qx*tall,at.qy*tall)) : float4(0);
        if(blend>.02f)tuft=mix(tuft,dense.cushion.sample(soft,at.q*taller+.37f*fold+.37f,gradient2d(at.qx*taller,at.qy*taller)),blend);
        tuft=saturate(.45f+(tuft-.45f)*(1.f+1.3f*blend*(1.f-blend)+.5f*smoothstep(1.f,3.f,fine)));
        // Several kinds and ages grow side by side.
        float kind=.5f+.5f*sin(18.85f*at.q.x+3.1f*sin(9.7f*at.q.y+.7f)+2.f*sin(12.566f*at.q.x+23.f*at.q.y));
        // The middle is closed. Towards the rim only the tallest shoots stand, one by one.
        float edge=bed+1.15f*(tuft.z-.52f)+.45f*smoothstep(.15f,.5f,bed);
        float cover=smoothstep(0.f,.22f,edge), body=smoothstep(-.05f,.60f,bed);
        ao*=1.f-.55f*smoothstep(-.25f,.02f,edge)*(1.f-cover);
        float3 green=mix(float3(.026f,.045f,.012f),float3(.044f,.055f,.018f),kind);
        green=mix(green,float3(.070f,.050f,.024f),.5f*smoothstep(.62f,.95f,tuft.w)*(1.f-.5f*body));
        green*=(.30f+1.45f*smoothstep(.12f,.88f,tuft.z))*(.70f+.50f*body);
        // Even a thick cushion dips where a furrow runs under it.
        green*=.62f+.38f*smoothstep(.15f,.65f,h);
        // Light shines through the tips at the rim of a cushion.
        green*=1.f+.55f*(1.f-body)*smoothstep(.35f,.8f,tuft.z);
        float2 lean=(tuft.xy*2.f-1.f)*.8f+(broad.xy*2.f-1.f)*.5f+slope*(.75f-.40f*body);
        float3 soft3=normalize(N*sqrt(max(.12f,1.f-dot(lean,lean)))+T*lean.x+B*lean.y);
        base=mix(base,green,cover);
        n=normalize(mix(n,soft3,cover));
        ao=mix(ao,mix(.50f,1.f,smoothstep(.05f,.6f,tuft.z))*mix(.8f,1.f,body),cover);
        rough=mix(rough,.96f,cover);
        sun=mix(sun,1.f-.4f*(1.f-tuft.z),cover);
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
    float liking=mossy(tone);
    Wood w{};
    if(i.kind<.5f) {
        Lie lie; lie.moss=liking;
        // The height itself is the chart, so nothing turns round where the scan does.
        lie.q=float2(i.uv.x*2.f,-own.y/tileWidth);
        lie.qx=float2(at.tx.x*2.f,-at.dx.y/tileWidth);
        lie.qy=float2(at.ty.x*2.f,-at.dy.y/tileWidth);
        lie.T=around; lie.B=-up;
        lie.size=float2(3.14159f*length(own.xz),tileWidth);
        lie.pick=patchAt(i.uv.x,own.y,at.dx,at.dy);
        lie.uv=i.uv.xy; lie.ux=at.tx; lie.uy=at.ty;
        lie.thick=.3f; lie.damp=shaded;
        w=sampleWood(bark,grain,dense,lie,N,V,lamp,range);
    } else if(foot<1.f) {
        float det=at.tx.x*at.ty.y-at.ty.x*at.tx.y;
        float over=abs(det)>1e-14f ? 1.f/det : 0.f;
        float3 pu=(at.dx*at.ty.y-at.dy*at.tx.y)*over, pv=(at.dy*at.tx.x-at.dx*at.ty.x)*over;
        constexpr float turns=18.f/tileWidth;
        Lie lie; lie.moss=liking;
        lie.q=float2(i.uv.x,i.uv.y*turns);
        lie.qx=float2(at.tx.x,at.tx.y*turns);
        lie.qy=float2(at.ty.x,at.ty.y*turns);
        float3 anyway=normalize(cross(N,abs(N.y)<.9f ? up : around));
        lie.T=dot(pu,pu)>1e-12f ? normalize(pu) : anyway;
        lie.B=dot(pv,pv)>1e-12f ? normalize(pv) : cross(N,anyway);
        lie.size=clamp(float2(length(pu),length(pv)/turns),.02f,2.f);
        lie.pick=Patch{float2(0),float2(0),0.f};
        lie.uv=i.uv.xy; lie.ux=at.tx; lie.uy=at.ty;
        lie.thick=i.rim>0.f ? .13f : clamp(i.uv.z,.002f,.3f);
        // Rain and dust stay on the upper side of a limb.
        lie.damp=.42f*smoothstep(.35f,1.f,N.y)*smoothstep(.02f,.07f,lie.thick)-.95f*smoothstep(0.f,.55f,i.rim);
        w=sampleWood(bark,grain,dense,lie,N,V,lamp,range);
    }
    if(foot>0.f){
        float y=unfolded(i.uv.w,own.y), way=abs(unfolded(i.uv.w+.0001f,own.y)-y-.0018f)<.0009f ? 18.f : -18.f;
        Lie lie; lie.moss=liking;
        lie.q=float2(i.uv.z*2.f,-y/tileWidth);
        lie.qx=float2(at.rx.x*2.f,-at.rx.y*way/tileWidth);
        lie.qy=float2(at.ry.x*2.f,-at.ry.y*way/tileWidth);
        lie.T=surfaceU(at.dx,at.dy,lie.qx,lie.qy,around);
        lie.B=surfaceU(at.dx,at.dy,lie.qx.yx,lie.qy.yx,-up);
        lie.size=float2(tileWidth);
        lie.pick=patchAt(i.uv.z,y,at.dx,at.dy);
        lie.uv=i.uv.zw; lie.ux=at.rx; lie.uy=at.ry;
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
    base=mix(base,float3(.150f,.112f,.076f)*(.6f+fibre),.8f*edge);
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
    float4 g=grain.sample(tile,i.uv.xy,gradient2d(at.tx,at.ty));
    // What the open sky hardly reaches is a furrow, and there the water stands.
    float moss=smoothstep(.66f,.95f,g.a), pool=(1.f-smoothstep(.30f,.6f,s.ao))*(1.f-moss);
    // The film breaks up over the grain, and only the wettest crests shine. The rest stays rough.
    // The chart is as long as it is wide on the bark, or the wet would be combed into strands.
    constexpr float2 chart=float2(8.f,76.4f);
    float4 drop=detail.sample(tile,i.uv.xy*chart-float2(0,f.eyeTime.w*.05f),gradient2d(at.tx*chart,at.ty*chart));
    float film=smoothstep(.60f,.78f,drop.z)*smoothstep(.35f,.8f,s.ao)*(1.f-.8f*moss);
    w.dim=mix(.40f+.12f*pool,-.05f,moss);
    s.base*=mix(float3(1),float3(.96f,1.10f,.88f),moss*wet);
    w.gloss=mix(mix(.66f,.50f,pool),.30f,film*(.55f+.45f*f.weather.x));
    w.gloss=mix(w.gloss,s.rough,.8f*moss);
    w.shine=(.16f+.18f*pool+.55f*film)*(1.f-.8f*moss);
}
// Light thrown back by the lit trunk and the leaves reaches under the limbs. It comes
// warm and green from below, so the plates and moss keep their form in the shade.
inline float3 barkBounce(Surface s,Raster i,constant Frame& f,float direct,float NoL) {
    float3 G=normalize(i.normal.xyz);
    float under=saturate(max(-1.1f*G.y,2.4f*(1.f-i.normal.w)-.2f))*(1.f-.8f*direct*NoL);
    float turned=saturate(.55f+1.3f*dot(s.normal,normalize(float3(G.x,-1.3f,G.z))));
    float3 bounce=float3(.30f,.33f,.20f)*(f.ground.xyz/float3(.24f,.26f,.17f))*under*turned*sqrt(s.ao);
    // Light goes on from plate to plate down a furrow, and the leaves all round are a second,
    // green sky. Without both, shade on the trunk is black.
    // It hardly finds its way down to the floor of a furrow.
    bounce+=(f.skylight.xyz*.17f+f.ground.xyz*float3(.70f,.66f,.62f))*(.04f+.88f*s.ao*s.ao)*(1.f-.6f*f.skylight.w);
    // Rough wood sends light that only grazes it back more strongly than a smooth face would.
    // It also lets the light run a little way round each crumb, so shade does not begin with a line.
    float round=saturate((dot(s.normal,f.light.xyz)+.30f)*.77f);
    bounce+=f.sun.xyz*(direct*.62f*round*round*(1.f-.7f*round)*s.ao);
    return s.base*bounce;
}
// Moonlight comes from one side: the rims and faces of the plates that turn to it are pale, the
// furrows stay black. Wet ridges show small hard points of light, and a thin cold edge where the
// wood turns away draws each limb against the dark.
inline float3 barkMoon(Surface s,constant Frame& f,float direct,float NoH,float NoV) {
    float h2=NoH*NoH, h8=h2*h2*h2*h2, h32=h8*h8*h8*h8;
    float gloss=h32*h32*h8*saturate(s.ao*2.2f-1.2f);
    float edge=(1-NoV)*(1-NoV)*(1-NoV)*saturate(.6f+.6f*s.normal.y);
    float side=saturate(dot(s.normal,f.light.xyz)), open=s.ao*s.ao;
    float3 faces=s.base*side*side*open*s.furrow*(.45f+direct)*2.8f;
    // What the sky gives a furrow is taken back, for so little light does not reach its floor.
    float3 dark=s.base*mix(f.ground.xyz,f.skylight.xyz,saturate(.55f+s.normal.y*.5f))*(.75f*s.ao*(1.f-open));
    return f.sun.xyz*(gloss*(.25f+direct)*(.55f-.3f*f.weather.y)+edge*.035f+faces)*f.skylight.w-dark*f.skylight.w;
}
