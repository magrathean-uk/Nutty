// The camera. The wood is drawn in true light, and everything between that light and the screen happens here: the
// samples of a pixel are put together, the sun shines through the air, what is close to the lens goes soft, bright
// things glow a little, the exposure follows, and the film and the screen come last. Lens.swift lays out the passes.
#pragma once
#include "Common.h"
#include "Sky.h"
#include "Fire.h"
#include "Stage.h"

// Matches LensFrame in Lens.swift.
struct LensFrame {
    // Where the trees stand whose shade falls through the air, and how much each counts. Two of them in a leap.
    float4 foot, other;
    // How bright the rays are, how far they are followed, how quickly the haze thins out upwards, and the steps.
    float4 shaft;
    // The camera of the picture before, in the axes of this one. The w of its eye is -1 with one sample to a pixel.
    float4 eye, right, up, ahead;
    // What stays sharp however fast the wood goes by: the middle of the animal and its reach.
    float4 body;
    // Nearer than x things go soft, by y. Z is the softness far off, w the share of the way that the shutter sees.
    float4 blur;
    // How far the exposure goes on its way in this picture, what the light should come to, and its two limits.
    float4 light;
    // How much the shade is opened and the light held back, how much light spreads, and how fine the grain is.
    float4 tone;
    // How far above white the screen goes just now, the number of the grain, the corners, the warmth of the hour.
    float4 look;
    // 1 in x where the wood is drawn smaller than the screen.
    float4 small;
};
struct Plate { float4 p [[position]]; float2 at; float2 screen; float ev [[flat]]; };
constexpr sampler lensSampler(filter::linear,address::clamp_to_edge);
constexpr sampler lensNearest(filter::nearest,address::clamp_to_edge);
inline float lensLuma(float3 c) {return dot(c,float3(.2126f,.7152f,.0722f));}
inline half lensLuma(half3 c) {return dot(c,half3(.2126h,.7152h,.0722h));}
// Metres along the look, from the depth that every vertex of the wood writes.
inline float lensDepth(float d) {return .008f/max(1.0002f-d,1e-6f);}

inline Plate lensCorner(uint i) {
    float2 p=float2(i==1 ? 3 : -1,i==2 ? 3 : -1);
    return {float4(p,0,1),float2(p.x,-p.y)*.5f+.5f,p,0.f};
}
// All but the last of these passes are kernels of one encoder. As passes with tiles of their own each of these small
// pictures cost more to load and to store than to work out.
inline Plate lensPlace(uint2 at,uint2 size) {
    float2 st=(float2(at)+.5f)/float2(size);
    return {float4(float2(at)+.5f,0,1),st,float2(st.x*2.f-1.f,1.f-st.y*2.f),0.f};
}
template<typename T> inline uint2 lensSize(T out) {return uint2(out.get_width(),out.get_height());}
// The last pass wants the exposure as well, once and not for every pixel.
vertex Plate lensLast(uint i [[vertex_id]],texture2d<float> exposure [[texture(5)]]) {
    Plate o=lensCorner(i);
    o.ev=exposure.read(uint2(0)).r;
    return o;
}

// MARK: The samples of one pixel

// A plain mean of light hangs a stair of bright steps on every twig before the sky, because one bright sample
// outshines three dark ones. Weighed by how much of its light the film can show, the edge stays smooth. It happens
// in the memory of the tile. All samples get the same colour, and storing them changes nothing any more.
#if __METAL_VERSION__ >= 230 && !defined(__METAL_IOS_SIMULATOR__)
struct Samples { half4 c [[color(0)]]; };
kernel void lensResolve(imageblock<Samples,imageblock_layout_implicit> tile,ushort2 at [[thread_position_in_threadgroup]]) {
    ushort count=tile.get_num_colors(at);
    // Nearly everywhere a single surface fills the pixel.
    if(count<=1)return;
    half3 sum=0;
    half all=0;
    for(ushort k=0;k<count;k++) {
        half3 c=tile.read(at,k,imageblock_data_rate::color).c.rgb;
        half w=half(popcount(tile.get_color_coverage_mask(at,k)))/(1.h+dot(c,half3(.2126h,.7152h,.0722h)));
        sum+=c*w;
        all+=w;
    }
    Samples one;
    one.c=half4(sum/all,1);
    tile.write(one,at,ushort(0xF));
}
#endif

// MARK: Half size

