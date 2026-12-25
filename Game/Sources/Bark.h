// The wood of the climb: bark of the trunk and the limbs, and torn wood.
#pragma once
#include "Common.h"

// Close bark, laid over the broad chart of the whole trunk. `plates` is colour and, in its fourth
// channel, where pale crusts sit. `form` is slopes, height and open sky. `cushion` is a carpet of
// moss: slopes, height and tint. `bare` is old wood without bark: slopes, how silver it is and open sky.
// See Tools/Plates.cpp, Tools/Cushion.cpp and Tools/BareWood.cpp.
// `rinds` and `rindForms` hold the same two for the other kinds of oak bark, and `growths` says where lichens
// sit and where rain runs down. See Tools/Rinds.cpp. Only an oak reads them.
struct DenseBark {
    texture2d<half> plates, form, cushion, bare;
    // The renderer's own fine chart. Others read it too, and they want it as it is.
    texture2d<float> grain;
    texture2d_array<half> rinds, rindForms;
    texture2d<half> growths;
};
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
    // Where between the deepest furrow and the highest plate it lies.
    float high;
};
// What sampleWood is to make of a tile: oak, the plates of a pine, or the paper higher up the pine.
constant int oakBark=0, pinePlates=1, pinePaper=2;
// The trunk wears pieces of one tile, each from another place, so that no repeat shows. Only in the
// finger's breadth where two of them meet are both read. The higher plate wins there, so the join
// follows the furrows. `share` is the part of the other piece, one half on the line itself.
// `kind` and `otherKind` say which bark each piece is of: 0 is that of Tools/Plates.cpp, and from 1 on they
// are layers of `rinds`. Only an oak has more than one.
struct Patch { float2 from, other; float share; int kind, otherKind; };
constant int ropes=1, flakes=2, blocks=3, net=4, young=5;
inline Patch patchAt(float turn,float y,float3 px,float3 py) {
    float x=turn*6.2831853f;
    float slow=sin(1.3f*y);
    float f=3.2f+.62f*sin(x+1.9f*y+.8f*slow)+.42f*sin(2.f*x-3.1f*y+1.7f)+.3f*sin(3.f*x+4.7f*y+slow)+.035f*sin(9.f*x+31.f*y);
    // How fast that changes in a metre, so that a join is as wide wherever it runs.
    float pace=max(abs(dfdx(f))/max(1e-6f,length(px)),abs(dfdy(f))/max(1e-6f,length(py)));
    float i=round(f), wide=clamp(.016f*pace,.0004f,.2f), next=f<i ? i-1.f : i+1.f;
    float2 stride=float2(.3719f,.6180f);
    return {fract(i*stride),fract(next*stride),.5f*saturate(1.f-(.5f-abs(f-i))/wide),0,0};
}
// Lets one kind of bark take over from another where `d` goes from below 0 to above it. That costs nothing: it
// uses the join between two pieces, so the line follows the furrows. `wide` is how far the join reaches in `d`.
inline void become(thread Patch& a,float d,float wide,int below,int above) {
    a.kind=d<0.f ? below : above;
    a.otherKind=a.kind;
    float share=.5f*saturate(1.f-abs(d)/wide);
    if(share>a.share) {a.share=share;a.other=a.from;a.otherKind=d<0.f ? above : below;}
}
inline float winner(float share,float a,float b) {
    return smoothstep(.3f,.7f,share+(b-a)*2.4f*share*(1.f-share));
}
// A vertex of the climbed trunk as TrunkVertex in Oak.swift packs it.
struct TrunkPoint { packed_float3 place; packed_short2 normal; packed_ushort2 shade; float turn; packed_short2 scar; };
inline Vertex unpacked(TrunkPoint v) {
    float3 p=v.place;
    float2 q=max(float2(short2(v.normal))/32767.f,-1.f), shade=float2(ushort2(v.shade))/65535.f;
    float3 n=float3(q.x,1.f-abs(q.x)-abs(q.y),q.y);
    if(n.y<0.f)n.xz=(1.f-abs(n.zx))*select(float2(-1.f),float2(1.f),n.xz>=0.f);
    // The scan runs back and forth up the trunk, as Bark.scan has it.
    float high=fmod(abs(p.y),36.f);
    high=high>18.f ? 36.f-high : high;
    return Vertex{float4(p,.25f*shade.y),float4(normalize(n),shade.x),
                  float4(v.turn,1.f-high/18.f,float2(short2(v.scar))/327670.f)};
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
    float thick;
    half damp;
    // How much moss this tree carries, and how far silver crusts have spread on it.
    half moss, crust;
    // What changes slowly along an oak: how deep its furrows are, a tint, and how much leafy lichen, yellow
    // lichen, white crust and rain stain there is, then green algae.
    half deep=1.h;
    half3 hue=1.h;
    half4 grows=0.h;
    half algae=0.h;
    float own=0.f;
};
// The other kinds have smaller pictures than the 4096 that levels are counted by here.
constant float formLess=.678f, skinLess=1.f;
template<int SKIN> inline float highAt(DenseBark dense,int kind,float2 at,float seen) {
    if(SKIN==oakBark && kind>0)return dense.rindForms.sample(step1,at,uint(kind-1),level(max(0.f,seen-formLess))).z;
    return dense.form.sample(step1,at,level(seen)).z;
}
template<int SKIN> inline half4 formAt(DenseBark dense,int kind,float2 at,float2 x,float2 y) {
    if(SKIN==oakBark && kind>0)return dense.rindForms.sample(close,at,uint(kind-1),gradient2d(x,y));
    return dense.form.sample(close,at,gradient2d(x,y));
}
template<int SKIN> inline half4 skinAt(DenseBark dense,int kind,float2 at,float2 x,float2 y) {
    if(SKIN==oakBark && kind>0)return dense.rinds.sample(close,at,uint(kind-1),gradient2d(x,y));
    return dense.plates.sample(close,at,gradient2d(x,y));
}
template<int SKIN> inline float plateAt(DenseBark dense,Patch pick,float2 q,float seen) {
    float a=highAt<SKIN>(dense,pick.kind,pick.from+q,seen);
    if(pick.share<=0.f)return a;
    float b=highAt<SKIN>(dense,pick.otherKind,pick.other+q,seen);
    return mix(a,b,winner(pick.share,a,b));
}
// How much moss a tree carries, 0 to 1. The pale dry oaks have almost none, the green ones most.
// MossBeds in Oak.swift has the same sum. Change both together.
inline float mossy(float3 tone) {
    return saturate(.42f+1.6f*(tone.g-.5f*(tone.r+tone.b))-.9f*(tone.g-1.f));
}
// How much damper or drier than the rest the bark is on this side of the trunk.
inline float mossSide(float2 p) {
    constexpr float2 north=float2(.873f,-.488f);
    float side=dot(p,north)/max(1e-4f,length(p));
    return .17f*smoothstep(-.1f,.9f,side)-.13f*smoothstep(.1f,.9f,-side);
}
// LESS wood does without things. 1 is without relief and without the shadows of single plates, for a hot phone, once
// the relief has been drawn in to nothing. 2 is also without grain and lies more than three metres off, where the sums
// below have left nothing of all three. So neither looks different at the moment it takes over. See KindModel.
template<int SKIN,int LESS=0> inline Wood sampleWood(texture2d<float> grain,DenseBark dense,Lie at,
                       float3 N,float3 V,float3 L,float range) {
    // On a trunk with leaning grain the two are not square to each other. Each is the way in which
    // its own count of tiles grows, and that is all that slopes and the line of sight need.
    float3 T=normalize(at.T-dot(at.T,N)*N), B=normalize(at.B-dot(at.B,N)*N);
    // Young wood has shallow fissures. They get deeper as the stem thickens.
    float old=smoothstep(.012f,.12f,at.thick);
    // A tile of paper is half as long as one of plates.
    float scale=min(at.size.x,at.size.y)/(SKIN==pinePaper ? .5f*tileWidth : tileWidth);
    float depth=(SKIN==pinePaper ? .0022f : SKIN==pinePlates ? .017f : furrowDepth)*scale*(.35f+.65f*old)*(SKIN==oakBark ? at.deep : 1.f);
    // It comes in evenly by doublings of the distance. At full speed the last metre is gone in a fifth of a second.
    float near=1.f-smoothstep(-.6f,1.3f,log2(range/max(.4f,scale)));
    float NoV=dot(V,N), facing=max(NoV,.24f);
    // Where the stem turns away, one step down the line of sight would leap over whole plates.
    near*=smoothstep(.13f,.46f,NoV);
    if(LESS>0)near=0.f;
    float2 q=at.q, qx=at.qx, qy=at.qy;
    float stood=gripLevel;
    float fine=max(min(length(qx),length(qy)),.35f*max(length(qx),length(qy)))*4096.f;
    float lod=max(0.f,log2(fine));
    if(near>.02f && length(float2(dot(V,T),dot(V,B))/at.size)*(depth*near/facing)*4096.f>1.1f*fine) {
        // Follow the line of sight down through the plates to the first bark that it meets. The
        // grain is left out: at a low angle it would fold the picture into waves.
        float2 whole=float2(dot(V,T),dot(V,B))/at.size*(depth*near/facing);
        float seen=max(lod,4.2f);
        // One reading for every texel and a half that the ray crosses. More would show nothing new.
        // Their spacing changes smoothly, or a line would show wherever one more is added.
                float steps=clamp(length(whole)*.86f*4096.f*.67f*exp2(-seen),2.f,SKIN==pinePaper ? 2.f : NoV<.42f ? 6.f : 5.f);
        // Hardly a plate stands higher than this, and few furrows are open to the floor.
        float pace=.86f/steps, upper=.96f, lower=upper;
        // How far the ray is above the bark at `upper`, and below it at `lower`.
        float above=0.f, below=0.f;
        for(float i=0.f;i<steps;i+=1.f) {
            lower=upper-pace;
            below=plateAt<SKIN>(dense,at.pick,at.q+whole*(lower-gripLevel),seen)-lower;
            if(below>=0.f)break;
            upper=lower;
            above=-below;
        }
        // Then close in between the two along straight lines, which leaves no steps.
        float met=mix(upper,lower,saturate(above/max(1e-5f,above+max(0.f,below))));
        // The last look is a closer one, or the edge of a plate would be as soft as putty.
        float gap=plateAt<SKIN>(dense,at.pick,at.q+whole*(met-gripLevel),max(lod,2.6f))-met;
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
    half4 g=formAt<SKIN>(dense,at.pick.kind,q+at.pick.from,qx,qy);
    half won=0.h;
    if(at.pick.share>0.f) {
        half4 g2=formAt<SKIN>(dense,at.pick.otherKind,q+at.pick.other,qx,qy);
        won=winner(at.pick.share,g.z,g2.z);
        g=mix(g,g2,won);
    }
    // Laid flat on the trunk, the picture would be drawn out into streaks on every steep face.
    // Let it run on down the face with the height, and see it as squarely as the face is seen.
    // Only along the trunk: across it, one wall of each furrow would be drawn out still further.
    half2 tilt=g.xy*2.h-1.h;
    float2 skin=q-float2(0.f,.95f)*(stood-gripLevel)*depth/at.size;
    float turned=NoV*sqrt(max(.05f,1.f-dot(tilt,tilt)))+dot(V,T)*tilt.x+dot(V,B)*tilt.y;
    float square=mix(1.f,clamp(max(NoV,.05f)/max(turned,.05f),.22f,1.f),near);
    qx=at.qx;qy=at.qy;
    // The same holds for colour, and more so: laid flat, its marks shrink to dashes from a low angle.
    // Where the grain ends the scan has to take over at once, or a smooth band lies between them.
    const half speck=LESS>1 ? 0.h : half(1.f-smoothstep(1.f,2.f,fine));
    float broadly=mix(1.f,clamp(1.f/max(fine,.3f),1.f,1.8f),float(speck));
    float2 cx=float2(qx.x,qx.y*square)*broadly, cy=float2(qy.x,qy.y*square)*broadly;
    bool blurred=broadly>2.f;
    // So coarse a level needs no more than one reading.
    float2 there=skin+at.pick.from;
    half4 c=blurred && at.pick.kind==0 ? dense.plates.sample(soft,there,level(log2(max(1.f,fine*broadly)))) : skinAt<SKIN>(dense,at.pick.kind,there,cx,cy);
    if(won>.01h)c=mix(c,skinAt<SKIN>(dense,at.pick.otherKind,skin+at.pick.other,cx,cy),won);
    // How much of what is seen here is the first kind of bark, and how much the thin one.
    half first=1.h, thin=0.h;
    if(SKIN==oakBark) {
        first=mix(at.pick.kind==0 ? 1.h : 0.h,at.pick.otherKind==0 ? 1.h : 0.h,won);
        thin=mix(at.pick.kind==young ? 1.h : 0.h,at.pick.otherKind==young ? 1.h : 0.h,won);
    }
    // Close by, compression shows as pink and blue specks. Hold the hue nearer to that of wood there.
    if(SKIN==oakBark)c.rgb=mix(c.rgb,dot(c.rgb,half3(.24h,.65h,.11h))*half3(1.12h,.98h,.86h),.55h*speck);
    half h=g.z;
    // Paper has neither moss nor lichen, and needs no chart to say where they grow.
    half4 broad=SKIN==pinePaper ? half4(.5h) : half4(grain.sample(soft,uv,level(max(2.f,lod-1.f))));
    half3 base=c.rgb*mix(half3(1.12h,1.09h,1.05h),half3(.86h,.86h,.80h),smoothstep(.3h,.75h,broad.a));
    // From a few metres off, plates and furrows shrink into each other and the hues of single plates
    // would be left as spots like camouflage. There the wood goes back to one grey-brown, and what the
    // coarse levels have lost in depth is given back to the furrows.
    const half far=half(smoothstep(2.2f,8.f,fine)), aged=half(old), mossed=half(at.moss), crusted=half(at.crust), deep=half(at.deep), level3=half(saturate(lod*.3f));
    if(SKIN==oakBark) {
        // The floors of its furrows are painted dark. Close by, where their real shade is seen, most of that goes.
        base/=1.h-.34h*first*(1.h-far)*(1.h-smoothstep(.16h,.60h,h));
        base*=half3(at.hue);
    }
    if(far>0.h) {
        half grey=dot(base,half3(.24h,.65h,.11h));
        // The orange of a pine is its own and carries as far as the tree is seen.
        if(SKIN==oakBark)base=mix(base,grey*mix(half3(1),half3(1.13h,.985h,.83h),first)*mix(base/max(grey,.0002h),half3(1),first),(.20h+.52h*first)*far);
        else if(SKIN==pinePlates)base=mix(base,grey*half3(1.36h,.92h,.68h),.45h*far);
        else base=mix(base,grey*half3(1.66h,.84h,.52h),.30h*far);
        base*=mix(1.h,SKIN==pinePaper ? .84h+.24h*h : .68h+.44h*smoothstep(.22h,.70h,h),far);
    }
    half4 sheets=half4(.5h,.5h,.6h,1.h);
    if(SKIN==pinePaper && far>0.h) {
        // Single flakes melt together here, and a real trunk then shows whole sheets of them. The same tile
        // three times as wide, so that it still closes round the stem, stands in for these.
        constexpr float2 wide=float2(1.f/3.f,.25f);
        // One plain reading does: `fine` counts texels of a picture twice as fine as this one.
        sheets=mix(sheets,dense.form.sample(soft,there*wide+float2(0.f,.37f),level(log2(max(1.f,fine*.15f)))),far);
        base*=.66h+.57h*sheets.z;
    }
    // Thin limbs are greyer and smoother.
    half lum=dot(base,half3(.24h,.65h,.11h));
    if(SKIN==oakBark)base=mix(mix(half3(lum),half3(.105h,.097h,.085h),.55h),base,.35h+.65h*aged);
    // The last years' twigs of a pine are buff and rough with the seats of old needles.
    else base=mix(mix(lum*half3(1.45h,.92h,.62h),half3(.120h,.080h,.050h),.6h),base,smoothstep(.0h,.35h,aged));
    half2 slope=tilt*((.45h+.55h*aged)*(1.h+.9h*far)*(SKIN==pinePaper ? .64h : SKIN==oakBark ? mix(1.h,deep,.7h) : 1.h));
    half ao=mix(1.h,mix(g.w,smoothstep(.18h,.86h,g.w),.38h*far),.55h+.45h*aged);
    if(SKIN==pinePaper) {slope+=(sheets.xy*2.h-1.h)*.60h*aged;ao*=mix(1.h,sheets.w,.7h);}
    half grit=.5h;
    // How many times longer than wide a pixel lies on the bark, in doublings.
    float low=log2(max(1e-9f,length(float2(qx.y,qy.y))*at.size.y)/max(1e-9f,length(float2(qx.x,qy.x))*at.size.x));
    // Grain, crumbs and small cracks at 17 pixels per mm for the last hand's width.
    if(speck>.01h) {
        // A crumb stands up from the bark, so from a low angle it still looks round. A picture of
        // it laid flat would shrink to a dash. So the grain is drawn out along the line of sight
        // by whole doublings, one melting into the next, until it looks as long as it is wide.
        float2 gx=qx*2.6f, gy=qy*2.6f;
        float draw=clamp(low+.6f*log2(square),0.f,3.f);
        float fold=floor(draw), shrink=exp2(-fold);
        const half blend=half(smoothstep(.32f,.68f,draw-fold));
        float2 own=skin*4.f;
        float2 dx1=float2(gx.x,gx.y*square*shrink), dy1=float2(gy.x,gy.y*square*shrink);
        half4 d=half4(dense.grain.sample(soft,float2(own.x+.37f*fold,own.y*shrink),gradient2d(dx1,dy1)));
        if(blend>.02h) {
            half4 e=half4(dense.grain.sample(soft,float2(own.x+.37f*fold+.37f,own.y*shrink*.5f),
                                        gradient2d(float2(dx1.x,dx1.y*.5f),float2(dy1.x,dy1.y*.5f))));
            // Two pictures at half strength each would look washed out.
            d=.5h+(mix(d,e,blend)-.5h)/sqrt(blend*blend+(1.h-blend)*(1.h-blend));
        }
        // Within a few centimetres a pixel is smaller than the finest crumb. The same tile once more, four
        // times as small, carries on from there.
        const half micro=half(1.f-smoothstep(.20f,.52f,fine));
        if(micro>.01h) {
            half4 m=half4(dense.grain.sample(soft,float2(own.x,own.y*shrink)*4.3f+.17f,gradient2d(dx1*4.3f,dy1*4.3f)));
            d+=(m-.5h)*half4(.75h,.75h,.62h,.45h)*micro;
        }
        grit=mix(.5h,d.z,speck);
        // Its dark specks are held back, or they would lie on the bark like pepper.
        base*=1.h+(1.35h-.16h*half(draw))*max(grit-.5h,-.17h);
        slope+=(d.xy*2.h-1.h)*.55h*speck;
        ao*=mix(1.h,.55h+.45h*smoothstep(.16h,.50h,d.w),speck);
    }
    // Lichen: its place comes from the broad chart, its outline from the crust of the scan.
    // An oak has lichens of its own further down.
    half lichen=SKIN!=pinePlates ? 0.h : 1.h-smoothstep(.10h+.36h*crusted,.47h+.42h*crusted,broad.a);
    half crust=smoothstep(.60h,.76h,c.a+.34h*lichen-.12h+.7h*(grit-.5h))*smoothstep(.45h,.7h,h);
    half3 flake=mix(half3(.178h,.192h,.160h),half3(.235h,.238h,.222h),crusted);
    base=mix(base,flake*(.45h+1.1h*grit),crust*.62h*lichen*(1.h-.55h*far*(1.h-crusted)));
    // A silver oak is pale all over its plates, not only where a crust has closed.
    if(SKIN==oakBark)base=mix(base,dot(base,half3(.24h,.65h,.11h))*half3(1.42h,1.40h,1.33h),.62h*smoothstep(.35h,1.h,crusted)*smoothstep(.3h,.6h,h));
    // Moss starts in the furrows on the damp side and climbs over the plates only where it is
    // dampest. Beyond it a green dust of algae lies on the bark.
    half grown=smoothstep(.50h,.86h,broad.a)+half(at.damp);
    half bed=grown*1.75h-.80h*mix(smoothstep(.25h,.95h,h),.72h,.7h*far)-1.53h+1.05h*mossed+.9h*max(0.h,mossed-1.h)+.30h*(1.h-g.w)*(1.h-far)+.7h*(c.a-.5h)+.5h*(grit-.5h);
    half dust=saturate(grown*.9h-.12h)*smoothstep(.05h,.6h,mossed)*(.35h+1.3h*grit)*(1.h-.45h*far);
    if(SKIN==pinePlates)base=mix(base,lum*half3(.80h,1.04h,.60h),.18h*saturate(dust));
    half rough=.80h+.12h*(1.h-g.w)+.05h*half(saturate(lod*.2f));
    if(SKIN==oakBark) {
        rough-=.10h*thin;
        // What grows on it and what the rain leaves. Two tiles of it close round the trunk, but aslant to those of
        // the bark, so the same patch never meets the same plates again.
        constexpr float2 a0=float2(1.f,.31f), b0=float2(0.f,.87f);
        float2 gq=float2(dot(at.q,a0),dot(at.q,b0))+float2(at.own,at.own*7.f), gx=float2(dot(at.qx,a0),dot(at.qx,b0)), gy=float2(dot(at.qy,a0),dot(at.qy,b0));
        half4 grew=dense.growths.sample(soft,gq,gradient2d(gx,gy));
        // Water has run down the same ways for years and left them dark, with green along their rims.
        half2 wet=saturate(half2(grew.a+.12h*(1.h-h)-.98h+half(at.grows.w),half(at.algae)+.55h*grew.a+.22h*(1.h-g.w)-.10h*h+.3h*grit-.65h)*half2(4.2h,2.h));
        base*=1.h-.45h*wet.x;
        base=mix(base,lum*half3(.72h,.98h,.40h)+half3(.004h,.010h,.001h),.72h*wet.y);
        // Lichens keep to the open backs of the plates. Leaves, yellow crumbs and white crusts, all in one sum.
        half3 over=grew.rgb-1.h+half3(at.grows.xyz)+.11h*(grit-.5h);
        half3 lives=saturate(over*mix(30.h,18.h,level3))*saturate((h-.22h)*3.4h);
        half body=(.62h+.76h*grit)*(.62h+.45h*g.w);
        // Its lobes are paler at their ends, where it still grows, and the old middle is grey.
        base=mix(base,mix(half3(.225h,.240h,.196h),half3(.150h,.162h,.130h),saturate(over.x*3.3h))*body,.88h*lives.x);
        base=mix(base,half3(.264h,.270h,.240h)*body,.74h*lives.z*(1.h-lives.x));
        base=mix(base,half3(.330h,.225h,.028h)*body,.85h*lives.y);
        // It lies on the bark like cloth and fills the small unevenness in.
        slope*=1.h-.35h*lives.x;
        rough=mix(rough,.93h,max(lives.x,lives.z));
    }
    float3 n=normalize(N*float(sqrt(max(.05h,1.h-dot(slope,slope))))+T*float(slope.x)+B*float(slope.y));

    half sun=1.h;
    if(near>.55f && dot(L,N)>-.05f) {
        // Each plate throws its own small shadow. The sun stands high, so it falls down the trunk.
        // Only whole plates count. The crust on them would break into dark spots like camouflage.
        float rise=dot(L,N);
        float2 way=float2(dot(L,T),dot(L,B))/at.size;
        float s=.0075f*scale;
        float over=plateAt<SKIN>(dense,at.pick,q+way*s,max(lod,3.7f))-stood-max(rise,.14f)*s/depth;
        float cover=over*(1.f/.075f);
        sun=half(1.f-.88f*smoothstep(.55f,.9f,near)*smoothstep(0.f,.9f,cover));
    }
    if(SKIN!=pinePaper && bed>-.24h) {
        // A cushion lies level with the plates, so it does not follow the furrows down.
        // Its shoots stand up as the crumbs do, so they are drawn out in the same way.
        float draw=clamp(low,0.f,3.f), fold=floor(draw);
        const half blend=half(smoothstep(.32f,.68f,draw-fold));
        float2 tall=float2(4.f,4.f*exp2(-fold)), taller=float2(4.f,2.f*exp2(-fold));
        half4 tuft=blend<.98h ? dense.cushion.sample(soft,at.q*tall+.37f*fold,gradient2d(at.qx*tall,at.qy*tall)) : half4(0);
        if(blend>.02h)tuft=mix(tuft,dense.cushion.sample(soft,at.q*taller+.37f*fold+.37f,gradient2d(at.qx*taller,at.qy*taller)),blend);
        tuft=saturate(.45h+(tuft-.45h)*(1.h+1.3h*blend*(1.h-blend)+.5h*half(smoothstep(1.f,3.f,fine))));
        // Several kinds and ages grow side by side.
        half kind=half(.5f+.5f*sin(18.85f*at.q.x+3.1f*sin(9.7f*at.q.y+.7f)+2.f*sin(12.566f*at.q.x+23.f*at.q.y)));
        // The middle is closed. Towards the rim only the tallest shoots stand, one by one.
        half edge=bed+1.15h*(tuft.z-.52h)+.45h*smoothstep(.15h,.5h,bed);
        half cover=smoothstep(0.h,.22h,edge), body=smoothstep(-.05h,.60h,bed);
        ao*=1.h-.55h*smoothstep(-.25h,.02h,edge)*(1.h-cover);
        half3 green=mix(half3(.026h,.045h,.012h),half3(.044h,.055h,.018h),kind);
        green=mix(green,half3(.070h,.050h,.024h),.5h*smoothstep(.62h,.95h,tuft.w)*(1.h-.5h*body));
        green*=(.30h+1.45h*smoothstep(.12h,.88h,tuft.z))*(.70h+.50h*body);
        // Even a thick cushion dips where a furrow runs under it.
        green*=.62h+.38h*smoothstep(.15h,.65h,h);
        // Light shines through the tips at the rim of a cushion.
        green*=1.h+.55h*(1.h-body)*smoothstep(.35h,.8h,tuft.z);
        half2 lean=(tuft.xy*2.h-1.h)*.8h+(broad.xy*2.h-1.h)*.5h+slope*(.75h-.40h*body);
        float3 soft3=normalize(N*float(sqrt(max(.12h,1.h-dot(lean,lean))))+T*float(lean.x)+B*float(lean.y));
        base=mix(base,green,cover);
        n=normalize(mix(n,soft3,float(cover)));
        ao=mix(ao,mix(.50h,1.h,smoothstep(.05h,.6h,tuft.z))*mix(.8h,1.h,body),cover);
        rough=mix(rough,.96h,cover);
        sun=mix(sun,1.h-.4h*(1.h-tuft.z),cover);
    }
    return Wood{float3(base),n,float(ao),float(rough),float(sun),float(h)};
}
// The height on the tree that a mirrored coordinate of the 18 m scan stands for, near `y`.
inline float unfolded(float v,float y) {
    float s=18.f*(1.f-v);
    float a=s+36.f*round((y-s)/36.f), b=-s+36.f*round((y+s)/36.f);
    return abs(a-y)<abs(b-y) ? a : b;
}

// Smooth chance along a line, for edges that wander.
inline float wander(float y,float salt) {
    float i=floor(y), f=y-i;
    float2 a=fract(sin((float2(i,i+1.f)+salt)*12.9898f)*43758.5453f);
    return mix(a.x,a.y,f*f*(3.f-2.f*f))*2.f-1.f;
}
// Fibres of bare wood. `across` and `along` are metres. Fine lines that run far along the grain, then
// brightness, the slope across them and how open a crack stands.
inline float3 fibres(texture2d<float> grain,float across,float along,float2 dx,float2 dy) {
    // Any finer across, and from a hand's width off they would all melt into one colour.
    constexpr float2 wide=float2(3.6f,.23f), thin=float2(9.3f,.71f);
    float4 a=grain.sample(tile,float2(across,along)*wide,gradient2d(dx*wide,dy*wide));
    float4 b=grain.sample(tile,float2(across,along)*thin+.37f,gradient2d(dx*thin,dy*thin));
    return float3(saturate(.5f+1.25f*(a.z-.5f)+1.05f*(b.z-.5f)),(a.x-.5f)+.8f*(b.x-.5f),1.f-smoothstep(.24f,.46f,min(a.w,b.w+.06f)));
}
// Up the trunk the eye only grazes the wood, and its grain has to stay sharp there.
constexpr sampler grazed(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(8));
// A lightning scar: a strip of bare grey wood that lies deeper than the bark, and on either side of
// it a rolled lip of new bark. `x` is metres from its middle, `wide` half the bare strip.
inline void scarred(thread Wood& w,DenseBark dense,float x,float y,float wide,float2 dx,float2 dy,
                    float3 N,float3 around,float3 V,float3 L,float night) {
    float side=x<0.f ? -1.f : 1.f;
    // The two edges wander each in its own way. Here and there a flake of old bark still holds.
    float own=side*7.3f, flake=wander(y*11.f,own+9.f)+.3f*wander(y*83.f,own+2.f);
    float edge=wide*(1.f+.24f*wander(y*4.1f,own)+.12f*wander(y*13.f,own+3.f)+.05f*wander(y*61.f,own+5.f)+.04f*wander(y*170.f,own+8.f)-.26f*smoothstep(.1f,.9f,flake));
    // The lips are as wide as a finger. Where the wood closes they meet in a seam.
    float low=smoothstep(0.f,.014f,wide), lip=(.019f+.004f*wander(y*2.7f,own+1.f))*(.45f+.55f*low), off=abs(x)-edge;
    if(off>lip*1.35f)return;
    float pixel=max(length(dx),length(dy)), soften=max(.0006f,length(float2(dx.x,dy.x)));
    float t=saturate(off/lip);
    // It ends against the old plates, high ones sooner than low ones, so its rim follows them.
    float rim=off/lip+.10f*wander(y*47.f,own+2.f)+.55f*(w.dark-.6f);
    float roll=(1.f-smoothstep(1.02f,1.14f,rim))*low;
    if(roll>0.f && off>-soften) {
        // New bark: smooth, a little warmer than the old, with crumbs and shallow creases.
        float4 g=float4(dense.grain.sample(grazed,float2(x,y)*4.24f,gradient2d(dx*4.24f,dy*4.24f)));
        float4 fold=float4(dense.bare.sample(grazed,float2(x*2.2f,y*1.1f)+.31f,gradient2d(dx*float2(2.2f,1.1f),dy*float2(2.2f,1.1f))));
        float3 young=mix(dot(w.colour,float3(.24f,.65f,.11f))*float3(1.12f,1.f,.86f),float3(.098f,.082f,.064f),.68f);
        // It has grown in thin wrinkles across, and its back catches the light.
        float wrinkle=wander(y*210.f+9.f*wander(x*60.f,own)+2.f*wander(y*31.f,own),own+4.f)*(1.f-smoothstep(.0008f,.0025f,pixel));
        young*=(.45f+1.1f*g.z)*(.55f+.45f*fold.w)*(.74f+.48f*fold.z)*(1.f+.10f*wrinkle)*(.62f+.62f*sin(3.14159f*saturate(.12f+.88f*t)));
        // Up out of the gap, over the top, and gently down into a crease against the old bark.
        float tilt=side*(2.1f*(t-.45f)-1.2f*pow(1.f-t,5.f))+(fold.x-.5f)*1.1f;
        float3 n=normalize(N+around*(tilt+.9f*(g.x-.5f))-float3(0,1,0)*(.9f*(g.y-.5f)+.16f*wrinkle));
        float seat=1.f-.70f*smoothstep(.84f,1.08f,rim);
        w.colour=mix(w.colour,young,.86f*roll);
        w.normal=normalize(mix(w.normal,n,roll));
        w.dark=mix(w.dark,(.30f+.70f*smoothstep(0.f,.22f,t))*seat*(.6f+.4f*fold.w),roll);
        w.sun=mix(w.sun,1.f,roll);
        w.roughness=mix(w.roughness,.78f,roll);
    }
    float bare=smoothstep(-soften,soften,-off)*step(.0015f,wide);
    if(bare<=0.f)return;
    // The wood lies deeper than the lips. Go on along the line of sight down to it.
    float deep=.0060f*low, NoV=max(dot(N,V),.24f);
    float2 to=float2(dot(V,around),V.y)*(deep/NoV);
    float at=x-to.x, down=y-to.y, inside=edge-abs(at);
    // The grain goes with the strip. It drifts across the tile, so that the tile is not seen to repeat.
    float2 uv=float2(at*4.f+.23f*down+.11f*sin(1.9f*down),-down*2.f), ux=float2(dx.x*4.f+.23f*dx.y,-dx.y*2.f), uy=float2(dy.x*4.f+.23f*dy.y,-dy.y*2.f);
    float4 g=float4(dense.bare.sample(grazed,uv,gradient2d(ux,uy)));
    // Within a hand's width a pixel is finer than the tile. The same threads once more, thinner, carry on.
    float micro=1.f-smoothstep(.00013f,.00032f,pixel);
    if(micro>.01f)g.xyz+=(float4(dense.bare.sample(grazed,uv*3.3f+.43f,gradient2d(ux*3.3f,uy*3.3f))).xyz-float3(.5f,.5f,.55f))*float3(.6f,.6f,.55f)*micro;
    float2 slope=(g.xy*2.f-1.f)*1.6f;
    float open=smoothstep(.05f,.92f,g.w), silver=saturate((g.z-.24f)*1.45f);
    // Bleached on the crests, brown below them, nearly black in the cracks. Rain leaves long stains.
    float stain=.5f+.5f*wander(at*46.f+1.4f*wander(down*2.1f,61.f)+5.f,63.f);
    stain=smoothstep(.35f,.95f,stain+.45f*wander(down*3.3f,67.f));
    float3 wood=mix(float3(.058f,.045f,.033f),float3(.232f,.220f,.196f),silver);
    wood=mix(wood,wood*float3(.70f,.58f,.46f),.75f*stain);
    wood*=mix(float3(.10f,.075f,.055f),float3(1.f),open);
    // A trace of algae where the damp rises from the ground, thicker in the shelter of the lips.
    float damp=(1.f-smoothstep(1.f,7.f,down))*(.35f+.65f*exp(-max(0.f,inside)*110.f))*smoothstep(-.4f,.5f,wander(down*7.f,71.f)+1.2f*(g.z-.5f));
    wood=mix(wood,dot(wood,float3(.24f,.65f,.11f))*float3(.78f,1.10f,.50f),.6f*damp);
    // The moon would make so pale a wood shine like a lamp.
    wood*=1.f-.32f*night;
    float3 n=normalize(N*sqrt(max(.1f,1.f-dot(slope,slope)))+around*(slope.x-.30f*at/max(wide,.01f))-float3(0,1,0)*slope.y);
    // Under the lip it is dark, and where the ray meets the lip from inside there is only its wall.
    float snug=smoothstep(0.f,.0085f,inside);
    float shade=1.f-smoothstep(-.002f,.003f,abs(at+dot(L,around)*deep/max(.2f,dot(N,L)))-edge);
    wood=mix(float3(.030f,.022f,.016f),wood,smoothstep(-.001f,.0035f,inside));
    // Slopes that melt into one pixel leave the wood rougher.
    float melt=smoothstep(.0003f,.003f,pixel);
    w.colour=mix(w.colour,wood,bare);
    w.normal=normalize(mix(w.normal,n,bare));
    w.dark=mix(w.dark,(.16f+.84f*snug)*(.30f+.70f*open),bare);
    w.sun=mix(w.sun,shade*(.25f+.75f*open),bare);
    w.roughness=mix(w.roughness,.80f+.12f*melt,bare);
}
// Round lumps on a lattice that closes round the trunk, big ones among small. How high, then the
// slope along both axes.
inline float3 lumps(float2 q,float round) {
    float2 i=floor(q), f=q-i;
    float sum=0.f, high=0.f; float2 way=0;
    for(int v=-1;v<2;v++)for(int u=-1;u<2;u++) {
        float2 c=i+float2(u,v), k=float2(fmod(c.x+4.f*round,round),c.y);
        float3 h=fract(sin(float3(dot(k,float2(127.1f,311.7f)),dot(k,float2(269.5f,183.3f)),dot(k,float2(419.2f,371.9f))))*43758.5453f);
        float2 d=float2(u,v)+h.xy-f;
        // Its own size for each. Where two meet they melt into each other, and the bigger one wins.
        float size=.34f+.62f*h.z*h.z, t=max(0.f,1.f-dot(d,d)/size), w=t*t*(.2f+size);
        sum+=w; high+=w*t; way+=w*d/size;
    }
    float over=1.f/max(sum,.04f);
    return float3(high*over,way*over);
}
// A burr: a swelling full of knobs of all sizes, with the bark of the tree drawn tight over them.
// `rise` is the slope of the swelling as a whole.
inline void burred(thread Wood& w,float share,float turn,float y,float pixel,float3 rise,float3 N,float3 T,float3 B) {
    constexpr float girth=1.885f;
    float2 at=float2(turn*girth,-y);
    // Nothing in it runs straight.
    at+=float2(sin(at.y*37.f+2.f*sin(at.y*13.f)),sin(turn*37.6991f+at.y*9.f))*.013f;
    float3 a=lumps(at*float2(33.f/girth,11.5f),33.f);
    float3 b=lumps(at*float2(88.f/girth,31.f)+a.yz*.3f,88.f);
    float fine=1.f-smoothstep(.0025f,.010f,pixel);
    // Bark.lip in Oak.swift: from there to 1 lies the hole of a rotted limb, inside a thick rolled rim.
    constexpr float lip=.62f;
    float hole=(share-lip)/(1.f-lip)+.10f*(a.x-.4f)+.05f*(b.x-.4f);
    share=min(1.f,share/lip);
    float edge=smoothstep(.04f,.36f,share+.22f*(a.x-.4f));
    if(edge<=0.f)return;
    float2 slope=-(a.yz*1.5f+b.yz*.75f*fine);
    float open=smoothstep(0.f,.45f,a.x), small=mix(1.f,smoothstep(0.f,.4f,b.x),fine);
    float3 skin=mix(w.colour,dot(w.colour,float3(.24f,.65f,.11f))*float3(1.22f,.99f,.78f),.7f);
    skin=mix(skin,float3(.118f,.090f,.064f),.30f)*(.40f+.92f*open*open)*(.62f+.46f*small);
    float3 n=normalize(N-rise*.050f+T*slope.x+B*slope.y+.55f*(w.normal-N));
    w.colour=mix(w.colour,skin,edge);
    w.normal=normalize(mix(w.normal,n,edge));
    w.dark=mix(w.dark,mix(w.dark,1.f,.4f)*(.30f+.70f*open)*(.55f+.45f*small),edge);
    if(hole>-.35f) {
        // The rim is smooth where it still grows inwards. Behind it there is rotten brown wood for a finger's
        // breadth, and then the dark.
        float rolled=smoothstep(-.35f,-.05f,hole), in=smoothstep(-.05f,.07f,hole);
        w.colour=mix(w.colour,skin*1.15f,.6f*rolled);
        w.normal=normalize(mix(w.normal,normalize(N-rise*.10f),.65f*rolled));
        float3 rot=float3(.070f,.040f,.022f)*(.4f+.9f*b.x)*(1.f-smoothstep(.02f,.42f,hole));
        w.colour=mix(w.colour,rot+float3(.0035f,.0028f,.0022f),in);
        w.dark*=1.f-.86f*smoothstep(-.03f,.30f,hole);
        w.sun*=1.f-.9f*in;
        w.roughness=mix(w.roughness,.96f,in);
    }
}
// MARK: The joint of a limb

// Two barks grow into one another over a web. `share` is how much of the trunk there is, evenly from 1 at the foot to 0 at
// the end of the web. The plates that stand higher win the seam, so it follows the furrows and is no soft smear. Only
// where webbed() lies between 0 and 1 are both barks read.
inline float webbed(float rim) {return smoothstep(.58f,.94f,rim);}
inline float webWon(float foot,float trunkHigh,float limbHigh) {
    return foot>=1.f ? 1.f : smoothstep(.36f,.64f,foot+(trunkHigh-limbHigh)*2.2f*foot*(1.f-foot));
}
// The ridge that is pushed up in the upper angle and hangs down on both sides. Joint in Oak.swift has its shape: `there` is
// how much of it stands here and `off` how far over its crest this is, in spans of 55 mm. `broad` is half its breadth in
// metres, `at` metres round and up the trunk, `green` how much moss sits on it.
inline void crotched(thread Wood& w,DenseBark dense,float there,float off,float broad,float3 skin,float green,float2 at,float2 dx,float2 dy,float3 N,float3 B) {
    if(there<=.02f)return;
    float4 g=float4(dense.grain.sample(soft,at*3.7f,gradient2d(dx*3.7f,dy*3.7f)));
    float4 fine=float4(dense.grain.sample(soft,at.yx*14.3f+.37f,gradient2d(dx.yx*14.3f,dy.yx*14.3f)));
    float pixel=length(float2(dx.y,dy.y)), crumb=g.z-.5f;
    // It is pushed up in lumps, thick here and thin there, and frays along its rims.
    float lump=.55f*sin(at.x*61.f+2.f*sin(at.x*23.f))+.45f*sin(at.x*143.f+at.y*40.f);
    // An even wave looks like a rope here, so the scan does it.
    float fray=2.6f*(fine.z-.5f);
    float o=off*.055f+broad*(.95f*crumb+.34f*fray+.95f*(w.high-.6f)), wide=broad*(1.f+.34f*lump)*(.35f+.65f*there);
    float share=smoothstep(.03f,.34f,there+.35f*crumb+.08f*lump);
    float crest=share*(1.f-smoothstep(.55f*wide,1.05f*wide+pixel,abs(o)));
    // Dirt and shade lie along both sides of it.
    float beside=share*exp(-(abs(o)-1.25f*wide)*(abs(o)-1.25f*wide)/(.16f*broad*broad+pixel*pixel));
    // Finer wrinkles run beside it, each fainter than the last.
    float away=abs(o)/broad, line=smoothstep(.45f,.95f,sin(away*4.1f+1.7f*lump+1.4f*fray))*(1.f-smoothstep(.12f*broad,.45f*broad,pixel));
    line*=share*smoothstep(1.3f,1.9f,away)*(1.f-smoothstep(1.9f,min(6.f,.046f/broad),away));
    w.colour*=1.f-.42f*line;
    w.normal=normalize(w.normal+B*(.22f*line*sign(o)));
    w.colour*=1.f-.34f*beside;
    w.dark*=1.f-.36f*beside;
    // Old leaves turn to earth over it, and there moss starts.
    float held=share*smoothstep(0.f,.5f*broad,o)*(1.f-smoothstep(1.4f*broad,3.0f*broad+.006f,o+1.2f*broad*crumb));
    w.colour=mix(w.colour,float3(.034f,.050f,.013f)*(.4f+1.4f*g.z),green*held*smoothstep(.42f,.60f,.5f*(g.z+fine.z)+.10f*lump));
    if(crest<=0.f)return;
    // The bark itself goes on through it, crushed and cracked across.
    float crack=smoothstep(.26f,.50f,g.w)*(.60f+.40f*smoothstep(-.6f,.1f,fray+.5f*lump));
    float3 n=normalize(N-B*(.50f*clamp(o/wide,-1.f,1.f))+1.15f*(w.normal-N)+B*(1.5f*(g.y-.5f))+normalize(cross(B,N))*(1.5f*(g.x-.5f)+.22f*fray));
    w.colour=mix(w.colour,mix(w.colour*.60f,skin,.55f)*(.25f+1.5f*g.z)*(.40f+.60f*crack),.92f*crest);
    w.normal=normalize(mix(w.normal,n,crest));
    w.dark*=mix(1.f,.55f+.45f*crack,crest);
    w.roughness=mix(w.roughness,.93f,crest);
}
// The close bark on the trunk at `turn` rounds and height `y`. `habit` is Habit.shown in Oak.swift:
// how far the grain leans, tiles round the trunk, moss and crusts.
inline Lie trunkLie(float turn,float y,float2 turns,float2 ys,float4 habit,float liking) {
    Lie lie;
    float tall=habit.y/(2.f*tileWidth), lean=habit.x/1.885f;
    lie.q=float2((turn+lean*y)*habit.y,-y*tall);
    lie.qx=float2((turns.x+lean*ys.x)*habit.y,-ys.x*tall);
    lie.qy=float2((turns.y+lean*ys.y)*habit.y,-ys.y*tall);
    lie.moss=liking;
    lie.crust=habit.w;
    lie.thick=.3f;
    return lie;
}

// The bark of an oak on the trunk. `habit.y` holds three things: tiles round the trunk, eight times the kind of
// bark, and a number of its own below the point. No oak wears the same from foot to top. At the foot the plates
// are deep and dark. Up the trunk they grow longer and flatter, and then the thin bark of young wood begins, in
// tongues, first on one side, and old bark comes back here and there. Each of the sums below is slow and
// smooth, and their lengths share no common multiple, so nothing is seen twice.
// The four slowest of them, each 0 to 1. `own` is the number that oakLie takes out of `habit`.
inline float4 oakWaves(float turn,float y,float own) {
    float x=turn*6.2831853f, wave=6.2831853f*own, s0=sin(1.31f*y+wave), z0=.5f+.5f*sin(x+.71f*y+wave);
    return float4(z0,.5f+.5f*sin(2.f*x-1.13f*y+2.f*wave+1.1f*s0),.5f+.5f*sin(x-.37f*y+3.f*wave+3.f*z0),.5f+.5f*sin(3.f*x+1.9f*y+wave+1.3f*s0));
}
inline float oakOwn(float4 habit) {float rest=habit.y-8.f*float(int(habit.y*.125f));return 2.f*fract(rest);}
// On the trunk the corners of the mesh bring the waves along. The foot of a limb has to work them out.
inline Lie oakLie(float turn,float y,float2 turns,float2 ys,float3 dx,float3 dy,float4 habit,float liking,float shaded,float4 slow) {
    const int kind=int(habit.y*.125f);
    float rest=habit.y-8.f*float(kind), tiles=floor(rest), own=2.f*fract(rest), wave=6.2831853f*own;
    float x=turn*6.2831853f, tall=tiles/(2.f*tileWidth);
    // How the grain wanders, in rounds, and how fast in a metre.
    float lean=habit.x/1.885f, bent=.0105f*sin(.83f*y+wave)+.0050f*sin(2.1f*y+2.f*wave);
    float going=lean+.0087f*cos(.83f*y+wave)+.0105f*cos(2.1f*y+2.f*wave);
    // Plates are short at the foot and long above. In rings of slower and faster years they crowd and stretch.
    float fall=exp(-max(y,-3.f)/13.f), s0=sin(1.31f*y+wave);
    float run=.74f*y-5.72f*fall+.075f*s0;
    float pace=.74f+.44f*fall+.098f*cos(1.31f*y+wave);
    Lie lie;
    lie.q=float2((turn+lean*y+bent)*tiles,-run*tall);
    lie.qx=float2((turns.x+going*ys.x)*tiles,-pace*ys.x*tall);
    lie.qy=float2((turns.y+going*ys.y)*tiles,-pace*ys.y*tall);
    lie.moss=liking;
    lie.crust=habit.w;
    lie.thick=.3f;
    lie.own=own;
    lie.size=float2(1.f,2.f*tileWidth/(tiles*pace));
    lie.pick=patchAt(turn,y+37.f*own,dx,dy);
    // Tongues of the thin bark reach down between the old plates.
    float stray=.55f*sin(x+.19f*y+wave)+.40f*sin(2.f*x-.61f*y+2.f*wave)+.28f*sin(5.f*x+2.3f*y+2.f*s0)+.12f*sin(12.f*x-5.3f*y+2.f*s0);
    float up=smoothstep(12.f,150.f,y+30.f*own), d=mix(-1.45f,.05f,up)+stray;
    float rate=max(abs(dfdx(d))/max(1e-6f,length(dx)),abs(dfdy(d))/max(1e-6f,length(dy)));
    // The practice oak keeps its bark, which stands for every old oak.
    if(kind>0 || own>0.f)become(lie.pick,d,clamp(.016f*rate,.0004f,.25f),kind,young);
    else {lie.pick.kind=0;lie.pick.otherKind=0;}
    half z0=half(slow.x), z1=half(slow.y), z2=half(slow.z), z3=half(slow.w);
    half foot=half(1.f-smoothstep(-.2f,4.5f,y)), high=half(smoothstep(3.f,30.f,y)), dry=half(saturate(.45f-2.9f*shaded)), crusts=half(habit.w);
    // Where something has rubbed it for years the bark is flat and pale.
    half worn=smoothstep(.86h,.99h,z1*(.55h+.45h*z2)+.12h*z3);
    lie.deep=(1.h+.32h*foot-.10h*high)*(.90h+.28h*z2)*(1.h-.38h*worn);
    lie.hue=mix(half3(1.h),half3(.70h,.67h,.63h),foot)*(1.h+.16h*high)*(.84h+.32h*mix(z0,z3,.35h))*(1.h+.16h*worn);
    lie.hue*=mix(half3(1.07h,.99h,.90h),half3(.96h,1.h,1.03h),z2);
    lie.algae=.52h*half(smoothstep(-.02f,.17f,shaded))*(.35h+.65h*z1)+.26h*foot*z0-.22h*high;
    // Each is the share of the bark it covers.
    lie.grows=half4(saturate(.01h+.24h*z0*z0*(.45h+.55h*dry)*(.5h+.5h*high)+.05h*crusts-.08h*foot),
                    saturate(.11h*dry*z3*z3*half(smoothstep(2.f,16.f,y))),
                    saturate(.02h+.17h*z2*z2*(1.h-.45h*dry)+.06h*crusts-.05h*foot),
                    .10h+.30h*z1*z1+.10h*foot);
    return lie;
}

// MARK: Scots pine

// The same piece of trunk in tiles of paper, half as tall and a third as wide: its flakes run up the tree.
inline Lie paperLie(Lie a) {
    constexpr float2 more=float2(3.f,2.f);
    a.q*=more;a.qx*=more;a.qy*=more;a.size/=more;
    a.pick.from=fract(a.pick.from*2.f+.31f);a.pick.other=fract(a.pick.other*2.f+.31f);
    return a;
}
// The scan was lit softly and warm. In the light of this wood the paper has to be deeper to be as orange.
// In June it is a dull salmon, not the orange of an evening in winter.
constant float3 paperHue=float3(.78f,.78f,.80f);
inline float3 inJune(float3 c) {return mix(c,dot(c,float3(.24f,.65f,.11f))*float3(1.34f,.93f,.72f),.55f)*paperHue;}
// The trunk of a pine at height `y`: thick grey plates at the foot, redder as they thin out, and from
// `start` metres on the orange paper, which first shows where single plates have come off.
template<int LESS> inline Wood pineTrunk(texture2d<float> grain,DenseBark dense,DenseBark paper,Lie lie,float turn,float y,float start,
                      float3 N,float3 V,float3 L,float range) {
    float x=turn*6.2831853f, up=(y-start)/(.34f*start);
    // Tongues of paper reach down between the plates, further on one side of the tree than on the other.
    float stray=.55f*sin(x+.21f*y)+.45f*sin(2.f*x-.83f*y+1.f)+.35f*sin(5.f*x+2.9f*y+2.f*sin(1.7f*y))+.22f*sin(11.f*x-6.1f*y+1.5f*sin(3.f*x+4.f*y));
    float turned=up+.62f*stray;
    Wood w{};
    float share=1.f;
    if(turned<.45f) {
        w=sampleWood<pinePlates,LESS>(grain,dense,lie,N,V,L,range);
        // A plate goes as a whole: the last to go are the high ones.
        share=smoothstep(-.10f,.10f,turned+.9f*(.62f-w.high));
        float light=dot(w.colour,float3(.24f,.65f,.11f)), low=1.f-smoothstep(-2.6f,-.35f,turned);
        // Old plates are weathered to grey-brown, with a breath of pink where a leaf has just come off.
        w.colour=mix(w.colour,light*float3(1.24f,.955f,.80f),.30f+.42f*low);
        w.colour*=1.f+.10f*low;
    }
    if(share>0.f) {
        Wood o=sampleWood<pinePaper,LESS>(grain,paper,paperLie(lie),N,V,L,range);
        // Whole sheets have gone grey or pale in long streaks, and it glows most high up.
        float streak=.5f+.25f*sin(7.f*x+1.1f*y+2.f*sin(.9f*y))+.25f*sin(13.f*x-.7f*y+1.7f*sin(1.9f*y+x));
        float light=dot(o.colour,float3(.24f,.65f,.11f));
        o.colour=mix(o.colour,light*float3(1.30f,.95f,.72f),.42f*smoothstep(.45f,.95f,streak)*(1.f-.5f*saturate(up*.4f)));
        o.colour=inJune(o.colour)*mix(.80f,1.f,smoothstep(.0f,.5f,streak));
        if(share>=1.f)return o;
        w.colour=mix(w.colour,o.colour,share);
        w.normal=normalize(mix(w.normal,o.normal,share));
        // The plates that are left stand over the paper and shade it.
        w.dark=mix(w.dark,o.dark,share)*(1.f-1.1f*share*(1.f-share));
        w.roughness=mix(w.roughness,o.roughness,share);
        w.sun=mix(w.sun,o.sun,share);
    }
    return w;
}
// Resin that ran down from a wound: clear amber where it is fresh, white and crusted where it is old.
inline void resined(thread Wood& w,texture2d<float> detail,float amount,float2 at,float2 dx,float2 dy,float3 N) {
    float4 g=detail.sample(tile,at*float2(9.f,2.4f),gradient2d(dx*float2(9.f,2.4f),dy*float2(9.f,2.4f)));
    float run=smoothstep(.30f,.52f,amount+.55f*(g.z-.5f)+.10f*(w.high-.5f));
    if(run<=0.f)return;
    float old=smoothstep(.35f,.62f,g.w+.25f*sin(at.y*31.f+at.x*90.f)), body=smoothstep(.45f,.95f,amount);
    float3 c=mix(float3(.150f,.070f,.020f),float3(.42f,.375f,.285f)*(.55f+.9f*g.z),.35f+.65f*old);
    w.colour=mix(w.colour,c,run*.9f);
    w.normal=normalize(mix(w.normal,normalize(N+.35f*(w.normal-N)),run*body));
    w.roughness=mix(w.roughness,mix(.24f,.62f,old),run);
    w.dark=mix(w.dark,min(1.f,w.dark*1.3f),run);
}
// A cone of last year: scales in two sets of spirals, each with a pale boss.
inline Wood coneWood(float2 uv,float3 N,float3 V,float3 around,float3 along) {
    float2 q=float2(uv.x*5.f+uv.y*4.f,uv.x*5.f-uv.y*4.f), i=floor(q), f=q-i-.5f;
    float d=max(abs(f.x),abs(f.y)), boss=1.f-smoothstep(.04f,.16f,length(f)), gap=smoothstep(.36f,.50f,d);
    float own=fract(sin(dot(i,float2(12.99f,78.23f)))*43758.5f);
    Wood w{};
    w.colour=mix(float3(.150f,.098f,.060f),float3(.225f,.185f,.140f),boss)*(.75f+.5f*own)*(1.f-.80f*gap);
    w.normal=normalize(N+around*(f.x+f.y)*1.1f+along*(f.x-f.y)*1.1f);
    w.dark=1.f-.65f*gap;w.roughness=.8f;w.sun=1.f-.5f*gap;w.high=.5f;
    return w;
}
// Bark, kinds 0 and 1. `tone` is the colour of this tree. KIND is that of TreeKind in World.swift: 0 for an
// oak, 1 for a pine, whose paper comes in `bark` and `dense.bare`. In `habit` a pine has the height at which
// its paper begins where an oak has its crusts.
// MARKS is false for a piece of trunk with neither burr nor scar, see TrunkStrips.
template<int KIND,int LESS=0,bool MARKS=true> inline void barkSurface(thread Surface& s,Raster i,Spot at,constant Frame& f,float3 tone,float4 habit,
                        texture2d<half> bark,texture2d<float> grain,DenseBark dense) {
    float3 p=i.local, own=at.own, V=at.view, L=at.light, N=s.normal;
    float ao=s.ao;
    // On a hot phone the relief is drawn in towards the eye. Then all this is as if it lay further off.
    const float range=length(f.eyeTime.xyz-i.world)/max(1e-3f,1.f-f.zenith.w);
    // Where the crown keeps out the sun, the plates throw no shadows of their own.
    float3 lamp=s.furrow>0.f ? L : -N;
    float3 around=normalize(float3(own.z,0,-own.x)), up=float3(0,1,0);
    // Moss keeps to the side that the noon sun never reaches, at every hour. MossBeds knows it too.
    float shaded=mossSide(own.xz);
    // At its foot a limb wears the bark of the trunk. Only the seam between needs both.
    float foot=i.kind<.5f ? 0.f : webbed(i.rim);
    float liking=clamp(mossy(tone)+habit.z,0.f,1.6f);
    // The green of an oak is what grows on it. Its bark itself is never greener than brown.
    float light=dot(tone,float3(.24f,.65f,.11f));
    tone=mix(tone,light*float3(1.03f,1.f,.93f),tone.g>max(tone.r,tone.b) ? .85f : .35f);
    DenseBark paper=dense;
    float papered=0.f;
    if(KIND==1) {
        paper.plates=bark;paper.form=dense.bare;
        papered=habit.w;habit.w=0.f;
        // Pines differ less than oaks, and only in how light they are.
        tone=float3(mix(1.f,light,.35f));
        // Moss stays at the foot.
        liking*=1.f-smoothstep(2.f,14.f,own.y);
    }
    // How many tiles go round. For an oak there is more in that number, see oakLie.
    const float tiles=KIND==0 ? fmod(floor(habit.y),8.f) : habit.y;
    Wood w{};
    if(i.kind<.5f) {
        // The height itself is the chart, so nothing turns round where the scan does.
        float2 turns=float2(at.tx.x,at.ty.x), ys=float2(at.dx.y,at.dy.y);
        Lie lie=KIND==0 ? oakLie(i.uv.x,own.y,turns,ys,at.dx,at.dy,habit,liking,shaded,float4(i.slow)) : trunkLie(i.uv.x,own.y,turns,ys,habit,liking);
        lie.T=normalize(around+habit.x*up); lie.B=-up;
        lie.size=float2(6.28318f*length(own.xz)/(tiles*sqrt(1.f+habit.x*habit.x)),KIND==0 ? lie.size.y : 2.f*tileWidth/habit.y);
        if(KIND!=0)lie.pick=patchAt(i.uv.x,own.y,at.dx,at.dy);
        lie.uv=i.uv.xy; lie.ux=at.tx; lie.uy=at.ty;
        lie.damp=shaded;
        w=KIND==1 ? pineTrunk<LESS>(grain,dense,paper,lie,i.uv.x,own.y,papered,N,V,lamp,range) : sampleWood<oakBark,LESS>(grain,dense,lie,N,V,lamp,range);
        if(KIND==1 && i.uv.z>.02f)resined(w,dense.grain,i.uv.z*10.f,float2(i.uv.x*1.885f,-own.y),float2(at.tx.x*1.885f,-at.dx.y),float2(at.ty.x*1.885f,-at.dy.y),N);
        if(KIND==1 && i.uv.z<-.002f)crotched(w,dense,-10.f*i.uv.z,10.f*i.uv.w,.0115f,float3(.085f,.054f,.039f),.25f,
                                           float2(i.uv.x*1.885f,own.y),float2(at.tx.x*1.885f,at.dx.y),float2(at.ty.x*1.885f,at.dy.y),N,-up);
        float2 swell=float2(dfdx(i.rim),dfdy(i.rim));
        if(MARKS && KIND==0 && i.rim>.01f) {
            float3 r1=cross(at.dy,N), r2=cross(N,at.dx);
            float det=dot(at.dx,r1);
            float3 rise=abs(det)>1e-14f ? (swell.x*r1+swell.y*r2)/det : 0.f;
            rise*=min(1.f,9.f/max(1e-4f,length(rise)));
            burred(w,i.rim,i.uv.x,own.y,max(length(at.dx),length(at.dy)),rise,N,around,-up);
        }
        float bare=length(i.uv.zw);
        if(MARKS && KIND==0 && bare>.001f) {
            float2 middle=i.uv.zw/bare;
            // What points into the trunk is the ridge over a limb.
            float2 outward=normalize(own.xz);
            float there=-10.f*dot(i.uv.zw,outward);
            if(there>0.f)crotched(w,dense,there,10.f*dot(i.uv.zw,around.xz),.0125f,float3(.070f,.054f,.040f),.85f*saturate(liking*1.3f-.1f),
                                  float2(i.uv.x*1.885f,own.y),float2(at.tx.x*1.885f,at.dx.y),float2(at.ty.x*1.885f,at.dy.y),N,-up);
            else if(dot(own.xz,middle)>0.f) {
                float2 over=float2(middle.y,-middle.x);
                scarred(w,dense,dot(own.xz,over),own.y,bare,float2(dot(at.dx.xz,over),at.dx.y),
                        float2(dot(at.dy.xz,over),at.dy.y),N,around,V,lamp,f.skylight.w);
            }
        }
    } else if(foot<1.f) {
        float det=at.tx.x*at.ty.y-at.ty.x*at.tx.y;
        float over=abs(det)>1e-14f ? 1.f/det : 0.f;
        float3 pu=(at.dx*at.ty.y-at.dy*at.tx.y)*over, pv=(at.dy*at.tx.x-at.dx*at.ty.x)*over;
        constexpr float turns=18.f/tileWidth;
        Lie lie; lie.moss=liking; lie.crust=habit.w;
        lie.q=float2(i.uv.x,i.uv.y*turns);
        lie.qx=float2(at.tx.x,at.tx.y*turns);
        lie.qy=float2(at.ty.x,at.ty.y*turns);
        float3 anyway=normalize(cross(N,abs(N.y)<.9f ? up : around));
        lie.T=dot(pu,pu)>1e-12f ? normalize(pu) : anyway;
        lie.B=dot(pv,pv)>1e-12f ? normalize(pv) : cross(N,anyway);
        lie.size=clamp(float2(length(pu),length(pv)/turns),.02f,2.f);
        lie.pick=Patch{float2(0),float2(0),0.f,0,0};
        lie.uv=i.uv.xy; lie.ux=at.tx; lie.uy=at.ty;
        lie.thick=i.rim>0.f ? .13f : clamp(i.uv.z,.002f,.3f);
        // Rain and dust stay on the upper side of a limb.
        lie.damp=.42f*smoothstep(.35f,1.f,N.y)*smoothstep(.02f,.07f,lie.thick)-.95f*smoothstep(0.f,.55f,i.rim);
        if(KIND==0) {
            // Only the thick beginning of a limb has plates like the trunk. The rest wears the thin bark, and lichens
            // like it best of all, for up there it is light.
            float2 q=lie.q*6.2831853f;
            lie.own=2.f*fract(habit.y);
            if(habit.y>3.5f || lie.own>0.f)
                become(lie.pick,.060f-lie.thick+.012f*sin(q.x+1.7f*q.y)+.009f*sin(3.f*q.x-4.1f*q.y+sin(q.y)),.003f,int(habit.y*.125f),young);
            float z0=.5f+.5f*sin(q.x+.9f*q.y+own.y), z1=.5f+.5f*sin(2.f*q.x-1.7f*q.y+2.f*own.y);
            lie.hue=.82f+.30f*z0;
            lie.algae=.35f*z1*(1.f-saturate(N.y))-.1f;
            lie.grows=half4(float4(.05f+.24f*z0*smoothstep(-.6f,.5f,N.y),.09f*z1*saturate(N.y),.04f+.14f*z1,.12f)*smoothstep(.010f,.05f,lie.thick)*(1.f-smoothstep(.2f,.9f,i.rim)));
        }
        if(KIND==1) {
            // On a stem the rest of the chart is free: -1 for a dead stub and -2 for a cone.
            float sort=max(0.f,-i.uv.w);
            if(sort>1.5f)w=coneWood(i.uv.xy,N,V,lie.T,lie.B);
            else {
                w=sampleWood<pinePaper,LESS>(grain,paper,paperLie(lie),N,V,lamp,range);
                // The lowest limbs are as old as the plates and grey above, where the rain runs.
                w.colour=inJune(w.colour);
                float low=1.f-smoothstep(-.9f,.5f,(own.y-papered)/(.34f*papered)), grey=dot(w.colour,float3(.24f,.65f,.11f));
                w.colour=mix(w.colour,grey*float3(1.18f,.98f,.84f)*.62f,saturate(.75f*low+.22f*smoothstep(.2f,.9f,N.y)));
                if(sort>.02f) {
                    float3 fibre=fibres(dense.grain,i.uv.x*.10f,own.y+i.uv.y*3.f,at.tx*float2(.10f,3.f),at.ty*float2(.10f,3.f));
                    w.colour=mix(w.colour,float3(.185f,.172f,.152f)*(.45f+1.05f*fibre.x)*(1.f-.6f*fibre.z),sort);
                    w.roughness=.9f;
                }
            }
        } else w=sampleWood<oakBark,LESS>(grain,dense,lie,N,V,lamp,range);
    }
    if(foot>0.f){
        float y=unfolded(i.uv.w,own.y), way=abs(unfolded(i.uv.w+.0001f,own.y)-y-.0018f)<.0009f ? 18.f : -18.f;
        float2 turns=float2(at.rx.x,at.ry.x), ys=float2(at.rx.y,at.ry.y)*way;
        Lie lie=KIND==0 ? oakLie(i.uv.z,y,turns,ys,at.dx,at.dy,habit,liking,shaded,oakWaves(i.uv.z,y,oakOwn(habit))) : trunkLie(i.uv.z,y,turns,ys,habit,liking);
        lie.T=surfaceU(at.dx,at.dy,lie.qx,lie.qy,around);
        lie.B=surfaceU(at.dx,at.dy,lie.qx.yx,lie.qy.yx,-up);
        lie.size=float2(2.f*tileWidth/tiles,KIND==0 ? lie.size.y : 2.f*tileWidth/tiles);
        if(KIND!=0)lie.pick=patchAt(i.uv.z,y,at.dx,at.dy);
        lie.uv=i.uv.zw; lie.ux=at.rx; lie.uy=at.ry;
        // Moss thins out before the seam, or it would end there in a line.
        lie.damp=shaded-.95f*(1.f-smoothstep(.30f,.85f,i.rim));
        Wood root=KIND==1 ? pineTrunk<LESS>(grain,dense,paper,lie,i.uv.z,y,papered,N,V,lamp,range) : sampleWood<oakBark,LESS>(grain,dense,lie,N,V,lamp,range);
        float mixIn=webWon(foot,root.high,w.high);
        w.colour=mix(w.colour,root.colour,mixIn);
        w.normal=normalize(mix(w.normal,root.normal,mixIn));
        w.dark=mix(w.dark,root.dark,mixIn);
        w.roughness=mix(w.roughness,root.roughness,mixIn);
        w.sun=mix(w.sun,root.sun,mixIn);
    }
    if(KIND==1 && f.weather.y>0.f) {
        // Rain deepens every colour. Wet paper of so clear an orange would turn to brick, so it is dulled first.
        w.colour=mix(w.colour,dot(w.colour,float3(.24f,.65f,.11f))*float3(1.28f,.95f,.76f),.34f*f.weather.y);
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
// Torn wood inside the bark, kind 7. The chart runs in metres across and along the fibres. Then come
// how near the pith it is, 0 to 1, and how near the free end of a splinter.
inline void tornSurface(thread Surface& s,Raster i,Spot at,texture2d<float> detail) {
    float3 N=s.normal;
    float2 uv=i.uv.xy;
    float heart=i.uv.z, tip=i.uv.w;
    float3 f=fibres(detail,uv.x+.0011f*sin(uv.y*70.f+uv.x*90.f),uv.y,at.tx,at.ty);
    float pixel=max(length(at.tx),length(at.ty)), far=smoothstep(.0006f,.004f,pixel);
    // Pale sapwood under the bark, brown heartwood within, and bands of the years between.
    float year=.5f+.5f*sin(heart*78.f+3.f*wander(uv.x*40.f,3.f));
    float3 base=mix(float3(.262f,.172f,.094f),float3(.122f,.074f,.043f),smoothstep(.14f,.42f,heart));
    base*=1.f-.22f*year*(1.f-far);
    base*=.20f+1.58f*f.x;
    // Sun and rain turn the ends grey, in streaks that run back down the fibres.
    float old=saturate(1.25f*smoothstep(.42f,1.15f,tip+.65f*(f.x-.5f)+.25f*wander(uv.x*330.f,7.f)));
    base=mix(base,float3(.205f,.188f,.160f)*(.36f+1.20f*f.x),.78f*old);
    float crack=saturate(1.15f*f.z*(1.f-.6f*far));
    base*=1.f-.78f*crack;
    float3 T=surfaceU(at.dx,at.dy,at.tx,at.ty,float3(1,0,0));
    N=normalize(N+T*(1.9f*f.y*(1.f-.5f*far)));
    if(dot(N,at.view)<0)N=normalize(N-2.f*dot(N,at.view)*at.view);
    s.rough=.88f;
    s.ao*=1.f-.45f*crack;
    s.base=base;
    s.normal=N;
}
// Rain soaks the bark, holds in its furrows and runs down the grain in a thin film.
inline void barkWet(thread Surface& s,thread Wetness& w,Raster i,Spot at,constant Frame& f,
                    texture2d<float> grain,texture2d<float> detail) {
    float wet=f.weather.y;
    float4 g=grain.sample(tile,i.uv.xy,gradient2d(at.tx,at.ty));
    // What the open sky hardly reaches is a furrow, and there the water stands.
    float moss=smoothstep(.66f,.95f,g.a);
    // That chart knows nothing of a scar. No moss grows on its bare wood or on its lips.
    float bare=i.kind<.5f ? length(i.uv.zw) : 0.f;
    if(bare>.001f) {
        float2 middle=i.uv.zw/bare;
        if(dot(at.own.xz,middle)>0.f)moss*=smoothstep(bare+.012f,bare+.026f,abs(dot(at.own.xz,float2(middle.y,-middle.x))));
    }
    float pool=(1.f-smoothstep(.30f,.6f,s.ao))*(1.f-moss);
    // The film breaks up over the grain, and only the wettest crests shine. The rest stays rough.
    // The chart is as long as it is wide on the bark, or the wet would be combed into strands.
    constexpr float2 chart=float2(8.f,76.4f);
    float4 drop=detail.sample(tile,i.uv.xy*chart-float2(0,f.eyeTime.w*.05f),gradient2d(at.tx*chart,at.ty*chart));
    float film=smoothstep(.60f,.78f,drop.z)*smoothstep(.35f,.8f,s.ao)*(1.f-.8f*moss);
    w.dim=mix(.40f+.12f*pool,.16f,moss);
    // Wet moss is a deeper green, not a brighter one: under a grey sky it would glow.
    s.base*=mix(float3(1),float3(.98f,1.05f,1.12f),moss*wet);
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
    bounce+=sunlit(f)*(direct*.55f*round*round*(1.f-.7f*round)*s.ao);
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
