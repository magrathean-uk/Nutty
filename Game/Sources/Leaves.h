// Leaves: on the twigs, and those that let go.
#pragma once
#include "Common.h"
#include "Clusters.h"

// MARK: The shape. LeafShape and OakBreeze in Foliage.swift have the same sums. Change both together.

// One leaf or shoot, as LeafRecord packs it.
struct Leaf {
    float3 anchor;
    uint cell;
    float4 turn;
    float length, fold, curl, droop, twist, sun, sky, age, own, ripple, chance;
    // 0 for one that is there as far as the wood is seen. The others go one after the other, 1 first.
    uint slot;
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
    l.anchor=v.p.xyz;l.cell=uint(v.p.w);l.slot=l.cell>>6;l.cell&=63;l.turn=v.n;l.length=v.uv.x;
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

// How the detail of a leaf goes with the distance. The squirrel does five metres in a second, so each
// step is spread over many metres, and each leaf takes it at a place of its own. LeafLevels in
// FoliageModel.swift has the same numbers.

// The leaf of this slot has gone here.
inline float leaves0(uint slot) {return 15.f+1.5f*float(slot);}
inline float leafStays(uint slot,float far) {return slot==0 ? 1.f : 1.f-smoothstep(leaves0(slot)-10.f,leaves0(slot),far);}
// Those that stay grow by just as much as the others leave open. The sum over all slots fits within half a
// hundredth. Far off they grow a little more, as a crown seen whole closes up.
inline float leafGain(float far) {return (1.f+.26f*smoothstep(6.f,28.f,far))/sqrt(1.f-.5f*smoothstep(7.f,24.f,far));}
// Its rows between tip and stalk leave the straight line only close by.
inline float leafFine(float far) {return 1.f-smoothstep(1.4f,2.9f,far);}
// The whole blade lies flat from 10 m on.
inline float leafFolded(float far,float chance) {return 1.f-smoothstep(4.f+2.f*chance,10.f,far);}
// The work that only a leaf before the eye is worth: real shade, spots and holes.
inline float leafClose(float far) {return 1.f-smoothstep(1.8f,5.f,far);}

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
    // What lies between it and the eye, from airAt.
    half4 air;
};
// What a leaf is made of at one point: the light it throws back on its two sides and the light
// it lets through.
struct Tissue { float3 top, under, through; float rough; };
// The leaves and twigs of the birch, in Birch.h.
inline float3 birchHang(float4 weight,float low,constant Frame& f);
inline Tissue birchTissue(float3 scan,float vein,float rim,float own,float turn,float2 spot);
inline float3 birchTwig(float own,float2 at,float cone);
// The leaves of the wild cherry and of the beech, in Cherry.h.
inline Tissue cherryTissue(float3 scan,float vein,float rim,float own,float turn,bool beech);

