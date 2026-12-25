// The silver birch: its bark, the curls of paper that stand off it, and what differs in its leaves and twigs.
#pragma once
#include "Bark.h"
#include "Leaves.h"
#include "Moss.h"

// `Place.part.z` of a tree that is a birch. BirchTree.kind in Birch.swift has the same number.
constant uint birchKind=2;

// Paper is colour and, in its fourth channel, how dark a pore is. `form` is slopes, height and open sky. `marks` is one
// round of the trunk and 15 m of it: how far inside a black crack a point lies, folds about the scar of a limb, the
// broad tone, and algae. See Tools/BirchBark.cpp. The rugged black in the cracks and at the foot is the oak's own scan.
struct PaperBark { texture2d<half> paper, form, marks; };
constant float marksTall=15.08f;
// One step of `marks` from its middle to its end is so many metres on the bark.
constant float markReach=.08f;

// `black` is how much more of the bark is cracked open here, `brow` the dark skin over a limb. Both come from the mesh.
inline Wood birchWood(DenseBark oak,PaperBark birch,Lie at,float2 chart,float2 cx,float2 cy,float black,float brow,
                      float3 N,float3 V,float3 L,float range) {
    float3 T=normalize(at.T-dot(at.T,N)*N), B=normalize(at.B-dot(at.B,N)*N);
    float2 q=at.q, qx=at.qx, qy=at.qy;
    float NoV=dot(V,N), facing=max(NoV,.24f);
    float fine=max(min(length(qx),length(qy)),.35f*max(length(qx),length(qy)))*4096.f;
    float near=1.f-smoothstep(.5f,1.4f,range);
    if(near>.01f) {
        // The layers are thin, so one look tells how far the line of sight still goes.
        float stood=float4(birch.form.sample(step1,q+at.pick.from,level(max(1.f,log2(fine))))).z;
        q+=float2(dot(V,T),dot(V,B))/at.size*(.0026f*near*(stood-.62f)/max(facing,.5f));
    }
    float4 g=float4(birch.form.sample(close,q+at.pick.from,gradient2d(qx,qy)));
    float4 c=float4(birch.paper.sample(close,q+at.pick.from,gradient2d(qx,qy)));
    if(at.pick.share>0.f) {
        float4 g2=float4(birch.form.sample(close,q+at.pick.other,gradient2d(qx,qy)));
        float won=winner(at.pick.share,g.z,g2.z);
        if(won>.01f) {
            g=mix(g,g2,won);
            c=mix(c,float4(birch.paper.sample(close,q+at.pick.other,gradient2d(qx,qy))),won);
        }
    }
    // The crack follows the torn layers. That also hides how coarse the marks are near the eye.
    float4 m=float4(birch.marks.sample(tile,chart+float2(.012f,.0008f)*(g.z-.62f),gradient2d(cx,cy)));
    float pore=c.a;
    float3 base=c.rgb;
    float2 slope=(g.xy*2.f-1.f)*1.02f;
    float ao=g.w, rough=.56f, sun=1.f;
    float lifted=1.f-smoothstep(.9f,1.9f,range), high=dot(L,N);
    if(lifted>.01f && high>.02f) {
        // Low sun runs along the bark. Whatever stands up between it and here, a lip of paper or the rim of a pore, throws
        // a small hooked shadow. Its length comes from the height of the sun over the bark.
        float2 way=float2(dot(L,T),dot(L,B)), run=way/at.size;
        float level1=max(0.f,log2(max(fine,1e-3f))), climb=high/.0052f, cast=0.f;
        for(uint k=0;k<3;k++) {
            float d=k==0 ? .0012f : k==1 ? .0032f : .0075f;
            float z=float4(birch.form.sample(close,q+at.pick.from+run*d,level(level1))).z;
            cast=max(cast,smoothstep(.02f,.15f,z-g.z-d*climb));
        }
        sun*=1.f-.80f*cast*lifted*(1.f-at.pick.share*2.f);
    }
    // No two hands' breadths have the same white: chalk, cream and a grey bloom.
    float tone=m.b-.5f;
    base*=mix(float3(1.f),tone<0.f ? float3(.66f,.67f,.70f) : float3(1.14f,1.11f,1.05f),saturate(abs(tone)*2.3f));
    // Rain runs down in the same ways year after year and leaves long soft grey streaks.
    float2 runs=float2(7.f,.55f);
    float streak=smoothstep(.50f,.88f,float4(birch.marks.sample(tile,chart*runs+.37f,gradient2d(cx*runs,cy*runs))).b)*(.55f+.55f*g.z);
    base*=mix(float3(1.f),float3(.66f,.66f,.635f),.75f*streak);
    // Folds of bark that closed about a lost limb.
    base*=1.f-.42f*m.g*m.g;
    slope.y+=.35f*(m.g-.3f)*smoothstep(0.f,.2f,m.g);
    // Green dust on the damp side, thickest where water runs down, and a little lichen.
    float damp=smoothstep(1.02f,1.62f,m.a+1.35f*at.damp+.30f*(1.f-g.z))*(1.f-.95f*pore);
    float lum=dot(base,float3(.24f,.65f,.11f));
    base=mix(base,lum*float3(.80f,.80f,.50f),.50f*damp);
    float crust=smoothstep(.76f,.86f,m.a+.25f*(g.z-.6f)-.6f*max(0.f,float(at.damp)));
    base=mix(base,float3(.40f,.43f,.35f)*(.6f+.6f*g.w),.30f*crust*(1.f-pore));
    // Young wood is not white yet: red-brown and smooth, with pale pores.
    float young=1.f-smoothstep(.011f,.044f,at.thick+.022f*(m.b-.5f)+.012f*(g.z-.62f));
    if(young>0.f) {
        float3 skin=mix(float3(.082f,.050f,.038f)*(.7f+1.0f*lum),float3(.25f,.21f,.17f),.65f*pore);
        base=mix(base,skin,young);
        rough=mix(rough,.48f,young);
        slope*=1.f-.6f*young;
    }
    float inside=max(m.r*2.f-1.f+1.3f*black,brow)-1.2f*young;
    if(inside>-.30f) {
        float4 o=float4(oak.form.sample(close,q+.31f,gradient2d(qx,qy)));
        // The paper is torn along the plates under it and along its own pores.
        float edge=inside+.30f*(o.z-.55f)+.10f*(pore-.3f)+.09f*(g.z-.6f);
        float wide=max(.018f,1.25f*sqrt(length(qx)*length(qy))*tileWidth/markReach);
        float open=smoothstep(-wide,wide,edge);
        if(open>0.f) {
            float3 p=float4(oak.plates.sample(close,q+.31f,gradient2d(qx,qy))).rgb;
            float grey=dot(p,float3(.24f,.65f,.11f));
            float3 rugged=mix(float3(grey),p,.60f)*float3(.50f,.415f,.345f)*(.25f+.89f*smoothstep(.18f,.85f,o.z))*(.72f+.56f*m.b);
            // Flakes of the old paper still hold on the backs of the plates near the rim.
            float held=smoothstep(.70f,.92f,o.z+.16f*(pore<.2f ? g.z : 0.f)-.35f*saturate(inside*1.6f))*(1.f-saturate(inside*.9f));
            rugged=mix(rugged,lum*float3(.62f,.60f,.57f),.34f*held);
            // Where the paper ends it stands over the crack and keeps out the light.
            float under=smoothstep(-.02f,.20f,edge);
            base=mix(base,rugged,open);
            slope=mix(slope,(o.xy*2.f-1.f)*1.65f,open);
            ao=mix(ao,mix(.30f,1.f,o.w)*(.45f+.55f*under),open);
            rough=mix(rough,.88f,open);
            sun=mix(sun,.35f+.65f*under,open);
        }
        // Its rim is lifted: a warm line of old layers.
        float rim=(1.f-open)*smoothstep(-.11f,-.01f,edge);
        base=mix(base,base*float3(.80f,.62f,.47f),.6f*rim);
    }
    if(fine<1.2f) {
        // Within a hand's width a pixel is finer than the scan. The threads of the paper carry on.
        float speck=1.f-smoothstep(.45f,1.2f,fine);
        float2 wide=float2(3.1f,8.3f);
        float4 d=float4(oak.grain.sample(soft,q*wide,gradient2d(qx*wide,qy*wide)));
        base*=1.f+.50f*speck*(d.z-.5f);
        slope+=(d.xy*2.f-1.f)*.26f*speck;
    }
    float3 n=normalize(N*sqrt(max(.05f,1.f-dot(slope,slope)))+T*slope.x+B*slope.y);
    return Wood{base,n,ao,rough,sun,g.z};
}

