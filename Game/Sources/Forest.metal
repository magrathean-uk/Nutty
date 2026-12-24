#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 p, n, uv; };
struct Frame {
    float4 eyeTime, rightX, upY, look, light;
    float4 paw[2];
    float4 focus, feedback, grid, shoulder[2], sunX, sunY, breeze;
    float4 skyShift;
    // Direct light, light from above and from below. See Daylight.swift.
    float4 sun, skylight, ground;
    // Rain, wet and autumn, then 1 where leaves may fall. See Weather.swift.
    float4 weather;
    // Height of the eye above the forest floor, and the one the far forest is looked up from.
    float4 floor;
};
// Where one draw belongs. Matches Placement in Renderer.swift.
struct Place { float4 origin, spin; uint4 part; float4 tone; };
struct Raster {
    float4 clip [[position]];
    float3 world;
    float4 normal;
    float4 uv;
    float kind [[flat]];
    float rim;
    float3 local;
    float parting;
#if defined(CHECK_CULLING)
    float collar [[flat]];
#endif
};
struct Sky { float4 p [[position]]; float2 uv; };
constexpr sampler tile(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
constexpr sampler soft(filter::linear, mip_filter::linear, address::repeat);
constexpr sampler leafSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler cmp(coord::normalized, address::clamp_to_edge, filter::linear, compare_func::less_equal);

// Today's light, as in ForestFrame. The time of day is measured as a difference from it, so
// that at noon every correction is exactly nothing.
constant float3 noonSun=float3(3.75f,3.13f,2.30f), noonSky=float3(.75f,.86f,1.04f);
// How golden the direct light is. 0 at noon, in the morning and under the moon.
inline float warmth(float3 sun) {
    return saturate(((sun.r-sun.b)/max(sun.r,.001f)-.40f)*3.f);
}
float3 finishLight(float3 c,float exposure) {
    c=max(c*exposure,0.0f);
    float3 shown=saturate(c*(2.51f*c+0.03f)/(c*(2.43f*c+0.59f)+0.14f));
    // When the eye is opened up for dusk and night, a thin cold veil keeps the blacks from
    // closing: the next branch and its open side must stay readable on a phone.
    return shown+float3(.009f,.012f,.024f)*saturate((exposure-1.f)*7.f)*(1.f-shown);
}

vertex Sky skyVertex(uint i [[vertex_id]]) {
    float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1);
    return {float4(p,0.99999,1),p};
}
// All rays use the same world basis as the projected wood. The distant
// forest has depth, so climbing changes the outline against the sky. The
// sun stays at infinity. Only the leaves and cloud layer move in the wind.
inline float3 skyRay(float2 screen,constant Frame& f) {
    return normalize(f.look.xyz + screen.x*f.rightX.xyz*f.rightX.w + screen.y*f.upY.xyz*f.upY.w);
}
// The photograph shows a round clearing with a level floor, taken 1.5 m above it. Heights are
// squeezed as the eye rises, but the floor keeps its true place below. `ground` is the distance
// to it along the ray, or 0 where the ray ends in the trees.
inline float3 crownRay(float3 d,constant Frame& f,thread float& ground) {
    float3 o = float3(f.eyeTime.x+f.skyShift.x,f.floor.y-1.5f,f.eyeTime.z+f.skyShift.z);
    float3 v = d.y<0.f ? normalize(float3(d.x,d.y*f.floor.y/f.floor.x,d.z)) : d;
    float along = dot(v,o);
    float distance = sqrt(max(0.f,along*along+36.f*36.f-dot(o,o)))-along;
    float3 p = o+v*distance;
    ground = 0;
    if(p.y<-1.5f && v.y<0.f) {
        ground = f.floor.x/-d.y;
        return normalize(o+v*(f.floor.y/-v.y));
    }
    float wave = dot(p,float3(-.29f,.16f,-.12f));
    float t = f.eyeTime.w*1.13f;
    float sway = sin(t+wave)*.108f+sin(2.f*t+p.z*.44f)*.037f;
    p.xz += float2(sway,.35f*sway+.031f*sin(2.f*t+p.x*.38f))*smoothstep(-1.5f,2.f,p.y);
    return normalize(p);
}
// What the wood fades into below a high branch.
inline float3 deepMist(constant Frame& f) {
    return mix(f.skylight.xyz*float3(.17f,.24f,.13f)+f.sun.xyz*.015f,float3(.020f,.042f,.085f),f.skylight.w);
}
inline float cloudCover(float3 ray, float t, texture2d<float> pattern) {
    // Intersect a high horizontal deck. No texture seam at the zenith.
    float2 q = ray.xz/max(.24f,ray.y)*.043f-float2(.00065f,.00024f)*t;
    float rough = pattern.sample(soft,q,level(0)).r*.56f
                + pattern.sample(soft,q*2.13f+.237f,level(0)).r*.28f
                + pattern.sample(soft,q*5.47f+.53f,level(0)).r*.16f;
    return smoothstep(.46f,.73f,rough);
}
inline float2 panorama(float3 dir) {
    return float2(atan2(dir.z,dir.x)*0.15915494f+0.5f,acos(clamp(dir.y,-1.f,1.f))*0.31830989f);
}
// The floor in front of the camera, 2.2 to 6.8 m away, as a tile that mirrors into the next.
inline float3 floorTile(float2 at,float fine,texture2d<float> sky) {
    float2 m=abs(fract(at)*2.f-1.f);
    return sky.sample(soft,panorama(normalize(float3(mix(-2.3f,2.3f,m.x),-1.5f,mix(2.2f,6.8f,m.y)))),level(fine)).rgb;
}
fragment half4 skyPixel(Sky i [[stage_in]],constant Frame& f [[buffer(1)]],
                        texture2d<float> sky [[texture(3)]],texture2d<float> pattern [[texture(9)]]) {
    float ground;
    float3 d=skyRay(i.uv,f), dir=crownRay(d,f,ground);
    float3 env=sky.sample(soft,panorama(dir),level(.12f+1.6f*f.look.w)).rgb;
    if(f.look.w>0.f) {
        // Behind the squirrel on the start screen the wood is out of focus: two rings of taps
        // on the disc of a wide lens.
        float3 a=normalize(cross(dir,float3(.13f,.98f,.15f))), b=cross(dir,a);
        for(uint k=0;k<12;k++) {
            float turn=2.3999632f*float(k)+.4f, reach=(k<4 ? .011f : .021f)*f.look.w;
            env+=sky.sample(soft,panorama(normalize(dir+(a*cos(turn)+b*sin(turn))*reach)),level(1.6f)).rgb;
        }
        env/=13.f;
    }
    if(ground>0.f && f.floor.x>1.5f) {
        // From above, the photograph only has a grazing view of the floor further out. Lay the
        // well seen patch in front of the camera there instead, mirrored from tile to tile.
        float2 at=f.eyeTime.xz+f.skyShift.xz+d.xz*ground;
        float fine=max(.12f,log2(ground*.12f));
        float3 near=floorTile(at*.108f+float2(.21f,.37f),fine,sky);
        // A second lay of it, turned and larger, breaks up the mirror images.
        float2 turned=float2(at.x*.809f-at.y*.588f,at.x*.588f+at.y*.809f);
        near=mix(near,floorTile(turned*.071f+.4f,fine,sky),smoothstep(.40f,.62f,pattern.sample(soft,at*.037f,level(0)).r));
        near*=.36f+.86f*pattern.sample(soft,at*.019f+.3f,level(1)).r;
        env=mix(env,near,smoothstep(1.5f,5.f,f.floor.x)*smoothstep(2.5f,6.f,length(at)));
    }
    float sun=saturate(dot(d,f.light.xyz));
    float clouds=max(cloudCover(d,f.eyeTime.w,pattern),.92f*f.weather.x);
    // The photograph is of a day. The hour is told by grading it, the sky behind it and the glow.
    float warm=warmth(f.sun.xyz), night=f.skylight.w, low=1.f-saturate(d.y);
    float3 dSun=f.sun.xyz-noonSun, dSky=f.skylight.xyz-noonSky;
    float3 zenith=mix(float3(.090f,.29f,.75f),float3(.10f,.17f,.50f),warm);
    float3 horizon=mix(float3(.64f,.84f,1.06f),float3(1.30f,.62f,.26f),warm);
    float3 blue=mix(zenith,horizon,1.f-d.y);
    float3 skyc=mix(blue,mix(float3(.77f,.91f,1.03f),float3(1.35f,.74f,.46f),warm),clouds*.82f);
    skyc=mix(skyc,mix(float3(.84f,1.02f,1.35f),float3(1.50f,.92f,.44f),warm),pow(sun,22.f)*saturate(f.sun.w));
    skyc*=max(1.f+dSky*.85f,0.f);
    // The distant leaves take the colour of the sun and of the sky.
    float3 wood=env*float3(.65f,.82f,.52f)*max(1.f+dSun*.14f+dSky*.50f,0.f);
    wood*=mix(float3(1),float3(1.22f,.90f,.58f),warm);
    float open=smoothstep(.53f,.98f,min(env.r,env.b));
    if(night>0.f) {
        // Deep blue overhead, paler behind the trunks so that the near wood stands out black.
        float3 dark=mix(float3(.012f,.028f,.088f),float3(.060f,.115f,.215f),low*low);
        dark=mix(dark,float3(.100f,.145f,.235f),clouds*.55f);
        // Moonlit leaves lose their green. Mist gathers between the far trunks.
        float lum=dot(env,float3(.21f,.72f,.07f));
        float3 pale=float3(.004f,.009f,.020f)+lum*float3(.035f,.068f,.120f)
                    +float3(.008f,.018f,.034f)*smoothstep(.45f,1.f,low);
        wood=mix(wood,pale,night);
        // A few stars between the crowns, none until the light has nearly gone. Only open sky
        // pays for the search.
        if(night>.55f && open>0.f) {
            float3 q=d*48.f, cell=floor(q);
            float3 h=fract(cell*float3(.1031f,.1030f,.0973f));
            h+=dot(h,h.yxz+33.33f);
            h=fract((h.xxy+h.yxx)*h.zyx);
            float3 away=cell+.3f+.4f*h-q;
            away-=d*dot(away,d);
            float star=step(.93f,fract(h.x*7.31f+h.y*3.17f))*(1.f-smoothstep(.05f,.14f,length(away)));
            dark+=float3(.55f,.65f,.85f)*star*(.25f+h.z)*(1.f-clouds)*smoothstep(.55f,.95f,night);
        }
        // An afterglow stays low down while the sky above it turns.
        skyc=mix(skyc,dark,night*(1.f-.75f*warm*saturate(low*1.6f)));
    }
    float3 c=mix(wood,skyc,open);
    if(d.y<0.f) {
        // Roots shade the floor where they enter it.
        if(ground>0.f) {
            float2 at=f.eyeTime.xz+d.xz*ground;
            c*=1.f-.7f*exp(-2.6f*max(0.f,length(at)-.42f))*(1.f-smoothstep(4.f,12.f,f.floor.x));
        }
        // From high up the wood goes down into mist.
        float away=ground>0.f ? ground : 36.f;
        float depth=smoothstep(3.f,10.f,f.floor.x)*smoothstep(0.f,.4f,-d.y);
        c=mix(c,deepMist(f),depth*(1.f-exp(-.007f*away)));
    }
    float3 tint=mix(mix(float3(1,.82f,.49f),float3(1,.56f,.20f),warm),float3(.55f,.70f,1.f),night*(1.f-warm));
    c+=tint*(pow(sun,58.f)*.40f+pow(sun,1200.f)*4.5f)*f.sun.w;
    return half4(half3(finishLight(c,f.ground.w)),1);
}

