// The wild cherry: a glossy skin of red and grey in level bands, rows of rust-coloured cork across it, black
// rugged seams with beads of gum, and rough scales at the foot. The beech wears the same form with nearly all of
// it smoothed away: silver grey, green on the damp side, with an eye wherever it lost a limb. Cherry.swift has
// the habits of both.
#pragma once
#include "Birch.h"

// `d.plates` is the skin: colour, and where it is cork. `d.form` is the relief of the birch, which was taken from
// a cherry, `marks` its broad marks, and `d.bare` slopes, height and open sky of the oak. `rugged` is how much more
// of the bark is broken here.
inline Wood cherryWood(texture2d<half> marks,DenseBark d,Lie at,float2 chart,float2 cx,float2 cy,float rugged,bool beech,
                       float3 N,float3 V,float3 L,float range) {
    float3 T=normalize(at.T-dot(at.T,N)*N), B=normalize(at.B-dot(at.B,N)*N);
    float2 q=at.q, qx=at.qx, qy=at.qy;
    float fine=max(min(length(qx),length(qy)),.35f*max(length(qx),length(qy)))*4096.f;
    float4 g=float4(d.form.sample(close,q+at.pick.from,gradient2d(qx,qy))), c=float4(d.plates.sample(close,q+at.pick.from,gradient2d(qx,qy)));
    if(at.pick.share>0.f) {
        float4 g2=float4(d.form.sample(close,q+at.pick.other,gradient2d(qx,qy)));
        float won=winner(at.pick.share,g.z,g2.z);
        if(won>.01f) {g=mix(g,g2,won);c=mix(c,float4(d.plates.sample(close,q+at.pick.other,gradient2d(qx,qy))),won);}
    }
    float4 m=float4(marks.sample(tile,chart+float2(.012f,.0008f)*(g.z-.62f),gradient2d(cx,cy)));
    float cork=beech ? 0.f : c.a, far=smoothstep(2.5f,9.f,fine);
    float3 base=c.rgb;
    // From mahogany to silver, a hand's breadth or an arm's length at a time.
    float tone=saturate(.5f+1.5f*(m.b-.5f)+at.hue.x);
    float lum=dot(base,float3(.24f,.65f,.11f));
    base=mix(lum*float3(1.42f,.87f,.70f),lum*float3(1.14f,1.05f,.98f),tone)*(.42f+.30f*cork)+base*(.58f-.30f*cork);
    // Old skin has gone greyer than the scan of a garden cherry.
    base=mix(base,dot(base,float3(.24f,.65f,.11f))*float3(1.10f,.99f,.90f),.34f);
    base*=.84f+.34f*tone;
    // Cork stands up from the skin where the pores of a birch lie in it.
    float2 slope=(g.xy*2.f-1.f)*mix(.9f,-1.15f,cork);
    float ao=mix(g.w,1.f,.6f*cork), rough=mix(mix(.34f,.50f,tone),.86f,cork), sun=1.f;
    rough=mix(rough,.62f,far);
    if(beech) {
        // Skin that never breaks: faint ripples across it where the wood swelled, thin scratches, and long stains.
        float ripple=sin(q.y*58.f+3.f*sin(q.x*12.566f+1.1f*q.y)+2.f*sin(q.x*25.13f-3.f*q.y));
        float veil=smoothstep(.30f,.75f,m.b);
        base=mix(float3(.128f,.130f,.118f),float3(.232f,.230f,.212f),veil)*(.86f+.20f*g.z+.9f*lum);
        base*=1.f-.20f*smoothstep(.62f,.80f,c.a)*(1.f-far);
        slope=slope*.20f+float2(0.f,.045f*ripple*(1.f-far));
        ao=mix(1.f,g.w,.3f);rough=.66f;
    }
    // Green dust on the damp side, and small grey crusts where it is dry.
    float damp=smoothstep(1.00f,1.60f,m.a+1.5f*at.damp+.25f*(1.f-g.z));
    base=mix(base,(beech ? .13f : lum)*float3(.78f,.98f,.44f),(beech ? .66f : .52f)*damp);
    float4 grew=float4(d.growths.sample(close,float2(q.x+.31f*q.y,.87f*q.y)+.41f,gradient2d(float2(qx.x+.31f*qx.y,.87f*qx.y),float2(qy.x+.31f*qy.y,.87f*qy.y))));
    float grey=smoothstep(.935f,.985f,grew.b+.25f*(m.a-.6f)), leafy=smoothstep(.925f,.99f,grew.r+.2f*(m.a-.6f));
    base=mix(base,float3(.205f,.206f,.176f)*(.62f+.35f*g.w+.45f*(g.z-.5f)),.66f*max(grey,leafy));
    rough=mix(rough,.9f,max(max(grey,leafy),damp));
    float young=1.f-smoothstep(.010f,.040f,at.thick);
    base=mix(base,(beech ? float3(.105f,.098f,.082f) : float3(.090f,.042f,.030f))*(.7f+2.2f*lum),.7f*young);
    // Broken places: seams along the trunk, scars of limbs, and all of the foot.
    float inside=m.r*2.f-1.f+1.35f*(beech ? min(rugged,0.f) : rugged)-1.2f*young-(beech ? .30f : 0.f);
    // Over a lost limb the bark lies in folds, like a lid over an eye.
    base*=1.f-(beech ? .40f : .18f)*m.g*m.g;
    slope.y+=(beech ? .42f : .15f)*(m.g-.3f)*smoothstep(0.f,.2f,m.g);
    if(inside>-.35f) {
        float4 o=float4(d.bare.sample(close,q+.31f,gradient2d(qx,qy)));
        float edge=inside+.34f*(o.z-.55f)+.16f*(cork-.3f), wide=max(.05f,1.25f*sqrt(length(qx)*length(qy))*tileWidth/markReach);
        float open=smoothstep(-wide,wide,edge);
        float crumb=float4(d.grain.sample(soft,q*4.f,gradient2d(qx*4.f,qy*4.f))).z;
        float3 scale=mix(float3(.058f,.046f,.038f),float3(.128f,.112f,.096f),smoothstep(.45f,.9f,o.z))*(.50f+1.0f*crumb)*(.75f+.5f*m.b);
        // The rim of the skin curls back from it and is bright red-brown.
        base=mix(base,(beech ? float3(.080f,.076f,.064f) : float3(.120f,.066f,.044f))*(.6f+.8f*g.w),.42f*smoothstep(-.13f,-.02f,edge)*(1.f-open));
        base=mix(base,scale,open);
        slope=mix(slope,(o.xy*2.f-1.f)*1.5f,open);
        ao=mix(ao,mix(.28f,1.f,o.w)*(.5f+.5f*smoothstep(-.02f,.2f,edge)),open);
        rough=mix(rough,.90f,open);
        // Gum has welled out of some of them and hangs there in beads, clear as amber.
        float weeps=beech ? 0.f : smoothstep(.58f,.70f,m.a+.10f*(m.b-.5f))*smoothstep(-.10f,.12f,edge)*(1.f-smoothstep(.35f,.7f,inside))*(1.f-smoothstep(1.2f,3.f,fine));
        if(weeps>.01f) {
            float3 k=lumps(float2(q.x*46.f,q.y*52.f),92.f);
            float bead=smoothstep(.40f,.62f,k.x*weeps);
            float2 round=-k.yz*2.2f;
            base=mix(base,mix(float3(.16f,.040f,.006f),float3(.50f,.19f,.030f),smoothstep(.5f,1.f,k.x)),.93f*bead);
            slope=mix(slope,round,bead);rough=mix(rough,.12f,bead);ao=mix(ao,1.f,.8f*bead);
        }
    }
    if(fine<1.2f) {
        float speck=1.f-smoothstep(.45f,1.2f,fine);
        float2 wide=float2(3.f,9.f);
        float4 e=float4(d.grain.sample(soft,q*wide,gradient2d(qx*wide,qy*wide)));
        base*=1.f+.42f*speck*(e.z-.5f);
        slope+=(e.xy*2.f-1.f)*(.12f+.35f*cork)*speck;
    }
    float3 n=normalize(N*sqrt(max(.05f,1.f-dot(slope,slope)))+T*slope.x+B*slope.y);
    return Wood{base,n,ao,rough,sun,g.z};
}

