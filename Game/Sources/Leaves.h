// Leaves: on the twigs, and those that let go.
#pragma once
#include "Common.h"

// MARK: The shape. LeafShape and OakBreeze in Foliage.swift have the same sums. Change both together.

// One leaf or shoot, as LeafRecord packs it.
struct Leaf {
    float3 anchor;
    uint cell;
    float4 turn;
    float length, fold, curl, droop, twist, sun, sky, age, own, ripple, chance;
    // Left out far away, where its neighbour stands for it.
    bool passing;
};
constant uint shapeRoom=240;
inline float4 openBytes(float x) {
    uint b=as_type<uint>(x);
    return float4(float3(b&255u,b>>8&255u,b>>16&255u)/255.f,float(b>>24)/126.f);
}
inline Leaf openLeaf(device const Vertex* list,uint i) {
    Vertex v=list[shapeRoom+i];
    float4 a=openBytes(v.uv.y), b=openBytes(v.uv.z), c=openBytes(v.uv.w);
    Leaf l;
    l.anchor=v.p.xyz;l.cell=uint(v.p.w);l.passing=l.cell>=64;l.cell&=63;l.turn=v.n;l.length=v.uv.x;
    l.fold=a.x;l.curl=a.y*2-1;l.droop=a.z*2-1;l.twist=a.w*2-1;
    l.sun=b.x;l.sky=b.y;l.age=b.z;l.own=b.w;l.ripple=c.x;l.chance=c.y;
    return l;
}
inline float3 turned(float4 q,float3 v) {
    float3 t=2.f*cross(q.xyz,v);
    return v+q.w*t+cross(q.xyz,t);
}
// The movement of the tip, then the turn about the midrib.
inline float4 leafSwing(Leaf l,float3 n,float4 weight,float time) {
    if(weight.x<=0.f)return float4(0);
    float stiff=.7f+.7f*fract(l.own*7.31f+l.chance*3.7f);
    float t=time*(.78f+.5f*fract(l.own*13.73f+l.chance*5.3f));
    float shift=6.2831853f*fract(l.own*3.17f+l.chance*11.9f);
    float lag=.45f*weight.x+.35f*fract(l.own*5.9f+l.chance*8.7f)+(l.cell>=24 ? .5f : 0.f);
    float g=gustAt(time-lag,weight.ywz/weight.x);
    float force=(.2f+.8f*g)*(.45f+.55f*min(1.f,4.f*weight.x))/stiff;
    float swing=sin(2.17f*t+shift)+.45f*sin(3.53f*t+2.f*shift);
    float flutter=sin(8.9f*t+3.f*shift)*g;
    float3 move=n*(force*(.008f*swing+.0035f*flutter));
    move+=float3(-n.z,0,n.x)*(force*.005f*sin(1.31f*t+1.7f*shift));
    move+=bearing*(.006f*g/stiff);
    return float4(move,force*(.18f*sin(2.83f*t+1.7f*shift)+.05f*flutter));
}

// MARK: The look.

struct Blade {
    float4 clip [[position]];
    float3 world;
    float2 uv;
    half3 normal, across;
    // Distance from the midrib in metres, and the rise of each half from it.
    half2 crease;
    // Sun and sky that reach it, then age and a number of its own.
    half4 light;
    half4 kind [[flat]];
};
// What a leaf is made of at one point: the light it throws back on its two sides and the light
// it lets through.
struct Tissue { float3 top, under, through; float rough; };