float3 shadowNdc(float3 p,constant Frame& f) {
    float3 L=f.light.xyz;
    float3 A=normalize(cross(float3(0,1,0),L));
    float3 B=cross(L,A);
    float3 v=p-f.focus.xyz;
    return float3(dot(v,A)/2.05f,dot(v,B)/2.05f,.5f-dot(v,L)*.071f);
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
// Signed displacement across the bark in radians. A rounded boundary
// keeps the elbow from snapping at a tangent to a branch. Reserve
// 18.5 mm for the coat and ease the last 13.5 mm of travel.
inline float archOffset(float angle,float height,float overlap,constant Frame& f) {
    float total=0.f;
    for(uint i=0;i<2;i++){
        float4 b=f.shoulder[i];
        if(b.z<=0.f)continue;
        float x=angle-b.x;
        float y=max(0.f,abs((height-b.y)*b.w)-overlap);
        float reach=1.f-smoothstep(.38f,1.45f,y);
        float edge=b.z*max(0.f,1.f-.42f*y*y);
        float push=edge+.0185f*f.feedback.z-abs(x);
        constexpr float band=.045f;
        float u=saturate((push+band)*(.5f/band));
        total+=reach*(band*u*u+max(0.f,push-band))*clamp(x*5.f,-1.f,1.f);
    }
    return total;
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
    return float3(bearing.x*main-bearing.z*across+.6f*fine,
                  -.13f*main+.8f*fine,
                  bearing.z*main+bearing.x*across+.5f*fine)*weight.x;
}
// Turn a blade about its stalk, where the movement is nothing.
inline Vertex bladeSway(Vertex v,float time,float4 weight) {
    if(weight.x<=0.f)return v;
    float wave=(v.p.w-6.f)*2.f, colour=v.uv.z;
    float stiff=.7f+.7f*fract(wave*7.31f+colour*3.7f);
    float t=time*(.78f+.5f*fract(wave*13.73f+colour*5.3f));
    float shift=6.2831853f*fract(wave*3.17f+colour*11.9f);
    float lag=.45f*weight.x+.35f*fract(wave*5.9f+colour*8.7f)+(v.uv.y>.5f ? .5f : 0.f);
    float g=gustAt(time-lag,weight.ywz/weight.x);
    float force=(.2f+.8f*g)*(.45f+.55f*min(1.f,4.f*weight.x))/stiff;
    float swing=sin(2.17f*t+shift)+.45f*sin(3.53f*t+2.f*shift);
    float flutter=sin(8.9f*t+3.f*shift)*g;
    float twist=force*(.18f*sin(2.83f*t+1.7f*shift)+.05f*flutter);
    float3 n=v.n.xyz;
    float3 move=n*(force*(.008f*swing+.0035f*flutter));
    move+=float3(-n.z,0,n.x)*(force*.005f*sin(1.31f*t+1.7f*shift));
    move+=bearing*(.006f*g/stiff);
    move+=n*((v.n.w-.5f)*.25f*twist);
    v.p.xyz+=move*v.uv.w;
    v.n.xyz=normalize(n+force*float3(.14f*swing,.12f*flutter,-.1f*swing)+float3(0,0,.4f*twist));
    return v;
}
inline Vertex moveOak(Vertex v,constant Frame& f,device const float4* weights,uint i) {
    // Only the bough and foliage meshes have a table of ring motions.
    if(v.p.w>=6.f && v.p.w<7.f)
        v=bladeSway(v,f.breeze.x/1.13f,weights[i]);
    if((v.p.w>=1.f && v.p.w<2.f) || v.p.w>=6.f)
        v.p.xyz+=bendOak(weights[i],f.breeze);
    return v;
}

inline Raster place(Vertex v,constant Frame& f,uint object,device const float* radii,float3 foot=float3(0)) {
    float3 p=v.p.xyz;
    float3 n=v.n.xyz;
    float parting=0;
    if(object>0) {
        float4 a=f.paw[object-1];
        // The digits draw in on recovery. Use the same deformation in the
        // shadow pass so the claws and their shadows meet on contact.
        // The metacarpals turn slightly inwards as a group. Leave the
        // elbows alone. The bend stays fixed while the palm carries weight.
        float swivel = smoothstep(-.036f,.001f,p.y);
        float gain = object==1 ? .139173f : -.139173f;
        p.xy=mix(p.xy,p.xy*.990268f+float2(p.y,-p.x)*gain,swivel);
        n.xy=mix(n.xy,n.xy*.990268f+float2(n.y,-n.x)*gain,swivel);
        float curl=saturate(a.w/0.012f);
        float digit=smoothstep(0.006f,0.028f,p.y)*curl;
        p.x*=1.f-.19f*digit;
        p.z+=.0038f*digit + .002f*curl*smoothstep(.002f,.035f,-p.y);
        p.y-=.002f*digit;
        // Guard hairs bend from their roots, which stay put, and claws never
        // move. The air is the gust beside the squirrel and the paw's own
        // reach, which parts the coat towards the elbow.
        if(v.p.w==2.f || v.p.w==5.f) {
            float3 near=float3(sin(f.feedback.x)*.32f,a.y,cos(f.feedback.x)*.32f);
            float3 wind=bearing*gustAt(f.eyeTime.w,near);
            float reach=saturate(a.w/.012f);
            float own=fract(v.uv.z*37.3f);
            float flick=.8f+.2f*sin(f.eyeTime.w*(8.3f+3.1f*own)+own*6.2831853f);
            float3 air=float3(wind.x*cos(a.x)-wind.z*sin(a.x),0,wind.x*sin(a.x)+wind.z*cos(a.x))*flick;
            air.y-=reach;
            float wrist=1.f-.7f*smoothstep(-.012f,.012f,p.y);
            parting=saturate(length(air))*wrist;
            if(v.p.w==5.f) {
                float bend=v.uv.w*v.uv.w;
                // Against bark the outer hairs lie down. They are up again at the
                // top of the swing, a little over 0.1 s after the paw leaves.
                float flat=(1.f-smoothstep(0.f,.012f,a.w))*(1.f-smoothstep(.004f,.018f,p.z));
                float3 move=air*(.0021f*wrist*(.65f+.7f*own))+float3(0,-.0008f,-.0012f)*flat;
                float floor=min(p.z,.00005f);
                p+=move*bend;
                p.z=max(p.z,floor);
            }
        }
        // The loaded paw is anchored to a specific piece of bark. Move the
        // proximal end with the squirrel so it cannot swing through the eye.
        float shoulder=smoothstep(.017f,.137f,-p.y);
        float side=object==1 ? -1.f : 1.f;
        float home=f.feedback.x+side*.145f;
        // The elbow sits 90 mm behind the paw. Shift the upper arm
        // first so the wrist does not have to clear the root by itself.
        bool nearBranch=f.shoulder[0].z+f.shoulder[1].z>0.f;
        if(nearBranch)home+=.52f*archOffset(home+side*.010f*f.feedback.z,a.y-.090f,0.f,f);
        float axis=mix(a.x,home,shoulder);
        float height=p.y+a.y;
        if(nearBranch && p.y<.001f){
            float centre=side*.010f*smoothstep(0.f,.09f,-p.y);
            // Spread any remaining clearance along the whole forearm.
            // Keep the loaded palm, digits and tips fixed on the bark.
            float push=archOffset(axis+centre*f.feedback.z,height,.070f,f);
            axis+=smoothstep(-.001f,.095f,-p.y)*push;
        }
        float angle=axis+p.x*f.feedback.z;
        float3 r=float3(sin(angle),0,cos(angle));
        float3 t=float3(r.z,0,-r.x);
        float radius=mix(a.z,f.feedback.y,shoulder);
        float surface=surfaceRadius(angle,height,f,radii);
        if(p.y>-.037f){
            float follow=smoothstep(-.037f,-.009f,p.y)*(1-.78f*smoothstep(.0025f,.016f,p.z));
            radius=mix(radius,surface,follow);
            // A claw enters the surface by a quarter of a millimetre at full load.
            if(v.p.w==3.f) p.z-=.00025f*(1.f-curl);
        }
        float lift=a.w*(1.f-.45f*saturate(-p.y*9.f));
        float outer=radius+p.z+lift;
        if(p.y<-.010f) {
            // Fur compresses against a high ridge under the wrist.
            float rest=outer-surface-.00009f;
            float u=saturate((.00075f-rest)/.0015f);
            outer+=.00075f*u*u+max(0.f,-rest-.00075f);
        }
        float3 rest=v.p.xyz, facing=n;
        p=r*outer + float3(0,height,0);
        n=t*n.x+float3(0,n.y,0)+r*n.z;
        if(f.skyShift.w>0.f) {
            // In the air the arms belong to the squirrel, not to the bark.
            // Stretch them out ahead, a little apart, with the fingers spread.
            float open=smoothstep(.004f,.03f,rest.y), back=max(0.f,-rest.y);
            float3 q=f.eyeTime.xyz+f.rightX.xyz*(side*(.050f+.55f*back)+rest.x*(1.f+.16f*open))
                    +f.look.xyz*(.250f+rest.y*.86f)+f.upY.xyz*(-.085f+rest.z-.62f*back-.008f*open);
            float3 m=f.rightX.xyz*facing.x+f.look.xyz*facing.y+f.upY.xyz*facing.z;
            p=mix(p,q,f.skyShift.w);
            n=normalize(mix(n,m,f.skyShift.w));
        }
    }
    if(object==0)p+=foot;
    Raster o;
    #if defined(CHECK_CULLING)
    o.collar=max(0.f,-v.n.w);
    #endif
    o.local=p;
    o.world=p;o.parting=parting;o.normal=float4(n,v.n.w);o.uv=v.uv;o.kind=floor(v.p.w);o.rim=object>0 ? v.p.y : fract(v.p.w)*4.f;
    float3 delta=p-f.eyeTime.xyz;
    float z=dot(delta,f.look.xyz);
    o.clip=float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    return o;
}
// Finds rest on the bark and turn with its face. Chips fly out from the break.
inline Vertex carry(Vertex v,constant Place& at) {
    float3 p=v.p.xyz, n=v.n.xyz;
    float s=sin(at.spin.x),c=cos(at.spin.x);
    if(at.part.x==4) {
        float t=at.spin.w, own=v.uv.w*6.2831853f, k=v.uv.z*6.2831853f;
        float a=t*(5.f+9.f*v.uv.w), sa=sin(a),ca=cos(a);
        p.yz=float2(p.y*ca-p.z*sa,p.y*sa+p.z*ca);
        n.yz=float2(n.y*ca-n.z*sa,n.y*sa+n.z*ca);
        // Up the trunk with the squirrel's push, outwards, then down.
        p+=float3(sin(k*3.f+own)*.9f,2.7f+1.3f*cos(own),.42f+.36f*sin(own))*t*(1.f-.22f*t);
        p.y-=4.9f*t*t;
    }
    p*=at.spin.y;
    v.p.xyz=at.origin.xyz+float3(p.x*c+p.z*s,p.y,p.z*c-p.x*s);
    v.n.xyz=float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
    return v;
}
inline Raster squirrelPlace(Vertex v,constant Frame& f,device const float4* rig,uint i);
inline Raster put(Vertex v,constant Frame& f,constant Place& at,device const float* radii,
                  device const float4* weights,uint i) {
    if(at.part.x==5) return squirrelPlace(v,f,weights,i);
    if(at.part.x>2){
        Raster o=place(carry(v,at),f,0,radii,float3(0));
        o.local=v.p.xyz;
        return o;
    }
    return place(moveOak(v,f,weights,i),f,at.part.x,radii,at.origin.xyz);
}
vertex Raster sceneVertex(device const Vertex* v [[buffer(0)]], constant Frame& f [[buffer(1)]],
                          constant Place& at [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],
                          uint i [[vertex_id]]) {
    return put(v[i],f,at,radii,weights,i);
}
vertex float4 depthVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],
                           constant Place& at [[buffer(2)]], device const float* radii [[buffer(3)]],
                          device const float4* weights [[buffer(4)]],
                          uint i [[vertex_id]]) {
    return float4(shadowNdc(put(v[i],f,at,radii,weights,i).world,f),1);
}
inline float visibility(float3 p,constant Frame& f,depth2d<float> map) {
    float3 q=shadowNdc(p,f);
    float2 st=q.xy*float2(.5,-.5)+.5;
    float2 o=float2(.00039,.00020);
    float bias=.00012;
    float s=map.sample_compare(cmp,st+o,q.z-bias)+map.sample_compare(cmp,st-o,q.z-bias);
    s+=map.sample_compare(cmp,st+float2(-o.y,o.x),q.z-bias)+map.sample_compare(cmp,st+float2(o.y,-o.x),q.z-bias);
    return mix(1.f,.25f*s,1.f-smoothstep(.82f,.98f,max(abs(q.x),abs(q.y))));
}

// The distant wood sets the broad shade. The actual oak crown has its
// own transmission at the point where the sun ray crosses the leaves.
// The volume wraps in time and fades beyond the near-trunk receivers.
inline float underCrown(float3 p,constant Frame& f,texture2d<float> sky,texture3d<float> field) {
    float3 L=f.light.xyz;
    float3 planar=p-L*p.y/max(.1f,L.y);
    float2 lightUV=planar.xz*float2(.16f,.104f)+float2(.116f,.125f);
    float mask=sky.sample(soft,lightUV,level(3.7f)).g;
    float broad=.18f+.82f*smoothstep(.07f,.64f,mask);
    // The shade was worked out for the first 18 m. Higher up it runs back and forth.
    float high=fmod(abs(p.y),36.f);
    float3 q=float3(p.x,high>18.f ? 36.f-high : high,p.z);
    float2 uv=float2(dot(q,f.sunX.xyz)+.5f,dot(q,f.sunY.xyz)+f.sunY.w);
    float coverage=1.f-smoothstep(.1764f,.25f,dot(p.xz,p.xz));
    constexpr sampler sun(coord::normalized,s_address::clamp_to_edge,t_address::clamp_to_edge,
                          r_address::repeat,filter::linear);
    float light=field.sample(sun,float3(uv,f.sunX.w),level(0)).r;
    return broad*mix(1.f,light,coverage);
}

