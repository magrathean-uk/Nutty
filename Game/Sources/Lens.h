// The camera. The wood is drawn in true light, and everything between that light and the screen happens here: the
// samples of a pixel are put together, the sun shines through the air, what is close to the lens goes soft, bright
// things glow a little, the exposure follows, and the film and the screen come last. Lens.swift lays out the passes.
#pragma once
#include "Common.h"
#include "Sky.h"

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
};
struct Plate { float4 p [[position]]; float2 at; float2 screen; float ev [[flat]]; };
constexpr sampler lensSampler(filter::linear,address::clamp_to_edge);
constexpr sampler lensNearest(filter::nearest,address::clamp_to_edge);
inline float lensLuma(float3 c) {return dot(c,float3(.2126f,.7152f,.0722f));}
// Metres along the look, from the depth that every vertex of the wood writes.
inline float lensDepth(float d) {return .008f/max(1.0002f-d,1e-6f);}

inline Plate lensCorner(uint i) {
    float2 p=float2(i==1 ? 3 : -1,i==2 ? 3 : -1);
    return {float4(p,0,1),float2(p.x,-p.y)*.5f+.5f,p,0.f};
}
vertex Plate lensVertex(uint i [[vertex_id]]) {return lensCorner(i);}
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

struct HalfPlate { half4 c [[color(0)]]; float z [[color(1)]]; };
fragment HalfPlate lensHalf(Plate i [[stage_in]],texture2d<half> scene [[texture(0)]],depth2d<float> depth [[texture(1)]]) {
    uint2 q=uint2(i.p.xy)*2u, last=uint2(scene.get_width()-1,scene.get_height()-1);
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
    return {half4(sum/all,1),lensDepth(near)};
}

// MARK: Rays of the sun