// What the body and the paws of the squirrel keep from the bark. barkSurface in Bark.h has the same.
inline float underPaws(float3 p,constant Frame& f) {
    float ao=1.f;
    if(f.floor.w>0.f && abs(p.y-f.floor.z)<.24f) {
        float2 q=float2(dot(p.xz,float2(cos(f.feedback.x),-sin(f.feedback.x))),p.y-f.floor.z);
        q=(q-float2(.012f*f.look.w,.004f))/float2(.042f,.074f);
        ao*=1.f-.62f*f.floor.w*exp(-dot(q,q))*step(0.f,dot(p.xz,float2(sin(f.feedback.x),cos(f.feedback.x))));
    }
    for(uint j=0;j<2;j++){
        float4 a=f.paw[j];
        float3 r=float3(sin(a.x),0,cos(a.x)), offset=p-r*a.z-float3(0,a.y,0);
        if(abs(offset.y)<.089f && dot(offset.xz,offset.xz)<.0036f){
            float2 q=float2(dot(offset.xz,float2(r.z,-r.x)),offset.y);
            float sign=j==0 ? 1.f : -1.f;
            q=q*.990268f+float2(-q.y,q.x)*(.139173f*sign);
            float2 palm=(q-float2(0,.004f))*float2(76.f,50.f), wrist=(q-float2(-sign*.004f,-.024f))*float2(74.f,44.f);
            float support=max(.89f*exp(-dot(palm,palm)),.64f*exp(-dot(wrist,wrist)));
            float4 x=(q.x+sign*float4(-.0128f,-.0046f,.0049f,.0134f))*235, y=(q.y-float4(.023f,.027f,.029f,.021f))*128, d=x*x+y*y;
            float nearest=min(min(d.x,d.y),min(d.z,d.w));
            float pads=max(.84f*exp(-nearest),.36f*exp(-.3f*nearest));
            ao*=1.f-max(support,pads)*(1.f-saturate(a.w*61));
        }
    }
    return ao;
}

