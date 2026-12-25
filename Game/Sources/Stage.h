// What stands behind the animal on the start screen: the real wood, seen by a long lens that is wide open.
//
// The lens looks at an animal half a metre away. All that is further off than a few metres is then out of focus by
// nearly the same amount, so its picture is the sharp one with every point spread over one round disc. Stage.swift has
// the wood drawn at small size in true light, and here it is spread. The sum of light along each row is worked out
// first. A disc is a pile of level strips, and the light in a strip is the difference of two such sums. So the disc is
// exact, with an even face and a clean rim, whatever its size, and there is no noise in it.
#pragma once
#include "Common.h"

// How far off the animal sits, and how wide the lens is open, in metres. Stage.swift hands over the glide.
constant float stageFocus=.47f, stageOpen=.0180f;
// The bark is shown as by a lens less wide, or half of it would be lost.
constant float stageBarkOpen=.0110f;
// So far below the lower forepaw the hind paws hold on.
constant float stageHind=.112f;
// Wood nearer than this belongs to the animal's own tree and is no part of what lies behind.
constant float stageNear=2.2f;
constant float stageGain=4.f, stageFrom=.45f;
// Half the angle of the disc of something endlessly far. As the camera leaves the lens closes.
inline float stageSpread(constant Frame& f) {return .5f*stageOpen/stageFocus*smoothstep(0.f,1.f,f.look.w);}
// The share of that for something `z` metres off.
inline float stageBlur(float z) {return saturate(1.f-stageFocus/max(z,.01f));}

// The light that falls through the leaves creeps over animal and trunk while it waits: soft patches a few centimetres
// wide, on their way across the sun by about a centimetre a second. None is left when the cloud comes.
inline float stageDrift(float3 p,constant Frame& f) {
    float share=smoothstep(.55f,.95f,f.look.w);
    if(share<=0.f)return 1.f;
    float3 A=normalize(cross(f.zenith.xyz,f.light.xyz)), B=cross(f.light.xyz,A);
    float t=f.eyeTime.w;
    float2 q=float2(dot(p,A),dot(p,B))*46.f+float2(.42f,-.17f)*t;
    float2 r=float2(q.x*.62f+q.y*.79f,q.y*.62f-q.x*.79f)*1.7f-float2(.11f,.23f)*t;
    float leaf=sin(q.x+.9f*sin(q.y*.7f+.21f*t))*sin(q.y+.8f*sin(q.x*.6f))+.6f*sin(r.x+.7f*sin(r.y))*sin(r.y);
    return mix(1.f,mix(.42f,1.28f,smoothstep(-.75f,.65f,leaf)),share);
}