// A place in the air that the sun reaches. The crown lets it through in patches, and a limb cuts it off. Those of
// the patches that are only half open make no ray, or the air would be milk.
inline float shaftLight(float3 p,float off,constant Frame& f,texture3d<float> field,texture2d<float> sky) {
    // Whole gaps between the boughs of the wood round about, as crownBroad has them but with harder edges.
    float3 planar=p-f.light.xyz*(p.y/max(.1f,f.light.y));
    float mask=sky.sample(soft,planar.xz*float2(.16f,.104f)+float2(.116f,.125f),level(1.6f)).g, gap=smoothstep(.70f,.90f,mask);
    if(gap<=0.f)return 0.f;
    // Far off the gaps alone are left. Holes that a hand would cover are finer than the steps of the march there.
    float fine=1.f-smoothstep(4.f,9.f,off);
    if(fine<=0.f)return gap*1.1f;
    // The shade of the crown runs back and forth every 18 m. Near a turn a ray would have a kink, so it fades.
    float high=fmod(abs(p.y),18.f), whole=smoothstep(.0f,1.2f,min(high,18.f-high));
    // Holes as small as a leaf run into each other within a hand's breadth of air. What is left are the larger ones.
    float3 A=normalize(cross(float3(0,1,0),f.light.xyz)), B=cross(f.light.xyz,A);
    float some=.25f*(crownField(p+A*.10f,f,field)+crownField(p-A*.10f,f,field)+crownField(p+B*.11f,f,field)+crownField(p-B*.11f,f,field));
    return gap*mix(1.1f,whole*smoothstep(.55f,.98f,some),fine);
}
// A quarter of the size. x is the light that the air throws towards the eye, y how far the look goes.
fragment float2 lensShafts(Plate i [[stage_in]],constant LensFrame& l [[buffer(0)]],constant Frame& f [[buffer(1)]],
                           texture2d<float> range [[texture(0)]],depth2d<float> shadows [[texture(6)]],
                           texture3d<float> field [[texture(8)]],texture2d<float> sky [[texture(3)]]) {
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
        float lit=l.foot.w*shaftLight(p-l.foot.xyz,t,f,field,sky);
        if(l.other.w>0.f)lit+=l.other.w*shaftLight(p-l.other.xyz,t,f,field,sky);
        if(lit>.004f)sum+=lit*glimpse(p,f,shadows)*exp(-above*l.shaft.z)*dt;
    }
    float c=dot(way,f.light.xyz)/stretch;
    // Mist throws most of the light on ahead and a little to all sides.
    float phase=.55f*ahead(c,.62f)+.45f*ahead(c,.15f);
    return float2(.85f*sum*stretch*phase,z);
}
// The mean of the sixteen starts, without mixing what lies near with what lies far. A plain mean over four by four would
// leave a weave wherever the light changes from place to place. This tent is that mean taken twice, and it leaves none.
fragment float2 lensCalm(Plate i [[stage_in]],texture2d<float> rays [[texture(0)]]) {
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
    return float2(sum/all,z);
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
    float lit=shaftLight(p,z,f,field,sky)*glimpse(p,f,shadows);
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
fragment half4 lensFirst(Plate i [[stage_in]],texture2d<float> image [[texture(0)]]) {return half4(half3(lensHalved(image,i.at,true)),1);}
fragment half4 lensDown(Plate i [[stage_in]],texture2d<float> image [[texture(0)]]) {return half4(half3(lensHalved(image,i.at,false)),1);}
// Back up again. Each size adds its own ring to the glow.
fragment half4 lensUp(Plate i [[stage_in]],texture2d<float> small [[texture(0)]],texture2d<float> own [[texture(1)]]) {
    float2 one=1.f/float2(small.get_width(),small.get_height());
    float3 c=4.f*small.sample(lensSampler,i.at).rgb;
    for(uint k=0;k<4;k++) {
        float2 way=float2(k&1u,k>>1)*2.f-1.f;
        c+=small.sample(lensSampler,i.at+one*way).rgb+2.f*small.sample(lensSampler,i.at+one*(k&1u ? float2(way.y,0) : float2(0,way.y))).rgb;
    }
    return half4(half3(mix(own.sample(lensSampler,i.at).rgb,c/16.f,.58f)),1);
}

// MARK: How bright each part of the picture is

// A sixteenth of the size: the mean of the light in stops, and of its square, and the nearest thing there.
struct GridPlate { float2 light [[color(0)]]; float near [[color(1)]]; };
fragment GridPlate lensGrid(Plate i [[stage_in]],texture2d<float> quarter [[texture(0)]],texture2d<float> range [[texture(1)]]) {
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
    return {sum/16.f,near};
}
// A guided filter (He and others, 2010): the light round a place, as a straight line of the light in the place itself.
// Within bark or leaves that is the mean, and their detail stays. At an edge against the sky it is the light
// itself, so that no halo can come round a twig.
fragment float2 lensGuide(Plate i [[stage_in]],texture2d<float> grid [[texture(0)]]) {
    float2 one=1.f/float2(grid.get_width(),grid.get_height()), sum=0.f;
    float all=0.f;
    for(int y=-2;y<=2;y++)for(int x=-2;x<=2;x++) {
        float w=(3.f-abs(float(x)))*(3.f-abs(float(y)));
        sum+=w*grid.sample(lensSampler,i.at+one*float2(x,y)).rg;
        all+=w;
    }
    sum/=all;
    float spread=max(0.f,sum.y-sum.x*sum.x), a=spread/(spread+.45f);
    return float2(a,sum.x*(1.f-a));
}
fragment float2 lensGuideSoft(Plate i [[stage_in]],texture2d<float> guide [[texture(0)]]) {
    float2 one=1.f/float2(guide.get_width(),guide.get_height()), sum=0.f;
    for(uint k=0;k<4;k++)sum+=guide.sample(lensSampler,i.at+one*(float2(k&1u,k>>1)*2.4f-1.2f)).rg;
    return .25f*sum;
}
// The exposure, one number in stops for the whole picture. It looks at the middle most, and it goes only part of the
// way in each picture. A leaf that passes is too small and too quick for it.
fragment float lensExposure(Plate i [[stage_in]],constant LensFrame& l [[buffer(0)]],texture2d<float> grid [[texture(0)]],
                            texture2d<float> before [[texture(1)]]) {
    float sum=0.f, all=0.f;
    for(int y=0;y<18;y++)for(int x=0;x<9;x++) {
        float2 at=(float2(x,y)+.5f)/float2(9,18), m=at*2.f-float2(1.f,.9f);
        float w=exp(-1.3f*dot(m,m));
        sum+=w*clamp(grid.sample(lensSampler,at).r,-7.f,2.f);
        all+=w;
    }
    // It comes to its limits slowly and never stands against them.
    float asked=(l.light.y-sum/all)*.38f, most=max(1e-3f,asked<0.f ? -l.light.z : l.light.w), goal=asked/sqrt(1.f+asked*asked/(most*most));
    return l.light.x>=1.f ? goal : mix(before.read(uint2(0)).r,goal,l.light.x);
}

// MARK: What is close to the lens

// The radius of the soft disc in pixels of half the size.
constant float lensWidest=15.f;
inline float lensSoft(float z,constant LensFrame& l) {return min(lensWidest,l.blur.y*max(0.f,1.f/z-1.f/l.blur.x));}
// Only what is nearer than all that matters, spread over a round disc with as much of it as covers each place.
fragment half4 lensNear(Plate i [[stage_in]],constant LensFrame& l [[buffer(0)]],texture2d<float> image [[texture(0)]],
                        texture2d<float> range [[texture(1)]],texture2d<float> nearest [[texture(2)]]) {
    float2 cell=1.f/float2(nearest.get_width(),nearest.get_height());
    float least=100.f;
    for(int y=-2;y<=2;y+=2)for(int x=-2;x<=2;x+=2) {
        float4 g=nearest.gather(lensSampler,i.at+cell*float2(x,y)*.75f);
        least=min(least,min(min(g.x,g.y),min(g.z,g.w)));
    }
    float R=lensSoft(least,l);
    if(R<.6f)return half4(0);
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
    if(all<=0.f)return half4(0);
    // It sets in without a line where the softness begins.
    float covered=min(1.f,all/float(looks))*smoothstep(.6f,2.2f,R);
    return half4(half3(sum/all*covered),half(covered));
}

// MARK: Film and screen

// What the film makes of light. The middle is the curve in which all colours of the wood were made. Above it the
// shoulder is long, and what no paper can show goes up into the room that the screen has.
inline float3 lensFilm(float3 c,float room,float light) {
    c=max(mix(float3(dot(c,float3(.25f,.65f,.10f))),c,1.08f),0.f);
    float3 seen=saturate(c*(2.51f*c+.052f)/(c*(2.50f*c+.62f)+.142f));
    if(room<=1.01f)return seen;
    // How bright it was before the picture was evened out decides. Sunlit birch and a common cloud are white paper. From
    // there on it rises, softly at first, to the sun itself four stops further.
    float over=saturate(log2(max(1e-3f,light))*.25f);
    return seen*(1.f+(room-1.f)*over*sqrt(over));
}
// One look for the whole game. Shade is a little cooler than light, the greens keep to the yellow side and never
// glow, and russet stays russet.
inline float3 lensColour(float3 c,constant LensFrame& l) {
    float3 was=c;
    float y=lensLuma(c), t=saturate(log2(max(y,1e-4f))/7.f+.85f);
    c*=mix(float3(.965f,1.f,1.055f),float3(1.02f,1.f,.965f),t);
    float green=max(0.f,c.g-max(c.r,c.b)), most=max(c.g,1e-4f);
    // The purest greens give the most. Moss at dusk is left as it is.
    c=mix(c,float3(y),.30f*smoothstep(.10f,.55f,green/most));
    c.r+=.11f*green;
    // The last light on red bark is the reddest thing there is. Film rolls it off towards amber.
    float red=saturate((c.r-1.9f*c.g)/max(c.r,1e-4f));
    c=mix(c,float3(y)*float3(1.45f,.93f,.50f),.68f*red);
    // Where that light does not fall, the bark is seen by the sky.
    c=mix(c,float3(y)*float3(1.06f,.98f,.93f),.45f*red*(1.f-smoothstep(.30f,.75f,t)));
    // What opening the shade takes from the depth of a picture, a slightly harder film gives back.
    c*=pow(clamp(y/.20f,.02f,6.f),.10f);
    return max(mix(was,c,l.look.w),0.f);
}
inline float lensHash(uint2 p,uint n) {
    uint x=p.x*1973u+p.y*9277u+n*26699u;
    x=(x^(x>>15))*0x2c1b3c6du;
    x=(x^(x>>12))*0x297a2d39u;
    return float((x^(x>>15))>>8)/16777216.f;
}

// With one sample to a pixel a twig is a row of dots. Where bright meets dark, the light is taken along the edge instead
// (after Lottes, FXAA 2009), and the dots join up.
inline float3 lensJoined(texture2d<float> scene,float2 at,float3 c) {
    float2 one=1.f/float2(scene.get_width(),scene.get_height());
    // Compared as the film shows it, or the sky would drown everything.
    auto shown=[](float3 v) {float y=lensLuma(v);return y/(1.f+y);};
    float a=shown(scene.sample(lensSampler,at-one*.5f).rgb), b=shown(scene.sample(lensSampler,at+one*float2(.5f,-.5f)).rgb),
          d=shown(scene.sample(lensSampler,at+one*float2(-.5f,.5f)).rgb), e=shown(scene.sample(lensSampler,at+one*.5f).rgb), m=shown(c);
    float least=min(m,min(min(a,b),min(d,e))), most=max(m,max(max(a,b),max(d,e)));
    if(most-least<max(.02f,most*.10f))return c;
    float2 way=float2((d+e)-(a+b),(a+d)-(b+e));
    way=clamp(way/(min(abs(way.x),abs(way.y))+max(.03f*(a+b+d+e),.004f)),-6.f,6.f)*one;
    float3 v[4]={scene.sample(lensSampler,at-way*.5f).rgb,scene.sample(lensSampler,at-way/6.f).rgb,
                 scene.sample(lensSampler,at+way/6.f).rgb,scene.sample(lensSampler,at+way*.5f).rgb};
    float3 sum=0.f;
    float all=0.f;
    for(uint k=0;k<4;k++) {
        float w=1.f/(1.f+lensLuma(v[k]));
        sum+=w*v[k];
        all+=w;
    }
    return sum/all;
}
fragment half4 lensFinish(Plate i [[stage_in]],constant LensFrame& l [[buffer(0)]],constant Frame& f [[buffer(1)]],
                          texture2d<float> scene [[texture(0)]],depth2d<float> depth [[texture(1)]],
                          texture2d<float> image [[texture(2)]],texture2d<float> range [[texture(3)]],
                          texture2d<float> close [[texture(4)]],texture2d<float> rays [[texture(6)]],
                          texture2d<float> glow [[texture(7)]],texture2d<float> guide [[texture(8)]]) {
    uint2 at=uint2(i.p.xy);
    float3 c=scene.read(at).rgb;
    if(l.eye.w==-1.f)c=lensJoined(scene,i.at,c);
    float z=lensDepth(depth.read(at));
    float2 size=float2(scene.get_width(),scene.get_height());
    float rim=length(i.screen*float2(.92f,.80f));
    // Far off the lens is a hair out of focus.
    if(l.blur.z>0.f && z>9.f)c=mix(c,image.sample(lensSampler,i.at).rgb,l.blur.z*smoothstep(9.f,34.f,z));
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
    if(l.shaft.x>0.f) {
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
    c=lensFilm(lensColour(c,l),l.look.x,light);
    // Grain as film has it: most in the middle greys, none in black and none in white.
    float grain=lensHash(at,uint(l.look.y))+lensHash(at,uint(l.look.y)+7u)-1.f, y=saturate(lensLuma(c));
    c+=grain*(.0009f+l.tone.w*sqrt(y)*(1.f-y));
    return half4(half3(max(c,0.f)),1);
}