// For bark, U grows around the stem and V decreases towards the next fork.
// A collar is sampled in both charts with their own tangents and derivatives.
struct Wood {
    float3 colour, normal;
    float dark, roughness, sun;
};
// How much the scanned plates toward the sun cover this point. Three taps over
// 15 mm give each furrow a soft edge of its own, finer than the shadow map.
inline float plateShadow(texture2d<float> grain,float2 uv,float2 toSun,float rise,float height,float2 metres) {
    float along=length(toSun);
    if(rise<=0.f || along<.001f)return 0.f;
    float cover=0.f;
    float3 reach=float3(.0035f,.0075f,.0145f);
    for(uint k=0;k<3;k++){
        float2 at=uv+toSun/along*reach[k]/metres;
        float over=(grain.sample(soft,at,level(1.f)).z-height)*.045f-reach[k]*rise/along;
        cover=max(cover,over);
    }
    return saturate(cover/.0032f);
}
inline Wood sampleWood(texture2d<float> bark,texture2d<float> grain,texture2d<float> detail,
                       float2 uv,float2 tx,float2 ty,float3 tangent,float3 N,float3 V,
                       float3 L,float2 metres) {
    tangent-=dot(tangent,N)*N;
    float3 T=normalize(tangent+float3(.0000001,0,0));
    float3 B=cross(N,T);
    // Within reach of the paws the plates get a depth of their own. It fades
    // out by the footprint, before a furrow is too narrow for the pixels.
    float near=1-smoothstep(.0008f,.0032f,max(length(tx*metres),length(ty*metres)));
    float4 g=grain.sample(tile,uv,gradient2d(tx,ty));
    if(near>.02f) {
        // Read the offset from a softer level. Sharp height at a grazing
        // angle folds the plates over themselves into swirls.
        float broad=grain.sample(soft,uv,level(3.f)).z;
        float facing=saturate(dot(V,N));
        float2 dir=float2(dot(V,T),-dot(V,B))/max(.6f,facing);
        float moist=1-.6f*smoothstep(.51f,.92f,g.a);
        uv+=(broad-.51f)*.022f*near*smoothstep(.12f,.5f,facing)*moist*dir/metres;
        g=grain.sample(tile,uv,gradient2d(tx,ty));
    }
    float4 pigment=bark.sample(tile,uv,gradient2d(tx,ty));
    float3 base=pigment.rgb;
    float moss=smoothstep(.51f,.92f,g.a),lichen=1.f-smoothstep(.08f,.49f,g.a);

    // Aperiodic bends slide along the grain. At the back u+1 remains the same bark.
    float2 scale=float2(8.f,62.f);
    float2 fine=uv*scale;
    fine+=float2(.062f,.108f)*sin(float2(uv.y*93.f+sin(uv.x*12.56637f),uv.x*18.84956f+uv.y*55.f));
    fine+=float2(.15f,.063f)*sin(float2(uv.y*19.1f+sin(uv.x*6.28319f),uv.x*6.28319f-uv.y*31.f));
    float2 fx=tx*scale,fy=ty*scale;
    // Height chooses the viewing offset. Use a finer footprint
    // there, then filter the visible colour and normal at screen scale.
    float weight=1-smoothstep(0.0040f,0.0160f,max(length(fx),length(fy)));
    if(weight>.001f) {
        float z=detail.sample(tile,fine,gradient2d(fx*.40f,fy*.40f)).w;
        float2 dir=float2(dot(V,T),-dot(V,B));
        float facing=saturate(dot(V,N));
        float relief=(z-.50f)*(.75f-.48f*moss)/(.46f+.54f*facing);
        fine+=relief*weight*dir*float2(.022f,.012f);
    }
    float4 cut=detail.sample(tile,fine,gradient2d(fx*.79f,fy*.79f));
    float ridge=smoothstep(.23f,.56f,cut.w);
    float plate=(1-moss);
    float lum=dot(base,float3(.24f,.65f,.11f));
    float3 pale=float3(.148f,.115f,.089f)*clamp(.64f+lum*2.8f,.68f,1.46f);
    base=mix(base,pale,.48f*plate*(1-.68f*lichen));
    float white=smoothstep(.58f,.91f,cut.z)*(1-.85f*moss);
    float reflectance=clamp((cut.z-.5f)*2.15f+1.f,.34f,1.94f);
    // Quieter faces on the high plates, so that the furrows carry the picture.
    float face=near*plate*smoothstep(.51f,.62f,g.z);
    float crevice=near*(1-smoothstep(.36f,.51f,g.z))*(1-.55f*moss);
    reflectance=mix(reflectance,1.f,.34f*face);
    base=mix(base,float3(.22f,.216f,.185f),.5f*white);
    base*=reflectance*float3(1.08f,1.13f,1.19f);
    float ao=mix(.30f,1.08f,ridge+.21f*(1-ridge)*moss)*mix(.77f,1.12f,smoothstep(.30f,.63f,g.z));
    ao*=1-.50f*crevice;
    base*=mix(float3(1),float3(.80f,.75f,.70f),crevice);
    float2 slopes=(g.xy*2-1)*(.61f+.30f*near)+(cut.xy*2-1)*(.84f-.23f*moss)*(1-.30f*face);
    float3 n=normalize(N*sqrt(max(.12f,1.f-dot(slopes,slopes)))+T*slopes.x+B*slopes.y);
    float sun=1.f;
    if(near>.02f) {
        float2 toSun=float2(dot(L,T),-dot(L,B));
        sun-=.72f*near*plateShadow(grain,uv,toSun,dot(L,N),g.z,metres);
    }
    return Wood{base,n,ao,clamp(pigment.a,.08f,1.f),sun};
}
float3 surfaceU(float3 dx, float3 dy, float2 tx, float2 ty,float3 fallback) {
    float det=tx.x*ty.y-ty.x*tx.y;
    float3 direction = (dx*ty.y-dy*tx.y)*(det<0?-1.f:1.f);
    return dot(direction,direction)>1e-26f ? normalize(direction) : fallback;
}

// The squirrel seen from behind, and from every other side. Squirrel.swift poses it: three rows
// for each bone. A vertex holds its two bones and the share of the second in uv.x, its colour
// in uv.y, the lie of its hair in uv.z, and in the fraction of p.w the length of its fur.
struct SquirrelBone { float4 x, y, z; };
inline SquirrelBone squirrelBone(float packed,device const float4* rig) {
    float whole=floor(packed);
    uint a=uint(fmod(whole,32.f)), b=uint(whole/32.f);
    float w=saturate((packed-whole)/.9f);
    SquirrelBone m;
    m.x=mix(rig[a*3],rig[b*3],w);
    m.y=mix(rig[a*3+1],rig[b*3+1],w);
    m.z=mix(rig[a*3+2],rig[b*3+2],w);
    return m;
}
inline float3 squirrelTurn(SquirrelBone m,float3 d) {return float3(dot(m.x.xyz,d),dot(m.y.xyz,d),dot(m.z.xyz,d));}
inline float3 squirrelMove(SquirrelBone m,float3 p) {return float3(dot(m.x,float4(p,1)),dot(m.y,float4(p,1)),dot(m.z,float4(p,1)));}
inline float4 squirrelClip(float3 p,constant Frame& f) {
    float3 delta=p-f.eyeTime.xyz;
    float depth=dot(delta,f.look.xyz);
    return float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,depth*1.0002f-.008f,depth);
}
// Only the sun's pass comes this way; the eye's has a pipeline of its own.
inline Raster squirrelPlace(Vertex v,constant Frame& f,device const float4* rig,uint i) {
    SquirrelBone m=squirrelBone(v.uv.x,rig);
    float3 p=squirrelMove(m,v.p.xyz);
    Raster o;
    #if defined(CHECK_CULLING)
    o.collar=0;
    #endif
    o.local=p;
    o.world=p;
    o.normal=float4(normalize(squirrelTurn(m,v.n.xyz)),v.n.w);
    o.uv=v.uv;
    o.kind=floor(v.p.w);
    o.rim=0;
    o.parting=0;
    o.clip=squirrelClip(p,f);
    return o;
}

// The squirrel's materials, kinds 20 to 39: 20 fur, 22 eye, 23 nose, 24 teeth, 25 tongue,
// 26 mouth, 27 claw, 28 loose hair, 29 whisker. Its head space and the eye's opening are those
// of SquirrelRig.swift and Tools/SquirrelBake.swift.
constant float squirrelEyeRadius=.315f*.042f;
constant float2 squirrelOpening=float2(.274f,.262f);
struct SquirrelRaster {
    float4 clip [[position]];
    float3 world;
    float3 normal;
    float3 flow;
    float3 rest;
    float3 restNormal;
    float3 restFlow;
    float3 colour;
    // Height in the fur, open sky, length of fur and the spacing of hairs, in metres.
    float4 coat;
    // For an eye: the way to the viewer in head space, and how far the lid is down.
    float4 gaze;
    float kind [[flat]];
    float shown [[flat]];
};

inline float3 squirrelColour(float packed) {
    uint c=uint(packed);
    float3 s=float3(float(c&255),float((c>>8)&255),float(c>>16))/255.f;
    return mix(s/12.92f,pow((s+.055f)/1.055f,float3(2.4f)),step(.04045f,s));
}
inline float3 squirrelWay(float packed) {
    uint q=uint(packed);
    float2 e=float2(float(q&4095),float(q>>12))/4095.f*2.f-1.f;
    float z=1.f-abs(e.x)-abs(e.y);
    if(z<0.f)e=(1.f-abs(e.yx))*select(float2(1),float2(-1),e<0.f);
    return normalize(float3(e,z));
}
// How far the lids are down, 0 open to 1 shut: a blink every few seconds, now and then two.
inline float squirrelBlink(float t) {
    float phase=fmod(t+1.9f,3.7f);
    float shut=saturate(1.f-abs(phase-.09f)/.085f);
    float again=fmod(t+1.9f,11.1f);
    shut=max(shut,saturate(1.f-abs(again-.34f)/.08f));
    return shut*shut*(3.f-2.f*shut);
}
// Squirrel.glance in SquirrelWaiting.swift is the same.
inline float squirrelGlance(float t) {
    float phase=fmod(t+4.f,11.f);
    return smoothstep(7.f,7.35f,phase)*(1.f-smoothstep(8.5f,8.95f,phase));
}
// Where the eyes rest: at the viewer, with small quick looks aside that always come back.
inline float2 squirrelSaccade(float t) {
    float slot=floor(t/1.3f), into=t-slot*1.3f;
    float2 h=fract(sin(float2(slot*12.9898f,slot*78.233f))*43758.5453f);
    float away=smoothstep(.62f,.66f,into)*(1.f-smoothstep(1.02f,1.07f,into));
    return (h-.5f)*float2(.20f,.10f)*away*step(.35f,fract(h.x*7.f+h.y*3.f));
}
// Below one inside the opening between the lids. `d` is from the middle of the ball, in head units.
inline float squirrelEgg(float2 d,float side) {
    float tip=.10f*side, c=cos(tip), s=sin(tip);
    float2 q=float2(d.x*c-d.y*s,d.x*s+d.y*c);
    float2 r=float2(squirrelOpening.x*(1.f-.10f*q.y/squirrelOpening.y),squirrelOpening.y);
    return length(q/r);
}
// The height, in head units, of the lower edge of the upper lid at this place across the eye.
inline float squirrelLid(float x,float blink) {
    float across=saturate(1.f-x*x/(.29f*.29f));
    float open=.112f+.062f*sqrt(across);
    float shut=-.035f-.055f*across;
    return mix(open,shut,blink);
}

