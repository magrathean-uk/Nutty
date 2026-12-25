// Spring: blossom on a cherry before its leaves, and the flowers of the floor, which have their weeks while the crowns
// are still open. Winter.swift draws them.
#pragma once
#include "Common.h"

// MARK: Blossom

struct Bloom {
    float4 clip [[position]];
    float2 at;
    half3 sun, sky, through;
    half4 air;
    half2 look [[flat]];
};
constant uint bloomsEach=36;
// How far the blossom is out. It comes with the buds and falls as the leaves unfold.
inline float blossoming(float4 dress) {return smoothstep(.20f,.65f,dress.y)*(1.f-smoothstep(.45f,.95f,dress.x))*step(.001f,dress.z);}
vertex Bloom bloomVertex(device const TwigCard* cards [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                         device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],uint v [[vertex_id]],uint i [[instance_id]]) {
    Bloom o={};
    o.clip=float4(0,0,-1,1);
    uint n=at.part.w+i/bloomsEach, k=i%bloomsEach;
    TwigCard card=cards[n];
    float4 look=unpack_unorm4x8_to_float(card.look), h=chance(n*37u+k,71), g=chance(n*37u+k,72);
    float4 weight=weights[n];
    float2 lean;
    float3 still=float3(card.root)+at.origin.xyz, on=grown(still,at.grow.x,f,lean), root=on+bendOak(weight,f.breeze);
    float far=length(root-f.eyeTime.xyz), out=blossoming(at.dress);
    // Each opens in its own time. Far off a third of them stands for all.
    float open=smoothstep(.7f*h.w,.7f*h.w+.3f,out);
    if(k>=12u)open*=1.f-smoothstep(7.f,13.f,far);
    open*=smoothstep(.5f,1.2f,far);
    if(open<=0.f || f.look.w>0.f)return o;
    // In bunches along the shoot, on short stalks all round it.
    uint bunch=k/4u;
    float4 b=chance(n*37u+bunch,73);
    float3 A=leant(lean,card.axis), aside=normalize(cross(A,float3(.31f,.2f,.93f))), over=cross(A,aside);
    float turn=b.x*6.2831853f, reach=.10f+.85f*b.y;
    float fork=(b.z-.3f)*.50f*(1.f-.5f*reach)*card.size;
    float3 seat=A*(reach*card.size)+(aside*cos(turn)+over*sin(turn))*max(0.f,fork);
    float a=h.x*6.2831853f, up=h.y*2.f-1.f, s=sqrt(1.f-up*up);
    float3 way=float3(cos(a)*s,up,sin(a)*s);
    float3 p=root+seat+way*(.030f+.012f*h.z);
    float3 V=normalize(f.eyeTime.xyz-p), N=normalize(way+float3(0,.25f,0));
    N=normalize(N*(dot(N,V)<0.f ? -1.f : 1.f)+V*.35f);
    float3 X=normalize(cross(N,float3(.2f,.9f,.3f))), Y=cross(N,X);
    float2 q=float2(v&1,v>>1)*2.f-1.f, spun0=float2(q.x*cos(a)-q.y*sin(a),q.x*sin(a)+q.y*cos(a));
    float size=.0155f*(.85f+.3f*g.x)*mix(.35f,1.f,open)*(k<12u ? 1.f+.7f*smoothstep(7.f,13.f,far) : 1.f);
    p+=(X*spun0.x+Y*spun0.y)*size;
    float3 own=inCrown(p-(on-still),at), L=f.light.xyz;
    float lit=crownBroad(own,f,sky)*mix(.4f,1.f,look.z), NoL=dot(way,L), back=pow(saturate(-dot(V,L)),3.f);
    float3 petal=mix(float3(.70f,.66f,.64f),float3(.72f,.60f,.60f),g.y*g.y);
    o.sun=half3(petal*f.sun.xyz*(lit*(.55f*abs(NoL)+.10f+.35f*back)));
    o.sky=half3(petal*(mix(f.ground.xyz,f.skylight.xyz,saturate(.6f+.4f*way.y))*(.62f+.38f*g.z)+lowSun(way,f)));
    o.air=half4(airAt(p,f));
    o.at=q;
    o.look=half2(half(open),half(g.w));
    float3 d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
fragment half4 bloomPixel(Bloom i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    // Five petals, each notched at its rim, about a green cup with a wreath of stamens.
    float r=length(i.at), a=atan2(i.at.y,i.at.x)+float(i.look.y)*6.28f, p=abs(fract(a*.79577472f)-.5f)*2.f;
    float rim=.62f+.36f*sqrt(saturate(1.f-p*p))-.10f*smoothstep(.16f,0.f,p), soft0=max(fwidth(r),.03f);
    float cover=1.f-smoothstep(rim-soft0,rim+soft0,r);
    if(cover<=.01f)discard_fragment();
    float seam=smoothstep(.80f,1.f,p)*smoothstep(.15f,.5f,r), spokes=smoothstep(.5f,.9f,sin(a*11.f+3.f*r))*smoothstep(.34f,.24f,abs(r-.22f)*2.5f);
    float3 c=float3(i.sun+i.sky)*(.80f+.24f*smoothstep(.1f,.8f,r))*(1.f-.28f*seam);
    c=mix(c,c*float3(.80f,.62f,.22f),.75f*spokes);
    c=mix(c,c*float3(.55f,.62f,.22f),1.f-smoothstep(.08f,.17f,r));
    if(f.skylight.w>0.f)c=moonlit(c,.6f,f);
    c=c*float(i.air.w)+float3(i.air.rgb);
    return half4(half3(finishLight(c,f.ground.w)),half(cover*min(1.f,float(i.look.x)*2.f)));
}

// MARK: On the floor

// `leaf` is across and along a frond, and 1 for a fern.
struct Flower { float4 clip [[position]]; half3 colour; half cover; half3 leaf; };
// Tufts stand in the cells of a grid that belongs to the wood, one plant to a cell. Each has twelve parts of four rows.
constant uint bedSide=44, plantParts=12;
constant float bedCell=.27f;
// `at.origin` is how far the wood lies from this frame, and `spin.x` how far spring is.
vertex Flower flowerVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],texture2d<float> noise [[texture(9)]],
                           uint v [[vertex_id]],uint i [[instance_id]]) {
    Flower o={};
    o.clip=float4(0,0,-1,1);
    uint n=i/plantParts, part=i%plantParts, row=v>>1;
    float hand=v&1 ? 1.f : -1.f, t=float(row)/3.f;
    // The bed lies where the eye looks down to the floor, further out the higher it is.
    float2 ahead0=f.look.xz/max(.2f,length(f.look.xz))*(2.f+1.35f*f.floor.x), heart=f.eyeTime.xz+at.origin.xz+ahead0;
    float2 middle=floor(heart/bedCell);
    int2 cell=int2(middle)+int2(n%bedSide,n/bedSide)-int(bedSide/2);
    uint number=uint(cell.x*73856093)^uint(cell.y*19349663);
    float4 h=chance(number,81), k=chance(number,82), g=chance(number*13u+part,83);
    float2 where=(float2(cell)+.1f+.8f*h.xy)*bedCell;
    // The same two beds as in floorLook: sheets of bluebells, and anemones in the light between them.
    float sheet=noise.sample(soft,where*.031f+.11f,level(0)).r, tuft=noise.sample(soft,where*.37f+.7f,level(0)).r;
    bool bell=sheet>.50f;
    float stands=bell ? smoothstep(.50f,.56f,sheet)*smoothstep(.30f,.48f,tuft+.3f*(h.z-.5f)) : smoothstep(.505f,.44f,sheet)*smoothstep(.42f,.55f,tuft+.35f*(h.z-.5f));
    // A young fern here and there, mostly where few flowers stand.
    bool fern=k.x<.035f+.05f*smoothstep(.40f,.25f,tuft);
    if(fern)stands=1.f;
    float3 foot=float3(where.x-at.origin.x,f.eyeTime.y-f.floor.x-.01f,where.y-at.origin.z);
    float trunk=length(foot.xz);
    float2 off=abs(where-heart)/(bedCell*float(bedSide/2-1));
    float grow0=at.spin.x*stands*smoothstep(.62f,.95f,trunk)*(1.f-smoothstep(.75f,.98f,max(off.x,off.y)))*(1.f-smoothstep(12.f,20.f,f.floor.x));
    if(grow0<.08f)return o;
    float4 mid=float4(onView(foot-f.eyeTime.xyz,f),dot(foot-f.eyeTime.xyz,f.look.xyz),0);
    if(mid.z<.1f || abs(mid.x)>f.rightX.w*1.1f+.3f/mid.z || abs(mid.y)>f.upY.w*1.1f+.4f/mid.z)return o;
    float size=grow0*(.75f+.5f*h.w), a=h.z*6.2831853f, sway=.012f*sin(f.breeze.x*1.7f+where.x*2.1f+where.y)+.02f*gustAt(f.breeze.x/1.13f,foot);
    float3 lean=float3(cos(a),0,sin(a)), p, way, base, N=float3(0,1,0);
    float wide, thin=0.f;
    if(fern) {
        // Fronds in a funnel. Each comes up as a crook and lays itself out from the foot on.
        float b=a+float(part)*2.39996f+.5f*(g.x-.5f), long0=(.30f+.16f*g.y)*size, curl=mix(3.4f,.55f,smoothstep(.15f,.95f,at.spin.x*(.8f+.4f*g.z)));
        float3 out=float3(cos(b),0,sin(b));
        float turn=.22f+.75f*t+curl*t*t*t, mid0=.22f+.38f*t+curl*t*t*t*.25f;
        p=(out*sin(mid0)+float3(0,cos(mid0),0))*(long0*t);
        way=out*sin(turn)+float3(0,cos(turn),0);
        wide=size*(row==0 ? .010f : row==1 ? .034f : row==2 ? .030f : .003f);
        base=mix(float3(.065f,.110f,.018f),float3(.150f,.225f,.034f),t)*(.8f+.4f*g.w);thin=.9f;
        N=normalize(out*cos(turn)*-1.f+float3(0,sin(turn),0)+float3(0,.3f,0));
        o.leaf=half3(half(hand),half(t),1.h);
    } else if(bell) {
        float tall=.26f*size;
        if(part<5u) {
            // Straps that rise from the foot and fall over.
            float b=a+float(part)*1.2566f+.6f*(g.x-.5f), long0=(.20f+.10f*g.y)*size;
            float3 out=float3(cos(b),0,sin(b));
            p=out*(long0*(.25f*t+.62f*t*t))+float3(0,long0*(1.05f*t-.72f*t*t),0);
            way=normalize(out*(.25f+1.24f*t)+float3(0,1.05f-1.44f*t,0));
            wide=.0062f*size*(1.f-.92f*t*t);
            base=mix(float3(.030f,.070f,.016f),float3(.060f,.120f,.026f),t)*(.8f+.4f*g.z);thin=.8f;
            N=normalize(cross(way,float3(-out.z,0,out.x)));N*=N.y<0.f ? -1.f : 1.f;
        } else {
            // The stalk nods to one side, and the bells hang from the nod.
            float s=part==5u ? t : .50f+.50f*float(part-5u)/6.f;
            p=float3(0,tall*(s-.16f*s*s*s*s),0)+lean*(tall*.34f*s*s*s);
            way=normalize(float3(0,1.f-.64f*s*s*s,0)+lean*(1.02f*s*s));
            wide=.0016f*size;base=float3(.055f,.070f,.060f);
            if(part>5u) {
                float drop=.019f*size;
                p+=lean*(.006f*size)+float3(0,-drop*t,0)+float3(-lean.z,0,lean.x)*(.007f*size*(g.x-.5f)*(1.f+t));
                way=float3(0,-1,0);
                wide=size*(row==0 ? .0022f : row==1 ? .0048f : row==2 ? .0045f : .0068f);
                base=mix(float3(.105f,.100f,.42f),float3(.165f,.130f,.50f),g.y)*mix(.8f,1.15f,t);thin=.6f;
                N=normalize(lean+float3(0,.4f,0));
            }
        }
    } else {
        float tall=.13f*size;
        if(part<4u) {
            float b=a+float(part)*1.5708f+.5f*(g.x-.5f), long0=.050f*size;
            float3 out=float3(cos(b),0,sin(b));
            p=float3(0,tall*.55f,0)+out*(long0*t)+float3(0,long0*(.25f*t-.45f*t*t),0);
            way=out;wide=size*(row==0 ? .002f : row==1 ? .013f : row==2 ? .015f : .003f);
            base=float3(.040f,.085f,.022f)*(.8f+.4f*g.z);thin=.8f;
        } else if(part==4u) {
            p=float3(0,tall*t,0)+lean*(.012f*size*t*t);way=float3(0,1,0);wide=.0012f*size;base=float3(.085f,.060f,.035f);
        } else {
            // Seven petals that open flat in the sun.
            float b=a+float(part-5u)*.8976f, long0=.0185f*size, rise=mix(1.1f,.25f,f.sun.w);
            float3 out=float3(cos(b),0,sin(b));
            way=normalize(out+float3(0,rise,0));
            p=float3(0,tall,0)+lean*(.012f*size)+way*(long0*t);
            wide=size*(row==0 ? .0012f : row==1 ? .0062f : row==2 ? .0070f : .0022f);
            base=mix(float3(.62f,.60f,.30f),float3(.70f,.70f,.70f),smoothstep(0.f,.25f,t));thin=.5f;
            N=normalize(float3(0,1,0)-out*rise*.6f);
        }
    }
    p+=bearing*(sway*p.y/.2f);
    p+=foot;
    float3 V=normalize(f.eyeTime.xyz-p), side=cross(way,V);
    side/=max(length(side),.25f);
    float range=length(f.eyeTime.xyz-p), least=.00026f*range, drawn=max(wide,least);
    p+=side*(hand*drawn);
    float2 wander=float2(p.x+at.origin.x,p.z+at.origin.z);
    float patch=smoothstep(.46f,.64f,noise.sample(soft,wander*.0117f+.77f,level(0)).r*.5f+noise.sample(soft,wander*.043f+.31f,level(0)).r*.5f);
    float3 L=f.light.xyz;
    float NoL=dot(N,L);
    // Between the leaves it is dark down by the foot.
    float open=.45f+.55f*smoothstep(0.f,.12f,p.y-foot.y);
    float3 c=base*(f.sun.xyz*(patch*open*(NoL>0.f ? NoL : -NoL*thin)*.8f+.02f)+mix(f.ground.xyz,f.skylight.xyz,.75f)*open*.85f+lowSun(N,f)*open);
    if(f.skylight.w>0.f)c=moonlit(c,.6f,f);
    float4 air=airAt(p,f);
    o.colour=half3(finishLight(c*air.w+air.rgb,f.ground.w));
    o.cover=half(saturate(wide/drawn));
    float3 d=p-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    return o;
}
fragment half4 flowerPixel(Flower i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    if(i.leaf.z>.5h) {
        // The leaflets stand off the rib like the teeth of a comb. Where they get too fine they are a thin green veil.
        float x=abs(float(i.leaf.x)), y=float(i.leaf.y)*17.f-.9f*x, tooth=abs(fract(y)-.5f)*2.f, fine=smoothstep(.25f,.7f,fwidth(y));
        if(x>.07f && tooth>mix(.95f-.55f*x,1.1f,fine))discard_fragment();
    }
    return half4(i.colour,f.feedback.w<0.f ? i.cover : 1.h);
}