kernel void lensHalf(uint2 to [[thread_position_in_grid]],texture2d<half> scene [[texture(0)]],depth2d<float> depth [[texture(1)]],
                     texture2d<half,access::write> out [[texture(10)]],texture2d<float,access::write> range [[texture(11)]]) {
    uint2 q=to*2u, last=uint2(scene.get_width()-1,scene.get_height()-1);
    half3 sum=0;
    half all=0;
    float near=1.f;
    for(uint k=0;k<4;k++) {
        uint2 at=min(q+uint2(k&1u,k>>1),last);
        half3 c=scene.read(at).rgb;
        half w=1.h/(1.h+dot(c,half3(.2126h,.7152h,.0722h)));
        sum+=c*w;
        all+=w;
        near=min(near,depth.read(at));
    }
    out.write(half4(sum/all,1),to);
    range.write(float4(lensDepth(near)),to);
}

// MARK: Rays of the sun

// A place in the air that the sun reaches, as the shade of the crown knows places: see inCrown. The crown lets it through in patches, and a limb cuts it off. Those of
// the patches that are only half open make no ray, or the air would be milk.
// `first` says whose layers, see veilsOf.
inline float shaftLight(float3 p,float off,constant Frame& f,texture3d<float> field,texture2d<float> sky,uint first=0) {
    // Whole gaps between the boughs of the wood round about, as crownBroad has them but with harder edges.
    float mask=sky.sample(soft,inWood(p,f)*float2(.16f,.12f)+float2(.116f,.125f),level(1.6f)).g, gap=smoothstep(.70f,.90f,mask);
    if(gap<=0.f)return 0.f;
    // Far off the gaps alone are left. Holes that a hand would cover are finer than the steps of the march there.
    float fine=1.f-smoothstep(4.f,9.f,off);
    if(fine<=0.f)return gap*1.1f;
    // The layers of the crown's shade are blurred by the disc of the sun already, so one look is enough.
    float2 own=veilsOf(first,p,f,field);
    return gap*mix(1.1f,smoothstep(.30f,.95f,own.x)*mix(.7f,1.f,own.y),fine);
}
// A quarter of the size. x is the light that the air throws towards the eye, y how far the look goes.
kernel void lensShafts(uint2 to [[thread_position_in_grid]],constant LensFrame& l [[buffer(0)]],constant Frame& f [[buffer(1)]],
                           texture2d<float> range [[texture(0)]],depth2d<float> shadows [[texture(6)]],
                           texture3d<float> field [[texture(8)]],texture2d<float> sky [[texture(3)]],
    texture2d<float,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    uint2 at=uint2(i.p.xy);
    float z=range.read(min(at*2u+uint2((at.x+at.y)&1u,at.y&1u),uint2(range.get_width()-1,range.get_height()-1))).r;
    float3 way=f.look.xyz+i.screen.x*f.rightX.xyz*f.rightX.w+i.screen.y*f.upY.xyz*f.upY.w;
    float stretch=length(way), end=min(z,l.shaft.y);
    // Sixteen starts in a square of four by four. lensCalm takes the mean over such a square, wherever it lies.
    uint2 b=at&3u;
    uint order=((b.x^b.y)&1u)*8u+((b.y)&1u)*4u+(((b.x>>1)^(b.y>>1))&1u)*2u+((b.y>>1)&1u);
    float start=(float(order)+.5f)/16.f, sum=0.f;
    int steps=int(l.shaft.w);
    float one=1.f/float(steps);
    for(int k=0;k<steps;k++) {
        float s=(float(k)+start)*one, t=end*s*(.35f+.65f*s), dt=end*one*(.35f+1.3f*s);
        float3 p=f.eyeTime.xyz+way*t;
        float above=max(0.f,p.y-f.eyeTime.y+f.floor.x);
        float lit=l.foot.w*shaftLight(homeward(p-l.foot.xyz,f),t,f,field,sky);
        if(l.other.w>0.f)lit+=l.other.w*shaftLight(p-l.other.xyz+float3(0,otherTree,0),t,f,field,sky,4);
        if(lit>.004f)sum+=lit*glimpse(p,f,shadows)*exp(-above*l.shaft.z)*dt;
    }
    float c=dot(way,f.light.xyz)/stretch;
    // Mist throws most of the light on ahead and a little to all sides.
    float phase=.55f*ahead(c,.62f)+.45f*ahead(c,.15f);
    out.write(float4(float2(.85f*sum*stretch*phase,z),0,0),to);
}
// The mean of the sixteen starts, without mixing what lies near with what lies far. A plain mean over four by four would
// leave a weave wherever the light changes from place to place. This tent is that mean taken twice, and it leaves none.
kernel void lensCalm(uint2 to [[thread_position_in_grid]],texture2d<float> rays [[texture(0)]],
    texture2d<float,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    float2 one=1.f/float2(rays.get_width(),rays.get_height()), at=i.p.xy*one;
    float z=rays.read(uint2(i.p.xy)).g, sum=0.f, all=0.f;
    for(int y=-3;y<=3;y+=2)for(int x=-3;x<=3;x+=2) {
        // The four at x-1 and x, by y-1 and y.
        float2 st=at+(float2(x,y)-.5f)*one;
        float4 r=rays.gather(lensNearest,st,int2(0),component::x), g=rays.gather(lensNearest,st,int2(0),component::y);
        float2 u=4.f-abs(float2(x-1,x)), v=4.f-abs(float2(y-1,y));
        float4 w=float4(u.x*v.y,u.y*v.y,u.y*v.x,u.x*v.x)/(.02f+abs(g-z)/z);
        sum+=dot(r,w);
        all+=dot(w,float4(1));
    }
    out.write(float4(float2(sum/all,z),0,0),to);
}

