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
    texture2d<float> plates, form, cushion, grain, bare;
    texture2d_array<float> rinds, rindForms;
    texture2d<float> growths;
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
    float thick, damp;
    // How much moss this tree carries, and how far silver crusts have spread on it.
    float moss, crust;
    // What changes slowly along an oak: how deep its furrows are, a tint, and how much leafy lichen, yellow
    // lichen, white crust and rain stain there is, then green algae.
    float deep=1.f;
    float3 hue=1.f;
    float4 grows=0.f;
    float algae=0.f, own=0.f;
};
// The other kinds have smaller pictures than the 4096 that levels are counted by here.
constant float formLess=.678f, skinLess=1.f;
template<int SKIN> inline float highAt(DenseBark dense,int kind,float2 at,float seen) {
    if(SKIN==oakBark && kind>0)return dense.rindForms.sample(step1,at,uint(kind-1),level(max(0.f,seen-formLess))).z;
    return dense.form.sample(step1,at,level(seen)).z;
}
template<int SKIN> inline float4 formAt(DenseBark dense,int kind,float2 at,float2 x,float2 y) {
    if(SKIN==oakBark && kind>0)return dense.rindForms.sample(close,at,uint(kind-1),gradient2d(x,y));
    return dense.form.sample(close,at,gradient2d(x,y));
}
template<int SKIN> inline float4 skinAt(DenseBark dense,int kind,float2 at,float2 x,float2 y) {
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
template<int SKIN> inline Wood sampleWood(texture2d<float> bark,texture2d<float> grain,DenseBark dense,Lie at,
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
    float4 g=formAt<SKIN>(dense,at.pick.kind,q+at.pick.from,qx,qy);
    float won=0.f;
    if(at.pick.share>0.f) {
        float4 g2=formAt<SKIN>(dense,at.pick.otherKind,q+at.pick.other,qx,qy);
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
    float4 c=blurred && at.pick.kind==0 ? dense.plates.sample(soft,there,level(log2(max(1.f,fine*broadly)))) : skinAt<SKIN>(dense,at.pick.kind,there,cx,cy);
    if(won>.01f)c=mix(c,skinAt<SKIN>(dense,at.pick.otherKind,skin+at.pick.other,cx,cy),won);
    // How much of what is seen here is the first kind of bark, and how much the thin one.
    float first=1.f, thin=0.f;
    if(SKIN==oakBark) {
        first=mix(at.pick.kind==0 ? 1.f : 0.f,at.pick.otherKind==0 ? 1.f : 0.f,won);
        thin=mix(at.pick.kind==young ? 1.f : 0.f,at.pick.otherKind==young ? 1.f : 0.f,won);
    }
    // Close by, compression shows as pink and blue specks. Hold the hue nearer to that of wood there.
    if(SKIN==oakBark)c.rgb=mix(c.rgb,dot(c.rgb,float3(.24f,.65f,.11f))*float3(1.12f,.98f,.86f),.55f*speck);
    float h=g.z;
    // Paper has neither moss nor lichen, and needs no chart to say where they grow.
    float4 broad=SKIN==pinePaper ? float4(.5f) : grain.sample(soft,uv,level(max(2.f,lod-1.f)));
    float3 base=c.rgb*mix(float3(1.12f,1.09f,1.05f),float3(.86f,.86f,.80f),smoothstep(.3f,.75f,broad.a));
    // From a few metres off, plates and furrows shrink into each other and the hues of single plates
    // would be left as spots like camouflage. There the wood goes back to one grey-brown, and what the
    // coarse levels have lost in depth is given back to the furrows.
    float far=smoothstep(2.2f,8.f,fine);
    if(SKIN==oakBark) {
        // The floors of its furrows are painted dark. Close by, where their real shade is seen, most of that goes.
        base/=1.f-.34f*first*(1.f-far)*(1.f-smoothstep(.16f,.60f,h));
        base*=at.hue;
    }
    if(far>0.f) {
        float grey=dot(base,float3(.24f,.65f,.11f));
        // The orange of a pine is its own and carries as far as the tree is seen.
        if(SKIN==oakBark)base=mix(base,grey*mix(float3(1),float3(1.13f,.985f,.83f),first)*mix(base/max(grey,1e-4f),float3(1),first),(.20f+.52f*first)*far);
        else if(SKIN==pinePlates)base=mix(base,grey*float3(1.36f,.92f,.68f),.45f*far);
        else base=mix(base,grey*float3(1.66f,.84f,.52f),.30f*far);
        base*=mix(1.f,SKIN==pinePaper ? .84f+.24f*h : .68f+.44f*smoothstep(.22f,.70f,h),far);
    }
    float4 sheets=float4(.5f,.5f,.6f,1.f);
    if(SKIN==pinePaper && far>0.f) {
        // Single flakes melt together here, and a real trunk then shows whole sheets of them. The same tile
        // three times as wide, so that it still closes round the stem, stands in for these.
        constexpr float2 wide=float2(1.f/3.f,.25f);
        // One plain reading does: `fine` counts texels of a picture twice as fine as this one.
        sheets=mix(sheets,dense.form.sample(soft,there*wide+float2(0.f,.37f),level(log2(max(1.f,fine*.15f)))),far);
        base*=.66f+.57f*sheets.z;
    }
    // Thin limbs are greyer and smoother.
    float lum=dot(base,float3(.24f,.65f,.11f));
    if(SKIN==oakBark)base=mix(mix(float3(lum),float3(.105f,.097f,.085f),.55f),base,.35f+.65f*old);
    // The last years' twigs of a pine are buff and rough with the seats of old needles.
    else base=mix(mix(lum*float3(1.45f,.92f,.62f),float3(.120f,.080f,.050f),.6f),base,smoothstep(.0f,.35f,old));
    float2 slope=tilt*((.45f+.55f*old)*(1.f+.9f*far)*(SKIN==pinePaper ? .64f : SKIN==oakBark ? mix(1.f,at.deep,.7f) : 1.f));
    float ao=mix(1.f,mix(g.w,smoothstep(.18f,.86f,g.w),.38f*far),.55f+.45f*old);
    if(SKIN==pinePaper) {slope+=(sheets.xy*2.f-1.f)*.60f*old;ao*=mix(1.f,sheets.w,.7f);}
    float grit=.5f;
    // How many times longer than wide a pixel lies on the bark, in doublings.
    float low=log2(max(1e-9f,length(float2(qx.y,qy.y))*at.size.y)/max(1e-9f,length(float2(qx.x,qy.x))*at.size.x));
    // Grain, crumbs and small cracks at 17 pixels per mm for the last hand's width.
    if(speck>.01f) {
        // A crumb stands up from the bark, so from a low angle it still looks round. A picture of
        // it laid flat would shrink to a dash. So the grain is drawn out along the line of sight
        // by whole doublings, one melting into the next, until it looks as long as it is wide.
        float2 gx=qx*2.6f, gy=qy*2.6f;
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
        // Within a few centimetres a pixel is smaller than the finest crumb. The same tile once more, four
        // times as small, carries on from there.
        float micro=1.f-smoothstep(.20f,.52f,fine);
        if(micro>.01f) {
            float4 m=dense.grain.sample(soft,float2(own.x,own.y*shrink)*4.3f+.17f,gradient2d(dx1*4.3f,dy1*4.3f));
            d+=(m-.5f)*float4(.75f,.75f,.62f,.45f)*micro;
        }
        grit=mix(.5f,d.z,speck);
        // Its dark specks are held back, or they would lie on the bark like pepper.
        base*=1.f+(1.35f-.16f*draw)*max(grit-.5f,-.17f);
        slope+=(d.xy*2.f-1.f)*.55f*speck;
        ao*=mix(1.f,.55f+.45f*smoothstep(.16f,.50f,d.w),speck);
    }
    // Lichen: its place comes from the broad chart, its outline from the crust of the scan.
    // An oak has lichens of its own further down.
    float lichen=SKIN!=pinePlates ? 0.f : 1.f-smoothstep(.10f+.36f*at.crust,.47f+.42f*at.crust,broad.a);
    float crust=smoothstep(.60f,.76f,c.a+.34f*lichen-.12f+.7f*(grit-.5f))*smoothstep(.45f,.7f,h);
    float3 flake=mix(float3(.178f,.192f,.160f),float3(.235f,.238f,.222f),at.crust);
    base=mix(base,flake*(.45f+1.1f*grit),crust*.62f*lichen*(1.f-.55f*far*(1.f-at.crust)));
    // A silver oak is pale all over its plates, not only where a crust has closed.
    if(SKIN==oakBark)base=mix(base,dot(base,float3(.24f,.65f,.11f))*float3(1.42f,1.40f,1.33f),.62f*smoothstep(.35f,1.f,at.crust)*smoothstep(.3f,.6f,h));
    // Moss starts in the furrows on the damp side and climbs over the plates only where it is
    // dampest. Beyond it a green dust of algae lies on the bark.
    float grown=smoothstep(.50f,.86f,broad.a)+at.damp;
    float bed=grown*1.75f-.80f*mix(smoothstep(.25f,.95f,h),.72f,.7f*far)-1.53f+1.05f*at.moss+.9f*max(0.f,at.moss-1.f)+.30f*(1.f-g.w)*(1.f-far)+.7f*(c.a-.5f)+.5f*(grit-.5f);
    float dust=saturate(grown*.9f-.12f)*smoothstep(.05f,.6f,at.moss)*(.35f+1.3f*grit)*(1.f-.45f*far);
    if(SKIN==pinePlates)base=mix(base,lum*float3(.80f,1.04f,.60f),.18f*saturate(dust));
    float rough=.80f+.12f*(1.f-g.w)+.05f*saturate(lod*.2f);
    if(SKIN==oakBark) {
        rough-=.10f*thin;
        // What grows on it and what the rain leaves. Two tiles of it close round the trunk, but aslant to those of
        // the bark, so the same patch never meets the same plates again.
        constexpr float2 a0=float2(1.f,.31f), b0=float2(0.f,.87f);
        float2 gq=float2(dot(at.q,a0),dot(at.q,b0))+float2(at.own,at.own*7.f), gx=float2(dot(at.qx,a0),dot(at.qx,b0)), gy=float2(dot(at.qy,a0),dot(at.qy,b0));
        float4 grew=dense.growths.sample(soft,gq,gradient2d(gx,gy));
        // Water has run down the same ways for years and left them dark, with green along their rims.
        float2 wet=saturate(float2(grew.a+.12f*(1.f-h)-.98f+at.grows.w,at.algae+.55f*grew.a+.22f*(1.f-g.w)-.10f*h+.3f*grit-.65f)*float2(4.2f,2.f));
        base*=1.f-.45f*wet.x;
        base=mix(base,lum*float3(.72f,.98f,.40f)+float3(.004f,.010f,.001f),.72f*wet.y);
        // Lichens keep to the open backs of the plates. Leaves, yellow crumbs and white crusts, all in one sum.
        float3 over=grew.rgb-1.f+at.grows.xyz+.11f*(grit-.5f);
        float3 lives=saturate(over*mix(30.f,18.f,saturate(lod*.3f)))*saturate((h-.22f)*3.4f);
        float body=(.62f+.76f*grit)*(.62f+.45f*g.w);
        // Its lobes are paler at their ends, where it still grows, and the old middle is grey.
        base=mix(base,mix(float3(.225f,.240f,.196f),float3(.150f,.162f,.130f),saturate(over.x*3.3f))*body,.88f*lives.x);
        base=mix(base,float3(.264f,.270f,.240f)*body,.74f*lives.z*(1.f-lives.x));
        base=mix(base,float3(.330f,.225f,.028f)*body,.85f*lives.y);
        // It lies on the bark like cloth and fills the small unevenness in.
        slope*=1.f-.35f*lives.x;
        rough=mix(rough,.93f,max(lives.x,lives.z));
    }
    float3 n=normalize(N*sqrt(max(.05f,1.f-dot(slope,slope)))+T*slope.x+B*slope.y);

    float sun=1.f;
    if(near>.55f && dot(L,N)>-.05f) {
        // Each plate throws its own small shadow. The sun stands high, so it falls down the trunk.
        // Only whole plates count. The crust on them would break into dark spots like camouflage.
        float rise=dot(L,N);
        float2 way=float2(dot(L,T),dot(L,B))/at.size;
        float s=.0075f*scale;
        float over=plateAt<SKIN>(dense,at.pick,q+way*s,max(lod,3.7f))-stood-max(rise,.14f)*s/depth;
        float cover=over*(1.f/.075f);
        sun=1.f-.88f*smoothstep(.55f,.9f,near)*smoothstep(0.f,.9f,cover);
    }
    if(SKIN!=pinePaper && bed>-.24f) {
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
    return Wood{base,n,ao,rough,sun,h};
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
        float4 g=dense.grain.sample(grazed,float2(x,y)*4.24f,gradient2d(dx*4.24f,dy*4.24f));
        float4 fold=dense.bare.sample(grazed,float2(x*2.2f,y*1.1f)+.31f,gradient2d(dx*float2(2.2f,1.1f),dy*float2(2.2f,1.1f)));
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
    float4 g=dense.bare.sample(grazed,uv,gradient2d(ux,uy));
    // Within a hand's width a pixel is finer than the tile. The same threads once more, thinner, carry on.
    float micro=1.f-smoothstep(.00013f,.00032f,pixel);
    if(micro>.01f)g.xyz+=(dense.bare.sample(grazed,uv*3.3f+.43f,gradient2d(ux*3.3f,uy*3.3f)).xyz-float3(.5f,.5f,.55f))*float3(.6f,.6f,.55f)*micro;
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
inline Lie oakLie(float turn,float y,float2 turns,float2 ys,float3 dx,float3 dy,float4 habit,float liking,float shaded) {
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
    // Four slow waves round and up the trunk, each 0 to 1.
    float z0=.5f+.5f*sin(x+.71f*y+wave), z1=.5f+.5f*sin(2.f*x-1.13f*y+2.f*wave+1.1f*s0);
    float z2=.5f+.5f*sin(x-.37f*y+3.f*wave+3.f*z0), z3=.5f+.5f*sin(3.f*x+1.9f*y+wave+1.3f*s0);
    float foot=1.f-smoothstep(-.2f,4.5f,y), high=smoothstep(3.f,30.f,y), dry=saturate(.45f-2.9f*shaded);
    // Where something has rubbed it for years the bark is flat and pale.
    float worn=smoothstep(.86f,.99f,z1*(.55f+.45f*z2)+.12f*z3);
    lie.deep=(1.f+.32f*foot-.10f*high)*(.90f+.28f*z2)*(1.f-.38f*worn);
    lie.hue=mix(float3(1.f),float3(.70f,.67f,.63f),foot)*(1.f+.16f*high)*(.84f+.32f*mix(z0,z3,.35f))*(1.f+.16f*worn);
    lie.hue*=mix(float3(1.07f,.99f,.90f),float3(.96f,1.f,1.03f),z2);
    lie.algae=.52f*smoothstep(-.02f,.17f,shaded)*(.35f+.65f*z1)+.26f*foot*z0-.22f*high;
    // Each is the share of the bark it covers.
    lie.grows=float4(saturate(.01f+.24f*z0*z0*(.45f+.55f*dry)*(.5f+.5f*high)+.05f*habit.w-.08f*foot),
                     saturate(.11f*dry*z3*z3*smoothstep(2.f,16.f,y)),
                     saturate(.02f+.17f*z2*z2*(1.f-.45f*dry)+.06f*habit.w-.05f*foot),
                     .10f+.30f*z1*z1+.10f*foot);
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
inline Wood pineTrunk(texture2d<float> grain,DenseBark dense,DenseBark paper,Lie lie,float turn,float y,float start,
                      float3 N,float3 V,float3 L,float range) {
    float x=turn*6.2831853f, up=(y-start)/(.34f*start);
    // Tongues of paper reach down between the plates, further on one side of the tree than on the other.
    float stray=.55f*sin(x+.21f*y)+.45f*sin(2.f*x-.83f*y+1.f)+.35f*sin(5.f*x+2.9f*y+2.f*sin(1.7f*y))+.22f*sin(11.f*x-6.1f*y+1.5f*sin(3.f*x+4.f*y));
    float turned=up+.62f*stray;
    Wood w{};
    float share=1.f;
    if(turned<.45f) {
        w=sampleWood<pinePlates>(grain,grain,dense,lie,N,V,L,range);
        // A plate goes as a whole: the last to go are the high ones.
        share=smoothstep(-.10f,.10f,turned+.9f*(.62f-w.high));
        float light=dot(w.colour,float3(.24f,.65f,.11f)), low=1.f-smoothstep(-2.6f,-.35f,turned);
        // Old plates are weathered to grey-brown, with a breath of pink where a leaf has just come off.
        w.colour=mix(w.colour,light*float3(1.24f,.955f,.80f),.30f+.42f*low);
        w.colour*=1.f+.10f*low;
    }
    if(share>0.f) {
        Wood o=sampleWood<pinePaper>(grain,grain,paper,paperLie(lie),N,V,L,range);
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
template<int KIND> inline void barkSurface(thread Surface& s,Raster i,Spot at,constant Frame& f,float3 tone,float4 habit,
                        texture2d<float> bark,texture2d<float> grain,DenseBark dense) {
    float3 p=i.local, own=at.own, V=at.view, L=at.light, N=s.normal;
    float ao=s.ao, range=length(f.eyeTime.xyz-i.world);
    // Where the crown keeps out the sun, the plates throw no shadows of their own.
    float3 lamp=s.furrow>0.f ? L : -N;
    float3 around=normalize(float3(own.z,0,-own.x)), up=float3(0,1,0);
    // Moss keeps to the side that the noon sun never reaches, at every hour. MossBeds knows it too.
    float shaded=mossSide(own.xz);
    // At its foot a limb wears the bark of the trunk. Only the seam between needs both.
    float foot=i.kind<.5f ? 0.f : smoothstep(.40f,.62f,i.rim);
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
        Lie lie=KIND==0 ? oakLie(i.uv.x,own.y,turns,ys,at.dx,at.dy,habit,liking,shaded) : trunkLie(i.uv.x,own.y,turns,ys,habit,liking);
        lie.T=normalize(around+habit.x*up); lie.B=-up;
        lie.size=float2(6.28318f*length(own.xz)/(tiles*sqrt(1.f+habit.x*habit.x)),KIND==0 ? lie.size.y : 2.f*tileWidth/habit.y);
        if(KIND!=0)lie.pick=patchAt(i.uv.x,own.y,at.dx,at.dy);
        lie.uv=i.uv.xy; lie.ux=at.tx; lie.uy=at.ty;
        lie.damp=shaded;
        w=KIND==1 ? pineTrunk(grain,dense,paper,lie,i.uv.x,own.y,papered,N,V,lamp,range) : sampleWood<oakBark>(bark,grain,dense,lie,N,V,lamp,range);
        if(KIND==1 && i.uv.z>.02f)resined(w,dense.grain,i.uv.z*10.f,float2(i.uv.x*1.885f,-own.y),float2(at.tx.x*1.885f,-at.dx.y),float2(at.ty.x*1.885f,-at.dy.y),N);
        float2 swell=float2(dfdx(i.rim),dfdy(i.rim));
        if(KIND==0 && i.rim>.01f) {
            float3 r1=cross(at.dy,N), r2=cross(N,at.dx);
            float det=dot(at.dx,r1);
            float3 rise=abs(det)>1e-14f ? (swell.x*r1+swell.y*r2)/det : 0.f;
            rise*=min(1.f,9.f/max(1e-4f,length(rise)));
            burred(w,i.rim,i.uv.x,own.y,max(length(at.dx),length(at.dy)),rise,N,around,-up);
        }
        float bare=length(i.uv.zw);
        if(KIND==0 && bare>.001f) {
            float2 middle=i.uv.zw/bare;
            if(dot(own.xz,middle)>0.f) {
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
            lie.grows=float4(.05f+.24f*z0*smoothstep(-.6f,.5f,N.y),.09f*z1*saturate(N.y),.04f+.14f*z1,.12f)*smoothstep(.010f,.05f,lie.thick)*(1.f-smoothstep(.2f,.9f,i.rim));
        }
        if(KIND==1) {
            // On a stem the rest of the chart is free: -1 for a dead stub and -2 for a cone.
            float sort=max(0.f,-i.uv.w);
            if(sort>1.5f)w=coneWood(i.uv.xy,N,V,lie.T,lie.B);
            else {
                w=sampleWood<pinePaper>(grain,grain,paper,paperLie(lie),N,V,lamp,range);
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
        } else w=sampleWood<oakBark>(bark,grain,dense,lie,N,V,lamp,range);
    }
    if(foot>0.f){
        float y=unfolded(i.uv.w,own.y), way=abs(unfolded(i.uv.w+.0001f,own.y)-y-.0018f)<.0009f ? 18.f : -18.f;
        float2 turns=float2(at.rx.x,at.ry.x), ys=float2(at.rx.y,at.ry.y)*way;
        Lie lie=KIND==0 ? oakLie(i.uv.z,y,turns,ys,at.dx,at.dy,habit,liking,shaded) : trunkLie(i.uv.z,y,turns,ys,habit,liking);
        lie.T=surfaceU(at.dx,at.dy,lie.qx,lie.qy,around);
        lie.B=surfaceU(at.dx,at.dy,lie.qx.yx,lie.qy.yx,-up);
        lie.size=float2(2.f*tileWidth/tiles,KIND==0 ? lie.size.y : 2.f*tileWidth/tiles);
        if(KIND!=0)lie.pick=patchAt(i.uv.z,y,at.dx,at.dy);
        lie.uv=i.uv.zw; lie.ux=at.rx; lie.uy=at.ry;
        // Moss thins out before the seam, or it would end there in a line.
        lie.damp=shaded-.95f*(1.f-smoothstep(.45f,1.f,i.rim));
        Wood root=KIND==1 ? pineTrunk(grain,dense,paper,lie,i.uv.z,y,papered,N,V,lamp,range) : sampleWood<oakBark>(bark,grain,dense,lie,N,V,lamp,range);
        // The plates that stand more open win the seam, so that it follows the furrows.
        float mixIn=foot>=1.f ? 1.f : smoothstep(.25f,.75f,foot+(root.dark-w.dark)*1.2f*foot*(1.f-foot));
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