inline void cherrySurface(thread Surface& s,Raster i,Spot at,constant Frame& f,float4 habit,texture2d<half> marks,DenseBark d) {
    float3 p=i.local, own=at.own, V=at.view, L=at.light, N=s.normal;
    float range=length(f.eyeTime.xyz-i.world);
    const bool beech=habit.y>5.f;
    float3 around=normalize(float3(own.z,0,-own.x)), up=float3(0,1,0);
    float foot=i.kind<.5f ? 1.f : webbed(i.rim);
    float2 piece=float2(fract(habit.w*5.17f+.3f),fract(habit.w*3.7f+.2f));
    Wood w{};
    if(foot<1.f) {
        float det=at.tx.x*at.ty.y-at.ty.x*at.tx.y, over=abs(det)>1e-14f ? 1.f/det : 0.f;
        float3 pu=(at.dx*at.ty.y-at.dy*at.tx.y)*over, pv=(at.dy*at.tx.x-at.dx*at.ty.x)*over;
        constexpr float turns=18.f/tileWidth;
        Lie lie; lie.moss=0; lie.crust=0;
        lie.q=float2(i.uv.x,i.uv.y*turns);
        lie.qx=float2(at.tx.x,at.tx.y*turns);
        lie.qy=float2(at.ty.x,at.ty.y*turns);
        float3 anyway=normalize(cross(N,abs(N.y)<.9f ? up : around));
        lie.T=dot(pu,pu)>1e-12f ? normalize(pu) : anyway;
        lie.B=dot(pv,pv)>1e-12f ? normalize(pv) : cross(N,anyway);
        lie.size=clamp(float2(length(pu),length(pv)/turns),.02f,2.f);
        lie.pick=Patch{float2(0),float2(0),0.f,0,0};
        lie.thick=i.rim>0.f ? .13f : clamp(i.uv.z,.002f,.3f);
        lie.damp=.26f*smoothstep(.35f,1.f,N.y)*smoothstep(.02f,.07f,lie.thick)-.05f;
        lie.hue=-.12f;
        if(i.rim>0.f) {
            // Its tone goes over into that of the trunk along the whole web, well before the pattern does.
            float near=smoothstep(0.f,.55f,i.rim), x=i.uv.z*6.2831853f, wave=.5f*sin(x+.43f*own.y+9.f*habit.w)+.5f*sin(2.f*x-.29f*own.y);
            lie.hue=mix(-.12f,.22f*(1.f-smoothstep(1.f,16.f,own.y))+.20f*wave-.10f,near);
            lie.damp=mix(float(lie.damp),float(mossSide(own.xz)),near);
        }
        constexpr float2 tall=float2(1.f,18.f/marksTall);
        w=cherryWood(marks,d,lie,i.uv.xy*tall+piece,at.tx*tall,at.ty*tall,.25f*smoothstep(.09f,.14f,lie.thick)-.12f,beech,N,V,L,range);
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
        lie.pick=patchAt(turn,y+31.f*habit.w,at.dx,at.dy);
        lie.damp=mossSide(own.xz);
        // Grey and dull low down, red and shining above.
        float x=turn*6.2831853f, wave=.5f*sin(x+.43f*y+9.f*habit.w)+.5f*sin(2.f*x-.29f*y);
        lie.hue=.22f*(1.f-smoothstep(1.f,16.f,y))+.20f*wave-.10f;
        // Rough scales climb from the foot in tongues.
        float rugged=1.f-smoothstep(-.5f,3.6f+1.1f*wave+.6f*sin(3.f*x+1.3f*y),y);
        rugged=max(rugged-.18f,.45f*smoothstep(.10f,.7f,trunk ? i.rim : 0.f));
        Wood root=cherryWood(marks,d,lie,float2(turn,-y/marksTall)+piece,float2(turns.x,-ys.x/marksTall),float2(turns.y,-ys.y/marksTall),rugged,beech,N,V,L,range);
        if(trunk) {
            // On a beech the ridge is a thin black moustache, on a cherry a rough brown weal.
            if(i.uv.z<-.002f)crotched(root,d,-10.f*i.uv.z,10.f*i.uv.w,beech ? .0060f : .0088f,beech ? float3(.030f,.028f,.023f) : float3(.060f,.038f,.030f),beech ? .12f : .2f,
                                      float2(i.uv.x*1.885f,own.y),float2(at.tx.x*1.885f,at.dx.y),float2(at.ty.x*1.885f,at.dy.y),N,-up);
        } else {
            // Under a limb smooth bark is pushed into folds, and they run round its foot.
            float arc=.13f*(1.f-i.rim), wave=sin(arc*430.f+1.6f*sin(arc*90.f+5.f*own.y)+1.3f*sin(turn*37.f)), low=smoothstep(.1f,.8f,-N.y)*smoothstep(.25f,.6f,i.rim);
            root.normal=normalize(root.normal+lie.B*(.16f*low*wave));
            root.colour*=1.f-.14f*low*smoothstep(.2f,1.f,-wave);
        }
        float won=webWon(foot,root.high,w.high);
        w.colour=mix(w.colour,root.colour,won);
        w.normal=normalize(mix(w.normal,root.normal,won));
        w.dark=mix(w.dark,root.dark,won);
        w.roughness=mix(w.roughness,root.roughness,won);
        w.sun=mix(w.sun,root.sun,won);
    }
    s.base=w.colour;
    s.normal=w.normal;
    s.ao*=w.dark*underPaws(p,f);
    s.rough=w.roughness;
    s.furrow*=w.sun;
}