// `scan` is the atlas, `relief` its veins and the distance from the rim. `turn` is how far the
// leaf has gone into autumn, 0 to 1.
inline Tissue tissue(float3 scan,float vein,float rim,bool dry,float age,float own,float turn,float2 spot,bool close=false) {
    Tissue t;
    if(dry) {
        // The scans were lit warm. On a green tree they would glow like paper.
        scan=mix(float3(dot(scan,float3(.3f,.6f,.1f))),scan,.55f);
        t.top=scan*float3(.25f,.265f,.33f)*(.75f+.5f*own);
        t.under=scan*float3(.30f,.35f,.46f);
        t.through=scan*float3(.13f,.125f,.13f)*(1.f-.5f*vein);
        t.rough=.72f;
        return t;
    }
    float3 share=scan*2.7778f;
    // The fine net of veins, which the flat light of the scanner all but washed out.
    float net=share.g*share.g;
    share*=mix(1.f,net,.75f);
    float shift=own-.5f;
    float3 top=mix(float3(.122f,.174f,.038f),float3(.0235f,.0475f,.0135f),smoothstep(0.f,.75f,age));
    top*=float3(1.f+.22f*shift,1.f+.16f*shift,1.f-.3f*shift);
    float3 through=mix(float3(.090f,.140f,.021f),float3(.031f,.0605f,.0125f),smoothstep(0.f,.85f,age));
    through*=float3(1.f+.34f*shift,1.f+.22f*shift,1.f);
    float3 under=mix(float3(.145f,.195f,.075f),float3(.082f,.122f,.066f),age);
    if(turn>0.f) {
        // The green goes from the rim inwards and stays longest beside the veins.
        // Blotches break the line between the colours.
        float2 q=spot*float2(1.f,1.33f)+own*17.f;
        float blotch=sin(q.x*9.f+1.7f*sin(q.y*7.f))*sin(q.y*8.f+1.9f*sin(q.x*11.f))+.5f*sin(q.x*23.f+2.f*sin(q.y*19.f))*sin(q.y*21.f);
        float x=saturate(turn*1.75f-.38f+.20f*(1.f-rim)-.30f*vein*(1.f-turn)+.09f*blotch+.45f*(share.g-1.f));
        float3 gold=mix(float3(.265f,.195f,.040f),float3(.27f,.130f,.030f),own);
        float3 copper=mix(float3(.185f,.080f,.026f),float3(.150f,.048f,.020f),own);
        float3 hue=mix(top,gold,smoothstep(.0f,.55f,x));
        hue=mix(hue,copper,smoothstep(.40f,.85f,x));
        hue=mix(hue,float3(.105f,.052f,.026f),smoothstep(.80f,1.f,x));
        float gone=smoothstep(.02f,.3f,x);
        through=mix(through,hue*float3(1.05f,.92f,.6f),gone);
        under=mix(under,hue*float3(.85f,.9f,1.2f)+.02f,gone);
        top=hue;
    }
    // Old leaves are eaten and brown along the rim.
    float worn=smoothstep(.55f,.9f,age)*smoothstep(.62f,.95f,fract(own*7.3f))*(1.f-smoothstep(.02f,.22f,rim+1.6f*(share.g-.92f)));
    float3 brown=float3(.12f,.060f,.026f);
    top=mix(top,brown,worn);
    under=mix(under,brown*1.2f,worn);
    through=mix(through,brown*.8f,worn);
    if(close) {
        // Brown tips on the older ones, then up to three spots of gall and mildew with a pale ring.
        float tip=smoothstep(.45f,.8f,age)*smoothstep(.55f,.8f,fract(own*3.9f))*(1.f-smoothstep(.05f,.17f+.05f*sin(spot.x*21.f+own*40.f),spot.y));
        float ring=0;
        for(int k=0;k<3;k++) {
            float4 h=fract(own*float4(41.3f,17.9f,73.1f,29.7f)*(float(k)+1.3f));
            if(h.w>.25f+.5f*age)continue;
            float r=length((spot-(.28f+.44f*h.xy))*float2(.75f,1.f))*(1.f+.16f*sin(9.f*atan2(spot.y-.5f,spot.x-.5f)+own*30.f));
            float wide=.006f+.016f*h.z*h.z;
            tip=max(tip,1.f-smoothstep(wide*.75f,wide,r));
            ring=max(ring,(1.f-smoothstep(wide,wide*1.9f,r))*.5f);
        }
        float3 pale=float3(.13f,.125f,.035f);
        top=mix(mix(top,pale,ring),brown,tip);
        under=mix(mix(under,pale,ring),brown*1.2f,tip);
        through=mix(mix(through,pale*1.2f,ring),brown*.45f,tip);
        // The cut edge of the blade, thin and pale.
        float cut=1.f-smoothstep(.015f,.06f,rim);
        top=mix(top,float3(.14f,.165f,.055f),.5f*cut);
        under=mix(under,float3(.16f,.18f,.09f),.4f*cut);
    }
    t.top=top*share*net*(1.f+1.3f*vein);
    t.under=under*mix(float3(1),share,.6f)*(1.f+.5f*vein);
    // Against the light the veins stand dark and the thin rim is brightest.
    t.through=through*share*net*(1.f-.58f*vein)*(1.12f-.17f*rim);
    t.rough=mix(.46f,.31f,age)+.5f*(1.f-net)+.2f*vein+.35f*saturate(turn*1.4f-.3f);
    return t;
}
// How far a leaf of a tree in autumn has turned. Each goes in its own time.
inline float turning(float autumn,float own,float chance) {
    return autumn<=0.f ? 0.f : saturate(autumn*(.06f+.92f*fract(own*5.77f+chance*3.1f)));
}
// Light on one point of a blade. `N` is the upper side. `lit` is the share of the sun and
// `open` that of the sky.
inline float3 leafLit(Tissue t,float3 N,float3 V,float lit,float open,float wet,constant Frame& f) {
    float3 L=f.light.xyz;
    bool above=dot(N,V)>0;
    float3 F=above ? N : -N;
    float3 face=above ? t.top : t.under;
    float rough=above ? t.rough : .8f;
    if(wet>0.f){face*=1.f-.22f*wet;rough=mix(rough,.2f,above ? wet : .6f*wet);}
    float NoL=dot(F,L), NoV=max(.05f,dot(F,V));
    float3 sun=f.sun.rgb*lit;
    // The neighbours colour what comes in from the side and from below.
    float3 green=float3(.72f,1.f,.55f);
    float3 low=f.ground.rgb*green, high=f.skylight.rgb;
    float3 front=mix(low,high,saturate(.5f+.5f*F.y)), back=mix(low,high,saturate(.5f-.5f*F.y));
    float3 c=(face*front+t.through*back*.9f)*open;
    c+=NoL>0 ? face*sun*NoL : t.through*sun*(-NoL*1.25f+.05f);
    // Wax: the sun as a broad spot, the sky as a sheen that grows towards grazing.
    float3 H=normalize(L+V);
    float NoH=saturate(dot(F,H)), a=rough*rough, a2=a*a;
    float d=a2/(3.14159f*pow(NoH*NoH*(a2-1.f)+1.f,2.f));
    float edge=pow(1.f-saturate(NoV),5.f);
    float shine=(above ? .045f : .02f)+.03f*wet;
    float k=.5f*a+.1f;
    c+=sun*(.50f*max(0.f,NoL)*d*(shine+.6f*pow(1.f-saturate(dot(H,V)),5.f))/(4.f*mix(NoV,1.f,k)*mix(saturate(NoL),1.f,k)));
    float3 R=reflect(-V,F);
    float up=smoothstep(-.15f,.75f,R.y);
    // What a blade mirrors is the crown over it, and the open sky only through the gaps.
    float3 over=high*mix(float3(.32f,.42f,.24f),float3(.80f,.86f,.80f),open*open);
    c+=mix(low*.35f,over,up)*open*(shine*.8f+(above ? .19f : .07f)*edge)*(1.f-.55f*rough+.5f*wet);
    return c;
}
// The air between, the forest floor and the glow round the sun, as scenePixel has them.
inline float3 leafAir(float3 c,float3 p,float3 V,constant Frame& f) {
    if(f.skylight.w>0.f)
        c=mix(c,dot(c,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),.72f*f.skylight.w);
    float range=length(f.eyeTime.xyz-p);
    float3 haze=max(float3(.23,.31,.39)+(f.skylight.xyz-noonSky)*.30f+(f.sun.xyz-noonSun)*.02f, 0.f);
    haze=mix(haze,float3(.30f,.20f,.14f),warmth(f.sun.xyz)*.6f);
    haze=mix(haze,float3(.028f,.055f,.105f),f.skylight.w*(1.f-.5f*warmth(f.sun.xyz)));
    c=mix(c,haze,1-exp(-range*.005f));
    // The light that hangs between the leaves of a crown, greened by them and golden near the sun.
    float glow=pow(saturate(.5f-.5f*dot(V,f.light.xyz)),6.f);
    float3 veil=f.skylight.rgb*float3(.080f,.115f,.052f)*(1.f-.75f*f.skylight.w)*(1.f-.35f*warmth(f.sun.rgb))+f.sun.rgb*float3(.026f,.032f,.010f)*(.25f+1.8f*glow);
    c=mix(c,veil,1.f-exp(-.020f*max(0.f,range-2.f)));
    float above=p.y-f.eyeTime.y+f.floor.x;
    if(above<3.f) {
        c*=1.f-.55f*exp(-1.9f*max(0.f,above));
        c=mix(c,deepMist(f),(1.f-exp(-.007f*range))*smoothstep(3.f,10.f,f.floor.x)*(1.f-above/3.f));
    }
    float3 halo=mix(float3(.98f,.72f,.35f),float3(.40f,.56f,.90f),f.skylight.w);
    return c+halo*pow(saturate(dot(-V,f.light.xyz)),86.f)*.13f*f.sun.w*smoothstep(1.f,7.f,range);
}
// The shade of the wood round about, from its picture. It changes slowly, so corners will do.
inline float farShade(float3 own,constant Frame& f,texture2d<float> sky) {
    float3 L=f.light.xyz;
    float3 planar=own-L*own.y/max(.1f,L.y);
    float mask=sky.sample(soft,planar.xz*float2(.16f,.104f)+float2(.116f,.125f),level(3.7f)).g;
    return .18f+.82f*smoothstep(.07f,.64f,mask);
}