// `scan` is the atlas, `relief` its veins and the distance from the rim. `turn` is how far the
// leaf has gone into autumn, 0 to 1.
inline Tissue tissue(float3 scan,float vein,float rim,bool dry,float age,float own,float turn,float2 spot,float close=0.f) {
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
        // Paler below, but of the same brown: any blue here turns pink under an evening sky.
        under=mix(under,hue*float3(.92f,.95f,.90f)+float3(.017f,.014f,.007f),gone);
        top=hue;
    }
    // Old leaves are eaten and brown along the rim.
    float worn=smoothstep(.55f,.9f,age)*smoothstep(.62f,.95f,fract(own*7.3f))*(1.f-smoothstep(.02f,.22f,rim+1.6f*(share.g-.92f)));
    float3 brown=float3(.12f,.060f,.026f);
    top=mix(top,brown,worn);
    under=mix(under,brown*1.2f,worn);
    through=mix(through,brown*.8f,worn);
    if(close>0.f) {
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
        tip*=close;ring*=close;
        float3 pale=float3(.13f,.125f,.035f);
        top=mix(mix(top,pale,ring),brown,tip);
        under=mix(mix(under,pale,ring),brown*1.2f,tip);
        through=mix(mix(through,pale*1.2f,ring),brown*.45f,tip);
        // The cut edge of the blade, thin and pale.
        float cut=close*(1.f-smoothstep(.015f,.06f,rim));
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
// The night, then the air as the corner of the leaf has it.
inline float3 leafAir(float3 c,half4 air,constant Frame& f) {
    if(f.skylight.w>0.f)
        c=moonlit(c,.72f,f);
    return c*float(air.a)+float3(air.rgb);
}
// The shade of the wood round about, from its picture. It changes slowly, so corners will do.
inline float farShade(float3 own,constant Frame& f,texture2d<float> sky) {
    float mask=sky.sample(soft,inWood(own,f)*float2(.16f,.12f)+float2(.116f,.125f),level(2.7f)).g;
    return .18f+.82f*smoothstep(.07f,.64f,mask);
}

// MARK: Leaves on the twigs.

// One corner of a leaf that holds on at `foot`: `u` and `v` in its cell, `rib` where the midrib lies.
struct Bent { float3 p, n, side; float lever; };
// `most` is the widest lever on the side of this corner. Between tip and stalk the blade goes from the straight
// line of the coarser strip into its true bow by `fine`, and out of the flat card by `folded`.
inline Bent bent(Leaf l,float4 head,float foot0,float u,float v,float rib,float most,float fine,float folded,
                 float3 foot,float4 weight,constant Frame& f,float loose=1.f) {
    Bent b;
    float size=l.length/(head.y-head.x), t=(head.y-v)/(head.y-head.x);
    float lever=(u-rib)*.75f*size, wide=abs(lever);
    float x=(u-foot0)*.75f*size;
    float wave=t*9.f+l.own*25.f+(lever<0 ? 2.1f : 0.f);
    float curl=l.curl*1.8f/l.length*folded, ripple=l.ripple*.7f*fine, droop=l.droop*folded, twist=l.twist*folded;
    float a=twist*t, s=sin(a), c=cos(a);
    float rise=wide*l.fold*folded;
    float3 own=float3(0,t*l.length,0);
    if(fine>0.f) {
        float z=rise+curl*wide*wide-droop*l.length*t*t+ripple*wide*sin(wave);
        own.xz=float2(x*c-z*s,x*s+z*c);
    }
    if(fine<1.f) {
        float z0=rise+curl*wide*most*.75f*size, z1=z0-droop*l.length;
        float2 end=float2(x*cos(twist)-z1*sin(twist),x*sin(twist)+z1*cos(twist));
        own.xz=mix(mix(float2(x,z0),end,t),own.xz,fine);
    }
    // The slope of the same sums. The crease along the midrib is left for the pixel.
    float3 slope=float3(-sign(lever)*(2.f*curl*wide+ripple*sin(wave)),
                        2.f*droop*t-ripple*wide*9.f/l.length*cos(wave),1.f);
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
// How large a leaf is at this time of the year, as a share of its full size, and in w how brown one is that holds
// on through the winter. LeafMesh.kept has the same number for each leaf. They go one by one in autumn, and in
// spring each unfolds slowly from its own bud.
inline float leafTurn(Leaf l) {return fract(l.own*5.31f+l.chance*9.73f);}
inline float leafThere(Leaf l,float4 dress,bool birch) {
    if(dress.x>=1.f)return 1.f;
    float k=leafTurn(l), wide=dress.z>0.f ? .40f : .07f;
    float there=smoothstep(0.f,wide,dress.x*(1.f+wide)-k);
    // An oak keeps a few dry ones until the buds push them off.
    if(!birch && k<.035f && dress.z<=0.f)there=max(there,1.f-smoothstep(.1f,.8f,dress.y));
    return there;
}
// How much of a leaf's own shadow is thrown, by its distance from the eye.
inline float throws(float far) {return 1.f-smoothstep(1.7f,3.6f,far);}

// All of a leaf or shoot that is the same at each of its corners. `there` is false for one that is not drawn.
struct Held { Leaf l; float4 weight; float3 still, foot, toEye; float far, rank, autumn; bool there, birch; };
inline Held held(uint id,device const Vertex* list,constant Frame& f,constant Place& at,device const float4* weights) {
    Held h={};
    Leaf l=openLeaf(list,id);
    // The wind never carries one further than a metre, so those long gone need no more sums.
    float2 lean;
    float3 still=grown(l.anchor+at.origin.xyz,at.grow.x,f,lean);
    // The next tree is drawn as if it stood a little further off, see Renderer.swift.
    float shift=float(at.part.z)*.01f;
    if(l.slot>0 && length(f.eyeTime.xyz-still)+shift>leaves0(l.slot)+1.f)return h;
    // The blade turns with the trunk its twig grows from.
    if(at.grow.x>0)l.turn=turnedBy(leaning(lean),l.turn);
    float4 weight=weights[id];
    float3 foot=still+bendOak(weight,f.breeze);
    const bool birch=at.part.y>>4==2;
    if(birch)foot+=birchHang(weight,l.age,f);
    float3 toEye=f.eyeTime.xyz-foot;
    float far=length(toEye), rank=far+shift;
    float autumn=turning(at.tone.w,l.own,l.chance);
    if(l.cell<48 && at.dress.x<1.f) {
        float left=leafThere(l,at.dress,birch);
        if(left<=0.f)return h;
        l.length*=left;
        l.age*=1.f-.92f*at.dress.z;
        autumn=max(autumn,smoothstep(.55f,.95f,at.dress.w)*(1.f-at.dress.z)*(.75f+.25f*l.own));
    }
    float stays=leafStays(l.slot,rank);
    if(stays<=0.f)return h;
    // One right at the lens would fill the picture. It draws back to its stalk while the eye goes by.
    if(far<.34f)l.length*=smoothstep(.10f,.34f,far);
    if(l.cell<48)l.length*=stays*leafGain(rank)*(birch ? 1.f+.50f*smoothstep(4.f,13.f,far) : 1.f);
    h.l=l;h.weight=weight;h.still=still;h.foot=foot;h.toEye=toEye;h.far=far;h.rank=rank;h.autumn=autumn;h.there=true;h.birch=birch;
    return h;
}
// `stage` is 0 for a strip cut to the outline, 1 for tip and stalk with the fold between them, 2 for a flat card.
// `shade` is what the wood round about leaves of the sun.
inline Blade unfold(int stage,uint corner,Held h,float shade,device const Vertex* list,constant Frame& f,constant Place& at) {
    Blade o={};
    o.clip=float4(0,0,-1,1);
    Leaf l=h.l;
    float4 weight=h.weight;
    float3 foot=h.foot, toEye=h.toEye, p, n, side;
    float far=h.far, rank=h.rank, autumn=h.autumn;
    const bool birch=h.birch;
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
                // Buds swell in spring.
                float full=1.f+.9f*at.dress.y;
                t=1.f+(row==0 ? .0085f*full : row==1 ? .0035f*full : -.0015f)/l.length;
                wide=row==0 ? .15f : row==1 ? 2.1f*full : 1.25f;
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
        // The lower end of a hanging twig swings further than its upper one.
        if(birch)p+=birchHang(weight,mix(l.age,l.twist*.5f+.5f,line),f)-birchHang(weight,l.age,f);
        // It is thinner than a pixel long before its leaves have gone, and fades within that.
        float going=l.slot==0 ? 1.f : 1.f-smoothstep(leaves0(l.slot)-7.f,leaves0(l.slot),rank);
        o.kind=half4(2,l.age,l.own,half(half0/drawn*going));
        o.crease=half2(half(x),half(bud && t>.96f ? 1 : 0));
        o.uv=float2(line,l.ripple>.9f ? 1.f : 0.f);
    } else {
        device const float4* shape=reinterpret_cast<device const float4*>(list)+l.cell*6;
        float4 head=shape[0];
        float foot0=shape[5].y, u, v, rib;
        float fine=stage==0 ? leafFine(rank) : 0.f, folded=stage<2 ? leafFolded(rank,l.chance) : 0.f;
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
        float loose=stage==0 ? 1.f : 1.f-smoothstep(5.5f,10.f,rank);
        Bent b=bent(l,head,foot0,u,v,rib,u<rib ? rib-head.z : head.w-rib,fine,folded,foot,weight,f,loose);
        p=b.p;n=b.n;side=b.side;
        o.uv=(float2(l.cell%8,l.cell/8)+float2(u,v))/float2(8,6);
        // The light keeps the crease where the blade has gone flat, so nothing changes in it.
        o.crease=half2(half(b.lever*100.f),half(l.fold));
        o.kind=half4(l.cell>=24 ? 1 : 0,l.age,l.own,autumn);
    }
    o.world=p;
    o.air=half4(airAt(p,f));
    o.normal=half3(n);
    o.across=half3(side);
    // Further off the leaves draw together: the eye sees the crown and no longer each blade.
    float calm=smoothstep(3.f,20.f,far);
    float lit=mix(saturate(l.sun*(.6f+.8f*fract(l.chance*5.3f+l.own*2.9f))),.22f+.6f*l.sun,.5f*calm);
    if(l.cell<48)o.kind.y=half(mix(birch ? .35f+.3f*l.own : l.age,.62f,.5f*calm));
    o.light=half4(half(lit*shade),half(mix(.17f+.83f*l.sky*sqrt(l.sky),.2f+.5f*l.sky,.6f*calm)),half(l.chance),half(fract(l.chance*7.9f+l.own)));
    float3 delta=p-f.eyeTime.xyz;
    o.clip=seen(onView(delta,f),dot(delta,f.look.xyz),f);
    return o;
}
#define LEAF_VERTEX(NAME,STAGE,CORNERS) \
vertex Blade NAME(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
                  device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],uint i [[vertex_id]]) { \
    Held h=held(i/CORNERS,v,f,at,weights); \
    if(!h.there){Blade o={};o.clip=float4(0,0,-1,1);return o;} \
    return unfold(STAGE,i%CORNERS,h,farShade(inCrown(h.still,at),f,sky),v,f,at); \
}
LEAF_VERTEX(leafNearVertex,0,16)
LEAF_VERTEX(leafMiddleVertex,1,6)
LEAF_VERTEX(leafFarVertex,2,4)
#undef LEAF_VERTEX