// Dust that turns over in a ray and catches the sun for a moment. It hangs in the wood, and where no ray falls there
// is none to be seen. As Showers in Weather.swift counts it. Below -1 `laid.w` says how much haze there is.
vertex Mote glintVertex(constant Frame& f [[buffer(1)]],uint v [[vertex_id]],uint n [[instance_id]],
                        texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    Mote o={};
    o.clip=float4(0,0,-1,1);
    o.uv=q;
    float t=f.eyeTime.w;
    float4 h=chance(n,31), k=chance(n,32);
    float3 eye=f.eyeTime.xyz, box=float3(2.6f,3.4f,2.6f), centre=eye+f.look.xyz*1.7f;
    float3 drift=bearing*(.05f+.05f*h.w)-float3(0,.012f+.02f*k.x,0);
    float3 rel=(fract((h.xyz*box+drift*t-centre)/box)-.5f)*box, p=centre+rel;
    p.xz+=.03f*float2(sin(t*(.5f+k.y)+6.f*k.z),cos(t*(.4f+k.z)+6.f*k.y));
    float3 d=p-eye;
    float z=dot(d,f.look.xyz);
    if(z<.3f)return o;
    // Each is a flake that flashes when it lies right.
    float flash=pow(.5f+.5f*sin(t*(1.7f+3.1f*k.x)+6.2831853f*k.w),6.f);
    float3 rim=1.f-smoothstep(.38f,.5f,abs(rel)/box);
    float c=dot(normalize(d),f.light.xyz), toward=.25f+2.2f*pow(saturate(c*.5f+.5f),4.f);
    float much=max(0.f,-1.f-f.laid.w)*(.12f+.88f*flash)*rim.x*rim.y*rim.z*smoothstep(.3f,.6f,z)*toward;
    if(much<.004f)return o;
    float lit=shaftLight(homeward(p,f),z,f,field,sky)*glimpse(p,f,shadows);
    if(lit*much<.004f)return o;
    // Finer than a pixel, so it is drawn as wide as one and as faint as it is fine.
    float pixel=f.upY.w/1311.f, r=.00042f*(.5f+k.y)/z, drawn=max(r,pixel*.62f);
    o.clip=seen(onView(d,f)+q*drawn,z,f);
    o.tone=float4(finishLight(f.sun.rgb*(lit*3.2f),f.ground.w),saturate(much*r*r/(drawn*drawn)*2.4f));
    return o;
}
fragment half4 glintPixel(Mote i [[stage_in]]) {
    float a=i.tone.a*(1.f-smoothstep(.35f,1.f,dot(i.uv,i.uv)));
    return half4(half3(i.tone.rgb*a),half(a));
}

// MARK: Light that spreads