// MARK: Leaves on the twigs.

// One corner of a leaf that holds on at `foot`: `u` and `v` in its cell, `rib` where the midrib lies.
struct Bent { float3 p, n, side; float lever; };
inline Bent bent(Leaf l,float4 head,float foot0,float u,float v,float rib,float fine,float folded,
                 float3 foot,float4 weight,constant Frame& f,float loose=1.f) {
    Bent b;
    float size=l.length/(head.y-head.x), t=(head.y-v)/(head.y-head.x);
    float lever=(u-rib)*.75f*size, wide=abs(lever);
    float x=(u-foot0)*.75f*size;
    float wave=t*9.f+l.own*25.f+(lever<0 ? 2.1f : 0.f);
    float curl=l.curl*1.8f/l.length*fine, ripple=l.ripple*.7f*fine, droop=l.droop*fine, twist=l.twist*fine;
    float z=wide*l.fold*folded+curl*wide*wide-droop*l.length*t*t+ripple*wide*sin(wave);
    // The slope of the same sums. The crease along the midrib is left for the pixel.
    float3 slope=float3(-sign(lever)*(2.f*curl*wide+ripple*sin(wave)),
                        2.f*droop*t-ripple*wide*9.f/l.length*cos(wave),1.f);
    float a=twist*t, s=sin(a), c=cos(a);
    float3 own=float3(x*c-z*s,t*l.length,x*s+z*c);
    slope=float3(slope.x*c-slope.z*s,slope.y,slope.x*s+slope.z*c);
    float3 up=turned(l.turn,float3(0,0,1));
    float4 swing=loose>0.f ? leafSwing(l,up,weight,f.breeze.x/1.13f)*loose : float4(0);
    b.p=foot+turned(l.turn,own)+swing.xyz*t+up*(lever*swing.w*min(1.f,4.f*t));
    // Water weighs the tip down.
    b.p.y-=.10f*f.weather.y*l.length*t*t;
    b.n=normalize(turned(l.turn,slope)+turned(l.turn,float3(-swing.w,0,0))-turned(l.turn,float3(0,1,0))*(dot(swing.xyz,up)/l.length));
    b.side=turned(l.turn,float3(c,0,s));
    b.lever=lever;
    return b;
}
// How much of a leaf's own shadow is thrown, by its distance from the eye.
inline float throws(float far) {return 1.f-smoothstep(1.7f,2.3f,far);}