// The same in clusters. Close by, a leaf is at most three rows of the strip in the picture and further off a card.
constant uint leafCorners[3]={15,6,4}, leafFaces[3]={16,4,2}, leafPack[3]={12,32,48};
constant uchar3 leafStrip[16]={uchar3(0,1,3),uchar3(3,1,4),uchar3(1,2,4),uchar3(4,2,5),uchar3(3,4,6),uchar3(6,4,7),uchar3(4,5,7),uchar3(7,5,8),
    uchar3(6,7,9),uchar3(9,7,10),uchar3(7,8,10),uchar3(10,8,11),uchar3(9,10,12),uchar3(12,10,13),uchar3(10,11,13),uchar3(13,11,14)};
constant uchar3 leafCard[2]={uchar3(0,1,2),uchar3(2,1,3)};
[[object,max_total_threadgroups_per_mesh_grid(8)]]
void leafObject(object_data Sorted& out [[payload]],mesh_grid_properties grid,device const Vertex* v [[buffer(0)]],
                constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const float4* weights [[buffer(4)]],
                device const uint2* tasks [[buffer(5)]],uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]] COUNTED) {
    const Task task(tasks[group]);
    constant Place& at=places[task.place];
    threadgroup Marks marks;
    clear(marks,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint id=task.first+lane, kind=3;
    if(lane<task.many) {
        Held h=held(id,v,f,at,weights);
        // The furthest that a corner can lie from the end of the stalk, with the bow, the wind and the least width of a shoot.
        float reach=h.l.length*1.15f+.03f+.0003f*h.far;
        if(h.there && inPicture(h.foot,reach,f) && !behindPost(h.foot,reach,postOf(at),f))kind=h.rank<2.9f ? 0 : h.rank<10.f ? 1 : 2;
    }
    if(kind<3)mark(marks,kind,lane);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(kind<3)out.list[placeOf(marks,kind,lane)]=uchar(lane);
    if(lane==0) {
        uint all=0;
        out.first=task.first;out.place=ushort(task.place);
        for(uint k=0;k<3;k++){uint n=howMany(marks,k);out.count[k]=uchar(n);all+=(n+leafPack[k]-1)/leafPack[k];count_triangles(n*leafFaces[k]);}
        grid.set_threadgroups_per_grid(uint3(all,1,1));
    }
}
using LeafMesh=metal::mesh<Blade,void,192,192,topology::triangle>;
[[mesh]] void leafMesh(LeafMesh out,object_data const Sorted& in [[payload]],device const Vertex* v [[buffer(0)]],
                       constant Frame& f [[buffer(1)]],constant Place* places [[buffer(2)]],device const float4* weights [[buffer(4)]],
                       texture2d<float> sky [[texture(3)]],uint group [[threadgroup_position_in_grid]],uint lane [[thread_index_in_threadgroup]]) {
    constant Place& at=places[in.place];
    uint stage=0, from=0;
    for(;stage<2;stage++) {
        uint n=in.count[stage], packs=(n+leafPack[stage]-1)/leafPack[stage];
        if(group<packs)break;
        group-=packs;from+=n;
    }
    uint first=group*leafPack[stage], count=min(leafPack[stage],in.count[stage]-first), corners=leafCorners[stage], faces=leafFaces[stage];
    if(lane==0)out.set_primitive_count(count*faces);
    if(lane>=count)return;
    uint base=lane*corners;
    Held h=held(in.first+in.list[from+first+lane],v,f,at,weights);
    float shade=farShade(inCrown(h.still,at),f,sky);
    for(uint k=0;k<corners;k++)out.set_vertex(base+k,unfold(int(stage),k,h,shade,v,f,at));
    for(uint k=0;k<faces;k++) {
        uchar3 t=stage==2 ? leafCard[k] : leafStrip[k];
        uint i=(lane*faces+k)*3;
        for(uint c=0;c<3;c++)out.set_index(i+c,uchar(base+t[c]));
    }
}

// The leaf as the sun sees it: 18 lines across, each from rim to rim. What hangs further up the light than
// this is in the layers of Dapple.h, so it stays out.
vertex float4 leafShadowVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                               device const float4* weights [[buffer(4)]],uint i [[vertex_id]]) {
    const uint id=i/36, corner=i%36, row=corner/2;
    Leaf l=openLeaf(v,id);
    float4 weight=weights[id];
    float2 lean;
    float3 foot=grown(l.anchor+at.origin.xyz,at.grow.x,f,lean)+bendOak(weight,f.breeze);
    if(at.part.y>>4==2)foot+=birchHang(weight,l.age,f);
    float far=length(f.eyeTime.xyz-foot), shown=throws(far);
    if(l.cell<48)l.length*=leafThere(l,at.dress,at.part.y>>4==2);
    if(l.length<.004f)return float4(0,0,-1,1);
    float3 L=f.light.xyz;
    float3 middle=l.anchor+turned(l.turn,float3(0,l.length*.5f,0));
    if(shown<=0.f || alongLight(middle.xz,f)>=veilFrom[1])return float4(0,0,-1,1);
    if(at.grow.x>0)l.turn=turnedBy(leaning(lean),l.turn);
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
        p=bent(l,head,shape[5].y,u,mix(head.x,head.y,t),rib,u<rib ? rib-head.z : head.w-rib,leafFine(far),1.f,foot,weight,f).p;
        p=foot+(p-foot)*shown;
    }
    return float4(shadowNdc(p,f),1);
}