struct SquirrelLight { float3 key, rim; float shade, sun, open, wood; };
// The wood's own light, with the soft key and the warm edge a film would add to a face.
inline SquirrelLight squirrelLamps(float3 p,constant Frame& f,texture2d<float> sky,
                                   depth2d<float> shadows,texture3d<float> field,float3 N) {
    SquirrelLight l;
    float3 toEye=-f.look.xyz, right=f.rightX.xyz, up=f.upY.xyz;
    float near=f.look.w;
    l.key=normalize(mix(f.light.xyz+toEye*.25f,toEye*.56f+up*.58f-right*.60f,.55f+.45f*near));
    l.rim=normalize(right*.80f+up*.48f-toEye*.42f);
    // Standing still on the start screen its own lamps carry it, and the fur, layer on layer,
    // is spared the reading of the wood's shadows.
    l.sun=.66f;
    if(near<1.f)l.sun=mix(underCrown(p,f,sky,field)*visibility(p+N*.0016f+f.light.xyz*.002f,f,shadows),.66f,near*near);
    l.shade=mix(l.sun,.70f+.30f*l.sun,near);
    l.open=f.ground.w;
    // The trunk shades what presses against it.
    float clear=length(p.xz)-f.feedback.y;
    l.shade*=mix(1.f,.35f+.65f*smoothstep(-.012f,.050f,clear),near);
    l.wood=mix(1.f,.62f+.38f*smoothstep(-.014f,.038f,clear),near);
    // On the start screen the light falls away below the face, which leads the picture.
    l.wood*=mix(1.f,.70f+.30f*smoothstep(-.125f,-.025f,p.y-f.eyeTime.y-.070f),near);
    return l;
}
// Light on a surface as a share of its own colour: near one where the key falls, about half and
// redder in the shade, so that the coat keeps the icon's colours.
inline float3 squirrelSkylight(float3 N,constant Frame& f,SquirrelLight l,float wrap) {
    float3 sunNow=f.sun.xyz/noonSun, skyNow=f.skylight.xyz/noonSky;
    float facing=saturate((dot(N,l.key)+wrap)/(1.f+wrap));
    float3 lamp=float3(1.12f,1.04f,.95f)*sunNow*facing*(.42f+.58f*l.shade);
    lamp+=float3(.30f,.23f,.14f)*sunNow*saturate(dot(N,f.light.xyz))*l.sun;
    float3 ambient=mix(float3(.30f,.17f,.13f),float3(.37f,.31f,.28f),saturate(.5f+.6f*N.y))*skyNow;
    float3 under=float3(.16f,.075f,.035f)*sunNow*saturate(-N.y);
    return (lamp*.90f+ambient+under)*l.wood;
}
inline float3 squirrelShow(float3 c,constant Frame& f,float exposure) {
    c=max(c*exposure,0.f);
    float3 over=max(c-.72f,0.f);
    c=min(c,.72f)+.28f*(1.f-exp(-over/.28f));
    if(f.skylight.w>0.f)c=mix(c,dot(c,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),.28f*f.skylight.w);
    return c;
}
inline float3 squirrelRim(float3 N,float3 V,constant Frame& f,SquirrelLight l) {
    float edge=1.f-saturate(dot(N,V));
    float back=saturate(dot(N,l.rim)*.75f+.45f);
    return float3(1.15f,.58f,.17f)*(edge*edge*sqrt(edge))*back*(f.sun.xyz/noonSun)*(.75f+.45f*l.shade);
}
// Light along a hair: a narrow pale sheen and a broader one in the colour of the coat.
inline float3 squirrelSheen(float3 T,float3 V,SquirrelLight l,float3 albedo,float shift,constant Frame& f) {
    float3 H=normalize(l.key+V);
    float a=dot(T,H)+shift, b=dot(T,H)-.22f+shift;
    float one=pow(sqrt(max(0.f,1.f-a*a)),110.f), two=pow(sqrt(max(0.f,1.f-b*b)),28.f);
    float facing=saturate(dot(H,V)*.5f+.5f);
    return (one*.035f+albedo*two*.22f)*facing*(f.sun.xyz/noonSun)*l.shade;
}
inline float squirrelHash(float3 p) {
    p=fract(p*float3(.1031f,.1030f,.0973f));
    p+=dot(p,p.yxz+33.33f);
    return fract((p.x+p.y)*p.z);
}
inline float squirrelNoise(float3 p) {
    float3 i=floor(p), f=fract(p);
    f=f*f*(3.f-2.f*f);
    float a=mix(squirrelHash(i),squirrelHash(i+float3(1,0,0)),f.x);
    float b=mix(squirrelHash(i+float3(0,1,0)),squirrelHash(i+float3(1,1,0)),f.x);
    float c=mix(squirrelHash(i+float3(0,0,1)),squirrelHash(i+float3(1,0,1)),f.x);
    float d=mix(squirrelHash(i+float3(0,1,1)),squirrelHash(i+float3(1,1,1)),f.x);
    return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
inline void squirrelArrive(float4 clip,float shown) {
    if(shown<1.f && fract(52.9829189f*fract(dot(clip.xy,float2(.00583715f,.06711056f))))>=shown)discard_fragment();
}
// The dark line round each eye, thick above and fine below, with a little flick at the outer
// corner. Drawn on the coat by its place in the resting body, so that it stays sharp.
inline float squirrelLash(float3 rest) {
    if(rest.y<.11f || rest.z<.055f)return 0.f;
    float3 h=float3(-rest.x,rest.z-.076f,rest.y-.127f)/.042f;
    float side=h.x<0.f ? -1.f : 1.f;
    float2 d=h.xy-float2(side*.468f,0);
    if(dot(d,d)>.20f || h.z<.05f)return 0.f;
    float egg=squirrelEgg(d,side);
    float above=smoothstep(-.08f,.20f,d.y), outer=saturate(d.x*side*4.f);
    float wide=mix(1.075f,1.195f+.10f*outer*above,above);
    return (1.f-smoothstep(wide-.04f,wide+.025f,egg))*mix(.45f,1.f,above);
}
// Fur and its sheen, for the skin and for every layer above it.
inline float3 squirrelCoat(thread const SquirrelRaster& i,constant Frame& f,SquirrelLight l,float3 N,float3 V,float tone,float open) {
    // In play it sits in the wood's own light, a deeper russet.
    float3 base=i.colour*tone*mix(float3(.88f,.82f,.76f),float3(1.20f,1.08f,.96f),f.look.w);
    float lash=squirrelLash(i.rest)*(1.f-.65f*squirrelBlink(f.eyeTime.w));
    base=mix(base,float3(.022f,.007f,.003f),lash);
    // Seen from behind it is small in the picture: the markings that model it are laid on
    // more strongly, a dark saddle and crown, lighter flanks, a tail dark along the bone.
    float play=1.f-f.look.w, pale=0.f;
    if(play>0.f) {
        float middle=1.f-smoothstep(.004f,.020f,abs(i.rest.x)), back=smoothstep(.15f,.85f,i.restNormal.z);
        float edge=1.f-saturate(abs(dot(N,V)));
        if(i.kind==21.f) {
            base*=mix(float3(1),mix(float3(1.25f,1.45f,1.5f),float3(.34f,.30f,.34f),middle*back),play);
            pale=smoothstep(.35f,.90f,edge)*play;
        } else {
            base*=mix(float3(1),mix(float3(1.18f,1.36f,1.45f),float3(.42f,.36f,.40f),middle),back*play);
            pale=smoothstep(.55f,.95f,edge)*(1.f-back)*play*.8f;
        }
        base=mix(base,float3(.60f,.30f,.09f),pale*.55f);
    }
    float3 T=normalize(i.flow+N*.42f);
    float3 c=base*squirrelSkylight(N,f,l,.40f)*open;
    c+=squirrelSheen(T,V,l,base,(tone-1.f)*.55f,f)*open*(1.f-lash);
    c+=squirrelRim(N,V,f,l)*mix(.35f,1.f,i.coat.x)*mix(float3(1),base*3.f,.35f)*(1.f-lash);
    // At night the moon catches its outline, so that it still parts from the dark wood.
    if(f.skylight.w>0.f) {
        float edge=1.f-saturate(dot(N,V));
        c+=(float3(.014f,.028f,.060f)*edge*edge*mix(.4f,1.f,i.coat.x)+base*float3(.035f,.050f,.080f))*f.skylight.w;
    }
    return c;
}

vertex SquirrelRaster squirrelVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                     constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                     texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                     texture3d<float> field [[texture(8)]],
                                     uint i [[vertex_id]],uint instance [[instance_id]]) {
    Vertex v=vertices[i];
    SquirrelBone m=squirrelBone(v.uv.x,rig);
    float kind=floor(v.p.w), t=f.eyeTime.w;
    float3 rest=v.p.xyz, p=squirrelMove(m,rest);
    SquirrelRaster o;
    o.kind=kind;
    o.shown=at.origin.w;
    o.rest=rest;
    o.colour=squirrelColour(v.uv.y);
    o.gaze=0;
    // The nose works as it smells.
    float phase=fmod(t+.6f,4.3f);
    float twitch=phase<.7f ? sin(phase*27.f)*sin(phase/.7f*3.14159f) : 0.f;
    if(kind>27.5f) {
        float3 tangent=normalize(squirrelTurn(m,v.n.xyz));
        float3 root=normalize(squirrelTurn(m,squirrelWay(v.uv.w)));
        float3 V=normalize(f.eyeTime.xyz-p);
        float along=saturate(fract(v.p.w)/.99f);
        float half_=v.uv.z;
        // Outline hairs show where the skin turns away; face on they would only be noise.
        if(v.n.w>.5f)half_*=1.f-smoothstep(.30f,.62f,abs(dot(root,V)));
        if(kind>28.5f)p+=f.upY.xyz*twitch*.0006f*(1.f-along);
        // Loose ends stir in the air.
        p+=f.rightX.xyz*(sin(t*2.3f+v.p.x*190.f+v.p.y*240.f)*.00035f*along*along*(1.f+2.f*f.sun.w*gustAt(t,p)));
        p+=normalize(cross(tangent,V))*half_;
        o.normal=root;
        o.flow=tangent;
        o.restNormal=float3(0,0,1);
        o.restFlow=float3(1,0,0);
        o.coat=float4(along,1,0,0);
    } else {
        float3 n=normalize(squirrelTurn(m,v.n.xyz));
        float3 way=squirrelWay(v.uv.z);
        float3 flow=squirrelTurn(m,way);
        flow=normalize(flow-n*dot(flow,n)+float3(1e-6f,0,0));
        float len=kind<21.5f ? fract(v.p.w)/.99f*.99f*.03f : 0.f;
        float h=at.spin.x>0.f ? 1.f-float(instance)/at.spin.x : 0.f;
        o.coat=float4(h,v.n.w,len,v.uv.w*.001f);
        if(kind==22.f) {
            float3 centre=p-n*squirrelEyeRadius;
            float3 g=normalize(f.eyeTime.xyz-centre);
            float3 d=m.x.xyz*g.x+m.y.xyz*g.y+m.z.xyz*g.z;
            float3 head=normalize(float3(-d.x,d.z,d.y));
            float side=rest.x>0.f ? -1.f : 1.f;
            // An eye turns only so far: beyond that it looks ahead of the face.
            float2 turned=head.xy*saturate(head.z*2.f+.6f);
            float far=length(turned);
            if(far>.50f)turned*=.50f/far;
            head=float3(turned,sqrt(1.f-dot(turned,turned)));
            float2 aside=squirrelSaccade(t)+float2(0,.34f*squirrelGlance(t));
            head=normalize(head+float3(aside.x-side*.125f,aside.y-.055f,0));
            float blink=squirrelBlink(t);
            o.gaze=float4(head,blink);
            // The lid has a thickness: what lies under it stands a little proud.
            float3 e=float3(-v.n.x,v.n.z,v.n.y);
            float over=smoothstep(-.014f,.006f,e.y*.315f-squirrelLid(e.x*.315f,blink));
            p+=n*squirrelEyeRadius*.050f*over*smoothstep(.30f,.55f,e.z);
        }
        if(kind==23.f)p+=f.upY.xyz*twitch*.0009f;
        p+=(n*(.80f*h)+flow*(.75f*h*h))*len;
        o.normal=n;
        o.flow=flow;
        o.restNormal=v.n.xyz;
        o.restFlow=way;
    }
    o.world=p;
    o.clip=squirrelClip(p,f);
    if(at.spin.x>0.f && kind<21.5f && o.coat.z>=.00045f) {
        float3 N=o.normal, V=normalize(f.eyeTime.xyz-p);
        SquirrelLight l=squirrelLamps(p,f,sky,shadows,field,N);
        float h=o.coat.x, brush=saturate((o.coat.z-.007f)/.008f);
        float3 c=squirrelCoat(o,f,l,N,V,1.f,o.coat.y*mix(.74f,1.06f,sqrt(h)));
        // Tips are paler than roots; on the tail they let the light through.
        c*=mix(float3(1),float3(1.10f,1.28f,1.25f),h*h);
        if(kind==21.f)c=mix(c*(.80f+.20f*h),c*float3(1.30f,1.75f,2.0f)+float3(.030f,.014f,.004f)*l.shade,h*h*h*(.5f+.5f*f.look.w));
        c+=float3(.10f,.055f,.012f)*brush*h*h*l.shade*(f.sun.xyz/noonSun);
        o.colour=squirrelShow(c,f,l.open);
    }
    return o;
}

fragment half4 squirrelFur(SquirrelRaster i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    float len=i.coat.z, h=i.coat.x;
    if(len<.00045f)discard_fragment();
    float3 rn=normalize(i.restNormal), rf=normalize(i.restFlow);
    float cell=max(i.coat.w,.0003f);
    float3 q=i.rest/cell;
    // Long hair is drawn out further into streaks.
    float brush=saturate((len-.007f)/.008f);
    q-=rf*dot(q,rf)*mix(.45f,.80f,brush);
    // One hair to a cell, a column that stands on the skin.
    float3 id=floor(q);
    float one=squirrelHash(id), two=squirrelHash(id+17.3f);
    float3 d=fract(q)-.5f-(float3(one,two,squirrelHash(id+41.7f))-.5f)*.42f;
    d-=rn*dot(d,rn);
    // Where hairs are finer than the pixels, they close up and end lower rather than sparkle.
    float far=saturate(length(fwidth(q))*.9f-.30f);
    float tall=(.50f+.50f*two)*(1.f-.30f*far);
    if(h>tall+.02f)discard_fragment();
    float thick=mix(.72f,.20f,h/tall)+.22f*far;
    if(dot(d,d)>thick*thick)discard_fragment();
    squirrelArrive(i.clip,i.shown);
    // The light was worked out at the corners. Roots lie in their own shade and tips catch it.
    float tone=mix(.78f+.44f*one,1.f,far*.8f)*mix(mix(.90f,.66f,brush),mix(1.14f,1.36f,brush),h*(1.f-.5f*far));
    float3 c=mix(i.colour*tone,float3(.016f,.005f,.002f),squirrelLash(i.rest)*(1.f-.65f*squirrelBlink(f.eyeTime.w)));
    return half4(half3(c),1);
}