// `stage` is 0 for a folded and curled strip cut to the outline, 1 for a fold only, 2 for a flat card.
inline Blade unfold(int stage,uint id,uint corner,device const Vertex* list,constant Frame& f,constant Place& at,
                    device const float4* weights,texture2d<float> sky) {
    Leaf l=openLeaf(list,id);
    float4 weight=weights[id];
    Blade o={};
    o.clip=float4(0,0,-1,1);
    float3 foot=l.anchor+at.origin.xyz+bendOak(weight,f.breeze);
    float3 toEye=f.eyeTime.xyz-foot;
    float far=length(toEye);
    float autumn=turning(at.tone.w,l.own,l.chance);
    float3 p,n,side;
    // Half of the leaves shrink away and the others grow by as much, so that the crown stays as full.
    // Still further off they grow a little more, as a crown seen whole closes up.
    float thin=stage==2 ? smoothstep(4.9f,7.1f,far) : 0.f;
    if(l.passing && thin>=1.f)return o;
    if(l.cell<48)l.length*=l.passing ? 1.f-thin : 1.f+.48f*thin+.26f*smoothstep(7.5f,12.f,far);
    if(l.cell>=48) {
        // The shoot: a bent ribbon that faces the eye, thick where it starts from a node. The last
        // one ends in a bud.
        if(corner>=15)return o;
        bool bud=l.chance>.5f;
        float t, x, wide=1;
        if(stage==0) {
            uint row=corner/3;
            x=float(corner%3)-1.f;
            t=1.f-float(row)*.25f;
            if(bud && row<3) {
                t=1.f+(row==0 ? .0085f : row==1 ? .0035f : -.0015f)/l.length;
                wide=row==0 ? .15f : row==1 ? 2.1f : 1.25f;
            } else if(bud && row==3)t=.5f;
            if(row==4)wide=1.35f;
        } else if(stage==1) {
            x=corner<3 ? 1.f : -1.f;
            t=1.f-.5f*float(corner%3);
        } else {
            x=corner&1 ? 1.f : -1.f;
            t=corner<2 ? 1.f : 0.f;
        }
        float bow=.3f*l.droop, line=min(t,1.f);
        float3 along=normalize(turned(l.turn,float3(0,1,2.f*bow*line)));
        side=normalize(cross(along,toEye));
        n=normalize(cross(side,along));
        float half0=.0031f*mix(l.ripple,l.fold,line)*wide;
        // Finer than a pixel of a phone, it covers only its share of one.
        float least=.00024f*far, drawn=max(half0,least);
        p=foot+turned(l.turn,float3(0,line*l.length,bow*line*line*l.length))+along*((t-line)*l.length)+side*(x*drawn);
        o.kind=half4(2,l.age,l.own,half(half0/drawn));
        o.crease=half2(half(x),half(bud && t>.96f ? 1 : 0));
        o.uv=float2(0);
    } else {
        device const float4* shape=reinterpret_cast<device const float4*>(list)+l.cell*6;
        float4 head=shape[0];
        float foot0=shape[5].y, u, v, rib;
        // The finer shape has died away before the coarser one takes over.
        float fine=stage==0 ? 1.f-smoothstep(1.4f,2.2f,far) : 0.f;
        float folded=stage<2 ? 1.f-smoothstep(3.6f,5.f,far) : 0.f;
        if(stage==0) {
            if(corner>=15)return o;
            float4 row=shape[1+corner/3];
            u=row[corner%3];v=row.w;rib=row.y;
        } else if(stage==1) {
            bool tip=corner<3;
            float4 row=shape[tip ? 1 : 5];
            uint c=corner%3;
            u=c==0 ? head.z : c==1 ? row.y : head.w;v=row.w;rib=row.y;
        } else {
            u=corner&1 ? head.w : head.z;v=corner<2 ? head.x : head.y;
            rib=corner<2 ? shape[1].y : foot0;
        }
        // Far away a blade's own flutter is about a pixel. There it goes with its twig alone.
        float loose=stage==2 ? 1.f-smoothstep(6.5f,9.f,far) : 1.f;
        Bent b=bent(l,head,foot0,u,v,rib,fine,folded,foot,weight,f,loose);
        p=b.p;n=b.n;side=b.side;
        o.uv=(float2(l.cell%8,l.cell/8)+float2(u,v))/float2(8,6);
        o.crease=half2(half(b.lever*100.f),half(l.fold*folded));
        o.kind=half4(l.cell>=24 ? 1 : 0,l.age,l.own,autumn);
    }
    o.world=p;
    o.normal=half3(n);
    o.across=half3(side);
    // Further off the leaves draw together: the eye sees the crown and no longer each blade.
    float calm=smoothstep(2.f,9.f,far);
    float lit=mix(saturate(l.sun*(.6f+.8f*fract(l.chance*5.3f+l.own*2.9f))),.22f+.6f*l.sun,.5f*calm);
    o.kind.y=half(mix(l.age,.62f,.5f*calm));
    o.light=half4(half(lit*farShade(l.anchor,f,sky)),half(mix(.08f+.92f*l.sky*sqrt(l.sky),.2f+.5f*l.sky,.6f*calm)),half(l.chance),half(fract(l.chance*7.9f+l.own)));
    float3 delta=p-f.eyeTime.xyz;
    o.clip=seen(onView(delta,f),dot(delta,f.look.xyz),f);
    return o;
}
#define LEAF_VERTEX(NAME,STAGE,CORNERS) \
vertex Blade NAME(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
                  device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],uint i [[vertex_id]]) { \
    return unfold(STAGE,i/CORNERS,i%CORNERS,v,f,at,weights,sky); \
}
LEAF_VERTEX(leafNearVertex,0,16)
LEAF_VERTEX(leafMiddleVertex,1,6)
LEAF_VERTEX(leafFarVertex,2,4)
#undef LEAF_VERTEX