// Bark of a birch, kinds 0 and 1. Every tree has its own piece of the marks. `habit.w` picks it.
inline void birchSurface(thread Surface& s,Raster i,Spot at,constant Frame& f,float4 habit,DenseBark oak,PaperBark birch) {
    float3 p=i.local, own=at.own, V=at.view, L=at.light, N=s.normal;
    float range=length(f.eyeTime.xyz-i.world);
    float3 around=normalize(float3(own.z,0,-own.x)), up=float3(0,1,0);
    float shaded=mossSide(own.xz);
    float foot=i.kind<.5f ? 1.f : webbed(i.rim);
    float2 piece=float2(fract(habit.w*7.31f),habit.w);
    Wood w{};
    if(foot<1.f) {
        float det=at.tx.x*at.ty.y-at.ty.x*at.tx.y, over=abs(det)>1e-14f ? 1.f/det : 0.f;
        float3 pu=(at.dx*at.ty.y-at.dy*at.tx.y)*over, pv=(at.dy*at.tx.x-at.dx*at.ty.x)*over;
        constexpr float turns=18.f/tileWidth;
        Lie lie; lie.moss=0; lie.crust=0;
        // Two tiles close round a limb as they do round the trunk, so its pores are finer than those of old bark.
        lie.q=float2(i.uv.x,i.uv.y*turns);
        lie.qx=float2(at.tx.x,at.tx.y*turns);
        lie.qy=float2(at.ty.x,at.ty.y*turns);
        float3 anyway=normalize(cross(N,abs(N.y)<.9f ? up : around));
        lie.T=dot(pu,pu)>1e-12f ? normalize(pu) : anyway;
        lie.B=dot(pv,pv)>1e-12f ? normalize(pv) : cross(N,anyway);
        lie.size=clamp(float2(length(pu),length(pv)/turns),.02f,2.f);
        lie.pick=Patch{float2(0),float2(0),0.f};
        lie.thick=i.rim>0.f ? .13f : clamp(i.uv.z,.002f,.3f);
        lie.damp=.30f*smoothstep(.35f,1.f,N.y)*smoothstep(.02f,.07f,lie.thick)-.05f;
        constexpr float2 tall=float2(1.f,18.f/marksTall);
        // The swelling that carries a limb is old and cracked. Further out there is less and less of that.
        float black=.55f*smoothstep(.075f,.14f,lie.thick)-.25f;
        w=birchWood(oak,birch,lie,i.uv.xy*tall+piece,at.tx*tall,at.ty*tall,black,-1.f,N,V,L,range);
    }
    if(foot>0.f) {
        bool trunk=i.kind<.5f;
        float turn=trunk ? i.uv.x : i.uv.z, y=own.y;
        float2 turns=trunk ? float2(at.tx.x,at.ty.x) : float2(at.rx.x,at.ry.x), ys=float2(at.dx.y,at.dy.y);
        if(!trunk) {
            y=unfolded(i.uv.w,own.y);
            ys=float2(at.rx.y,at.ry.y)*(abs(unfolded(i.uv.w+.0001f,own.y)-y-.0018f)<.0009f ? 18.f : -18.f);
        }
        Lie lie=trunkLie(turn,y,turns,ys,float4(habit.x,2.f,0,0),0.f);
        lie.T=normalize(around+habit.x*up); lie.B=-up;
        if(!trunk) {
            lie.T=surfaceU(at.dx,at.dy,lie.qx,lie.qy,around);
            lie.B=surfaceU(at.dx,at.dy,lie.qx.yx,lie.qy.yx,-up);
        }
        lie.size=float2(3.14159f*(trunk ? length(own.xz) : .3f),tileWidth);
        lie.pick=patchAt(turn,y,at.dx,at.dy);
        lie.damp=shaded;
        float2 chart=float2(turn,-y/marksTall)+piece;
        // On the trunk the mesh says how rugged it is and where a brow lies. On a limb it ends within a hand of the foot.
        float black=trunk ? i.rim : 0.f, brow=trunk ? i.uv.z*10.f : clamp(1.5f*(i.rim-.90f)+.20f*N.y,-1.f,1.f);
        Wood root=birchWood(oak,birch,lie,chart,float2(turns.x,-ys.x/marksTall),float2(turns.y,-ys.y/marksTall),black,brow,N,V,L,range);
        float won=webWon(foot,root.high,w.high);
        w.colour=mix(w.colour,root.colour,won);
        w.normal=normalize(mix(w.normal,root.normal,won));
        w.dark=mix(w.dark,root.dark,won);
        w.roughness=mix(w.roughness,root.roughness,won);
        w.sun=mix(w.sun,root.sun,won);
    }
    // Under a blue sky white bark goes cold sooner than any other. This keeps the chalk of it warm.
    s.base=w.colour*float3(.885f,.840f,.785f);
    s.normal=w.normal;
    s.ao*=w.dark*underPaws(p,f);
    s.rough=w.roughness;
    s.furrow*=w.sun;
}
// Rain runs off the paper in a film. Only the cracks drink it.
inline void birchWet(thread Wetness& w,Surface s) {
    float pale=smoothstep(.10f,.35f,s.base.g);
    w.dim=mix(.42f,.24f,pale);
    w.gloss=mix(.60f,.30f,pale);
    w.shine=mix(.22f,.50f,pale);
}