fragment half4 squirrelSkin(SquirrelRaster i [[stage_in]],constant Frame& f [[buffer(1)]],
                            texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                            texture3d<float> field [[texture(8)]]) {
    squirrelArrive(i.clip,i.shown);
    float3 N=normalize(i.normal), V=normalize(f.eyeTime.xyz-i.world);
    SquirrelLight l=squirrelLamps(i.world,f,sky,shadows,field,N);
    float open=i.coat.y, kind=i.kind;
    float3 sunNow=f.sun.xyz/noonSun;
    float3 H=normalize(l.key+V);
    float3 c;
    if(kind<21.5f) {
        // Under the hairs: the same coat, streaked along the way it lies.
        float cell=max(i.coat.w,.0003f);
        float3 rf=normalize(i.restFlow);
        float3 q=i.rest/(cell*1.15f);
        q-=rf*dot(q,rf)*.78f;
        float fine=squirrelNoise(q), broad=squirrelNoise(i.rest*320.f);
        float far=saturate(length(fwidth(q))*1.1f-.35f);
        float tone=1.f+mix((fine-.5f)*.55f,0.f,far)+(broad-.5f)*.12f;
        c=squirrelCoat(i,f,l,N,V,tone,open*.92f);
    } else if(kind>27.5f) {
        float along=i.coat.x;
        float3 T=normalize(i.flow);
        float3 base=i.colour;
        float across=sqrt(max(0.f,1.f-pow(dot(T,l.key),2.f)));
        if(kind>28.5f) {
            c=base*(.55f+.55f*across)*(f.sun.xyz/noonSun*.6f+f.skylight.xyz/noonSky*.4f);
        } else {
            c=base*squirrelSkylight(N,f,l,.8f)*mix(.82f,1.14f,along);
            c+=squirrelSheen(T,V,l,base,0.f,f);
            c+=squirrelRim(N,V,f,l)*along;
        }
    } else if(kind<22.5f) {
        // The eye. `e` is the place on the ball in head space, `g` the way it looks.
        float3 e=normalize(float3(-i.restNormal.x,i.restNormal.z,i.restNormal.y));
        float side=i.rest.x>0.f ? -1.f : 1.f;
        float3 g=normalize(i.gaze.xyz);
        float2 at=e.xy*.315f;
        float egg=squirrelEgg(at,side);
        float3 r=normalize(cross(float3(0,1,0),g)), u=cross(g,r);
        float2 q=float2(dot(e,r),dot(e,u));
        float rho=acos(clamp(dot(e,g),-1.f,1.f));
        float edge=max(fwidth(rho),.004f);
        float around=atan2(q.y,q.x);
        // White, greyer and warmer round the back of the ball.
        float3 white=mix(float3(.82f,.79f,.76f),float3(.52f,.40f,.36f),smoothstep(.55f,1.15f,rho));
        // The iris: rich amber, bright below and dark towards the lid, fibres and a dark rim.
        const float wide=.735f, pupil=.385f;
        float x=saturate((rho-pupil)/(wide-pupil));
        float fibres=squirrelNoise(float3(around*11.f,rho*7.f,side*3.f))*.60f+squirrelNoise(float3(around*29.f,rho*19.f,7.f))*.40f;
        float low=saturate(.5f-q.y/(sin(wide)*1.45f));
        float3 amber=mix(float3(.045f,.012f,.0012f),float3(.58f,.235f,.006f),smoothstep(.18f,.95f,low));
        amber=mix(amber*1.25f+float3(.06f,.022f,0),amber*.62f,smoothstep(.15f,.8f,x));
        amber*=.30f+1.40f*fibres;
        amber=mix(amber,float3(.026f,.008f,.002f),smoothstep(.72f,.97f,x));
        float3 ball=mix(amber,white,smoothstep(wide-edge,wide+edge*1.5f,rho));
        ball=mix(float3(.0035f,.0020f,.0016f),ball,smoothstep(pupil-edge,pupil+edge*2.f+.012f,rho));
        // Shade cast by the upper lid and the rim round about.
        float lid=squirrelLid(at.x,i.gaze.w);
        float below=smoothstep(.0f,.20f,lid-at.y);
        float inside=smoothstep(.55f,1.04f,egg);
        ball*=mix(float3(.34f,.25f,.24f),float3(1),below)*(1.f-.45f*inside*inside*smoothstep(-.3f,.6f,at.y/.27f));
        float3 lamp=squirrelSkylight(normalize(mix(e.x*f.rightX.xyz+e.y*f.upY.xyz-e.z*f.look.xyz,-f.look.xyz,.5f)),f,l,.9f);
        c=ball*(lamp*.75f+.30f*(f.skylight.xyz/noonSky));
        // A wet cornea: the sun as a sharp spot up and to the left, a smaller one below, and a
        // broad soft piece of sky.
        float3 spot=normalize(g-r*.235f+u*.275f), second=normalize(g+r*.29f-u*.27f);
        float sharp=smoothstep(.9916f,.9942f,dot(e,spot)), small=smoothstep(.9982f,.9992f,dot(e,second));
        float dome=smoothstep(.02f,.46f,q.y)*(1.f-smoothstep(wide-.16f,wide+.02f,rho));
        float cloud=.55f+.45f*squirrelNoise(float3(q*26.f,side));
        float3 skyLight=f.skylight.xyz/noonSky;
        c+=float3(.12f,.15f,.23f)*dome*cloud*skyLight*below;
        c+=(sharp*1.25f+small*.38f)*(sunNow*.5f+.5f)*saturate(1.2f-i.gaze.w*2.f);
        // Lids: a dome of short fur, warm cream at the margin, with a lash along the edge.
        float up=at.y-lid;
        float floorLid=mix(-.33f,lid+.006f,i.gaze.w*i.gaze.w);
        float covered=max(smoothstep(-.003f,.003f,up),smoothstep(-.003f,.003f,floorLid-at.y));
        // Seen from the side, all of the ball past the opening is lid as well.
        covered=max(covered,max(smoothstep(1.02f,1.12f,egg),1.f-smoothstep(.05f,.25f,e.z)));
        if(covered>0.f) {
            float3 skin=mix(float3(.56f,.24f,.065f),float3(.36f,.075f,.009f),smoothstep(-.6f,.9f,at.y/.22f));
            float streak=squirrelNoise(float3((at.x+.25f*up*at.x*8.f)*150.f,at.y*34.f,side));
            float dome=saturate(1.f-egg*egg*.62f);
            float3 flesh=skin*(.78f+.44f*streak)*(.70f+.48f*sqrt(dome))*squirrelSkylight(N,f,l,.55f);
            flesh+=float3(.10f,.06f,.03f)*smoothstep(.55f,1.f,dome)*sunNow*i.gaze.w;
            flesh+=squirrelRim(N,V,f,l)*.5f;
            // The crease above, and the lashes: a line with short points hanging from it.
            flesh*=1.f-.22f*(1.f-smoothstep(.006f,.050f,abs(up-.125f)))*i.gaze.w;
            float points=abs(fract(at.x*34.f+side*.3f)-.5f)*2.f;
            float below=i.gaze.w*step(up,0.f)*.010f*points;
            float lash=(1.f-smoothstep(.014f+below,.024f+below,abs(up)))*(1.f-smoothstep(1.08f,1.20f,egg))*smoothstep(.20f,.45f,e.z);
            // Open, only a dark brown edge shows at the front; the rest of the ball is coat.
            float edgeDark=(1.f-smoothstep(.05f,.55f,i.gaze.w))*(1.f-smoothstep(1.10f,1.22f,egg))*smoothstep(.20f,.45f,e.z)*step(0.f,up);
            flesh=mix(flesh,float3(.040f,.012f,.005f)*(.6f+.8f*streak),edgeDark);
            c=mix(c,mix(flesh,float3(.020f,.007f,.004f),lash),covered);
        }
        // The dark line where ball meets lid.
        float above=smoothstep(-.1f,.17f,at.y);
        c=mix(c,float3(.012f,.004f,.002f),smoothstep(mix(.97f,.86f,above),mix(1.05f,.95f,above),egg)*(1.f-smoothstep(1.10f,1.22f,egg))*mix(.55f,1.f,above)*(1.f-i.gaze.w));
    } else if(kind<23.5f) {
        // The nose: fine leather with a soft wet shine.
        float3 q=i.rest*2100.f;
        float3 bump=float3(squirrelNoise(q),squirrelNoise(q+11.f),squirrelNoise(q+23.f))-.5f;
        float3 n=normalize(N+bump*.55f);
        float grain=squirrelNoise(i.rest*3100.f);
        c=i.colour*(.86f+.28f*grain)*squirrelSkylight(n,f,l,.45f)*open;
        float shine=pow(saturate(dot(n,H)),24.f);
        c+=float3(.16f,.12f,.11f)*shine*sunNow*l.shade+squirrelRim(N,V,f,l)*.3f;
    } else if(kind<24.5f) {
        c=i.colour*squirrelSkylight(N,f,l,.8f)*open*.98f;
        c+=float3(.14f)*pow(saturate(dot(N,H)),60.f)*sunNow;
    } else if(kind<25.5f) {
        float grain=squirrelNoise(i.rest*2600.f);
        c=i.colour*(.90f+.20f*grain)*squirrelSkylight(N,f,l,.6f)*open*.92f;
        c+=float3(.10f,.07f,.07f)*pow(saturate(dot(N,H)),22.f)*sunNow;
    } else if(kind<26.5f) {
        c=i.colour*(.35f+.45f*saturate(dot(N,l.key)))*open*(f.skylight.xyz/noonSky);
    } else {
        c=i.colour*squirrelSkylight(N,f,l,.4f);
        c+=float3(.45f,.36f,.32f)*pow(saturate(dot(N,H)),50.f)*sunNow;
        c+=squirrelRim(N,V,f,l)*.3f;
    }
    return half4(half3(squirrelShow(c,f,l.open)),1);
}

// Finds: acorn, heart, winged seeds and ember.
// Albedo, normal and light of the small things on the bark. The charts are those of
// FindModels, and T runs towards rising uv.x. `glow` is added after the sun and sky.
struct FindLook { float3 base, normal, glow; float rough, transmission; };

// How far a point is from the seam between two jittered cells, for cracks between plates.
inline float findCrack(float3 p) {
    float3 cell=floor(p), q=p-cell;
    float first=8.f, second=8.f;
    for(int z=-1;z<=1;z++)for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
        float3 o=float3(x,y,z), id=cell+o;
        float3 h=fract(sin(float3(dot(id,float3(127.1f,311.7f,74.7f)),dot(id,float3(269.5f,183.3f,246.1f)),
                                  dot(id,float3(113.5f,271.9f,124.6f))))*437.5453f);
        float d=length(o+h-q);
        if(d<first){second=first;first=d;}
        else second=min(second,d);
    }
    return second-first;
}