inline float3 lensBlock(texture2d<float> image,float2 at,float2 one,bool first) {
    float3 a=image.sample(lensSampler,at+one*float2(-1,-1)).rgb, b=image.sample(lensSampler,at+one*float2(1,-1)).rgb,
           c=image.sample(lensSampler,at+one*float2(-1,1)).rgb, d=image.sample(lensSampler,at+one*float2(1,1)).rgb;
    if(!first)return .25f*(a+b+c+d);
    // One dazzling point must not count for more than a patch of them, or it would flicker as it moves. The sun
    // is larger than a point and keeps its glow.
    float4 w=1.f/(1.f+.06f*float4(lensLuma(a),lensLuma(b),lensLuma(c),lensLuma(d)));
    return (a*w.x+b*w.y+c*w.z+d*w.w)/dot(w,float4(1));
}
// Half the size, by the thirteen looks of Jimenez (Advanced Warfare, 2014).
inline float3 lensHalved(texture2d<float> image,float2 at,bool first) {
    float2 one=1.f/float2(image.get_width(),image.get_height());
    float3 sum=.5f*lensBlock(image,at,one,first);
    for(uint k=0;k<4;k++)sum+=.125f*lensBlock(image,at+one*(float2(k&1u,k>>1)*2.f-1.f),one,first);
    return sum;
}
kernel void lensFirst(uint2 to [[thread_position_in_grid]],texture2d<float> image [[texture(0)]],
    texture2d<half,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    out.write(half4(half3(lensHalved(image,i.at,true)),1),to);
}
kernel void lensDown(uint2 to [[thread_position_in_grid]],texture2d<float> image [[texture(0)]],
    texture2d<half,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    out.write(half4(half3(lensHalved(image,i.at,false)),1),to);
}
// Back up again. Each size adds its own ring to the glow.
kernel void lensUp(uint2 to [[thread_position_in_grid]],texture2d<float> small [[texture(0)]],texture2d<float> own [[texture(1)]],
    texture2d<half,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    float2 one=1.f/float2(small.get_width(),small.get_height());
    float3 c=4.f*small.sample(lensSampler,i.at).rgb;
    for(uint k=0;k<4;k++) {
        float2 way=float2(k&1u,k>>1)*2.f-1.f;
        c+=small.sample(lensSampler,i.at+one*way).rgb+2.f*small.sample(lensSampler,i.at+one*(k&1u ? float2(way.y,0) : float2(0,way.y))).rgb;
    }
    out.write(half4(half3(mix(own.sample(lensSampler,i.at).rgb,c/16.f,.58f)),1),to);
}

// MARK: How bright each part of the picture is