inline half4 bladePixel(bool close,Blade i,constant Frame& f,constant Place& at,texture2d<float> scan,
                        texture2d<float> relief,depth2d<float> shadows) {
    bool shoot=i.kind.x>1.5h;
    float4 colour=float4(.05f,.045f,.03f,1), r=0;
    float cover=1, near=close ? leafClose(length(f.eyeTime.xyz-i.world)) : 0.f;
    // Holes and spots are a few millimetres wide, so they come last.
    float worn=saturate(1.6f*near-.6f);
    if(!shoot) {
        colour=scan.sample(leafSampler,i.uv,bias(.3f*near-.6f));
        // Smaller pictures of a leaf are softer. Move the cut so that it keeps its area.
        if(worn>0.f && i.kind.z>.78h) {
            // One in five has been eaten through.
            float2 at=fract(i.uv*float2(8,6))*float2(.75f,1.f);
            float own=i.kind.z;
            for(int k=0;k<3;k++) {
                float3 h=fract(own*float3(57.1f,91.7f,23.3f)*(float(k)+1.7f));
                float2 q=at-(.27f+.42f*h.xy)*float2(.75f,1.f);
                float wide=.012f+.030f*h.z*h.z, r=length(q)*(1.f+.22f*sin(3.f*atan2(q.y,q.x)+h.x*9.f)+.1f*sin(7.f*atan2(q.y,q.x)));
                colour.a=min(colour.a,saturate((r-wide*worn+.02f*(1.f-worn))*60.f+.5f));
            }
        }
        float softness=saturate(scan.calculate_clamped_lod(leafSampler,i.uv)*.2f);
        float cut=mix(.5f,.36f,softness);
        if(f.feedback.w<0)cover=saturate((colour.a-cut)/max(.8f*length(float2(dfdx(colour.a),dfdy(colour.a)))*1.25f,.02f)+.5f);
        else if(colour.a<cut)discard_fragment();
        // Looked up before anything returns, for its size on the screen comes from the pixels beside it.
        r=relief.sample(leafSampler,i.uv);
        // Nothing is left of these pixels, so they need no light. They are the corners of the cards round about a leaf.
        if(f.feedback.w<0 && cover<=0.f)return half4(0);
    } else if(f.feedback.w>=0 && i.kind.w<.55h)discard_fragment();
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    float3 p=i.world, d=f.eyeTime.xyz-p;
    float there=at.origin.w;
    if(f.look.w>0.f && dot(d,d)>2.2f)there=min(there,stageThere(f));
    there=grained(i.clip.xy,there,f);
    if(there<=0.f)discard_fragment();
    cover*=there;
    if(p.y<f.eyeTime.y-f.floor.x)discard_fragment();
    float3 V=normalize(d), N=normalize(float3(i.normal)), T=normalize(float3(i.across)), c;
    float lit=i.light.x, open=i.light.y, wet=f.weather.y;
    if(shoot) {
        float x=i.crease.x;
        N=normalize(N*sqrt(max(.02f,1.f-x*x))+T*x);
        float3 base=mix(mix(float3(.105f,.105f,.045f),float3(.12f,.088f,.058f),float(i.kind.z)),float3(.17f,.085f,.040f),float(i.crease.y));
        if(at.part.y>>4==2)base=birchTwig(i.kind.z,float2(i.uv.x,x),i.uv.y);
        // Rime on all sides, and snow along the top.
        base=mix(base,float3(.60f,.65f,.69f),f.bark.z*(1.f-.8f*f.bark.w)*(.30f+.25f*N.y));
        base=mix(base,float3(.78f,.82f,.86f),f.bark.y*smoothstep(.05f,.55f,N.y));
        lit*=visibility(p+N*.002f,f,shadows);
        c=base*(mix(f.ground.rgb,f.skylight.rgb,saturate(.5f+.5f*N.y))*open+f.sun.rgb*(lit*saturate(dot(N,f.light.xyz))));
        return half4(half3(finishLight(leafAir(c,i.air,f),f.ground.w)),f.feedback.w<0 ? half(there)*i.kind.w : 1.h);
    }
    float lever=i.crease.x*.01f;
    // The two halves meet in a rounded gutter, a millimetre wide.
    N=normalize(N-T*(i.crease.y*lever/(abs(lever)+.0007f)));
    float2 bump=r.xy*2.f-1.f;
    N=normalize(N+(T*bump.x+cross(N,T)*bump.y)*(.8f+.8f*near));
    if(near>0.f) {
        float plain=lit;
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
        // Where it hardly counts yet, one look at the map will do.
        float3 from=p+(dot(N,f.light.xyz)<0 ? -N : N)*.0013f+f.light.xyz*.002f;
        lit*=near>.6f ? visibility(from,f,shadows) : glimpse(from,f,shadows);
        // Deep in the gutter less of the sky is seen.
        open*=1.f-.3f*near*r.z*(dot(N,V)>0 ? 1.f : .3f);
        lit=mix(plain,lit,near);
    }
    Tissue t=at.part.y>>4>=3 && i.kind.x<.5h ? cherryTissue(colour.rgb,r.z,r.w,i.kind.z,i.kind.w,at.part.y>>4==4)
        : at.part.y>>4==2 && i.kind.x<.5h ? birchTissue(colour.rgb,r.z,r.w,i.kind.z,i.kind.w,fract(i.uv*float2(8,6)))
        : tissue(colour.rgb,r.z,r.w,i.kind.x>.5h,i.kind.y,i.kind.z,i.kind.w,fract(i.uv*float2(8,6)),worn);
    // Each tree has a green of its own, out of the number that its bark colour is.
    if(i.kind.x<.5h) {
        float tree=fract(dot(at.tone.xyz,float3(37.1f,91.7f,53.3f)))-.5f, still=1.f-smoothstep(.1f,.4f,float(i.kind.w));
        float3 tint=1.f+still*tree*float3(.34f,.06f,-.30f);
        t.top*=tint;t.under*=tint;t.through*=tint;
        // The first leaves of an oak are bronze, and light green soon after.
        float young=at.dress.z*(1.f-smoothstep(.25f,.95f,at.dress.x+.35f*float(i.kind.z)));
        if(young>0.f) {
            float3 bronze=mix(float3(1.45f,.86f,.80f),float3(1.12f,1.03f,.8f),float(i.kind.z));
            t.top*=mix(float3(1),bronze,young);t.through*=mix(float3(1),bronze,young);t.under*=mix(float3(1),bronze,.7f*young);
        }
    }
    if(i.kind.x>.5h || i.kind.w>.3h) {
        float rime=f.bark.z*(1.f-.8f*f.bark.w)*(1.f-smoothstep(.02f,.30f,r.w))*.6f;
        t.top=mix(t.top,float3(.55f,.60f,.64f),rime);t.under=mix(t.under,float3(.50f,.55f,.59f),rime);
    }
    c=leafLit(t,N,V,lit,open,wet,f);
    if(f.flame.w>0.f)c+=fireLeaf(p,N,t.top,t.through,f);
    return half4(half3(finishLight(leafAir(c,i.air,f),f.ground.w)),half(cover));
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
    float z=dot(d,f.look.xyz), far=length(d), radius=length(homeward(p,f).xz);
    // On the start screen one would hang there as sharp as a print before a wood that is out of focus.
    if(z<.15f || stageThere(f)<=0.f)return o;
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
    if(f.skylight.w>0.f)c=moonlit(c,.72f,f);
    c=mix(c,airColour(-V,i.tone.a,f),airShare(i.tone.a,9.f));
    return half4(half3(finishLight(c,f.ground.w)),1);
}
