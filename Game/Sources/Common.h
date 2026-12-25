// What every shader of the wood shares: the frame, the light of the hour, the wind and the shade.
#pragma once
#include <metal_stdlib>
using namespace metal;

// A simulator knows only the pictures 0 to 30. There the wood is all oaks, and what has its place further up moves
// into those of the pine and the birch, and the lichens borrow the clouds. `Renderer.place` does the same on the other side.
#ifdef __APPLE_EMBEDDED_SIMULATOR__
#define HIGH(N) ((N)<40 ? (N)-9 : 9)
#else
#define HIGH(N) N
#endif

struct Vertex { float4 p, n, uv; };
struct Frame {
    float4 eyeTime, rightX, upY, look, light;
    float4 paw[2];
    // Two axes of the plane across the light. W of the second makes metres along the light out of level ones.
    float4 focus, feedback, grid, shoulder[2], sunX, sunY, breeze;
    float4 skyShift;
    // Direct light, light from above and from below. See Daylight.swift.
    float4 sun, skylight, ground;
    // Rain, wet and autumn, then 1 where leaves may fall. See Weather.swift.
    float4 weather;
    // Height of the eye above the forest floor, and the one the far forest is looked up from.
    float4 floor;
    // In a leap the seconds since the edge, and how little one weighs.
    float4 clear;
    // Where the traced maps of the two hands and of the body lie: angle, height and half their size in
    // radians and metres. Then how much each counts, and the room above white. See Tracing.swift.
    float4 lap[3], laid;
    // Degrees that the sun stands above the horizon, how much of the sky is overcast, the mist near
    // the floor, and which way round the sun stands. See Daylight.swift.
    float4 air;
    // The light of the tree about the animal: open sky, light from lit bark, light from lit leaves, and 1
    // while the limbs that throw their traced shade on the trunk are all there.
    float4 about;
    // Straight up in this frame, and the way back into the straight space at the height of the squirrel. Then for the
    // tree the eye is on and for the other one the foot with the number of the first knot, and the knots of its line.
    // TrunkLine.swift says how a trunk grows.
    float4 zenith, home[3], stem[2];
    short2 knots[2][32];
    // The year and the weather, as Season.swift packs them: leaf, buds, colour, falling, then rain, snowing, fog,
    // litter, then wet, snow, frost, thaw, then the way the air goes in x and z, the gust here and in the crowns.
    float4 trees, falls, bark, blowing;
    // The shade of the crown, four layers of the tree that is climbed and four of the other one: the light it was
    // drawn for with its slice in w, then where, and how far it has swayed since. See Dapple.h.
    struct Veil { float4 way, middle, sway; } veil[8];
    // How far up the picture of the wood round about each of the two trees stands, then its sway.
    float4 wood;
    // Snow on the bark: four drifts of the tree the eye is on and four of the other one, then the paw prints, two to a
    // row. SnowMarks in Winter.swift packs them, snowOnBark in Snow.h reads them.
    uint4 drifts[2], prints[12];
    // The fire on the squirrel: heat, how burnt the coat is, embers and seconds since it caught. Then its middle in
    // this frame's space, and how strong its light is on what stands about.
    float4 fire, flame;
};
// Where one draw belongs. Matches Placement in Renderer.swift.
// `dress` is for trees: how far in leaf, buds, how young the leaves are, and how bare it is.
struct Place { float4 origin, spin; uint4 part; float4 tone; uint4 grow; float4 dress; };
struct Raster {
    float4 clip [[position]];
    float3 world;
    float4 normal;
    float4 uv;
    float kind [[flat]];
    float rim;
    // On a tree its place on the straight one, and the lean of the trunk there.
    float3 local;
    half2 lean;
    // Slow things, worked out at the corners: what lies between here and the eye (airAt), and how much
    // sun the wood round about lets through (crownBroad).
    half4 air;
    half broad;
    // Open sky, light from lit bark, light from lit leaves and the sun that far limbs leave, as Tracing.h
    // followed them.
    half4 light;
    // On the trunk of an oak four waves of its bark that take a forearm and more to turn. See oakWaves.
    half4 slow;
#if defined(CHECK_CULLING)
    float collar [[flat]];
#endif
};
struct Sky { float4 p [[position]]; float2 uv; };
// On the start screen the wood behind the animal is a picture of its own, see Stage.h. All of the real one is there from
// the moment the camera glides. StageModel.glides is the same number.
inline float stageThere(constant Frame& f) {return f.look.w>.93f ? 0.f : 1.f;}
constexpr sampler tile(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
constexpr sampler soft(filter::linear, mip_filter::linear, address::repeat);
constexpr sampler leafSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler cmp(coord::normalized, address::clamp_to_edge, filter::linear, compare_func::less_equal);

// MARK: Trunks that bend

// For the rules every trunk is a straight post. A place (x, s, z) of it stands at C(s) + R(s)(x, 0, z): C is the middle
// of the trunk as it grew and R the shortest turn from upright to the way it runs there. All that belongs to a tree
// goes this way in the vertex stage. TrunkLine.swift has the same sums. Change both together.
//
// `at.grow.x` is 0 for what does not bend, 1 on the tree the eye is on and 2 on the other one. `at.grow.y` is 1 for the
// squirrel, its arms and their shade, which are laid out in the straight space at its own height.

// The turn from upright to a trunk that goes `t` aside in a metre, and the way back.
inline float3 leant(float2 t,float3 v) {
    float n=rsqrt(1.f+dot(t,t));
    float3 w=float3(t.y,0,-t.x)*n, c=cross(w,v);
    return v+c+cross(w,c)/(1.f+n);
}
inline float3 upright(float2 t,float3 v) {return leant(-t,v);}
// The same as four numbers, to go before the turn of a leaf or a tuft.
inline float4 leaning(float2 t) {
    float n=rsqrt(1.f+dot(t,t));
    return normalize(float4(t.y*n,0,-t.x*n,1.f+n));
}
inline float4 turnedBy(float4 a,float4 b) {return float4(a.w*b.xyz+b.w*a.xyz+cross(a.xyz,b.xyz),a.w*b.w-dot(a.xyz,b.xyz));}
// The middle of a trunk at a height of the wood, as x and z from its foot, then its lean.
inline float4 trunkLine(uint k,float y,constant Frame& f) {
    float x=clamp((y-f.stem[k].y)*.25f-f.stem[k].w,1.f,29.999f);
    uint i=uint(x);
    float u=x-float(i), v=1.f-u, u2=u*u, u3=u2*u;
    float2 a=float2(f.knots[k][i-1]), b=float2(f.knots[k][i]), c=float2(f.knots[k][i+1]), d=float2(f.knots[k][i+2]);
    float2 place=a*(v*v*v)+b*(3.f*u3-6.f*u2+4.f)+c*(3.f*u2-3.f*u3+3.f*u+1.f)+d*u3;
    float2 tilt=a*(-.5f*v*v)+b*(1.5f*u2-2.f*u)+c*(.5f+u-1.5f*u2)+d*(.5f*u2);
    return float4(place*(1.f/(6.f*4096.f)),tilt*(1.f/(4.f*4096.f)));
}
// Where a place of a straight tree really is. `lean` is what turns with it.
inline float3 grown(float3 p,uint line,constant Frame& f,thread float2& lean) {
    lean=0.f;
    if(line==0)return p;
    float4 l=trunkLine(line-1,p.y,f);
    lean=l.zw;
    float2 foot=f.stem[line-1].xz;
    return float3(foot.x+l.x,p.y,foot.y+l.y)+leant(lean,float3(p.x-foot.x,0,p.z-foot.y));
}
// Close to the squirrel: from the wood into its straight space and back.
inline float3 homeward(float3 p,constant Frame& f) {
    return float3(dot(f.home[0],float4(p,1)),dot(f.home[1],float4(p,1)),dot(f.home[2],float4(p,1)));
}
inline float3 outwardWay(float3 d,constant Frame& f) {return f.home[0].xyz*d.x+f.home[1].xyz*d.y+f.home[2].xyz*d.z;}
inline float3 outward(float3 p,constant Frame& f) {return outwardWay(p-float3(f.home[0].w,f.home[1].w,f.home[2].w),f);}
// The frame of that space lies behind the one of the wood. Renderer.pair puts it there.
inline constant Frame& nearFrame(constant Frame& f) {return (&f)[1];}
inline constant Frame& frameOf(constant Place& at,constant Frame& f) {return at.grow.y>0 ? (&f)[1] : f;}

// Today's light, as in ForestFrame. The time of day is measured as a difference from it, so
// that at noon every correction is exactly nothing.
constant float3 noonSun=float3(3.75f,3.13f,2.30f), noonSky=float3(.75f,.86f,1.04f);
// Lit bark warms what faces it, lit leaves turn it green. In shares of the sun's light.
constant float3 barkGlow=float3(.150f,.108f,.070f), leafGlow=float3(.060f,.098f,.026f);
// On a trunk in a wood a patch of sun is about four times as bright as the shade beside it at midday, and three
// times in a low sun. Leaves in the light pass a good part on, so for them the plain values hold.
inline float3 sunlit(constant Frame& f) {return f.sun.xyz*mix(1.65f,1.25f,f.skylight.w);}
constant float shadeSky=.78f;
// How golden the direct light is. 0 at noon, in the morning and under the moon.
inline float warmth(float3 sun) {
    return saturate(((sun.r-sun.b)/max(sun.r,.001f)-.40f)*3.f);
}
// When the sun is low its last light comes in level between the trunks, under every crown, and warms the
// side that looks that way. The other side is left to the cool sky. Nothing of it by day or by night.
inline float3 lowSun(float3 N,constant Frame& f) {
    float late=warmth(f.sun.xyz);
    if(late<=0.f)return float3(0);
    float side=saturate(.42f+.62f*dot(N,normalize(float3(f.light.x,.12f,f.light.z))));
    return f.sun.xyz*(late*.105f*side*side);
}
// As the light goes, so does colour. First only its strength: copper and rust turn umber. The blue of the
// moon comes last, for blue laid over what is still warm would make it pink. `share` is what goes by night.
inline float3 moonlit(float3 c,float share,constant Frame& f) {
    float night=f.skylight.w;
    float3 hue=mix(float3(1.07f,.98f,.88f),float3(.72f,.98f,1.55f),smoothstep(.65f,1.f,night));
    return mix(c,dot(c,float3(.21f,.72f,.07f))*hue,share*night);
}
// The moon comes in from one side of the picture, from the one where it stands, and a little from the
// front. Straight from its own place it would leave whatever hangs on the dark side of a trunk unseen.
inline float moonSide(float3 N,constant Frame& f) {
    float3 from=f.light.xyz*.5f+f.rightX.xyz*clamp(3.f*dot(f.light.xyz,f.rightX.xyz),-1.f,1.f)-f.look.xyz*.45f+float3(0,.25f,0);
    float lit=saturate(.18f+.82f*dot(N,normalize(from)));
    return lit*lit;
}
// The film. Deep shade comes out nearly as dark as it is, so that it stays readable, and the shoulder
// is long: a leaf against the sky keeps its colour. Black stays black at every hour.
// `room` is how many times brighter than white paper the screen can get, 1 on an ordinary one. Only what
// would be blown out goes up there: the sun, glints, gaps in the crown. The rest stays exactly as it is.
inline float3 finishLightIn(float3 c,float exposure,float room) {
    c=max(c*exposure,0.0f);
    // The camera of Lens.h takes the light as it is and has a film of its own. No sample may outshine a whole patch.
    if(room<0.f)return min(c,96.f);
    // Each colour goes over the shoulder by itself and would turn pale there. This gives back what is lost.
    c=max(mix(float3(dot(c,float3(.25f,.65f,.10f))),c,1.10f),0.f);
    float3 seen=saturate(c*(2.51f*c+.052f)/(c*(2.50f*c+.62f)+.142f));
    if(room<=1.f)return seen;
    float over=saturate((max(c.r,max(c.g,c.b))-1.3f)*.18f);
    return seen*(1.f+(room-1.f)*over*(2.f-over));
}
// Every place that finishes its light has the frame at hand as `f`.
#define finishLight(c,exposure) finishLightIn(c,exposure,f.laid.w)
// What the wood fades into below a high branch.
inline float3 deepMist(constant Frame& f) {
    return mix(f.skylight.xyz*float3(.17f,.24f,.13f)+f.sun.xyz*.015f,float3(.020f,.042f,.085f),f.skylight.w);
}

// The sun's map reaches so many metres each way from its focus. It is dense in the middle and thins
// out evenly to the edge, so that a claw and a limb overhead both have their shade in one picture.
// ClipVolume in Renderer.swift has the same reach.
constant float shadowReach=6.5f, shadowPull=.30f, shadowDepth=.071f;
inline float2 shadowSquash(float2 u) { return u*(1.f+shadowPull)/(abs(u)+shadowPull); }
inline float3 shadowNdc(float3 p,constant Frame& f) {
    float3 L=f.light.xyz;
    float3 A=normalize(cross(f.zenith.xyz,L));
    float3 B=cross(L,A);
    float3 v=p-f.focus.xyz;
    return float3(shadowSquash(float2(dot(v,A),dot(v,B))/shadowReach),.5f-dot(v,L)*shadowDepth);
}
// At a given height the two actual trunk triangles form a pair of segments.
// Intersect the radial ray with the relevant segment. Interpolating in UV alone
// would leave the claw floating on the chord, most visibly beside a branch.
inline float surfaceRadius(float angle,float height,constant Frame& f,device const float* radii) {
    constexpr float tau=6.28318530718f;
    float x=fract(angle/tau+.5f)*f.grid.x;
    float y=clamp((height-f.grid.z)*f.grid.w,0.f,f.grid.y-.001f);
    uint stride=uint(f.grid.x)+1;
    uint k=uint(y)*stride+uint(x);
    float a=radii[k], b=radii[k+1], c=radii[k+stride], d=radii[k+stride+1];
    float step=tau/f.grid.x, v=fract(y);
    float left=sin(fract(x)*step),right=sin((1.f-fract(x))*step);
    if(right*b*(1-v) >= left*c*v)
        return sin(step)*mix(a,c,v)*b/(left*a+right*b);
    return sin(step)*mix(b,d,v)*c/(left*c+right*d);
}

// The wind, as OakBreeze in Oak.swift has it. Change both together.
constant float3 bearing=float3(.829f,0,.559f);
inline float gustAt(float time,float3 p) {
    float along=dot(p.xz,bearing.xz), r=length(p.xz);
    float open=1.f-.82f*smoothstep(-.2f,.75f,along/max(.01f,r))*(1.f-smoothstep(1.4f,3.8f,r));
    float t=time-along/3.2f;
    float swell=sin(t*.47f+5.3f)+.7f*sin(t*.761f+4.23f)+.45f*sin(t*.2113f+.23f);
    return open*smoothstep(-.3f,1.5f,swell);
}
inline float3 bendOak(float4 weight,float4 clock) {
    if(weight.x<=0.f)return float3(0);
    float time=clock.x/1.13f;
    float3 p=weight.ywz/weight.x;
    float lift=saturate((p.y+2.f)/17.f);
    float a=.054f+.047f*lift, b=.012f+.015f*lift;
    float g=gustAt(time-.45f*weight.x,p);
    float phase=-p.x*.82f-p.z*.37f+p.y*.43f;
    float ripple=p.z*1.12f-p.x*1.36f+p.y*.29f;
    float main=a*(.4f*g+(.1f+.38f*g)*sin(1.13f*time+phase));
    float across=a*.2f*g*sin(1.87f*time+1.3f*phase);
    float fine=b*(.15f+.85f*g)*sin(2.74f*time+ripple);
    // A leap that ends on the trunk runs up it and shakes what grows there. ViewPose.shiver in Flight.swift.
    if(clock.y>0.f)fine+=clock.y*exp2(-abs(p.y-clock.z)*.17f)*sin(clock.w*46.f-abs(p.y-clock.z)*1.6f+3.f*phase);
    return float3(bearing.x*main-bearing.z*across+.6f*fine,
                  -.13f*main+.8f*fine,
                  bearing.z*main+bearing.x*across+.5f*fine)*weight.x;
}
// How much of the map one metre takes up here, along both of its sides.
inline float2 shadowScale(float2 q) {
    // The way back out of shadowSquash.
    float2 u=abs(q)*shadowPull/(1.f+shadowPull-abs(q))+shadowPull;
    return .5f*(1.f+shadowPull)*shadowPull/(u*u*shadowReach);
}
// A thing that comes in or goes out grain by grain. `there` is how much of it is there. Where a pixel
// has several samples each takes a step of its own, so the grain is as many times as faint. Returns the
// share of the pixel to cover, 0 for none.
inline float grained(float2 at,float there,constant Frame& f) {
    if(there>=1.f)return 1.f;
    float grain=fract(52.9829189f*fract(dot(at,float2(.06711056f,.00583715f))));
    return f.feedback.w<0.f ? floor(saturate(there)*-f.feedback.w+grain)/-f.feedback.w : (grain<there ? 1.f : 0.f);
}
// The map also holds limbs far above, with an edge that is much too hard. What stands so many metres or more up
// the light is left to the layers of Dapple.h. A place further out in the crown has the next layer to wait for.
constant float veilFrom[5]={.5f,1.2f,2.3f,3.9f,8.f};
// The layers belong to the straight tree, so the light is taken into its space too.
inline float3 homeLight(constant Frame& f) {return float3(dot(f.home[0].xyz,f.light.xyz),dot(f.home[1].xyz,f.light.xyz),dot(f.home[2].xyz,f.light.xyz));}
inline float alongLight(float2 p,constant Frame& f) {float3 L=homeLight(f);return dot(p,L.xz)/max(1e-4f,1.f-L.y*L.y);}
inline float mapReach(float3 p,constant Frame& f) {
    p=homeward(p,f);
    if(dot(p.xz,p.xz)>9.f)return 1.3f;
    float s=alongLight(p.xz,f);
    for(uint k=1;k<4;k++)if(veilFrom[k]-s>.15f)return veilFrom[k]-s;
    return 6.f;
}
// 1 for what throws its shade in the map, 0 for what a layer has.
inline float mapHas(float gap,float reach) {return 1.f-smoothstep(reach,reach+.3f,gap);}
inline float shadowEdge(float2 q) { return 1.f-smoothstep(.93f,.995f,max(abs(q.x),abs(q.y))); }
constant float shadowTexel=1.f/1536.f;
inline float visibility(float3 p,constant Frame& f,depth2d<float> map) {
    float3 q=shadowNdc(p,f);
    float2 st=q.xy*float2(.5,-.5)+.5;
    float2 o=float2(.92f,.47f)*shadowTexel;
    float bias=.00012;
    float s=map.sample_compare(cmp,st+o,q.z-bias)+map.sample_compare(cmp,st-o,q.z-bias);
    s+=map.sample_compare(cmp,st+float2(-o.y,o.x),q.z-bias)+map.sample_compare(cmp,st+float2(o.y,-o.x),q.z-bias);
    if(s>=3.99f)return 1.f;
    constexpr sampler plain(coord::normalized,address::clamp_to_edge,filter::nearest);
    float4 z=map.gather(plain,st), hit=step(z,float4(q.z-bias));
    float gap=(q.z-dot(z,hit)/max(1.f,dot(hit,float4(1))))/shadowDepth;
    return mix(1.f,.25f*s,shadowEdge(q.xy)*mapHas(gap,mapReach(p,f)));
}
// One look at the map, for those that take several of their own round about.
inline float glimpse(float3 p,constant Frame& f,depth2d<float> map) {
    float3 q=shadowNdc(p,f);
    return mix(1.f,map.sample_compare(cmp,q.xy*float2(.5,-.5)+.5,q.z-.00012f),shadowEdge(q.xy));
}
// The same on bark that looks towards `N`, with the soft edge that the width of the sun gives: sharp
// where the thing that throws it is near, and wide below a high limb.
inline float softVisibility(float3 p,float3 N,constant Frame& f,depth2d<float> map) {
    constexpr sampler plain(coord::normalized,address::clamp_to_edge,filter::nearest);
    float3 L=f.light.xyz, A=normalize(cross(f.zenith.xyz,L)), B=cross(L,A);
    float3 q=shadowNdc(p,f);
    float inside=shadowEdge(q.xy);
    if(inside<=0.f)return 1.f;
    float2 st=q.xy*float2(.5,-.5)+.5, scale=shadowScale(q.xy);
    // The bark itself rises towards the sun on one side. Metres of light way for a metre across.
    float2 rise=clamp(-float2(dot(N,A),dot(N,B))/max(dot(N,L),.12f),-6.f,6.f);
    // Where, in metres across the light, to look for what stands in the way.
    constexpr float wide=.011f;
    constexpr float2 look[4]={float2(.92f,.38f),float2(-.38f,.92f),float2(-.92f,-.38f),float2(.38f,-.92f)};
    float gap=0.f, count=0.f;
    for(uint k=0;k<4;k++) {
        float2 m=look[k]*wide;
        float over=(q.z-map.sample(plain,st+m*scale*float2(1,-1)))/shadowDepth-max(0.f,dot(m,rise))-.004f;
        if(over>0.f){gap+=over;count+=1.f;}
    }
    float4 here=(q.z-map.gather(plain,st))/shadowDepth-.004f;
    float4 hit=step(0.f,here);
    gap+=dot(here,hit);
    count+=dot(hit,float4(1));
    if(count==0.f)return 1.f;
    inside*=mapHas(gap/count,mapReach(p,f));
    if(inside<=0.f)return 1.f;
    // Shade all round is shade through and through.
    if(count==8.f)return 1.f-inside;
    // Never finer than the map itself.
    float2 least=1.1f*shadowTexel/scale;
    float2 reach=max(least,min(wide,.0105f*gap/count));
    float s=0.f;
    constexpr float2 disc[8]={float2(.35f,.12f),float2(-.12f,.35f),float2(-.35f,-.12f),float2(.12f,-.35f),
                              float2(.60f,-.72f),float2(.72f,.60f),float2(-.60f,.72f),float2(-.72f,-.60f)};
    for(uint k=0;k<8;k++) {
        float2 m=disc[k]*reach;
        s+=map.sample_compare(cmp,st+m*scale*float2(1,-1),q.z-(.0017f+max(0.f,dot(m,rise)))*shadowDepth);
    }
    return mix(1.f,.125f*s,inside);
}

// MARK: Air

// Where the glow of the sky comes from. That is the true sun, also when it has all but set, and later the moon.
constant float3 moonWay=float3(-.6894f,.5878f,.4235f);
inline float3 sunTrue(constant Frame& f) {
    float high=f.air.x*.01745329f, c=cos(high);
    return float3(sin(f.air.w)*c,sin(high),cos(f.air.w)*c);
}
inline float3 sunWay(constant Frame& f) {return f.air.x<-6.f ? f.light.xyz : sunTrue(f);}
// How much a mist that lies on the floor hides between the eye and a place `above` it. It thins out upwards.
inline float mistShare(float range,float above,constant Frame& f) {
    constexpr float thin=.55f;
    float a=max(0.f,above)*thin, b=max(0.f,f.floor.x)*thin, d=b-a;
    float mean=abs(d)<.02f ? exp(-a) : (exp(-a)-exp(-b))/d;
    return 1.f-exp(-.11f*f.air.z*mean*max(0.f,range-1.5f));
}
// It is water and no leaf colours it: as pale as the light that falls into it from above.
inline float3 mistColour(constant Frame& f) {
    float grey=dot(f.skylight.rgb,float3(.25f,.62f,.13f));
    return mix(float3(grey),f.skylight.rgb,.55f)*.37f+f.sun.rgb*mix(.042f,.012f,f.skylight.w);
}

// The colour of the air between the trees at this hour, looking along `d` through `range` metres.
// Under the sun it is lit by the leaves round about, warm and green, and only turns blue far away.
// The grey mist is for rain, for the ends of the day and for the night.
inline float3 airColour(float3 d,float range,constant Frame& f) {
    float day=1.f-f.skylight.w;
    float3 mist=f.skylight.rgb*mix(float3(.30f),float3(.20f,.26f,.24f),day)+f.sun.rgb*mix(.030f,.022f,day);
    float fair=day*day*(1.f-.8f*f.weather.x);
    // Mist and falling snow are lit through and through, and without leaves nothing makes the air green.
    float thick=max(f.falls.z,.7f*f.falls.y), bare=1.f-f.trees.x;
    mist=mix(mist,f.skylight.rgb*.62f+f.sun.rgb*.030f,day*thick);
    fair*=1.f-thick;
    float3 close=f.skylight.rgb*mix(float3(.16f,.24f,.10f),float3(.27f,.27f,.26f),bare)+f.sun.rgb*mix(float3(.058f,.067f,.026f),float3(.050f,.047f,.040f),bare);
    float3 off=f.skylight.rgb*mix(float3(.24f,.34f,.29f),float3(.37f,.38f,.38f),bare)+f.sun.rgb*mix(float3(.042f,.052f,.046f),float3(.050f,.050f,.049f),bare);
    float3 air=mix(mist,mix(close,off,smoothstep(12.f,55.f,range)),fair);
    float sun=saturate(dot(d,sunWay(f))), s2=sun*sun, s6=s2*s2*s2, s24=s6*s6*s6*s6;
    // Lit air round the sun, wide and without an edge.
    air+=f.sun.rgb*f.sun.w*(.030f*s6+.075f*s24)*(1.f-.6f*f.skylight.w);
    return air;
}
// How much of what stands `range` metres off is lost in it. It is a little thicker over the floor.
inline float airShare(float range,float above) {
    float damp=1.f+.7f*exp(-.25f*max(0.f,above));
    return 1.f-exp(-.0062f*damp*max(0.f,range-3.f));
}
// The same with mist and falling snow. Season.veil says how much they may take from a limb, and this stays below it.
inline float hazeShare(float range,float above,constant Frame& f) {
    return 1.f-(1.f-airShare(range,above))*exp(-.050f*min(1.f,f.falls.z+.30f*f.falls.y)*max(0.f,range-1.f));
}
// All that lies between the eye and a place in the wood: multiply by w, then add the rest. Everything
// that is drawn takes it from here, so that one tree does not stand in a mist of its own.
inline float4 airAt(float3 p,constant Frame& f) {
    float3 way=p-f.eyeTime.xyz;
    float range=length(way), above=dot(way,f.zenith.xyz)+f.floor.x;
    way/=max(range,1e-4f);
    float share=hazeShare(range,above,f), mist=mistShare(range,above,f);
    float4 a=float4(airColour(way,range,f)*(share*(1.f-mist))+mistColour(f)*mist,(1.f-share)*(1.f-mist));
    // Lower down it is darker and damper, darkest where a trunk enters the floor.
    if(above<3.f) {
        a.w*=1.f-.55f*exp(-1.9f*max(0.f,above));
        float deep=(1.f-exp(-.007f*range))*smoothstep(3.f,10.f,f.floor.x)*(1.f-max(0.f,above)/3.f);
        a=float4(a.rgb*(1.f-deep)+deepMist(f)*deep,a.w*(1.f-deep));
    }
    // The glare of the sun itself spills over what stands before it.
    float sun=saturate(dot(way,sunWay(f))), s4=sun*sun*sun*sun, s16=s4*s4*s4*s4;
    float3 glare=mix(float3(.98f,.76f,.42f),float3(.40f,.56f,.90f),f.skylight.w);
    a.rgb+=glare*(s16*s16*s16*s16*.07f*f.sun.w*smoothstep(1.f,7.f,range));
    return a;
}

float3 surfaceU(float3 dx, float3 dy, float2 tx, float2 ty,float3 fallback) {
    float det=tx.x*ty.y-ty.x*tx.y;
    float3 direction = (dx*ty.y-dy*tx.y)*(det<0?-1.f:1.f);
    return dot(direction,direction)>1e-26f ? normalize(direction) : fallback;
}

// What a material hands to the light in scenePixel.
struct Surface {
    float3 base, normal, glow=0;
    float ao, rough=.84f, fuzz=0, transmission=0, coverage=1;
    // The share of the sun that the bark's own plates let through.
    float furrow=1;
    // A leaf's midrib, and where its blade is thin.
    float rib=0, thin=0;
};
// Where a pixel lies, for its material. `own` is its place on its own tree. The rest are the
// changes of place and chart from one pixel to the next.
struct Spot {
    // On wood all of it is as the straight tree has it, and so is the way to the sun.
    float3 own, view, dx, dy, light;
    float2 tx, ty, rx, ry;
};
// How rain changes a material: how much deeper its colour gets, how smooth and how shiny.
struct Wetness { float dim=.2f, gloss=.3f, shine=.5f; };

// Drops and loose leaves: flat pieces that are worked out from their number, the clock and the eye.
struct Mote {
    float4 clip [[position]];
    float2 uv;
    float4 tone;
    float3 normal;
    float kind [[flat]];
};
inline float4 chance(uint n,uint salt) {
    uint4 x=uint4(n,n^0x5bd1e995u,n+0x9e3779b9u,n*2654435761u)+salt*uint4(1013904223u,1664525u,69069u,362437u);
    x=(x^(x>>16))*0x7feb352du;
    x=(x^(x>>15))*0x846ca68bu;
    return float4((x^(x>>16))>>8)/16777216.f;
}
// View units: the same length across and up, before the frame of the screen.
inline float2 onView(float3 d,constant Frame& f) {
    return float2(dot(d,f.rightX.xyz),dot(d,f.upY.xyz))/dot(d,f.look.xyz);
}
inline float4 seen(float2 view,float z,constant Frame& f) {
    return float4(view/float2(f.rightX.w,f.upY.w)*z,z*1.0002f-.008f,z);
}

#include "Dapple.h"