// A sixteenth of the size: the mean of the light in stops, and of its square, and the nearest thing there.
kernel void lensGrid(uint2 to [[thread_position_in_grid]],texture2d<float> quarter [[texture(0)]],texture2d<float> range [[texture(1)]],
                     texture2d<float,access::write> out [[texture(10)]],texture2d<float,access::write> nearest [[texture(11)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    uint2 q=uint2(i.p.xy)*4u, last=uint2(quarter.get_width()-1,quarter.get_height()-1);
    float2 sum=0.f;
    for(uint k=0;k<16;k++) {
        float v=log2(max(lensLuma(quarter.read(min(q+uint2(k&3u,k>>2),last)).rgb),.001f));
        sum+=float2(v,v*v);
    }
    float near=100.f;
    float2 one=1.f/float2(range.get_width(),range.get_height()), from=floor(i.p.xy)*8.f+1.f;
    for(uint k=0;k<16;k++) {
        float4 g=range.gather(lensNearest,(from+2.f*float2(k&3u,k>>2))*one);
        near=min(near,min(min(g.x,g.y),min(g.z,g.w)));
    }
    out.write(float4(sum/16.f,0,0),to);
    nearest.write(float4(near),to);
}
// A guided filter (He and others, 2010): the light round a place, as a straight line of the light in the place itself.
// Within bark or leaves that is the mean, and their detail stays. At an edge against the sky it is the light
// itself, so that no halo can come round a twig.
kernel void lensGuide(uint2 to [[thread_position_in_grid]],texture2d<float> grid [[texture(0)]],
    texture2d<float,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    float2 one=1.f/float2(grid.get_width(),grid.get_height()), sum=0.f;
    float all=0.f;
    for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++) {
        float w=(3.f-abs(float(x)))*(3.f-abs(float(y)));
        sum+=w*grid.sample(lensSampler,i.at+one*float2(x,y)).rg;
        all+=w;
    }
    sum/=all;
    float spread=max(0.f,sum.y-sum.x*sum.x), a=spread/(spread+.45f);
    out.write(float4(float2(a,sum.x*(1.f-a)),0,0),to);
}
kernel void lensGuideSoft(uint2 to [[thread_position_in_grid]],texture2d<float> guide [[texture(0)]],
    texture2d<float,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    float2 one=1.f/float2(guide.get_width(),guide.get_height()), sum=0.f;
    for(uint k=0;k<4;k++)sum+=guide.sample(lensSampler,i.at+one*(float2(k&1u,k>>1)*2.4f-1.2f)).rg;
    out.write(float4(.25f*sum,0,0),to);
}
// The exposure, one number in stops for the whole picture. It looks at the middle most, and it goes only part of the
// way in each picture. A leaf that passes is too small and too quick for it.
kernel void lensExposure(uint2 to [[thread_position_in_grid]],constant LensFrame& l [[buffer(0)]],texture2d<float> grid [[texture(0)]],
                            texture2d<float> before [[texture(1)]],
    texture2d<float,access::write> out [[texture(10)]]) {
    float sum=0.f, all=0.f;
    for(int y=0;y<18;y++)for(int x=0;x<9;x++) {
        float2 at=(float2(x,y)+.5f)/float2(9,18), m=at*2.f-float2(1.f,.9f);
        float w=exp(-1.3f*dot(m,m));
        sum+=w*clamp(grid.sample(lensSampler,at).r,-7.f,2.f);
        all+=w;
    }
    // It comes to its limits slowly and never stands against them.
    float asked=(l.light.y-sum/all)*.38f, most=max(1e-3f,asked<0.f ? -l.light.z : l.light.w), goal=asked/sqrt(1.f+asked*asked/(most*most));
    out.write(float4(l.light.x>=1.f ? goal : mix(before.read(uint2(0)).r,goal,l.light.x)),to);
}

// MARK: What is close to the lens

// The radius of the soft disc in pixels of half the size.
constant float lensWidest=15.f;
inline float lensSoft(float z,constant LensFrame& l) {return min(lensWidest,l.blur.y*max(0.f,1.f/z-1.f/l.blur.x));}
// Only what is nearer than all that matters, spread over a round disc with as much of it as covers each place.
kernel void lensNear(uint2 to [[thread_position_in_grid]],constant LensFrame& l [[buffer(0)]],texture2d<float> image [[texture(0)]],
                        texture2d<float> range [[texture(1)]],texture2d<float> nearest [[texture(2)]],
    texture2d<half,access::write> out [[texture(10)]]) {
    const Plate i=lensPlace(to,lensSize(out));
    float2 cell=1.f/float2(nearest.get_width(),nearest.get_height());
    float least=100.f;
    for(int y=-2;y<=2;y+=2)for(int x=-2;x<=2;x+=2) {
        float4 g=nearest.gather(lensSampler,i.at+cell*float2(x,y)*.75f);
        least=min(least,min(min(g.x,g.y),min(g.z,g.w)));
    }
    float R=lensSoft(least,l);
    if(R<.6f){out.write(half4(0),to);return;}
    float2 one=1.f/float2(image.get_width(),image.get_height());
    float turn=6.2831853f*fract(52.9829189f*fract(dot(i.p.xy,float2(.06711056f,.00583715f))));
    float3 sum=0.f;
    float all=0.f;
    constexpr int looks=28;
    for(int k=0;k<looks;k++) {
        float r=R*sqrt((float(k)+.5f)/float(looks)), a=2.3999632f*float(k)+turn;
        float2 st=i.at+one*r*float2(cos(a),sin(a));
        float own=lensSoft(range.sample(lensNearest,st).r,l);
        float w=saturate(own-r+1.f)*step(.3f,own)*R*R/max(1.f,own*own);
        if(w<=0.f)continue;
        sum+=w*image.sample(lensSampler,st).rgb;
        all+=w;
    }
    if(all<=0.f){out.write(half4(0),to);return;}
    // It sets in without a line where the softness begins.
    float covered=min(1.f,all/float(looks))*smoothstep(.6f,2.2f,R);
    out.write(half4(half3(sum/all*covered),half(covered)),to);
}

// MARK: Film and screen

// What the film makes of light. The middle is the curve in which all colours of the wood were made. Above it the
// shoulder is long, and what no paper can show goes up into the room that the screen has.
inline half3 lensFilm(half3 c,float room,float light) {
    // Far beyond white already, and a half would not hold the square of the sun.
    c=min(c,60.h);
    c=max(mix(half3(dot(c,half3(.25h,.65h,.10h))),c,1.08h),0.h);
    half3 seen=saturate(c*(2.51h*c+.052h)/(c*(2.50h*c+.62h)+.142h));
    if(room<=1.01f)return seen;
    // How bright it was before the picture was evened out decides. Sunlit birch and a common cloud are white paper. From
    // there on it rises, softly at first, to the sun itself four stops further.
    float over=saturate(log2(max(1e-3f,light))*.25f);
    return seen*half(1.f+(room-1.f)*over*sqrt(over));
}
// One look for the whole game. Shade is a little cooler than light, the greens keep to the yellow side and never
// glow, and russet stays russet.
inline half3 lensColour(half3 c,constant LensFrame& l,half fire=0) {
    const half3 was=c;
    half y=lensLuma(c), t=saturate(log2(max(y,.0002h))/7.h+.85h);
    c*=mix(half3(.965h,1.h,1.055h),half3(1.02h,1.h,.965h),t);
    half green=max(0.h,c.g-max(c.r,c.b)), most=max(c.g,.0002h);
    // The purest greens give the most. Moss at dusk is left as it is.
    c=mix(c,half3(y),.30h*smoothstep(.10h,.55h,green/most));
    c.r+=.11h*green;
    // The last light on red bark is the reddest thing there is. Film rolls it off towards amber.
    half red=saturate((c.r-1.9h*c.g)/max(c.r,.0002h));
    // Fire is red of itself. It has next to no blue, which no lit bark is without.
    if(fire>0.h)red*=1.h-fire*smoothstep(.13h,.06h,c.b/max(c.r,.0002h));
    // Nor has the flame of a clot that lies there, and it stays as orange as it is.
    red*=1.h-smoothstep(.11h,.05h,c.b/max(c.r,.0002h))*smoothstep(.35h,1.1h,c.r);
    // Only a ripe berry is redder than any light on bark or fur. It keeps its red.
    red*=1.h-smoothstep(.76h,.92h,red);
    c=mix(c,y*half3(1.45h,.93h,.50h),.68h*red);
    // Where that light does not fall, the bark is seen by the sky.
    c=mix(c,y*half3(1.06h,.98h,.93h),.45h*red*(1.h-smoothstep(.30h,.75h,t)));
    // What opening the shade takes from the depth of a picture, a slightly harder film gives back.
    c*=pow(clamp(y*5.h,.02h,6.h),.10h);
    return max(mix(was,c,half(l.look.w)),0.h);
}
inline float lensHash(uint2 p,uint n) {
    uint x=p.x*1973u+p.y*9277u+n*26699u;
    x=(x^(x>>15))*0x2c1b3c6du;
    x=(x^(x>>12))*0x297a2d39u;
    return float((x^(x>>15))>>8)/16777216.f;
}

// Compared as the film shows it, or the sky would drown everything.
inline float lensShown(float3 v) {float y=lensLuma(v);return y/(1.f+y);}
// With one sample to a pixel a twig is a row of dots. Where bright meets dark, the light is taken along the edge instead
// (after Lottes, FXAA 2009), and the dots join up.
inline float3 lensJoined(texture2d<half> scene,float2 at,float3 c) {
    float2 one=1.f/float2(scene.get_width(),scene.get_height());
    float a=lensShown(float3(scene.sample(lensSampler,at-one*.5f).rgb)), b=lensShown(float3(scene.sample(lensSampler,at+one*float2(.5f,-.5f)).rgb)),
          d=lensShown(float3(scene.sample(lensSampler,at+one*float2(-.5f,.5f)).rgb)), e=lensShown(float3(scene.sample(lensSampler,at+one*.5f).rgb)), m=lensShown(c);
    float least=min(m,min(min(a,b),min(d,e))), most=max(m,max(max(a,b),max(d,e)));
    if(most-least<max(.02f,most*.10f))return c;
    float2 way=float2((d+e)-(a+b),(a+d)-(b+e));
    way=clamp(way/(min(abs(way.x),abs(way.y))+max(.03f*(a+b+d+e),.004f)),-6.f,6.f)*one;
    float3 v[4]={float3(scene.sample(lensSampler,at-way*.5f).rgb),float3(scene.sample(lensSampler,at-way/6.f).rgb),
                 float3(scene.sample(lensSampler,at+way/6.f).rgb),float3(scene.sample(lensSampler,at+way*.5f).rgb)};
    float3 sum=0.f;
    float all=0.f;
    for(uint k=0;k<4;k++) {
        float w=1.f/(1.f+lensLuma(v[k]));
        sum+=w*v[k];
        all+=w;
    }
    return sum/all;
}
// The wood may be drawn smaller than the screen, and this brings it to full size. Twelve points round a place say which way
// an edge runs there. The filter lies down along it, so that a twig stays a line and is no stair, and never goes beyond
// what the four nearest points have. After EASU of FidelityFX Super Resolution 1 (AMD, 2021, MIT licence). Light is weighed
// as the film shows it, or one bright point of sky would eat the twig before it.
inline half3 lensPut(texture2d<half> scene,int2 at,int2 last) {
    half3 c=scene.read(uint2(clamp(at,int2(0),last))).rgb;
    return c/(1.h+lensLuma(c));
}
inline void lensEdge(thread float2& way,thread float& far,float w,float a,float b,float c,float d,float e) {
    float x=d-b, y=e-a;
    way+=w*float2(x,y);
    x=saturate(abs(x)/max(max(abs(d-c),abs(c-b)),1e-5f));
    y=saturate(abs(y)/max(max(abs(e-c),abs(c-a)),1e-5f));
    far+=w*(x*x+y*y);
}
inline float3 lensGrown(texture2d<half> scene,float2 st) {
    float2 q=st*float2(scene.get_width(),scene.get_height())-.5f, base=floor(q), t=q-base;
    int2 o=int2(base), last=int2(scene.get_width()-1,scene.get_height()-1);
    half3 f=lensPut(scene,o,last), g=lensPut(scene,o+int2(1,0),last), j=lensPut(scene,o+int2(0,1),last), k=lensPut(scene,o+int2(1,1),last);
    half3 least=min(min(f,g),min(j,k)), most=max(max(f,g),max(j,k));
    half3 even=mix(mix(f,g,half(t.x)),mix(j,k,half(t.x)),half(t.y)), c=even;
    // Where all is one colour there is no edge to find. That is much of the picture.
    if(any(most-least>.012h)) {
        half3 b=lensPut(scene,o+int2(0,-1),last), d=lensPut(scene,o+int2(1,-1),last), e=lensPut(scene,o+int2(-1,0),last),
              h=lensPut(scene,o+int2(2,0),last), i=lensPut(scene,o+int2(-1,1),last), l=lensPut(scene,o+int2(2,1),last),
              n=lensPut(scene,o+int2(0,2),last), m=lensPut(scene,o+int2(1,2),last);
        float B=lensLuma(b), D=lensLuma(d), E=lensLuma(e), F=lensLuma(f), G=lensLuma(g), H=lensLuma(h),
              I=lensLuma(i), J=lensLuma(j), K=lensLuma(k), L=lensLuma(l), N=lensLuma(n), M=lensLuma(m);
        float2 way=0.f;
        float far=0.f;
        lensEdge(way,far,(1.f-t.x)*(1.f-t.y),B,E,F,G,J);
        lensEdge(way,far,t.x*(1.f-t.y),D,F,G,H,K);
        lensEdge(way,far,(1.f-t.x)*t.y,F,I,J,K,N);
        lensEdge(way,far,t.x*t.y,G,J,K,L,M);
        float much=dot(way,way);
        way=much<3e-5f ? float2(1,0) : way*rsqrt(much);
        far=.25f*far*far;
        float stretch=1.f/max(abs(way.x),abs(way.y));
        float2 lie=float2(1.f+(stretch-1.f)*far,1.f-.5f*far);
        float lobe=.5f-.29f*far, end=1.f/lobe;
        const half3 v[12]={b,d,e,f,g,h,i,j,k,l,n,m};
        constexpr float2 where[12]={{0,-1},{1,-1},{-1,0},{0,0},{1,0},{2,0},{-1,1},{0,1},{1,1},{2,1},{0,2},{1,2}};
        half3 sum=0;
        half all=0;
        for(int x=0;x<12;x++) {
            float2 r=where[x]-t;
            r=float2(dot(r,way),dot(r,float2(-way.y,way.x)))*lie;
            float s=min(dot(r,r),end), p=.4f*s-1.f, u=lobe*s-1.f;
            half w=half((1.5625f*p*p-.5625f)*(u*u));
            sum+=w*v[x];
            all+=w;
        }
        c=sum/all;
        // A little of what a smooth mean would have lost is put on top.
        c=clamp(c+.35h*(c-even),least,most);
    }
    float3 back=float3(c);
    return back/max(1e-3f,1.f-lensLuma(back));
}
// GLIDE is for the way from the start screen into the climb: what lies far off is still out of focus. See Stage.h.
template<bool GLIDE> inline half4 lensDone(Plate i,constant LensFrame& l,constant Frame& f,texture2d<half> scene,depth2d<float> depth,
                          texture2d<float> image,texture2d<float> range,texture2d<float> close,texture2d<float> rays,
                          texture2d<float> glow,texture2d<float> guide,texture2d<float> wood) {
    uint2 at=uint2(i.p.xy);
    bool grown=l.small.x>0.f;
    float2 st=i.at, whole=float2(scene.get_width(),scene.get_height());
    // Air over a fire bends what lies behind it.
    if(f.flame.w>.08f)st=clamp(st+fireShimmer(i.screen,f)*whole.y/whole,.5f/whole,1.f-.5f/whole);
    float3 c=grown ? lensGrown(scene,st) : float3(scene.read(uint2(st*whole)).rgb);
    if(l.eye.w==-1.f)c=lensJoined(scene,i.at,c);
    float z=lensDepth(grown ? depth.sample(lensNearest,i.at) : depth.read(at));
    float2 size=float2(scene.get_width(),scene.get_height());
    float rim=length(i.screen*float2(.92f,.80f));
    float sharp=1.f;
    if(GLIDE) {
        if(stageThere(f)>0.f) {
            float share=smoothstep(.25f,.75f,stageBlur(z))*smoothstep(0.f,.30f,f.look.w);
            if(share>0.f){float4 far=stageSmooth(wood,i.at);c=mix(c,far.rgb,share*far.a);sharp=1.f-share*far.a;}
        } else if(z>stageNear)sharp=0.f;
        c=stageBark(c,i.at,z,i.p.xy,image,range,wood,f);
        c=stageTwig(c,i.screen,z,f);
    }
    // Far off the lens is a hair out of focus.
    if(l.blur.z>0.f && z>9.f)c=mix(c,image.sample(lensSampler,i.at).rgb,l.blur.z*sharp*smoothstep(9.f,34.f,z));
    // The wood goes by while the shutter is open. Only at the rim, where one does not look.
    if(l.blur.w>0.f && rim>.42f) {
        float3 p=f.eyeTime.xyz+(f.look.xyz+i.screen.x*f.rightX.xyz*f.rightX.w+i.screen.y*f.upY.xyz*f.upY.w)*z;
        float3 d=p-l.eye.xyz;
        float ahead=dot(d,l.ahead.xyz);
        float still=smoothstep(l.body.w,l.body.w*1.5f,length(p-l.body.xyz))*smoothstep(.42f,1.05f,rim);
        if(ahead>.02f && still>0.f) {
            float2 was=float2(dot(d,l.right.xyz)/l.right.w,dot(d,l.up.xyz)/l.up.w)/ahead;
            float2 way=(i.screen-was)*float2(.5f,-.5f)*size*(l.blur.w*still);
            float far=length(way), most=.0095f*size.y;
            // It never gets longer than a breath.
            way*=most/(most+far);
            far=far*most/(most+far);
            if(far>.8f) {
                float3 sum=c;
                float all=1.f, start=lensHash(at,1u)-.5f;
                for(int k=-2;k<=2;k++) {
                    float2 st=i.at+way*((float(k)+start)/5.f)/size;
                    float w=smoothstep(-.12f,-.03f,(range.sample(lensNearest,st).r-z)/z);
                    sum+=w*image.sample(lensSampler,st).rgb;
                    all+=w;
                }
                c=mix(c,sum/all,saturate(far-.8f));
            }
        }
    }
    if(l.blur.y>0.f) {
        float4 n=close.sample(lensSampler,i.at);
        c=c*(1.f-n.a)+n.rgb;
    }
    if(l.shaft.x>.002f) {
        // Four neighbours, and of those the ones that lie as far off as this place.
        float2 q=i.at*float2(rays.get_width(),rays.get_height())-.5f, t=fract(q);
        float2 st=(floor(q)+1.f)/float2(rays.get_width(),rays.get_height());
        float4 r=rays.gather(lensNearest,st,int2(0),component::x), g=rays.gather(lensNearest,st,int2(0),component::y);
        float4 w=float4((1.f-t.x)*t.y,t.x*t.y,t.x*(1.f-t.y),(1.f-t.x)*(1.f-t.y))/(.03f+abs(g-z)/z);
        c+=f.sun.rgb*(l.shaft.x*f.ground.w*dot(r,w)/dot(w,float4(1)));
    }
    c=mix(c,glow.sample(lensSampler,i.at).rgb,l.tone.z);
    // Bright and dark in one picture: the light round a place is brought nearer to the middle, its detail stays.
    float own=log2(max(lensLuma(c),.001f)), light=max(c.r,max(c.g,c.b))*exp2(i.ev);
    float2 line=guide.sample(lensSampler,i.at).rg;
    float x=line.x*own+line.y+i.ev+2.6f;
    float open=x<0.f ? -x*l.tone.x/(1.f-.16f*x) : -x*l.tone.y/(1.f+.10f*x);
    // A little more than the light asks for, as one would print a wood.
    c*=exp2(i.ev+open+.15f)*(1.f-l.look.z*rim*rim*rim*rim);
    half3 seen=lensFilm(lensColour(half3(min(c,200.f)),l,half(saturate(2.f*(f.fire.x+f.fire.z)))),l.look.x,light);
    // Grain as film has it: most in the middle greys, none in black and none in white.
    float grain=lensHash(at,uint(l.look.y))+lensHash(at,uint(l.look.y)+7u)-1.f, y=saturate(float(lensLuma(seen)));
    seen+=half(grain*(.0009f+l.tone.w*sqrt(y)*(1.f-y)));
    return half4(max(seen,0.h),1);
}
#define LENS_DONE Plate i [[stage_in]],constant LensFrame& l [[buffer(0)]],constant Frame& f [[buffer(1)]], \
    texture2d<half> scene [[texture(0)]],depth2d<float> depth [[texture(1)]],texture2d<float> image [[texture(2)]], \
    texture2d<float> range [[texture(3)]],texture2d<float> close [[texture(4)]],texture2d<float> rays [[texture(6)]], \
    texture2d<float> glow [[texture(7)]],texture2d<float> guide [[texture(8)]]
fragment half4 lensFinish(LENS_DONE) {return lensDone<false>(i,l,f,scene,depth,image,range,close,rays,glow,guide,image);}
fragment half4 stageFinish(LENS_DONE,texture2d<float> wood [[texture(9)]]) {return lensDone<true>(i,l,f,scene,depth,image,range,close,rays,glow,guide,wood);}