// The leaf as the sun sees it: 18 lines across, each from rim to rim. What stands further up the ray to
// the trunk is in the baked dapple already, so it stays out. Dapple.swift has the same bounds.
vertex float4 leafShadowVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    const uint id=i/36, corner=i%36, row=corner/2;
    Leaf l=openLeaf(v,id);
    float4 weight=weights[id];
    float3 foot=l.anchor+at.origin.xyz+bendOak(weight,f.breeze);
    float far=length(f.eyeTime.xyz-foot), shown=throws(far);
    float3 L=f.light.xyz, A=normalize(cross(float3(0,1,0),L)), B=cross(L,A);
    float3 middle=l.anchor+turned(l.turn,float3(0,l.length*.5f,0));
    bool baked=dot(middle,L)-dot(middle,B)*L.y/B.y>=1.5f && abs(dot(middle,A))<.75f;
    if(shown<=0.f || baked)return float4(0,0,-1,1);
    float t=float(row)/17.f, hand=corner&1 ? 1.f : -1.f;
    float3 p;
    if(l.cell>=48) {
        float up=1.f-t, bow=.3f*l.droop;
        float3 way=normalize(turned(l.turn,float3(0,1,2.f*bow*up)));
        p=foot+turned(l.turn,float3(0,up*l.length,bow*up*up*l.length))
          +normalize(cross(way,L))*(hand*.0031f*mix(l.ripple,l.fold,up)*shown);
    } else {
        device const float4* shape=reinterpret_cast<device const float4*>(v)+l.cell*6;
        device const float4* line=reinterpret_cast<device const float4*>(v)+288+l.cell*9;
        float4 head=shape[0];
        float4 pair=line[row/2];
        float u=row&1 ? (hand<0 ? pair.z : pair.w) : (hand<0 ? pair.x : pair.y);
        float along=min(t*4.f,3.999f);
        uint k=uint(along);
        float rib=mix(shape[1+k].y,shape[2+k].y,along-float(k));
        float fine=1.f-smoothstep(1.4f,2.2f,far), folded=1.f-smoothstep(3.6f,5.f,far);
        p=bent(l,head,shape[5].y,u,mix(head.x,head.y,t),rib,fine,folded,foot,weight,f).p;
        p=foot+(p-foot)*shown;
    }
    return float4(shadowNdc(p,f),1);
}