// The small picture has no point as bright as a true gap in the leaves or a wet leaf in the sun, for each of its points is
// the mean of many. What is lost of that is given back to the brightest, and they are what the lens draws as discs.
inline float3 stageBright(float3 c,constant Frame& f) {
    float y=dot(c,float3(.25f,.65f,.10f));
    return min(c*(1.f+stageGain*(1.f-.9f*f.bark.y)*smoothstep(stageFrom,3.f*stageFrom,y)),60.f);
}
// Each texel holds the light of its row up to and with itself, and in w how many of them lay behind.
kernel void stageRows(uint2 to [[thread_position_in_grid]],texture2d<float> wood [[texture(0)]],constant Frame& f [[buffer(1)]],
                      texture2d<float,access::write> out [[texture(10)]]) {
    uint wide=wood.get_width();
    float4 sum=0.f;
    for(uint x=0;x<wide;x++) {
        sum+=float4(stageBright(wood.read(uint2(x,to.y)).rgb,f),1.f);
        out.write(sum,uint2(x,to.y));
    }
}
// The same out of the picture itself, while the camera glides. What is near is left out, and what lies round it fills
// its place.
kernel void stageRowsFar(uint2 to [[thread_position_in_grid]],texture2d<float> wood [[texture(0)]],texture2d<float> range [[texture(1)]],
                         constant Frame& f [[buffer(1)]],texture2d<float,access::write> out [[texture(10)]]) {
    uint wide=out.get_width();
    float2 from=float2(wood.get_width(),wood.get_height()), one=from/float2(wide,out.get_height());
    float4 sum=0.f;
    for(uint x=0;x<wide;x++) {
        float4 here=0.f;
        for(uint k=0;k<6;k++) {
            uint2 at=uint2(min((float2(x,to.y)+float2((float(k&1u)+.5f)*.5f,(float(k>>1)+.5f)/3.f))*one,from-1.f));
            if(range.read(at).r>stageNear)here+=float4(mix(wood.read(at).rgb,stageBright(wood.read(at).rgb,f),smoothstep(0.f,.8f,f.look.w)),1.f);
        }
        sum+=here/6.f;
        out.write(sum,uint2(x,to.y));
    }
}
inline float4 stageUpTo(texture2d<float> rows,float x,uint y) {
    // x counts the edges between texels, 0 the left edge of the picture.
    float i=floor(x), part=x-i;
    float4 a=i>0.f ? rows.read(uint2(uint(i)-1u,y)) : float4(0), b=i<float(rows.get_width()) ? rows.read(uint2(uint(i),y)) : a;
    return mix(a,b,part);
}
kernel void stageDisc(uint2 to [[thread_position_in_grid]],constant Frame& f [[buffer(1)]],texture2d<float> rows [[texture(0)]],
                      texture2d<half,access::write> out [[texture(10)]]) {
    float2 size=float2(rows.get_width(),rows.get_height()), at=(float2(to)+.5f)*size/float2(out.get_width(),out.get_height()), screen=at/size*2.f-1.f;
    float2 r=max(float2(.6f),stageSpread(f)*.5f*size/float2(f.rightX.w,f.upY.w));
    // Towards the corners the barrel of the lens cuts the disc to the shape of a cat's eye.
    float2 off=.46f*screen*r;
    int first=int(floor(at.y-r.y)), last=int(ceil(at.y+r.y));
    float4 sum=0.f;
    for(int y=max(0,first);y<=min(last,int(size.y)-1);y++) {
        float k=float(y)+.5f-at.y, u=k/r.y, v=(k-off.y)/r.y, a=1.f-u*u, b=1.f-v*v;
        if(a<=0.f || b<=0.f)continue;
        a=r.x*sqrt(a);
        b=r.x*sqrt(b);
        float left=clamp(at.x+max(-a,off.x-b),0.f,size.x), right=clamp(at.x+min(a,off.x+b),0.f,size.x);
        if(right<=left)continue;
        sum+=stageUpTo(rows,right,uint(y))-stageUpTo(rows,left,uint(y));
    }
    out.write(half4(half3(sum.rgb/max(sum.w,1e-3f)),half(saturate(sum.w))),to);
}
// The small picture on the large screen, by the smooth cubic of Sigg and Hadwiger (GPU Gems 2, 2005), or its texels
// would show as a net.
inline float4 stageSmooth(texture2d<float> image,float2 st) {
    constexpr sampler even(filter::linear,address::clamp_to_edge);
    float2 size=float2(image.get_width(),image.get_height()), q=st*size-.5f, i=floor(q), t=q-i, u=1.f-t;
    float2 w0=u*u*u/6.f, w1=2.f/3.f-.5f*t*t*(2.f-t), w2=2.f/3.f-.5f*u*u*(2.f-u), w3=t*t*t/6.f;
    float2 g=w0+w1, h=w2+w3, a=(i-.5f+w1/g)/size, b=(i+1.5f+w3/h)/size;
    return g.y*(g.x*image.sample(even,a,level(0))+h.x*image.sample(even,float2(b.x,a.y),level(0)))
          +h.y*(g.x*image.sample(even,float2(a.x,b.y),level(0))+h.x*image.sample(even,b,level(0)));
}
// The bark goes out of focus as it turns away from the lens and towards it. The fur does not: hairs are finer than what
// could be known of them here. What is bark follows from how far it lies from the middle of the trunk.
constexpr sampler stageNearest(filter::nearest,address::clamp_to_edge);
// It is sharp where the paws hold on, and softer above, between and below. `up` is a height on the trunk.
inline float stageRound(float z,float up,constant Frame& f) {
    float low=min(f.paw[0].y,f.paw[1].y), off=min(min(abs(up-f.paw[0].y),abs(up-f.paw[1].y)),abs(up-low+stageHind));
    return .5f*stageBarkOpen*(max(0.f,abs(1.f/stageFocus-1.f/max(z,.05f))-.13f)+.62f*smoothstep(.018f,.065f,off));
}
// The radius of the disc that bark at a place of the picture is spread over, and 0 for what is no bark.
// `seen` is its light: a thigh lies as close to the middle of the trunk as a plate that stands out, but it is russet.
inline float stageBarkAt(float2 st,float z,float3 seen,constant Frame& f) {
    if(z>stageNear)return 0.f;
    float2 at=float2(st.x*2.f-1.f,1.f-st.y*2.f);
    float3 p=f.eyeTime.xyz+(f.look.xyz+at.x*f.rightX.xyz*f.rightX.w+at.y*f.upY.xyz*f.upY.w)*z;
    p=homeward(p,f);
    float over=length(p.xz)-f.feedback.y;
    if(over>.055f)return 0.f;
    // The body leans there, a hand's breadth long, whatever colour its belly has.
    float2 out=float2(sin(f.feedback.x),cos(f.feedback.x));
    float up=p.y-min(f.paw[0].y,f.paw[1].y)+.064f;
    float body=length(float3(dot(p.xz,out)-f.feedback.y-.062f,up-clamp(up,-.065f,.085f),dot(p.xz,float2(out.y,-out.x))));
    if(body<.045f)return 0.f;
    float3 white=f.sun.rgb*.2f+f.skylight.rgb;
    float russet=seen.r*white.g/max(1e-4f,seen.g*white.r);
    return smoothstep(.055f,.040f,over)*smoothstep(.045f,.052f,body)*(1.f-smoothstep(-.012f,.002f,over)*smoothstep(1.45f,1.75f,russet))*stageRound(z,p.y,f);
}
inline float3 stageBark(float3 c,float2 at,float z,float2 pixel,texture2d<float> image,texture2d<float> range,texture2d<float> wood,constant Frame& f) {
    // It comes into focus as the camera leaves, not at once.
    float share=smoothstep(.62f,.93f,f.look.w);
    if(share<=0.f)return c;
    constexpr sampler even(filter::linear,address::clamp_to_edge);
    float2 one=.5f/float2(f.rightX.w,f.upY.w);
    float size=float(image.get_height())*2.f*one.y, r=0.f;
    if(z>stageNear) {
        // The soft rim of the trunk lies over what is behind it, spread as far as the bark next to here is.
        // The trunk is solid: where the furthest look finds none of it, the nearer ones need not be made.
        if(range.sample(stageNearest,at-float2(.0059f*one.x,0.f)).r>stageNear)return c;
        for(int k=0;k<4 && r<=0.f;k++) {
            float2 st=at-float2((.0008f+.0017f*float(k))*one.x,0.f);
            float z0=range.sample(stageNearest,st).r;
            if(z0<=stageNear)r=max(1e-6f,stageBarkAt(st,z0,image.sample(even,st).rgb,f));
        }
    } else r=stageBarkAt(at,z,image.sample(even,at).rgb,f);
    r*=share;
    if(r*size<1.f)return c;
    float turn=6.2831853f*fract(52.9829189f*fract(dot(pixel,float2(.06711056f,.00583715f))));
    float4 sum=0.f;
    // A small disc is full with fewer.
    int looks=clamp(int(1.6f*r*size)+4,6,12);
    for(int k=0;k<looks;k++) {
        float s=r*sqrt((float(k)+.5f)/float(looks)), a=2.3999632f*float(k)+turn;
        float2 st=at+s*float2(cos(a),sin(a))*one;
        float3 here=image.sample(even,st).rgb;
        float z0=range.sample(stageNearest,st).r, own=share*stageBarkAt(st,z0,here,f);
        // While the camera moves the picture still has that wood sharp.
        if(z0>stageNear && stageThere(f)>0.f)here=wood.sample(even,st).rgb;
        // What is sharper than its distance from here does not reach so far.
        // The wood behind is soft already and comes in between.
        float w=z0>stageNear ? 1.f : smoothstep(.6f*s,1.1f*s,own);
        sum+=w*float4(here,1.f);
    }
    if(sum.w<=0.f)return c;
    return mix(c,sum.rgb/sum.w,smoothstep(1.f,2.3f,r*size)*smoothstep(0.f,2.f,sum.w));
}
// An oak leaf that hangs at `at` along `way`, `L` long: how much of a place it covers when it is spread over a disc
// of radius `b`. All in metres, in a level that faces the lens.
inline float stageLeaf(float2 q,float2 at,float2 way,float L,float broad,float b) {
    q-=at;
    float t=dot(q,way)/L, side=abs(dot(q,float2(way.y,-way.x))+.35f*L*t*(1.f-t)*(broad-.2f)*4.f);
    if(t<-.2f || t>1.2f || side>.4f*L+b)return 0.f;
    float u=saturate(t), wide=broad*L*(.10f+1.05f*sqrt(u)*(1.f-u*u*u))*(1.f-.15f*cos(6.2831853f*(2.7f*u+.15f)))-.10f*broad*L;
    float end=max(-t,t-1.f)*L;
    return smoothstep(b,-b,max(side-wide,end))*smoothstep(b,-b,end-.5f*b);
}
// A twig that hangs down into the picture a little way behind the squirrel, just out of focus. It has a place in the wood,
// so as the camera leaves it slides out of the picture. By the time the cloud is over it is gone for good.
inline float3 stageTwig(float3 c,float2 screen,float z,constant Frame& f) {
    float there=smoothstep(.45f,.7f,f.look.w);
    if(there<=0.f)return c;
    float s=sin(f.feedback.x), k=cos(f.feedback.x), low=min(f.paw[0].y,f.paw[1].y);
    float3 out=float3(s,0,k), along=float3(k,0,-s);
    float3 hang=out*(f.feedback.y+.140f)+along*.42f+float3(0,low+.250f,0);
    float3 d=outward(hang,f)-f.eyeTime.xyz;
    float far=dot(d,f.look.xyz);
    if(far<.1f || z<far)return c;
    float2 q=(screen*float2(f.rightX.w,f.upY.w)-onView(d,f))*far;
    if(q.x<-.17f || q.y<-.16f)return c;
    // The air moves it, the tips more than the wood.
    float t=f.eyeTime.w, sway=.030f*sin(t*.83f)+.014f*sin(t*1.9f+1.f);
    q=float2(q.x+sway*q.y,q.y-sway*q.x);
    float b=max(.0008f,.75f*stageOpen/stageFocus*abs(1.f-stageFocus/far)*far);
    // The wood of it comes in at the upper right and bends down to the left.
    float x=-q.x, bend=.012f-.30f*x-3.2f*x*x;
    float thick=.0017f*(1.f-3.f*max(0.f,x));
    float stem=saturate(thick/b)*smoothstep(b+thick,0.f,abs(q.y-bend)*.85f)*smoothstep(.108f,.095f,x);
    float leaf=saturate(f.trees.x), size=mix(.4f,1.f,leaf);
    float3 light=f.skylight.rgb*.55f, through=f.sun.rgb*.16f;
    float3 green=mix(float3(.088f,.150f,.034f),float3(.235f,.118f,.034f),saturate(f.trees.z));
    float3 sum=c;
    sum=mix(sum,finishLight(float3(.055f,.042f,.032f)*(f.skylight.rgb+f.sun.rgb*.2f),f.ground.w),stem*there);
    if(leaf<=.02f)return sum;
    constexpr int leaves=6;
    const float4 set[leaves]={{-.020f,.004f,-.35f,-.94f},{-.046f,-.008f,.30f,.95f},{-.058f,-.015f,-.93f,.36f},{-.074f,-.027f,.12f,-.99f},{-.094f,-.044f,-.90f,-.44f},{-.096f,-.046f,-.30f,-.95f}};
    for(int n=0;n<leaves;n++) {
        float own=.05f*sin(t*(1.3f+.23f*float(n))+2.1f*float(n)), h=fract(.618f*float(n)+.2f);
        float2 way=float2(set[n].z+own*set[n].w,set[n].w-own*set[n].z);
        float over=stageLeaf(q,set[n].xy,way,(.050f+.014f*h)*size,.27f+.10f*fract(h*3.7f),b);
        if(over<=0.f)continue;
        // Light comes through some and only falls on others.
        float3 tone=green*(light+through*(.35f+1.5f*h))*mix(1.f,.8f,smoothstep(.0f,b*.9f+.0012f,abs(dot(q-set[n].xy,float2(way.y,-way.x)))));
        sum=mix(sum,finishLight(moonlit(tone,.75f,f),f.ground.w),over*there*smoothstep(.02f,.2f,leaf));
    }
    return sum;
}
// It stands where the sky would, so that the fur lies over it hair by hair.
fragment half4 stagePixel(Sky i [[stage_in]],texture2d<float> wood [[texture(HIGH(44))]]) {
    return half4(half3(stageSmooth(wood,float2(i.uv.x,-i.uv.y)*.5f+.5f).rgb),1);
}