inline FindLook findLook(float kind,float4 uv,float3 local,float3 N,float3 T,float3 V,float time,
                         texture2d<float> detail) {
    FindLook o={float3(.2f),N,float3(0),.7f,0};
    T-=N*dot(T,N);
    T=T*rsqrt(max(dot(T,T),1e-12f));
    float3 B=cross(N,T);
    // Three planar samples of the shared detail, free of chart seams.
    float4 grit=(detail.sample(tile,local.xy*9.f)+detail.sample(tile,local.yz*9.f+.37f)
                 +detail.sample(tile,local.zx*9.f+.71f))/3.f;
    if(kind<8.5f){
        // Ripe chestnut shell, streaked from cup to point and paler at the end.
        float wander=detail.sample(tile,float2(uv.x*2.f,uv.y*.11f)).z;
        float fine=detail.sample(tile,float2(uv.x*7.f,uv.y*.06f+.3f)).z;
        float streak=saturate(.5f+(wander-.5f)*1.5f+(fine-.5f)*1.3f
                              +.13f*sin(uv.x*182.2124f+3.f*sin(uv.x*25.13274f+uv.y*2.f)));
        o.base=mix(float3(.105f,.015f,.006f),float3(.50f,.125f,.018f),streak);
        o.base=mix(o.base,float3(.60f,.27f,.055f),.55f*smoothstep(.45f,.82f,uv.y));
        o.base=mix(o.base,float3(.66f,.49f,.27f),smoothstep(.73f,.86f,uv.y));
        o.base=mix(o.base,float3(.12f,.052f,.022f),smoothstep(.885f,.93f,uv.y));
        o.normal=normalize(N+T*(fine-.5f)*.12f);
        o.rough=mix(.23f,.6f,smoothstep(.72f,.9f,uv.y));
        // A little fill lifts the polished shell off dark bark when the sun is behind it.
        o.glow=o.base*(.07f+.16f*pow(1.f-saturate(dot(N,V)),3.f));
    } else if(kind<9.5f){
        // Dry grey-brown cup: dark under each scale, weathered at its tip.
        float3 scale=mix(float3(.19f,.092f,.040f),float3(.38f,.225f,.108f),uv.z);
        o.base=mix(scale*.45f,scale*1.25f,smoothstep(.05f,.95f,uv.y));
        o.base*=clamp(1.f+(grit.z-.5f)*1.5f,.55f,1.5f);
        float2 slope=grit.xy*2.f-1.f;
        o.normal=normalize(N+(T*slope.x+B*slope.y)*.45f);
        o.rough=.88f;
        o.glow=o.base*.04f;
    } else if(kind<10.5f){
        // Waxy seed: deep red, darker at the point, with a soft bloom at the edge.
        o.base=mix(float3(.12f,.003f,.008f),float3(.36f,.012f,.012f),smoothstep(.06f,.6f,uv.y));
        o.base*=clamp(1.f+(grit.z-.5f)*.55f,.75f,1.25f);
        float edge=pow(1.f-saturate(dot(N,V)),3.f);
        o.glow=float3(.035f,.001f,.002f)+float3(.09f,.022f,.020f)*edge;
        o.rough=.22f;
        o.transmission=.14f;
    } else if(kind<11.5f){
        if(uv.y<-.5f){
            o.base=mix(float3(.14f,.085f,.028f),float3(.30f,.20f,.065f),grit.z);
            o.rough=.55f;
            o.transmission=.08f;
        } else {
            // Paper wing: a stout rib on the thick edge and veins curving off it.
            float along=uv.x-.34f*uv.y*uv.y-.16f*uv.y+.018f*sin(uv.y*17.f+uv.x*23.f);
            float wave=abs(fract(along*11.f)-.5f)*2.f;
            float vein=smoothstep(.62f,.95f,wave)*smoothstep(.98f,.55f,uv.y);
            float rib=1.f-smoothstep(.08f,.2f,uv.y);
            float fibre=detail.sample(tile,float2(uv.x*.8f,uv.y*2.6f)).z;
            o.base=mix(float3(.27f,.165f,.060f),float3(.43f,.30f,.125f),saturate(uv.y+(fibre-.5f)));
            o.base=mix(o.base,float3(.085f,.042f,.014f),max(.85f*vein,rib));
            o.normal=normalize(N+B*(wave-.5f)*.14f);
            o.rough=.52f;
            o.transmission=mix(.4f,.08f,max(vein,rib));
            o.glow=o.base*.04f;
        }
    } else if(kind<12.5f){
        float breath=.82f+.18f*sin(time*1.7f);
        float bristle=clamp(1.f+(grit.z-.5f)*2.2f,.45f,1.8f);
        if(uv.z>.5f){
            // The inside is paler and warmed by the coal it holds.
            o.base=float3(.21f,.112f,.047f)*(.7f+.6f*grit.w);
            o.glow=float3(.34f,.075f,.008f)*breath*pow(saturate(1.f-uv.y),1.6f);
            o.rough=.6f;
        } else {
            o.base=float3(.092f,.060f,.036f)*bristle;
            float2 slope=grit.xy*2.f-1.f;
            o.normal=normalize(N+(T*slope.x+B*slope.y)*.6f);
            o.rough=.9f;
        }
        // Fresh pale tissue along the split.
        float torn=smoothstep(.34f,.47f,abs(uv.x-.5f))*smoothstep(.2f,.45f,uv.y);
        o.base=mix(o.base,float3(.36f,.215f,.095f),.75f*torn);
    } else if(kind<13.5f){
        // Charred plates over a live core. The cracks widen and close with each slow breath.
        float breath=.5f+.5f*sin(time*1.7f);
        float gap=findCrack(local*235.f+(grit.xyz-.5f)*.5f);
        float crack=1.f-smoothstep(.02f,.12f+.08f*breath,gap);
        float heat=.75f+.5f*grit.w;
        o.base=float3(.030f,.012f,.008f)*(1.f-crack)+float3(.10f,.02f,.004f)*crack;
        float3 hot=mix(float3(.85f,.11f,.004f),float3(1.7f,.55f,.06f),crack*crack);
        o.glow=hot*crack*heat*(.72f+.38f*breath)+float3(.055f,.006f,.001f)*(.7f+.5f*breath);
        o.rough=.8f;
    } else {
        // Torn oak: dark furrowed bark on one face, pale stringy wood everywhere else.
        if(uv.y>.5f){
            float furrow=detail.sample(tile,float2(local.x*5.f,(local.y+local.z)*34.f)+uv.w).z;
            o.base=float3(.085f,.062f,.045f)*clamp(1.f+(furrow-.5f)*2.4f,.4f,1.9f);
            o.rough=.92f;
        } else {
            float strand=detail.sample(tile,float2(local.x*3.f,(local.y+local.z*1.7f)*90.f)+uv.w).z;
            o.base=mix(float3(.30f,.165f,.070f),float3(.68f,.48f,.255f),saturate(.5f+(strand-.5f)*2.2f));
            o.base*=.86f+.28f*uv.w;
            o.rough=.82f;
            o.transmission=.06f;
        }
        float2 slope=grit.xy*2.f-1.f;
        o.normal=normalize(N+(T*slope.x+B*slope.y)*.4f);
    }
    return o;
}

fragment half4 scenePixel(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
    texture2d<float> bark [[texture(0)]],texture2d<float> grain [[texture(1)]],
    texture2d<float> detail [[texture(2)]],texture2d<float> sky [[texture(3)]],
    texture2d<float> leaf [[texture(4)]],texture2d<float> coat [[texture(5)]],
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0){
        if(i.kind==6.f && leaf.sample(leafSampler,i.uv.xy).a<.46f)discard_fragment();
        return half4(0,0,0,half(i.collar/255.f));
    }
    #endif
    // A tree that comes into view behind the trunk arrives grain by grain.
    if(at.origin.w<1.f && fract(52.9829189f*fract(dot(i.clip.xy,float2(.06711056f,.00583715f))))>=at.origin.w)
        discard_fragment();
    float3 p=i.world, N=normalize(i.normal.xyz),L=f.light.xyz;
    // Nothing is seen through the forest floor.
    if(p.y<f.eyeTime.y-f.floor.x)discard_fragment();
    // The bark's own frame: the charts and the shade of the crown belong to one tree.
    float3 own=at.part.x==0 ? p-at.origin.xyz : p;
    float3 V=normalize(f.eyeTime.xyz-p);
    float3 base;
    float ao=i.normal.w;
    float rough=.84f, fuzz=0;
    float2 uv=i.uv.xy;
    float transmission=0,coverage=1,furrow=1;
    float rib=0,thin=0;
    float3 dx=dfdx(p),dy=dfdy(p);
    float2 tx=dfdx(uv),ty=dfdy(uv);
    float2 rx=dfdx(i.uv.zw),ry=dfdy(i.uv.zw);
    float3 glow=0;
    if(i.kind>7.5f){
        float3 axis=surfaceU(dx,dy,tx,ty,normalize(float3(p.z,0,-p.x)));
        FindLook look=findLook(i.kind,i.uv,i.local,N,axis,V,f.eyeTime.w,detail);
        base=look.base;
        N=look.normal;
        rough=look.rough;
        transmission=look.transmission;
        glow=look.glow;
    } else if(i.kind<1.5f){
        float3 around=float3(own.z,0,-own.x);
        float3 tangent=i.kind<.5f ? around : surfaceU(dx,dy,tx,ty,around);
        // A bough uses a smaller circumference. Shorten its plates along
        // the branch as well, fading into the full trunk chart at the lip.
        float2 chart=i.kind>.5f ? float2(1,1.82f) : float2(1);
        // Metres across one unit of the trunk chart, and of a bough's finer one.
        float2 trunkMetres=float2(1.885f,18.f);
        float2 metres=i.kind>.5f ? float2(.94f,9.9f) : trunkMetres;
        Wood w=sampleWood(bark,grain,detail,uv*chart,tx*chart,ty*chart,tangent,N,V,L,metres);
        if(i.rim>0.f){
            float3 axis=surfaceU(dx,dy,rx,ry,around);
            Wood root=sampleWood(bark,grain,detail,i.uv.zw,rx,ry,axis,N,V,L,trunkMetres);
            float mixIn=saturate(i.rim);
            w.colour=mix(w.colour,root.colour,mixIn);
            w.normal=normalize(mix(w.normal,root.normal,mixIn));
            w.dark=mix(w.dark,root.dark,mixIn);
            w.roughness=mix(w.roughness,root.roughness,mixIn);
            w.sun=mix(w.sun,root.sun,mixIn);
        }
        base=w.colour*at.tone.xyz;
        N=w.normal;
        ao*=w.dark;
        rough=w.roughness;
        furrow=w.sun;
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
    } else if(i.kind>6.5f) {
        // Exposed end grain inside the torn bark edge. The splits narrow
        // towards the pith. Keep them off the live collar.
        float phase=i.uv.z;
        float2 cut=float2(cos(phase),sin(phase));
        float2 grainUV=float2(uv.x*cut.y-uv.y*cut.x,dot(uv,cut));
        float4 chip=detail.sample(tile,grainUV*float2(.038f,.344f)+.27f);
        float4 knot=detail.sample(tile,uv*.074f+phase);
        float2 q=uv-float2(.096f,-.117f);
        float r=length(q), t=atan2(q.y,q.x)+phase;
        float rings=smoothstep(.42f,.93f,sin((r+.019f*sin(7.f*t)+.042f*knot.w)*85.f));
        float split=pow(max(0.f,cos(4.f*t+.26f*sin(r*11.f)+.27f*chip.z)),115.f)*smoothstep(.29f,.95f,r);
        float edge=smoothstep(.73f,.94f,length(uv)+.17f*(chip.w-.5f));
        float ridge=grainUV.x-.23f+.12f*sin(grainUV.y*6.f+phase);
        float crack=exp(-abs(ridge)*47.f);
        float fibre=saturate((chip.z-.46f)*2.4f+.48f);
        base=mix(float3(.092f,.046f,.026f),float3(.47f,.31f,.164f),fibre);
        base*=clamp(.55f+1.2f*(knot.z-.3f),.21f,1.25f);
        base*=1.f-.17f*rings;
        base*=1.f-.79f*max(crack,split);
        base=mix(base,float3(.045f,.026f,.016f)*(.46f+fibre),edge);
        float3 face=normalize(cross(dx,dy));
        if(dot(face,N)<0)face=-face;
        float3 T=surfaceU(dx,dy,tx,ty,float3(1,0,0));
        N=normalize(N+face*.79f+(chip.x-.5f)*T*1.12f+(knot.y-.5f)*cross(N,T)*.8f);
        rough=.93f;
        if(dot(N,V)<0)N=-N;
    } else if(i.kind>5.5f) {
        // Distance from the midrib in metres. The stored sum is one half there.
        float lever=(i.normal.w-.5f)*.25f;
        rib=saturate(1.6f-abs(lever)/max(.0008f,fwidth(lever)));
        thin=1.f-smoothstep(.45f,.95f,leaf.sample(leafSampler,uv,level(3.5f)).a);
        ao=1;
        // Each half is nearly flat, so the fold shows as a crease in the light.
        float3 face=normalize(cross(dx,dy));
        N=normalize(mix(N,dot(face,N)<0 ? -face : face,.55f));
        float4 albedo=leaf.sample(leafSampler,uv);
        if(f.feedback.w<0)coverage=smoothstep(.20f,.74f,albedo.a);
        else if(albedo.a<.46f)discard_fragment();
        bool below=dot(N,V)<0;
        bool autumn=uv.y>.5f;
        float3 hue=autumn ? mix(float3(.35f,.28f,.21f),float3(.86f,.67f,.46f),i.uv.z)
                          : mix(float3(.12f,.24f,.10f),float3(.73f,.82f,.34f),i.uv.z);
        base=albedo.rgb*hue*(1.f+.22f*rib);
        if(below){N=-N;base*=float3(1.08f,1.05f,1.17f);}
        rough=autumn ? .82f : mix(.68f,.39f,i.uv.z);
        transmission=autumn ? .29f : mix(.41f,.75f,i.uv.z);
    } else if(i.kind==3) {
        base=mix(float3(.024,.012,.008),float3(.125,.079,.052),i.uv.w);
        rough=.31f;
    } else if(i.kind==4) {
        base=float3(.205,.056,.017);
        rough=.64f;
    } else {
        float3 hairs=coat.sample(tile,uv).rgb;
        float guardHair=i.kind==5 ? 1.f : 0.f;
        float pale=guardHair*smoothstep(.32f,.98f,i.uv.w);
        // The coat of the squirrel seen whole: orange-red, deeper on the digits, with a few pale
        // longer fibres. Use the same coordinates along the shaft and tuft.
        float distal=smoothstep(-.006f,.025f,i.rim);
        float variation=saturate((hairs.r-.46f)*1.35f+.70f*i.uv.z+.18f*hairs.b+.04f+pale*.13f);
        base=mix(float3(.125,.030,.008),float3(.43,.128,.030),variation);
        // Without the warm sun on it, in rain and at dusk, orange must not turn to red.
        float cool=saturate(f.skylight.w+.6f*f.weather.x);
        base=mix(base,dot(base,float3(.35f,.55f,.10f))*float3(1.55f,.78f,.42f),.55f*cool);
        base*=1.f+clamp((hairs.r-.48f)*2.35f,-.6f,.82f);
        float paleBand=.28f*pale+.29f*smoothstep(.66f,.94f,hairs.b);
        base=mix(base,float3(.66,.29,.075),paleBand*(.73f+.4f*variation));
        base=mix(base,base*float3(.80f,.78f,.90f),distal);
        ao=mix(ao,sqrt(ao),.59f);
        float3 axis=normalize(float3(p.z,0,-p.x));
        N=normalize(N+axis*(hairs.y-.5f)*.66f);
        rough=.80f;
        fuzz=.192f;
        // Where the hairs open, the paler undercoat shows between them, in
        // short furrows that run with the grain.
        float open=smoothstep(.52f,.72f,coat.sample(tile,uv*float2(1.7f,.45f)+.31f).r);
        base=mix(base,float3(.68f,.34f,.11f),.45f*i.parting*open*(1.f-guardHair*i.uv.w));
    }
    // On an autumn tree most green blades have turned, a spray at a time.
    if(i.kind==6.f && uv.y<=.5f && at.tone.w>0.f && fract(i.uv.z*7.7f)<.86f) {
        float3 turned=mix(float3(1.9f,.62f,.13f),float3(1.9f,1.34f,.17f),fract(i.uv.z*13.1f));
        base=mix(base,dot(base,float3(.24f,.65f,.11f))*turned,at.tone.w);
    }
    // Rain soaks what it reaches: deeper colour, a tighter shine and water held in the furrows.
    if(f.weather.y>0.f) {
        float wet=f.weather.y, shine=.5f, dim=.2f, gloss=.3f;
        if(i.kind<1.5f) {
            float2 chart=i.kind>.5f ? float2(1,1.82f) : float2(1);
            float4 g=grain.sample(tile,uv*chart,gradient2d(tx*chart,ty*chart));
            float moss=smoothstep(.51f,.92f,g.a), pool=(1.f-smoothstep(.40f,.53f,g.z))*(1.f-moss);
            // Hard rain sends a thin film down the grain.
            float2 run=uv*chart*float2(9.f,11.f)-float2(0,f.eyeTime.w*.13f);
            float film=smoothstep(.58f,.72f,detail.sample(tile,run,gradient2d(tx*chart*9.f,ty*chart*9.f)).z)
                       *smoothstep(.45f,.8f,f.weather.x);
            dim=mix(.42f+.2f*pool,-.1f,moss);
            base*=mix(float3(1),float3(.96f,1.12f,.86f),moss*wet);
            gloss=mix(mix(.44f,.24f,pool),.17f,film);
            gloss=mix(gloss,rough,.8f*moss);
            N=normalize(mix(N,normalize(i.normal.xyz),(.5f*pool+.3f*film)*wet));
            shine=(.5f+.4f*pool+.9f*film)*(1.f-.8f*moss);
        } else if(i.kind==2.f || i.kind==5.f) {
            // The coat clumps into darker streaks, with a bead of light here and there.
            float clump=smoothstep(.44f,.66f,coat.sample(tile,uv*float2(2.6f,.3f)).r);
            dim=mix(.44f,.04f,clump);
            gloss=.36f;
            fuzz*=1.f-.7f*wet;
            float bead=smoothstep(.68f,.8f,coat.sample(tile,uv*3.3f+.17f).r);
            glow+=f.skylight.rgb*(.16f*bead*clump*wet);
            shine=.25f;
        } else if(i.kind>7.5f) {
            dim=.12f; gloss=.1f; shine=1.4f;
        }
        base=max(mix(float3(dot(base,float3(.24f,.65f,.11f))),base,1.f+.3f*wet),0.f)*(1.f-dim*wet);
        rough=mix(rough,gloss,wet);
        float3 R=reflect(-V,N);
        float fresnel=.03f+.2f*pow(1.f-saturate(dot(N,V)),5.f);
        glow+=f.skylight.rgb*(fresnel*shine*wet*ao*(.2f+.8f*saturate(.6f*R.y+.4f)));
    }
    // A thin blade takes its shadow from the sunward face, or it would
    // shade its own underside and let no light through.
    bool blade=i.kind>5.5f && i.kind<6.5f;
    float3 lift=blade ? (dot(N,L)<0 ? -N : N)*.0013f+L*.002f : N*.0013f;
    float direct=underCrown(own,f,sky,field)*visibility(p+lift,f,shadows)*furrow;
    float3 H=normalize(V+L);
    float NoL=saturate(dot(N,L)),NoH=saturate(dot(N,H)),NoV=max(.02f,saturate(dot(N,V)));
    float a=rough*rough,a2=a*a;
    float spec=a2/(3.14159f*pow(NoH*NoH*(a2-1)+1,2.f));
    float k=(rough+1)*(rough+1)*.125f;
    float F=.032f+.968f*pow(1-saturate(dot(H,V)),5.f);
    spec*=F/(4*mix(NoV,1.f,k)*mix(NoL,1.f,k));
    float3 ambient=mix(f.ground.xyz,f.skylight.xyz,saturate(.55f+N.y*.5f));
    float3 sunlight=f.sun.xyz*direct;
    // The squirrel's own arms keep more of the light at night, or they are lost on the bark.
    ambient*=1.f+(i.kind>1.5f && i.kind<5.5f ? 2.5f+9.f*fuzz : 0.f)*f.skylight.w*f.skylight.w;
    if(fuzz>0.f) {
        // The long hairs scatter light along the forearm. Spread the wrist
        // highlight so a shallow bend does not read as a narrow stripe.
        float3 radial=normalize(float3(p.x,0,p.z));
        NoL=mix(NoL,saturate(dot(radial,L)),.38f);
        spec*=.38f;
    }
    float3 c=base*ambient*ao + (base+spec)*sunlight*NoL*ao;
    if(i.kind<1.5f) {
        // Light thrown back by the lit trunk and the leaves reaches under the limbs. It comes
        // warm and green from below, so the plates and moss keep their form in the shade.
        float3 G=normalize(i.normal.xyz);
        float under=saturate(max(-1.1f*G.y,2.4f*(1.f-i.normal.w)-.2f))*(1.f-.8f*direct*NoL);
        float turned=saturate(.55f+1.3f*dot(N,normalize(float3(G.x,-1.3f,G.z))));
        c+=base*float3(.30f,.37f,.14f)*(f.ground.xyz/float3(.24f,.26f,.17f))*under*turned*sqrt(ao);
    }
    c+=base*(transmission*abs(dot(N,L))+.05f*transmission)*sunlight;
    if(blade){
        // With the sun behind, the thin margin glows and the midrib stands dark.
        float behind=saturate(-dot(N,L))*saturate(.4f-dot(V,L));
        c+=base*float3(1.25f,1.35f,.5f)*(transmission*behind*(.25f+1.1f*thin))*sunlight;
        c*=1.f-.45f*rib*saturate(-2.f*dot(N,L));
    }
    c+=base*fuzz*pow(1-NoV,2.f)*(1-.5f*f.skylight.w+sunlight);
    c+=glow;
    // Everything that only the night does, behind one branch: by day it costs a test.
    if(f.skylight.w>0.f) {
        float3 night=c;
        if(i.kind>7.5f) {
            // Finds catch the moon: a hard point on the shell and a pale rim, over a little of
            // their own colour.
            float h2=NoH*NoH, h8=h2*h2*h2*h2, rim=(1-NoV)*(1-NoV);
            night+=(f.sun.xyz*(h8*h8*h8*h8*h8*.6f+rim*.10f)+base*.12f)*f.skylight.w;
        } else {
            if(i.kind<1.5f) {
                // The ridges of the bark look wet: small hard points of moon, and a thin cold edge
                // where the wood turns away, which draws each limb against the dark.
                float h2=NoH*NoH, h8=h2*h2*h2*h2, h32=h8*h8*h8*h8;
                float gloss=h32*h32*h8*saturate(ao*2.2f-1.2f);
                float edge=(1-NoV)*(1-NoV)*(1-NoV)*saturate(.6f+.6f*N.y);
                night+=f.sun.xyz*(gloss*(.25f+direct)*.55f+edge*.035f)*f.skylight.w;
            }
            // Under the moon colour all but goes: leaves and bark turn slate, the paws keep some
            // of their chestnut.
            float drain=i.kind>5.5f && i.kind<6.5f ? .72f : i.kind<1.5f || i.kind>6.5f ? .45f : .3f;
            night=mix(night,dot(night,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),drain*f.skylight.w);
        }
        c=night;
    }
    float range=length(f.eyeTime.xyz-p);
    float3 haze=max(float3(.23,.31,.39)+(f.skylight.xyz-noonSky)*.30f+(f.sun.xyz-noonSun)*.02f, 0.f);
    haze=mix(haze,float3(.30f,.20f,.14f),warmth(f.sun.xyz)*.6f);
    haze=mix(haze,float3(.028f,.055f,.105f),f.skylight.w*(1.f-.5f*warmth(f.sun.xyz)));
    c=mix(c,haze,1-exp(-range*.005f));
    // Lower down it is darker and damper, darkest where a trunk enters the floor.
    float above=p.y-f.eyeTime.y+f.floor.x;
    if(above<3.f) {
        c*=1.f-.55f*exp(-1.9f*max(0.f,above));
        c=mix(c,deepMist(f),(1.f-exp(-.007f*range))*smoothstep(3.f,10.f,f.floor.x)*(1.f-above/3.f));
    }
    float3 halo=mix(float3(.98f,.72f,.35f),float3(.40f,.56f,.90f),f.skylight.w);
    // The glow lies in the air towards the sun, not on the bark in front of the nose.
    c+=halo*pow(saturate(dot(-V,L)),86.f)*.13f*f.sun.w*smoothstep(1.f,7.f,range);
    return half4(half3(finishLight(c,f.ground.w)),coverage);
}