inline half4 bladePixel(bool close,Blade i,constant Frame& f,constant Place& at,texture2d<float> scan,
                        texture2d<float> relief,depth2d<float> shadows) {
    bool shoot=i.kind.x>1.5h;
    float4 colour=float4(.05f,.045f,.03f,1);
    float cover=1;
    if(!shoot) {
        colour=scan.sample(leafSampler,i.uv,bias(close ? -.3f : -.6f));
        // Smaller pictures of a leaf are softer. Move the cut so that it keeps its area.
        if(close && i.kind.z>.78h) {
            // One in five has been eaten through.
            float2 at=fract(i.uv*float2(8,6))*float2(.75f,1.f);
            float own=i.kind.z;
            for(int k=0;k<3;k++) {
                float3 h=fract(own*float3(57.1f,91.7f,23.3f)*(float(k)+1.7f));
                float2 q=at-(.27f+.42f*h.xy)*float2(.75f,1.f);
                float wide=.012f+.030f*h.z*h.z, r=length(q)*(1.f+.22f*sin(3.f*atan2(q.y,q.x)+h.x*9.f)+.1f*sin(7.f*atan2(q.y,q.x)));
                colour.a=min(colour.a,saturate((r-wide)*60.f+.5f));
            }
        }
        float softness=saturate(scan.calculate_clamped_lod(leafSampler,i.uv)*.2f);
        float cut=mix(.5f,.36f,softness);
        if(f.feedback.w<0)cover=saturate((colour.a-cut)/max(.8f*length(float2(dfdx(colour.a),dfdy(colour.a)))*1.25f,.02f)+.5f);
        else if(colour.a<cut)discard_fragment();
    } else if(f.feedback.w>=0 && i.kind.w<.55h)discard_fragment();
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    float grain=fract(52.9829189f*fract(dot(i.clip.xy,float2(.06711056f,.00583715f))));
    if(at.origin.w<1.f && grain>=at.origin.w)discard_fragment();
    float3 p=i.world, d=f.eyeTime.xyz-p;
    if(f.look.w>0.f && dot(d,d)>2.2f && grain<f.look.w*1.6f)discard_fragment();
    if(p.y<f.eyeTime.y-f.floor.x)discard_fragment();
    float3 V=normalize(d), N=normalize(float3(i.normal)), T=normalize(float3(i.across)), c;
    float lit=i.light.x, open=i.light.y, wet=f.weather.y;
    if(shoot) {
        float x=i.crease.x;
        N=normalize(N*sqrt(max(.02f,1.f-x*x))+T*x);
        float3 base=mix(mix(float3(.105f,.105f,.045f),float3(.12f,.088f,.058f),float(i.kind.z)),float3(.17f,.085f,.040f),float(i.crease.y));
        lit*=visibility(p+N*.002f,f,shadows);
        c=base*(mix(f.ground.rgb,f.skylight.rgb,saturate(.5f+.5f*N.y))*open+f.sun.rgb*(lit*saturate(dot(N,f.light.xyz))));
        return half4(half3(finishLight(leafAir(c,p,V,f),f.ground.w)),f.feedback.w<0 ? i.kind.w*(1.h-smoothstep(7.h,9.3h,half(length(d)))) : 1.h);
    }
    float4 r=relief.sample(leafSampler,i.uv);
    float lever=i.crease.x*.01f;
    // The two halves meet in a rounded gutter, a millimetre wide.
    N=normalize(N-T*(i.crease.y*lever/(abs(lever)+.0007f)));
    float2 bump=r.xy*2.f-1.f;
    N=normalize(N+(T*bump.x+cross(N,T)*bump.y)*(close ? 1.6f : .8f));
    if(close) {
        // The leaf above throws its outline on this one: the same scan, turned, larger and soft.
        // The thinner the crown above, the less of it.
        float own=i.light.w*6.2831853f, s=sin(own), co=cos(own);
        float2 q=fract(i.uv*float2(8,6))-.5f;
        q=float2(q.x*co-q.y*s,q.x*s+q.y*co)*(.75f+.5f*float(i.light.z))+float2(s,co)*.42f;
        float2 cell=float2(floor(float(i.light.z)*7.99f),floor(float(i.light.w)*2.99f));
        float leaf=scan.sample(leafSampler,(cell+saturate(q+.5f))/float2(8,6),level(3.2f)).a;
        lit=mix(min(1.f,lit*1.7f+.12f),lit*lit*.7f,smoothstep(.22f,.72f,leaf));
        // Where the neighbours are in the shadow map, their real shade takes over.
        lit=mix(lit,min(1.f,float(i.light.x)*1.5f+.1f),.75f*throws(length(d)));
        lit*=visibility(p+(dot(N,f.light.xyz)<0 ? -N : N)*.0013f+f.light.xyz*.002f,f,shadows);
        // Deep in the gutter less of the sky is seen.
        open*=1.f-.3f*r.z*(dot(N,V)>0 ? 1.f : .3f);
    }
    Tissue t=tissue(colour.rgb,r.z,r.w,i.kind.x>.5h,i.kind.y,i.kind.z,i.kind.w,fract(i.uv*float2(8,6)),close);
    // Each tree has a green of its own, out of the number that its bark colour is.
    if(i.kind.x<.5h) {
        float tree=fract(dot(at.tone.xyz,float3(37.1f,91.7f,53.3f)))-.5f, still=1.f-smoothstep(.1f,.4f,float(i.kind.w));
        float3 tint=1.f+still*tree*float3(.34f,.06f,-.30f);
        t.top*=tint;t.under*=tint;t.through*=tint;
    }
    c=leafLit(t,N,V,lit,open,wet,f);
    return half4(half3(finishLight(leafAir(c,p,V,f),f.ground.w)),half(cover));
}
#define LEAF_PIXEL(NAME,CLOSE) \
fragment half4 NAME(Blade i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
                    texture2d<float> scan [[texture(10)]],texture2d<float> relief [[texture(11)]], \
                    depth2d<float> shadows [[texture(6)]]) { \
    return bladePixel(CLOSE,i,f,at,scan,relief,shadows); \
}
LEAF_PIXEL(leafNearPixel,true)
LEAF_PIXEL(leafFarPixel,false)
#undef LEAF_PIXEL

