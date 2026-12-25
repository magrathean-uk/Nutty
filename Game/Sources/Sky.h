// The far wood, the sky and the forest floor behind everything else.
#pragma once
#include "Common.h"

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
// Fair weather cloud on a high deck, from the alpha of the floor picture. x is how much of it hides
// the blue, y how much light its own body keeps from this side.
inline float2 cloudCover(float3 ray,constant Frame& f,texture2d<float> pattern) {
    float t=f.eyeTime.w;
    float2 q=ray.xz/max(.16f,ray.y+.05f)*.105f-float2(.00065f,.00024f)*t+float2(.18f,.41f);
    // A broad heap, billows on it, and torn edges on those. The small parts drift a little faster.
    float body=pattern.sample(soft,q).a;
    if(body<.004f)return float2(0,1);
    float billow=pattern.sample(soft,q*3.3f+float2(.3f,.7f)-.0009f*t).a, torn=pattern.sample(soft,q*9.1f+float2(.6f,.2f)-.0021f*t).a;
    float thick=body+smoothstep(0.f,.20f,body)*(.42f*(billow-.36f)+.20f*(torn-.36f));
    // Seen from below a heap is bright where it is thin and where it bulges to the sun, and soft grey
    // under its thickest part.
    float2 sunward=normalize(f.light.xz)*.012f;
    float over=pattern.sample(soft,q+sunward,bias(2.f)).a;
    return float2(smoothstep(.06f,.50f,thick),saturate(1.08f-.95f*smoothstep(.18f,.95f,.55f*over+.55f*thick)));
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
                        texture2d<float> sky [[texture(3)]],texture2d<float> pattern [[texture(9)]],
                        texture2d<float> cloud [[texture(18)]]) {
    float ground=0;
    float3 d=skyRay(i.uv,f), env=0;
    // In play the wood and the floor of FarWood.h hide all that lies below the eye.
    if(f.look.w<=0.f && d.y<-.005f)return half4(0,0,0,1);
    // The photograph is only for the start screen. In play the wood of FarWood.h stands in front.
    float photo=saturate(f.look.w*3.f);
    if(photo>0.f) {
        float3 dir=crownRay(d,f,ground);
        env=sky.sample(soft,panorama(dir),level(max(0.f,2.4f*f.look.w-.88f))).rgb;
        if(f.look.w>0.f) {
            // Behind the squirrel on the start screen the wood is out of focus: two rings of taps
            // on the disc of a wide lens.
            float3 a=normalize(cross(dir,float3(.13f,.98f,.15f))), b=cross(dir,a);
            for(uint k=0;k<8;k++) {
                float turn=2.3999632f*float(k)+.4f, reach=(k<3 ? .017f : .036f)*f.look.w;
                env+=sky.sample(soft,panorama(normalize(dir+(a*cos(turn)+b*sin(turn))*reach)),level(1.8f)).rgb;
            }
            env/=9.f;
            env=mix(env,mix(float3(dot(env,float3(.30f,.60f,.10f))),env,.62f)*float3(1.16f,1.f,.80f),f.look.w);
        }
        if(ground>0.f && f.floor.x>1.5f) {
            // From above, the photograph only has a grazing view of the floor further out. Lay the
            // well seen patch in front of the camera there instead, mirrored from tile to tile.
            float2 at=f.eyeTime.xz+f.skyShift.xz+d.xz*ground;
            float fine=max(0.f,log2(ground*.06f));
            float3 near=floorTile(at*.108f+float2(.21f,.37f),fine,sky);
            // A second lay of it, turned and larger, breaks up the mirror images.
            float2 turned=float2(at.x*.809f-at.y*.588f,at.x*.588f+at.y*.809f);
            near=mix(near,floorTile(turned*.071f+.4f,fine,sky),smoothstep(.40f,.62f,pattern.sample(soft,at*.037f,level(0)).r));
            near*=.36f+.86f*pattern.sample(soft,at*.019f+.3f,level(1)).r;
            env=mix(env,near,smoothstep(1.5f,5.f,f.floor.x)*smoothstep(2.5f,6.f,length(at)));
        }
    }
    float sun=saturate(dot(d,f.light.xyz));
    float2 cover=cloudCover(d,f,cloud);
    float clouds=max(cover.x,.92f*f.weather.x);
    // The photograph is of a day. The hour is told by grading it, the sky behind it and the glow.
    float warm=warmth(f.sun.xyz), night=f.skylight.w, low=1.f-saturate(d.y);
    float3 dSun=f.sun.xyz-noonSun, dSky=f.skylight.xyz-noonSky;
    // How late it is: the colours of the air change with the height of the sun, not only its own.
    float late=saturate((noonSky.y-f.skylight.y)*1.7f);
    float3 zenith=mix(float3(.055f,.205f,.60f),float3(.115f,.20f,.40f),late);
    float3 horizon=mix(float3(.60f,.80f,1.00f),float3(1.05f,.60f,.36f),late);
    float rise=saturate(d.y), pale=(1.f-rise)*(1.f-rise);
    float3 blue=mix(zenith,horizon,.12f*(1.f-rise)+.88f*pale);
    // Late in the day the warmth goes over a pale peach and a soft grey into the blue, round the sun too.
    float glowing=max(pale,smoothstep(.62f,1.f,sun)*.85f);
    // The light goes in the west. Over the other half of the sky the blue comes down.
    float west=smoothstep(-.35f,.55f,dot(d.xz,normalize(f.light.xz)));
    glowing*=mix(1.f,.45f+.55f*west,late);
    float3 evening=glowing<.45f ? mix(zenith,float3(.42f,.43f,.47f),glowing/.45f)
                                : mix(float3(.42f,.43f,.47f),float3(1.12f,.70f,.44f),(glowing-.45f)/.55f);
    blue=mix(blue,evening,late);
    // A heap of cloud is white towards the sun and grey-blue where its own body stands in the way.
    // In a shower there is only the grey sheet.
    float lit=mix(cover.y,.45f,f.weather.x);
    float3 heap=mix(mix(float3(.50f,.57f,.68f),float3(.33f,.38f,.47f),late),mix(float3(1.34f,1.34f,1.33f),mix(float3(.70f,.71f,.72f),float3(1.60f,1.00f,.62f),west),late),lit);
    float3 skyc=mix(blue,heap,clouds*.92f);
    skyc=mix(skyc,mix(float3(.84f,1.02f,1.35f),float3(1.50f,.92f,.44f),warm),(.55f*pow(sun,26.f)+.3f*pow(sun,160.f))*saturate(f.sun.w));
    // Only the brightness of the hour. Its colour is in the gradient, and twice over it turns violet.
    skyc*=max(1.f+dot(dSky,float3(.3f,.5f,.2f))*mix(.85f,.45f,late),0.f);
    // The distant leaves take the colour of the sun and of the sky.
    float3 wood=env*float3(.65f,.82f,.52f)*max(1.f+dSun*.14f+dSky*.50f,0.f);
    wood*=mix(float3(1),float3(1.22f,.90f,.58f),warm);
    float open=mix(1.f,smoothstep(.53f,.98f,min(env.r,env.b)),photo);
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
    // Between the peach of the west and the blue overhead lies a pale grey, never lilac.
    skyc.rb-=1.1f*max(0.f,min(skyc.r,skyc.b)-skyc.g);
    float3 c=mix(wood,skyc,open);
    if(photo>0.f && d.y<0.f) {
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
    c+=tint*(pow(sun,90.f)*.30f+pow(sun,900.f)*1.6f+pow(sun,7000.f)*9.f)*f.sun.w;
    // A grain finer than one step of the screen, or the clear sky shows as bands.
    float grain=fract(52.9829189f*fract(dot(i.p.xy,float2(.06711056f,.00583715f))))-.5f;
    return half4(half3(finishLight(c,f.ground.w)+grain/300.f),1);
}