#if defined(CHECK_GRIPS)
// Test the actual vertex placement on Metal, independent of raster coverage.
kernel void inspectGrips(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                         device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                         uint2 i [[thread_position_in_grid]]) {
    uint part=i.x/4+1;
    float3 p=place(v[i.x],frames[i.y],part,radii).world;
    result[i.y*8+i.x]=float4(p,frames[i.y].paw[part-1].w);
}

// Follow the centre of the forearm in eight-millimetre steps.
// Use the live placement, including the elbow and the surface.
kernel void inspectForearms(device const Vertex* v [[buffer(0)]],constant Frame* frames [[buffer(1)]],
                             device float4* result [[buffer(2)]],device const float* radii [[buffer(3)]],
                             uint2 i [[thread_position_in_grid]]) {
    uint part=i.x<22?1:2;
    float3 p=place(v[i.x],frames[i.y],part,radii).world;
    result[i.y*44+i.x]=float4(p,1);
}

// Every vertex of both paws, including guard hairs and whiskers. The
// collision ellipse extruded outwards is a conservative check at the
// flared root. It is not a triangle test against the whole curving limb.
kernel void inspectPawVolume(device const Vertex* vertices [[buffer(0)]],
                             constant Frame* poses [[buffer(1)]],
                             device atomic_uint* counts [[buffer(2)]],
                             device const float* radii [[buffer(3)]],
                             constant float4* limbs [[buffer(4)]],
                             constant uint4& batch [[buffer(5)]],
                             device atomic_uint* sections [[buffer(6)]],
                             uint2 i [[thread_position_in_grid]]) {
    constant Frame &pose=poses[i.y];
    Vertex v=vertices[i.x];
    uint part=batch.x, index=batch.y+i.y;
    uint material=uint(v.p.w)-2;
    if(material>3)return;
    device atomic_uint* record=counts+((index*2+part-1)*4+material)*6;
    float3 p=place(v,pose,part,radii).world;
    // Per 8 mm slice, compare the rightmost left-arm point with
    // the leftmost right-arm point. Ignore neither hair nor claws.
    uint h=uint(clamp(floor((p.y-pose.eyeTime.y)*125.f)+32.f,0.f,63.f));
    float x=dot(p,pose.rightX.xyz)*(part==1?1.f:-1.f);
    uint row=(index*2+part-1)*66;
    atomic_fetch_max_explicit(sections+row+h,uint(round((.5f+x)*1e6f)),memory_order_relaxed);
    atomic_fetch_max_explicit(sections+row+64,uint(round((1.f-distance(p,pose.eyeTime.xyz))*1e6f)),memory_order_relaxed);
    float angle=atan2(p.x,p.z);
    float bark=surfaceRadius(angle,p.y,pose,radii)-length(p.xz);
    if(bark>.00001f){
        atomic_fetch_add_explicit(record,1u,memory_order_relaxed);
        atomic_fetch_max_explicit(record+1,uint(round(bark*1e6f)),memory_order_relaxed);
        if(bark>.0005f)atomic_fetch_add_explicit(record+4,1u,memory_order_relaxed);
    }
    if(v.p.w==3 && v.uv.y==1 && pose.paw[part-1].w==0 && bark>.00024f)
        atomic_fetch_add_explicit(record+5,1u,memory_order_relaxed);
    if(index<batch.w)return; // free rotations deliberately ignore branches
    constexpr float tau=6.28318530718f;
    for(uint k=0;k<batch.z;k++){
        float4 b=limbs[k];
        float y=(p.y-b.y)/b.w;
        if(abs(y)>=1.10f)continue;
        float a=angle-b.x;
        float x=(a-tau*round(a/tau))/b.z;
        float overlap=1.f-length(float2(x,y));
        float distance=overlap*min(b.w,b.z/pose.feedback.z);
        // For an ellipse, the radial gap times the smaller axis
        // bounds the Euclidean clearance on the unrolled trunk below.
        if(distance>-.005f)
            atomic_fetch_max_explicit(sections+row+65,uint(round((.005f+distance)*1e6f)),memory_order_relaxed);
        if(overlap>0) {
            atomic_fetch_add_explicit(record+2,1u,memory_order_relaxed);
            atomic_fetch_max_explicit(record+3,uint(round(1e6f*distance)),memory_order_relaxed);
        }
    }
}
#endif