// MARK: Curls of paper

// One curl, as BirchCurl in Birch.swift packs it: where it holds on, the way round the trunk it runs, then its length
// across the trunk, its height, how far it rolls up in radians and a number of its own.
struct PaperCurl { packed_float3 root; float angle; packed_float4 shape; };
constant uint curlSteps=14;
struct CurlPoint {
    float4 clip [[position]];
    float3 world;
    half3 normal;
    float2 uv;
    half2 along;
    half4 air;
};
// `far` is how far off the eye is. The curl is made on the straight tree.
inline float3 curlPlace(PaperCurl c,float far,uint v,constant Frame& f,thread float3& n,thread float2& uv,thread float& along) {
    float3 root=c.root, R=float3(sin(c.angle),0,cos(c.angle)), T=float3(R.z,0,-R.x);
    float4 shape=c.shape;
    float hand=shape.x<0.f ? -1.f : 1.f, size=abs(shape.x), own=shape.w;
    // Further off than this it would be a few pixels. There it lies flat and is only a mark on the bark.
    float up=1.f-smoothstep(1.9f,3.1f,far);
    float press=loadAt(root,f);
    float s=float(v>>1)/float(curlSteps-1), side=v&1 ? 1.f : -1.f;
    float roll=shape.z*up*(1.f-.85f*press);
    // It trembles in the air, the free end most.
    roll+=.16f*sin(f.breeze.x*(3.1f+2.f*own)+own*40.f)*up*(.3f+gustAt(f.breeze.x/1.13f,root));
    // Flat at first, then tighter and tighter. The sum of short straight pieces is near enough.
    float2 at=0; float a=0;
    const uint steps=v>>1;
    for(uint k=0;k<steps;k++) {
        float t=(float(k)+.5f)/float(curlSteps-1);
        a=roll*t*t;
        at+=float2(cos(a),sin(a))*(size/float(curlSteps-1));
    }
    a=roll*s*s;
    // Torn, so its width goes up and down and it ends in a slant.
    // It starts and ends in a point, so no cut edge shows where it leaves the bark.
    float torn=smoothstep(0.f,.34f,s)*(1.f-.92f*pow(s,1.8f))*(1.f+.30f*sin(s*9.f+own*50.f+side*1.7f)*smoothstep(0.f,.2f,s));
    float high=shape.y*torn*side*.5f+size*(own-.5f)*.5f*s*s;
    float3 way=T*hand;
    n=normalize(-way*sin(a)+R*cos(a));
    uv=float2(size*s*hand,-high);
    along=s;
    return root+way*(at.x*up)+R*(at.y+.0006f*up-.0015f*(1.f-up))+float3(0,high*up,0);
}
vertex CurlPoint curlVertex(device const PaperCurl* list [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            uint v [[vertex_id]],uint n [[instance_id]]) {
    CurlPoint o={};
    PaperCurl c=list[n];
    c.root=float3(c.root)+at.origin.xyz;
    float2 lean;
    float3 there=grown(float3(c.root),at.grow.x,f,lean);
    float far=length(there-f.eyeTime.xyz);
    if(far>3.1f){o.clip=float4(0,0,-1,1);return o;}
    float3 normal; float2 uv; float s;
    float3 p=there+leant(lean,curlPlace(c,far,v,f,normal,uv,s)-float3(c.root));
    normal=leant(lean,normal);
    float3 d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    o.world=p;
    o.normal=half3(normal);
    o.uv=uv/tileWidth+float2(c.shape.w,fract(c.shape.w*17.3f));
    o.along=half2(half(s),half(c.shape.w));
    o.air=half4(airAt(p,f));
    return o;
}
vertex float4 curlShadowVertex(device const PaperCurl* list [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               uint v [[vertex_id]],uint n [[instance_id]]) {
    PaperCurl c=list[n];
    c.root=float3(c.root)+at.origin.xyz;
    float2 lean;
    float3 there=grown(float3(c.root),at.grow.x,f,lean);
    float far=length(there-f.eyeTime.xyz);
    if(far>2.4f)return float4(0,0,-1,1);
    float3 normal; float2 uv; float s;
    return float4(shadowNdc(there+leant(lean,curlPlace(c,far,v,f,normal,uv,s)-float3(c.root)),f),1);
}
fragment half4 curlPixel(CurlPoint i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> sky [[texture(3)]],
                         depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]],texture2d<float> paper [[texture(26)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    float3 p=i.world, V=normalize(f.eyeTime.xyz-p), N=normalize(float3(i.normal)), L=f.light.xyz;
    bool outer=dot(N,V)>0;
    float3 F=outer ? N : -N;
    float4 c=paper.sample(tile,i.uv);
    float s=i.along.x;
    // White on the side it showed the weather, buff and orange on the other.
    float3 face=outer ? c.rgb*float3(.885f,.840f,.785f) : mix(float3(.46f,.27f,.15f),float3(.52f,.38f,.26f),float(i.along.y))*(.55f+.75f*c.g);
    float sun=underCrown(homeward(p,f),f,sky,field)*visibility(p+F*.0012f+L*.0015f,f,shadows);
    float NoL=dot(F,L);
    float3 ambient=mix(f.ground.rgb,f.skylight.rgb,saturate(.55f+.5f*F.y));
    // The light of the crown and what the white trunk throws back, as sceneLight and barkBounce have them.
    float3 strewn=mix(float3(dot(f.sun.xyz,float3(.25f,.62f,.13f))),f.sun.xyz,.62f);
    ambient=ambient*float3(1.f,.95f,.90f)+strewn*float3(.037f,.031f,.023f)*((1.f-.6f*f.weather.x)*(.50f+.68f*saturate(.5f+.5f*NoL)))+lowSun(F,f);
    ambient+=f.skylight.xyz*.15f+f.ground.xyz*float3(.62f,.58f,.55f);
    // Its torn rim is thin and frayed, and the shred is streaked along its length.
    face*=.80f+.40f*saturate(.5f+2.2f*(c.g-.62f));
    float open=mix(.62f,1.f,s);
    float3 lit=face*(ambient*open+f.sun.rgb*(sun*max(0.f,NoL)));
    // A few layers thin: with the sun behind it, it glows orange-brown.
    lit+=float3(.50f,.215f,.070f)*(.4f+.6f*c.g)*f.sun.rgb*(sun*max(0.f,-NoL)*.95f);
    lit=moonlit(lit,.45f,f);
    lit+=fireLeaf(p,F,face,float3(.50f,.215f,.070f)*.6f,f);
    lit=lit*float(i.air.w)+float3(i.air.rgb);
    return half4(half3(finishLight(lit,f.ground.w)),1);
}

// MARK: Leaves and twigs. Leaves.h unfolds them. These are the places where a birch is not an oak.

// How far a hanging twig has swung out at `low`, in shares of the longest one. BirchTwig in Birch.swift has its length.
// All that hangs on one twig has the same `weight`, which is where its root is, so it swings as one.
inline float3 birchHang(float4 weight,float low,constant Frame& f) {
    if(weight.x<=0.f || low<=0.f)return float3(0);
    float3 root=weight.ywz/weight.x;
    float time=f.breeze.x/1.13f, own=fract(dot(root,float3(3.71f,1.93f,5.17f)));
    float g=gustAt(time,root), pace=2.0f+.7f*own, phase=6.2831853f*own;
    // The lightest air moves it. The bow of a rope: the root leads and the end follows late.
    float x=low*1.3f, bow=x*x/(.35f+x), late=1.1f*x;
    float along=.055f*g+(.020f+.050f*g)*sin(pace*time+phase-late);
    float across=(.016f+.030f*g)*sin(pace*.83f*time+2.f*phase-late);
    return float3(bearing.x*along-bearing.z*across,.25f*along*x,bearing.z*along+bearing.x*across)*bow;
}
inline Tissue birchTissue(float3 scan,float vein,float rim,float own,float turn,float2 spot) {
    Tissue t;
    float3 share=scan*2.7778f;
    float net=share.g*share.g, shift=own-.5f;
    share*=mix(1.f,net,.6f);
    float3 tint=float3(1.f+.34f*shift,1.f+.16f*shift,1.f-.35f*shift);
    float3 top=float3(.058f,.104f,.020f)*tint, through=float3(.082f,.142f,.016f)*tint, under=float3(.098f,.142f,.066f);
    if(turn>0.f) {
        // Green to a clear yellow, all at once and longest green along the veins. Brown spots come last.
        float x=saturate(turn*2.1f-.22f-.22f*vein*(1.f-turn)+.16f*(1.f-rim));
        float3 gold=mix(float3(.46f,.315f,.026f),float3(.43f,.245f,.022f),own);
        float mid=smoothstep(.02f,.62f,x);
        top=mix(top,gold*.86f,mid);
        through=mix(through,gold*float3(1.05f,1.f,.6f),mid);
        under=mix(under,gold*.80f+float3(.02f,.02f,.012f),mid);
        float2 q=spot*float2(1.f,1.33f)*17.f+own*31.f;
        float rust=smoothstep(.55f,.85f,sin(q.x+1.7f*sin(q.y*.8f))*sin(q.y+1.9f*sin(q.x*.7f))+.55f*(1.f-rim))*smoothstep(.45f,.95f,turn);
        float3 brown=float3(.16f,.075f,.026f);
        top=mix(top,brown,rust);through=mix(through,brown*.7f,rust);under=mix(under,brown*1.1f,rust);
    }
    t.top=top*share*(1.f+.8f*vein);
    t.under=under*mix(float3(1),share,.6f)*(1.f+.5f*vein);
    t.through=through*share*(1.f-.50f*vein)*(1.12f-.17f*rim);
    t.rough=.40f+.3f*(1.f-net)+.15f*vein;
    return t;
}
// A twig is red-brown with a bloom of wax and pale warts. A cone is made of small scales. `at` is how far along it and
// how far across, -1 to 1.
inline float3 birchTwig(float own,float2 at,float cone) {
    if(cone>.5f) {
        float2 q=float2(at.x*13.f,at.y*2.2f+.5f*fmod(floor(at.x*13.f),2.f));
        float2 k=fract(q)-.5f;
        float scale=1.f-smoothstep(.15f,.5f,length(k));
        return mix(float3(.052f,.040f,.018f),float3(.17f,.125f,.055f),scale)*(.8f+.4f*own);
    }
    float wart=smoothstep(.86f,.97f,fract(sin(floor(at.x*70.f)*12.9898f+own*78.233f)*43758.5453f));
    return mix(mix(float3(.088f,.040f,.026f),float3(.112f,.062f,.042f),own),float3(.27f,.23f,.18f),.7f*wart);
}
#define BIRCH_LEAF(NAME,CLOSE) \
fragment half4 NAME(Blade i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
                    texture2d<float> scan [[texture(29)]],texture2d<float> relief [[texture(30)]], \
                    depth2d<float> shadows [[texture(6)]]) { \
    return bladePixel(CLOSE,i,f,at,scan,relief,shadows); \
}
BIRCH_LEAF(birchNearPixel,true)
BIRCH_LEAF(birchFarPixel,false)
#undef BIRCH_LEAF