// Its leaves: a fresh, slightly blue green, and in autumn crimson and orange on one twig, red first where the sun
// falls and along the rim.
inline Tissue cherryTissue(float3 scan,float vein,float rim,float own,float turn,bool beech) {
    Tissue t;
    float3 share=scan*2.7778f;
    float net=share.g*share.g, shift=own-.5f;
    share*=mix(1.f,net,.6f);
    float3 tint=float3(1.f+.30f*shift,1.f+.14f*shift,1.f-.25f*shift);
    float3 top=float3(.040f,.086f,.022f)*tint, through=float3(.072f,.130f,.018f)*tint, under=float3(.088f,.128f,.066f);
    if(turn>0.f) {
        float x=saturate(turn*2.0f-.25f-.25f*vein*(1.f-turn)+.30f*(1.f-rim));
        float3 red=mix(float3(.300f,.034f,.022f),float3(.440f,.150f,.024f),smoothstep(.15f,.85f,own));
        // A beech goes from yellow to copper.
        if(beech)red=mix(float3(.330f,.130f,.030f),float3(.430f,.245f,.040f),own);
        float mid=smoothstep(.02f,.70f,x);
        // Between green and red it is a dull bronze for a day or two.
        top=mix(mix(top,float3(.105f,.070f,.020f),min(1.f,2.f*mid)),red*.80f,smoothstep(.35f,1.f,mid));
        through=mix(mix(through,float3(.16f,.095f,.016f),min(1.f,2.f*mid)),red*float3(1.25f,1.1f,.7f),smoothstep(.35f,1.f,mid));
        under=mix(under,red*.62f+float3(.045f,.034f,.026f),mid);
    }
    t.top=top*share*(1.f+.6f*vein);
    t.under=under*mix(float3(1),share,.6f)*(1.f+.5f*vein);
    t.through=through*share*(1.f-.50f*vein)*(1.12f-.17f*rim);
    t.rough=.34f+.3f*(1.f-net)+.15f*vein;
    return t;
}