// Forest.metal still names these for solid things that are leaves. There are none any more.
inline Vertex bladeSway(Vertex v,float,float4) {return v;}
inline void leafSurface(thread Surface&,Raster,Spot,constant Frame&,texture2d<float>,float) {}
inline float3 leafLight(float3 c,Surface,float3,float3,float3) {return c;}

// Loose leaves cross the wood on the wind, outside the trunk, and drop past it.
vertex Mote fallVertex(constant Frame& f [[buffer(1)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    float2 q=float2(v&1,v>>1);
    float t=f.eyeTime.w, autumn=f.weather.z;
    float3 eye=f.eyeTime.xyz;
    Mote o={};
    o.clip=float4(0,0,-1,1);
    float4 h=chance(n,5), k=chance(n,6);
    // The eye looks well up, so most of the air they cross is overhead.
    // A few always fall, close enough round the trunk that one or two are usually in sight.
    bool sure=n<7;
    float wide=sure ? 2.8f : 4.4f, tall=sure ? 4.2f : 5.6f;
    float drift=.35f+.4f*h.w, fall=.38f+.3f*k.x;
    float2 cell=(h.xz*wide+bearing.xz*(drift*t))/wide;
    float2 flat=(fract(cell)-.5f)*wide;
    // Whether one of the others lets go is settled as it sets out, by the gust there then.
    float age=fract(cell.x)*wide/(bearing.x*drift);
    float4 own=chance(n,7u+uint(floor(cell.x))%4096u);
    float odds=.25f*gustAt(t-age,float3(-wide*.5f,eye.y,flat.y))+.6f*autumn;
    if(!sure && own.x>=odds)return o;
    float low=eye.y-.3f;
    float3 p=float3(flat.x,low+fract((h.y*tall-fall*t-low)/tall)*tall,flat.y);
    float gust=gustAt(t,p);
    float swing=t*(1.6f+1.4f*k.y)+k.z*6.2831853f;
    p+=float3(sin(swing),.35f*sin(2.f*swing),cos(.83f*swing))*.13f+bearing*(.3f*gust);
    float3 d=p-eye;
    float z=dot(d,f.look.xyz), far=length(d), radius=length(p.xz);
    if(z<.15f)return o;
    // Never close across the middle of the view.
    float2 s=onView(d,f)/float2(f.rightX.w,f.upY.w);
    float middle=(1.f-smoothstep(.45f,.8f,abs(s.x)))*(1.f-smoothstep(.3f,.65f,s.y));
    float shown=(1.f-middle*(1.f-smoothstep(1.5f,2.2f,far)))*smoothstep(.6f,.9f,far)
                *smoothstep(.45f,.65f,radius)*(1.f-smoothstep(wide*.5f-.4f,wide*.5f,max(abs(flat.x),abs(flat.y))))
                *smoothstep(0.f,.4f,p.y-low)*(1.f-smoothstep(tall-.4f,tall,p.y-low));
    if(shown<=0.f)return o;
    bool old=own.y<mix(.10f,.45f,autumn);
    uint scan=uint(own.z*24.f)+(old ? 24 : 0);
    // Most rock from side to side and slide down each stroke. The rest spin about their length.
    float round=k.w*6.2831853f+t*(.25f+.5f*h.x)+.8f*sin(.4f*t+h.z*6.f);
    float3 level=float3(cos(round),0,sin(round)), edge=float3(-level.z,0,level.x);
    float lean=h.x<.7f ? .95f*sin(swing)+.35f*gust*sin(2.7f*t+k.w*9.f) : t*(3.f+3.f*h.y);
    p+=edge*(h.x<.7f ? .16f*sin(swing-1.1f) : 0.f)+float3(0,h.x<.7f ? .05f*cos(2.f*swing) : 0.f,0);
    float nod=.5f*sin(.9f*t+k.x*7.f)-.25f;
    float3 along=normalize(level*cos(nod)+float3(0,sin(nod),0));
    float3 flat0=normalize(cross(along,cross(float3(0,1,0),along)));
    float3 side=cross(along,flat0), up=flat0*cos(lean)+side*sin(lean);
    side=cross(along,up);
    float span=(.085f+.05f*own.w)*shown;
    p+=along*((.5f-q.y)*span)+side*((q.x-.5f)*span*.75f);
    d=p-eye;
    z=dot(d,f.look.xyz);
    o.clip=seen(onView(d,f),z,f);
    o.uv=(float2(scan%8,scan/8)+q)/float2(8,6);
    // Each half stands a little proud of the midrib.
    o.normal=normalize(up-side*((q.x-.5f)*.9f));
    o.kind=dot(up,-d)>0 ? 1.f : -1.f;
    // The colour of a leaf in its last days, and the sun where it happens to be.
    o.tone=float4(old ? -1.f : max(.25f+.35f*h.y,autumn*(.45f+.5f*h.y)),own.w,.35f+.65f*smoothstep(-.4f,.5f,sin(3.f*p.x+5.f*p.z+4.f*p.y)),far);
    return o;
}
fragment half4 fallPixel(Mote i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> scan [[texture(10)]],
                         texture2d<float> relief [[texture(11)]]) {
    float4 colour=scan.sample(leafSampler,i.uv);
    if(colour.a<.46f)discard_fragment();
    float4 r=relief.sample(leafSampler,i.uv);
    float3 N=normalize(i.normal), V=-f.look.xyz;
    if(dot(N,V)*i.kind<0)V=reflect(V,N);
    Tissue t=tissue(colour.rgb,r.z,r.w,i.tone.x<0,.8f,i.tone.y,max(0.f,i.tone.x),fract(i.uv*float2(8,6)));
    float3 c=leafLit(t,N,V,i.tone.z,.8f,f.weather.y,f);
    if(f.skylight.w>0.f)c=mix(c,dot(c,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),.72f*f.skylight.w);
    c=mix(c,mix(float3(.23f,.31f,.39f),float3(.028f,.055f,.105f),f.skylight.w),1.f-exp(-i.tone.a*.005f));
    return half4(half3(finishLight(c,f.ground.w)),1);
}