// Weather: a passing shower and leaves that let go. Every drop and leaf is worked out from its
// number, the forest clock and the eye, so a pause or a replay holds the same picture.
struct Mote {
    float4 clip [[position]];
    float2 uv;
    float4 tone;
    float3 normal;
    float kind [[flat]];
};
// As Showers in Weather.swift has them.
constant uint rainDrops=1500, splashes=28;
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
vertex Mote rainVertex(constant Frame& f [[buffer(1)]],device const float* radii [[buffer(3)]],
                       uint v [[vertex_id]],uint n [[instance_id]]) {
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    float t=f.eyeTime.w, rain=f.weather.x;
    float3 eye=f.eyeTime.xyz, L=f.light.xyz;
    Mote o={};
    o.clip=float4(0,0,-1,1);
    o.uv=q;
    if(n<rainDrops) {
        // A box of falling water that travels with the eye. The drops keep their places in the wood.
        float amount=saturate(rain*float(rainDrops)-float(n));
        if(amount<=0.f)return o;
        // Every third one is kept close: the bark is near, and only drops in front of it show.
        float4 h=chance(n,1);
        bool close=n%3==0;
        float3 box=close ? float3(1.3f,1.7f,1.3f) : float3(4.4f,5.2f,4.4f);
        float3 centre=eye+f.look.xyz*(close ? .4f : 1.6f)+float3(0,close ? .1f : .5f,0);
        float3 fall=(float3(0,-6.2f,0)+bearing*1.2f)*(.85f+.3f*h.w);
        float3 rel=(fract((h.xyz*box+fall*t-centre)/box)-.5f)*box;
        float3 head=centre+rel, tail=head-fall*(close ? .012f : .024f);
        float za=dot(head-eye,f.look.xyz), zb=dot(tail-eye,f.look.xyz);
        if(min(za,zb)<.1f)return o;
        // The trunk keeps most of it off its lee.
        float radius=length(head.xz);
        float lee=smoothstep(-.2f,.75f,dot(head.xz,bearing.xz)/max(.01f,radius))*(1.f-smoothstep(.6f,2.2f,radius));
        float3 edge=1.f-smoothstep(.36f,.5f,abs(rel)/box);
        float back=pow(saturate(dot(normalize(head-eye),L)),5.f);
        float alpha=(.46f+.4f*back)*amount*edge.x*edge.y*edge.z*(1.f-.85f*lee)
                    *smoothstep(.34f,.4f,radius)*smoothstep(.1f,.3f,min(za,zb));
        if(alpha<=0.f)return o;
        float2 a=onView(head-eye,f), b=onView(tail-eye,f);
        float2 along=normalize(a-b+float2(0,1e-6f));
        float z=q.y>0.f ? za : zb;
        float width=clamp(.0019f/z,.0012f,.0042f);
        o.clip=seen((q.y>0.f ? a : b)+float2(along.y,-along.x)*(q.x*width),z,f);
        o.tone=float4(finishLight(f.skylight.rgb*.5f+f.sun.rgb*(.03f+.3f*back),f.ground.w),alpha);
    } else if(n<rainDrops+splashes) {
        // Small crowns of water on the bark by the paws. Each lands somewhere new.
        float4 h=chance(n,2);
        float beat=t/(.22f+.16f*h.x)+h.y, age=fract(beat);
        float4 at=chance(n,3u+uint(floor(beat))%4096u);
        float low=eye.y-.22f, turn=f.feedback.x;
        float height=low+fract(at.x-low/.62f)*.62f;
        float angle=turn+(fract(at.y-turn/1.3f)-.5f)*1.3f;
        float3 R=float3(sin(angle),0,cos(angle));
        float3 centre=R*(surfaceRadius(angle,height,f,radii)+.005f)+float3(0,height,0);
        float3 d=centre-eye;
        float z=dot(d,f.look.xyz);
        if(z<.1f || dot(d,R)>0.f)return o;
        float size=(.0012f+.0028f*age)*(.7f+.6f*at.z);
        o.clip=seen(onView(d,f)+q*(size/z),z,f);
        o.kind=1;
        o.tone=float4(finishLight(f.skylight.rgb*.8f+f.sun.rgb*.06f,f.ground.w),.7f*saturate(rain*1.6f)*(1.f-age));
    } else {
        // A drop on the lens, one to each side and never over the way ahead.
        float side=(n-rainDrops-splashes)==0 ? -1.f : 1.f;
        float beat=t/(side<0.f ? 5.3f : 6.7f)+(side<0.f ? .17f : .64f), age=fract(beat);
        float4 h=chance(n,4u+uint(floor(beat))%4096u);
        float2 at=float2(side*(.52f+.36f*h.x),.08f+.76f*h.y-.05f*age*age);
        float size=(.011f+.012f*h.z)*f.upY.w;
        float alpha=smoothstep(.35f,.7f,rain)*smoothstep(0.f,.04f,age)*(1.f-smoothstep(.3f,.75f,age))*step(h.w,.7f);
        if(alpha<=0.f)return o;
        o.clip=float4(at+q*size/float2(f.rightX.w,f.upY.w),0,1);
        o.kind=2;
        o.tone=float4(finishLight(f.skylight.rgb*.85f,f.ground.w),alpha);
    }
    return o;
}
fragment half4 rainPixel(Mote i [[stage_in]]) {
    float3 colour=i.tone.rgb;
    float alpha=i.tone.a, r=length(i.uv);
    if(i.kind<.5f) {
        alpha*=(1.f-i.uv.x*i.uv.x)*(1.f-smoothstep(.2f,1.f,abs(i.uv.y)));
    } else if(i.kind<1.5f) {
        // A broken ring with droplets thrown up from it.
        float ring=smoothstep(.45f,.65f,r)*(1.f-smoothstep(.75f,1.f,r));
        alpha*=ring*saturate(.4f+.8f*sin(atan2(i.uv.y,i.uv.x)*6.f));
    } else {
        // Clear in the middle, a dim rim below and one bright point towards the sky.
        float body=1.f-smoothstep(.82f,1.f,r);
        float rim=body*smoothstep(.55f,.9f,r);
        float spark=1.f-smoothstep(.08f,.3f,length(i.uv-float2(-.25f,.42f)));
        colour=mix(colour*mix(1.f,.45f,rim*saturate(.5f-i.uv.y)),float3(1),spark);
        alpha*=body*(.08f+.11f*rim)+.45f*spark;
    }
    return half4(half3(colour*alpha),half(alpha));
}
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
    bool old=own.y<mix(.12f,.85f,autumn);
    uint pick=old ? uint(own.z*8.f) : uint(own.z*6.f);
    o.uv=old ? float2((float(pick%2)+q.y)*.5f,.5f+(float(pick/2)+1.f-q.x)*.125f)
             : (q+float2(pick%3,pick/3))/float2(3,4);
    // Tumble about two axes, quicker in the gust.
    float a=t*(1.1f+2.2f*h.x)+k.w*6.2831853f+1.5f*gust, b=t*(.7f+1.3f*k.y)+h.z*6.2831853f;
    float3 along=float3(cos(a)*cos(b),sin(b),sin(a)*cos(b));
    float3 side=normalize(cross(along,float3(sin(b*1.3f),cos(a*.8f),.4f)));
    float span=(.1f+.07f*own.w)*shown;
    p+=along*((q.y-.5f)*span)+side*((q.x-.5f)*span*(old ? .58f : .7f));
    d=p-eye;
    z=dot(d,f.look.xyz);
    o.clip=seen(onView(d,f),z,f);
    o.normal=normalize(cross(side,along));
    float3 hue=old ? mix(float3(.35f,.28f,.21f),float3(.86f,.67f,.46f),h.y)
                   : mix(float3(.12f,.24f,.10f),float3(.73f,.82f,.34f),h.y);
    if(!old && autumn>0.f)hue=mix(hue,mix(float3(.9f,.33f,.07f),float3(.95f,.66f,.09f),h.y),autumn);
    o.tone=float4(hue,far);
    return o;
}
fragment half4 fallPixel(Mote i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> leaf [[texture(4)]]) {
    float4 albedo=leaf.sample(leafSampler,i.uv);
    if(albedo.a<.46f)discard_fragment();
    float3 base=albedo.rgb*i.tone.rgb, N=normalize(i.normal);
    // Half in the sun on average, with some of it coming through from behind.
    float3 c=base*(mix(f.ground.rgb,f.skylight.rgb,saturate(.55f+.5f*abs(N.y)))
                   +f.sun.rgb*(.12f+.3f*abs(dot(N,f.light.xyz))));
    c=mix(c,mix(float3(.23f,.31f,.39f),float3(.028f,.055f,.105f),f.skylight.w),1.f-exp(-i.tone.a*.005f));
    return half4(half3(finishLight(c,f.ground.w)),1);
}

// Measured crop origins and stem bases in the 2048-square moss atlas.
struct Sprig { float4 root, axis, across; };
constant float4 patches[] = {
    {98,178,227,354}, {555,125,167,996}, {871,110,178,968},
    {1292,325,317,623}, {1694,349,227,354}, {112,1316,311,400},
    {537,1331,341,495}, {995,1275,251,549}, {1440,1318,341,495}
};
constant float bases[] = {224,626,1011,1327,1820,278,679,1152,1582};
struct MossPoint {
    float4 clip [[position]];
    float3 p;
    half3 normal;
    float2 uv;
    half3 tone;
};

inline float loadAt(float3 root,constant Frame& f) {
    float press=0;
    for(uint k=0;k<2;k++){
        float4 a=f.paw[k];
        float3 delta=(root-float3(sin(a.x)*a.z,a.y+.008f,cos(a.x)*a.z))*float3(51,32,51);
        float distance=dot(delta,delta);
        press=max(press,(1-smoothstep(.36f,1.42f,distance))*(1-smoothstep(.0005f,.0065f,a.w)));
    }
    return press;
}

vertex MossPoint sprigVertex(device const Sprig* data [[buffer(0)]],constant Frame& f [[buffer(1)]],
                             uint v [[vertex_id]],uint n [[instance_id]]) {
    Sprig s=data[n];
    float3 delta=s.root.xyz-f.eyeTime.xyz;
    float3 R=normalize(float3(s.root.x,0,s.root.z));
    float distance2=dot(delta,delta);
    MossPoint out={};
    if(distance2>.7f || dot(delta,R)>.023f){
        out.clip=float4(0,0,-1,1);
        return out;
    }
    uint id=uint(s.root.w);
    float4 chart=patches[id];
    float2 q=float2(v&1,v>>1);
    float2 pixel=chart.xy+float2(q.x,1-q.y)*chart.zw;
    float u=(pixel.x-bases[id])/chart.w;
    float wind=.025f*sin(3.1f*f.eyeTime.w+s.root.x*8.f+s.root.y*5.f);
    float3 stem=s.axis.xyz;
    float pressure=loadAt(s.root.xyz,f);
    // Leave the stem base pinned and fold the tip against the grain.
    stem-=R*dot(stem,R)*pressure*.91f;
    stem.y-=pressure*length(s.axis.xyz)*.58f;
    float fade=1-smoothstep(.21f,.69f,distance2);
    float3 p=s.root.xyz+fade*(stem*q.y+s.across.xyz*(u+wind*q.y));
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    out.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    out.p=p;
    out.normal=half3(normalize(R+.59f*normalize(cross(s.axis.xyz,s.across.xyz))));
    out.uv=pixel/2048.f;
    out.tone=half3(q.y,s.across.w,pressure);
    return out;
}

fragment half4 sprigPixel(MossPoint i [[stage_in]],constant Frame& f [[buffer(1)]],
                          texture2d<float> sky [[texture(3)]],depth2d<float> shadow [[texture(6)]],
                          texture2d<float> atlas [[texture(7)]],texture3d<float> field [[texture(8)]]) {
    float4 v=atlas.sample(leafSampler,i.uv);
    float coverage=1.f;
    if(f.feedback.w<0)coverage=smoothstep(.10f,.65f,v.a);
    else if(v.a<.35f)discard_fragment();
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0) return half4(0);
    #endif
    float3 N=float3(i.normal),L=f.light.xyz;
    // Muted roots and translucent, lighter tips.
    float3 c=v.rgb*float3(.60f,.68f,.53f)+float3(.014f,.023f,.004f);
    float3 base=c*mix(.47f,1.16f,float(i.tone.y))*(.36f+.64f*float(i.tone.x));
    float sun=underCrown(i.p,f,sky,field)*visibility(i.p+N*.0009f,f,shadow)*(.08f+.92f*abs(dot(N,L)));
    float3 ambient=float3(.50,.57,.50)*max(1.f+(f.skylight.xyz-noonSky),0.f);
    float3 sunlight=float3(1.38,1.15,.76)+(f.sun.xyz-noonSun)*float3(.368f,.367f,.330f);
    float3 lit=base*(ambient+sunlight*sun);
    lit*=1.f-.68f*float(i.tone.z);
    lit=mix(lit,dot(lit,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),.55f*f.skylight.w);
    return half4(half3(finishLight(lit,f.ground.w)),coverage);
}

// MetalFX writes perceptual BGRA8 into private storage. Read its sRGB view
// at exact pixel centres. The display target performs the final sRGB encode.
fragment half4 presentScaled(Sky i [[stage_in]], texture2d<half, access::read> image [[texture(0)]]) {
    return image.read(uint2(i.p.xy));
}
