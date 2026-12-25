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
// MARK: The sky

// What the air scatters, from the table of Tools/air.py. Across lies the turn from the sun, down the look
// upwards, in depth the height of the sun. Under the 40 looks lie four rows of light, one for each height.
constexpr sampler airSoft(coord::normalized,filter::linear,address::clamp_to_edge);
constant float skyLooks=40.f, skyRows=44.f;
inline float skyHour(float high) {
    // As height_of there, the other way round.
    return high<0.f ? .3f-.3f*sqrt(min(1.f,-high/16.f)) : .3f+.7f*sqrt(min(1.f,high/70.f));
}
inline float4 airGlow(float3 d,float3 sun,float hour,texture3d<float> air) {
    float2 a=d.xz, b=sun.xz;
    float turned=.5f-.5f*dot(a,b)/max(1e-4f,sqrt(dot(a,a)*dot(b,b)));
    float up=sqrt(max(0.f,asin(clamp(d.y,0.f,1.f))*.63661977f));
    return air.sample(airSoft,float3(turned,clamp(up*skyLooks,.5f,skyLooks-.5f)/skyRows,hour),level(0));
}
// 0 the sun on a cloud, 1 an even sky, 2 the haze about the sun, 3 the sky on the wood.
inline float4 airRow(uint row,float hour,texture3d<float> air) {
    return air.sample(airSoft,float3(.5f,(skyLooks+.5f+float(row))/skyRows,hour),level(0));
}
// How haze throws light on ahead.
inline float ahead(float c,float g) { float g2=g*g, k=1.f+g2-2.f*g*c; return .0795775f*(1.f-g2)/(k*sqrt(k)); }

// How torn an edge is at a place on the sheet of cloud. Lumps upon lumps, for one size alone would show its squares.
inline float tornAt(float2 q,texture2d<float> noise) {
    return noise.sample(soft,q*.43f,level(0)).r*.50f+noise.sample(soft,float2(q.x*.8f-q.y*.6f,q.x*.6f+q.y*.8f)*1.03f+.3f,level(0)).r*.36f
          +noise.sample(soft,q*2.41f+.7f,level(0)).r*.14f-.5f;
}
// One look at the picture of the clouds. The squares it is packed in are five texels wide and show in the wide soft
// rim of a rain sheet. Four looks spread over one square hide them, and rain cloud has nothing so fine to lose.
inline float4 packedCloud(float2 uv,float fine,bool rain,sampler dome,texture2d<float> clouds) {
    if(!rain)return clouds.sample(dome,uv,level(fine));
    float2 s=1.6f*exp2(fine)/float(clouds.get_width()), t=float2(s.x,-s.y);
    return .25f*(clouds.sample(dome,uv+s,level(fine))+clouds.sample(dome,uv-s,level(fine))
                +clouds.sample(dome,uv+t,level(fine))+clouds.sample(dome,uv-t,level(fine)));
}
// The traced clouds: x what they give back of an even sky, y of the sun, z how much they cover.
// They are half domes, looked up from below, with the sun to the right. See Tools/clouds.py.
inline float3 cloudsAt(float2 at,float row,float high,float pixel,float2 q,texture2d<float> clouds,texture2d<float> noise) {
    constexpr sampler dome(filter::linear,mip_filter::linear,address::clamp_to_edge);
    float2 uv=(at*.5f+.5f+float2(0,row))*.5f;
    float fine=max(0.f,log2(pixel*float(clouds.get_width())*.15915494f));
    float4 a=packedCloud(uv,fine,row>.5f,dome,clouds);
    // Most of a fair sky is clear, and there is nothing more to look up.
    if(a.a<.004f)return float3(0);
    float4 b=packedCloud(uv+float2(.5f,0),fine,row>.5f,dome,clouds);
    // The light goes over from one height of the sun to the next.
    float lit=high>45.f ? mix(a.b,a.g,saturate((high-45.f)/23.f)) : high>25.f ? mix(b.r,a.b,(high-25.f)/20.f) :
              high>12.f ? mix(b.g,b.r,(high-12.f)/13.f) : high>4.f ? mix(b.b,b.g,(high-4.f)/8.f) : mix(b.a,b.b,saturate((high+3.f)/7.f));
    // The trace is as fine as a finger held out. Torn edges finer than that are added where it is thin.
    // The rim of a rain sheet is wide and soft, and strong tearing would show there as a weave.
    float edge=a.a*(1.f-a.a), cover=edge>.004f ? saturate(a.a+edge*(row>.5f ? .35f : 1.3f)*tornAt(q,noise)) : a.a;
    return float3(float2(a.r*a.r*1.2f,lit*lit*2.5f)*(cover/max(a.a,.01f)),cover);
}
// All clouds along `d`. They drift over the wood and back in some minutes, so that every tree has another sky
// above it and mostly some blue. The light in them belongs to one place of the sun, so they do not go round.
// A shower comes up from where the wind blows.
inline float3 cloudLook(float3 d,float3 sun,float pixel,constant Frame& f,texture2d<float> clouds,texture2d<float> noise) {
    float t=f.eyeTime.w;
    float2 off=normalize(sun.xz);
    float2 q=d.xz/(d.y+.35f)+off*(-.42f+.46f*sin(t*.0131f+2.4f))+float2(-off.y,off.x)*(.10f+.44f*sin(t*.0093f+.4f));
    float Q=dot(q,q), y=(sqrt(max(0.f,1.f+Q*(1.f-.1225f)))-.35f*Q)/(1.f+Q);
    y=clamp(y,0.f,1.f);
    // The clouds were lit from one side. That side stays where it is while the sun goes round, or the sky would turn.
    float2 flat=q/max(1e-4f,sqrt(Q)), to=float2(.035f,.9994f);
    float2 at=float2(dot(flat,to),dot(flat,float2(-to.y,to.x)))*(acos(y)*.63661977f);
    float high=asin(sun.y)*57.29578f, over=f.air.y;
    float front=smoothstep(0.f,.42f,over*1.42f-(.5f+.5f*dot(d.xz,bearing.xz)));
    float3 c=0;
    if(front<1.f)c+=(1.f-front)*cloudsAt(at,0.f,high,pixel,q,clouds,noise);
    // A sheet of rain cloud is darker where it hangs lower.
    if(front>0.f)c+=front*cloudsAt(at,1.f,high,pixel,q,clouds,noise)*float3(float2(1.f+.7f*(noise.sample(soft,q*.017f+.2f,level(0)).r*.6f+noise.sample(soft,q*.047f,level(0)).r*.4f-.5f)),1.f);
    // Far off all of them sink into the pale rim.
    return c*smoothstep(.02f,.16f,d.y);
}

// Stars: one to a cell on a sheet that keeps every angle true, so that all of them are round. `pixel` is the
// angle of a pixel. A bright one is not larger than a faint one, only brighter.
inline float3 starsAt(float3 d,float pixel) {
    float open=1.f+max(0.f,d.y);
    float2 q=d.xz/open;
    float3 c=0;
    for(uint k=0;k<2;k++) {
        float scale=k==0 ? 34.f : 15.f;
        float2 p=q*scale+(k==0 ? 7.3f : 91.7f), cell=floor(p);
        float4 h=chance(uint(int(cell.x)+4096)*8192u+uint(int(cell.y)+4096),21u+k);
        // Each is half as often as one of 0.6 times its light.
        float light=(k==0 ? .035f : .16f)*min(12.f,pow(max(h.z,.004f),-.75f)-.92f);
        float2 off=(p-cell-.18f-.64f*h.xy)*open/scale;
        float r=dot(off,off)/(pixel*pixel*.75f);
        if(r>9.f)continue;
        // From the ember of Betelgeuse to the blue of Rigel, most of them white.
        float hue=h.w*2.f-1.f;
        hue*=hue*hue;
        c+=light*exp(-r)*(hue<0.f ? mix(float3(1),float3(1.25f,.86f,.55f),-hue) : mix(float3(1),float3(.72f,.88f,1.35f),hue));
    }
    return c;
}
// The Milky Way: a pale arch, brighter towards one end, split along its middle by dark dust.
inline float3 milkyWay(float3 d,texture2d<float> noise) {
    constexpr float3 pole=float3(.788f,.268f,-.554f), heart=float3(-.391f,.920f,-.036f);
    float off=dot(d,pole);
    if(abs(off)>.42f)return float3(0);
    float2 q=float2(dot(d,heart),dot(d,cross(pole,heart)));
    float lump=noise.sample(soft,q*.031f+off*.02f,level(0)).r*.5f+noise.sample(soft,q*.083f+float2(off*.11f,.3f),level(0)).r*.3f
              +noise.sample(soft,q*.21f+float2(.7f,off*.27f),level(0)).r*.2f;
    float wide=.115f+.05f*q.x, band=exp(-off*off/(wide*wide));
    float dust=smoothstep(.40f,.62f,lump+.10f*q.x)*exp(-pow((off-.02f+.10f*(lump-.5f))/.055f,2.f));
    return float3(.0112f,.0137f,.0182f)*(band*(.35f+1.3f*lump)*(1.f-.75f*dust)*(.65f+.5f*q.x));
}

// The whole of it, in the light of the hour. `pixel` is the angle of a pixel.
inline float3 heaven(float3 d,float pixel,constant Frame& f,texture3d<float> air,texture2d<float> clouds,texture2d<float> moon,
                     texture2d<float> noise) {
    float high=f.air.x, hour=skyHour(high);
    float3 S=sunTrue(f);
    float4 blue=airGlow(d,S,hour,air), haze=airRow(2,hour,air);
    // Between the last haze of the sun and the first of the moon one goes over into the other.
    float turn=smoothstep(-3.5f,-10.f,high);
    float2 west=float2(sin(f.air.w),cos(f.air.w))*.9945f;
    float3 low=high<-6.f ? float3(west.x,-.1045f,west.y) : S;
    float c=dot(d,low), m=dot(d,moonWay), day=saturate((high+6.f)/5.f);
    float3 sky=blue.rgb;
    float moonUp=smoothstep(6.f,-9.f,high);
    float3 hazy=haze.rgb*(1.f-turn), moony=float3(.72f,.92f,1.2f)*turn;
    // Rain washes the air and hides the glow.
    float washed=.7f*f.air.y;
    if(turn<1.f)sky+=hazy*(blue.a*mix(.62f*ahead(c,.60f)+.32f*ahead(c,.82f)+.06f*ahead(c,.955f),.0795775f,washed));
    if(turn>0.f)sky+=moony*(blue.a*mix(.7f*ahead(m,.60f)+.3f*ahead(m,.84f),.0795775f,washed));
    float3 cloud=cloudLook(d,S,pixel,f,clouds,noise);
    float clear=1.f-cloud.z, thin=cloud.z*clear;
    // The disc is wider than the true one, as every lens makes it.
    float disc=day*(1.f-f.air.y)*saturate((high+.8f)*.8f);
    if(disc>0.f && c>.99f) {
        float away=sqrt(max(0.f,2.f-2.f*c));
        sky+=haze.rgb*(disc*(26.f*(1.f-smoothstep(.0062f,.0062f+max(.0016f,1.5f*pixel),away))+1.1f*exp(-away*75.f)+(f.laid.w<0.f ? 4.f*exp(-away*170.f) : 0.f)));
    }
    if(moonUp>0.f) {
        float3 L=moonWay;
        float covered=0.f;
        if(m>.9998f) {
            // It leans, as it does on its way down.
            float3 A=normalize(cross(float3(0,1,0),L)), B=cross(L,A);
            float2 at=float2(dot(d,A),dot(d,B))/.0132f;
            at=float2(at.x*.82f+at.y*.57f,at.y*.82f-at.x*.57f);
            constexpr sampler face(filter::linear,mip_filter::linear,address::clamp_to_zero);
            float seen=moon.sample(face,float2(.5f+.4808f*at.x,.5f-.4808f*at.y),level(max(0.f,log2(pixel/.000214f)-.35f))).r;
            covered=1.f-smoothstep(.96f,1.02f,length(at));
            // By dusk it is a pale thing, at night it is the brightest there is, and still has its face.
            sky+=float3(1.f,.97f,.90f)*(seen*mix(.20f,.98f,moonUp)*moonUp);
        }
        float dark=smoothstep(-5.f,-12.f,high);
        if(dark>0.f && clear>.02f) sky+=(1.f-covered)*dark*(starsAt(d,pixel)*(1.f-.7f*smoothstep(.85f,.999f,m))+milkyWay(d,noise));
        float away=sqrt(max(0.f,2.f-2.f*m));
        sky+=float3(.62f,.78f,1.05f)*(moonUp*(.085f*exp(-away*17.f)+.07f*exp(-away*75.f)));
    }
    if(cloud.z<=0.f)return sky;
    // A cloud over the blue. Its own light comes from the whole sky, from the sun and from the wood below.
    float3 sun=airRow(0,hour,air).rgb, even=airRow(1,hour,air).rgb;
    // Through a whole sheet of rain cloud little of the colour of a low sun comes down, and less of its light.
    float sheet=f.air.y*(1.f-smoothstep(4.f,30.f,high));
    sun=mix(sun,float3(dot(sun,float3(.21f,.72f,.07f)))*float3(1.06f,.98f,.98f),.72f*f.air.y)*(1.f-.35f*sheet);
    // A low sun shines on their undersides, and they glow against a sky that has gone deep. By night they are
    // dark, but for their edges.
    float eve=smoothstep(16.f,3.f,high)*(1.f-smoothstep(-3.f,-7.f,high))*(1.f-sheet), dark=smoothstep(-5.f,-12.f,high);
    // Light that has gone through so much water has lost its blue: a rain cloud is grey.
    even=mix(even,float3(dot(even,float3(.21f,.72f,.07f)))*float3(.97f,1.f,1.05f),.8f*f.air.y);
    // One that snows is high, thin and bright, and so is mist.
    float grey=mix(.62f,.92f,saturate(max(f.falls.y,f.falls.z)))+.55f*f.falls.y;
    float3 lit=cloud.x*mix(.55f+.45f*cloud.x,1.f,f.air.y)*(even*(mix(1.05f,grey,f.air.y)*(1.f-.42f*eve-.55f*dark))+sun*float3(.030f,.036f,.024f))+cloud.y*sun*(mix(.39f,.27f,f.air.y)*(1.f+3.6f*eve));
    // Where it is thin the glow behind it comes through, and its edge blazes.
    if(thin>0.f)lit+=(hazy*(.55f*ahead(c,.86f)+.10f*ahead(c,.965f))+moony*(.5f*ahead(m,.86f)))*(thin*blue.a*(1.f-.8f*f.air.y));
    return sky*clear+lit;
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
                        texture3d<float> air [[texture(4)]],texture2d<float> clouds [[texture(HIGH(31))]],
                        texture2d<float> moon [[texture(HIGH(32))]]) {
    float ground=0;
    float3 d=skyRay(i.uv,f), env=0;
    // The angle of a pixel, for whatever must not be finer than one.
    float slant=dot(d,f.look.xyz), pixel=abs(dfdy(i.uv.y))*f.upY.w*slant*sqrt(slant);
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
    // The photograph is of a day. The hour is told by grading it and by the sky behind it.
    float warm=warmth(f.sun.xyz), night=f.skylight.w, low=1.f-saturate(d.y);
    float3 dSun=f.sun.xyz-noonSun, dSky=f.skylight.xyz-noonSky;
    // The distant leaves take the colour of the sun and of the sky.
    float3 wood=env*float3(.65f,.82f,.52f)*max(1.f+dSun*.14f+dSky*.50f,0.f);
    wood*=mix(float3(1),float3(1.22f,.90f,.58f),warm);
    float open=mix(1.f,smoothstep(.53f,.98f,min(env.r,env.b)),photo);
    if(night>0.f && photo>0.f) {
        // Moonlit leaves lose their green. Mist gathers between the far trunks.
        float lum=dot(env,float3(.21f,.72f,.07f));
        float3 pale=float3(.004f,.009f,.020f)+lum*float3(.035f,.068f,.120f)
                    +float3(.008f,.018f,.034f)*smoothstep(.45f,1.f,low);
        wood=mix(wood,pale,night);
    }
    float3 skyc=0;
    if(open>0.f) {
        skyc=heaven(d,pixel,f,air,clouds,moon,pattern);
        // Fog and falling snow hang before the sky as they do before the trees, thickest along the ground.
        float thick=min(1.f,f.falls.z+.85f*f.falls.y);
        if(thick>0.f)skyc=mix(skyc,airColour(d,40.f,f),1.f-exp(-2.6f*thick/max(.35f,d.y)));
    }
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
    // A grain finer than one step of the screen, or the clear sky shows as bands.
    float grain=fract(52.9829189f*fract(dot(i.p.xy,float2(.06711056f,.00583715f))))-.5f;
    // One step of it is wider in the light than in the dark.
    c=finishLight(c,f.ground.w);
    return half4(half3(c+grain*(.0005f+.0098f*sqrt(c))),1);
}

// MARK: Looking into the light

// When the sun stands behind the crown its light spills over the leaves in front of it. How much, the crown
// itself says: a few looks from the eye to the sun, through the leaves as the wind moves them and past the
// limbs in the sun's map. Each look stands for one side of the disc, and the rays on that side live from it.
// All of it is worked out at the corners of one square. It is added to the picture and changes nothing in it.
struct Glare { float4 clip [[position]]; float2 at; float3 tone [[flat]]; float4 one [[flat]], two [[flat]]; float rays [[flat]]; };
vertex Glare glareVertex(constant Frame& f [[buffer(1)]],texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                         texture3d<float> field [[texture(8)]],texture3d<float> air [[texture(4)]],uint v [[vertex_id]]) {
    Glare o={};
    o.clip=float4(0,0,-1,1);
    float night=f.skylight.w;
    if(dot(f.light.xyz,f.look.xyz)<.2f || f.sun.w<=0.f)return o;
    float3 A=normalize(cross(float3(0,1,0),f.light.xyz)), B=cross(f.light.xyz,A);
    float side[8], through=0.f;
    for(uint k=0;k<8;k++) {
        float turn=.78539816f*(float(k)+.5f);
        float3 to=A*cos(turn)+B*sin(turn), p=f.eyeTime.xyz+to*.012f, q=f.eyeTime.xyz+to*.052f;
        float near=crownField(homeward(p,f),f,field)*glimpse(p,f,shadows), wide=crownField(homeward(q,f),f,field)*glimpse(q,f,shadows);
        side[k]=.65f*near+.35f*wide;
        through+=.125f*side[k];
    }
    float broad=crownBroad(f.eyeTime.xyz,f,sky);
    through*=broad;
    // With no sun coming through there is nothing to lay over the picture.
    if(through<.02f)return o;
    float some=smoothstep(.02f,.14f,through);
    float2 at=(float2(v&1,v>>1)*2.f-1.f), middle=onView(f.light.xyz,f);
    o.at=at;
    float3 day=airRow(2,skyHour(f.air.x),air).rgb*float3(1.f,.97f,.88f);
    o.tone=mix(day,float3(.45f,.62f,1.f),night)*(f.sun.w*through*some*mix(.60f,.20f,night));
    float4 all=float4(max(.02f,through/max(broad,.01f)));
    o.one=min(2.2f,float4(side[0],side[1],side[2],side[3])/all);
    o.two=min(2.2f,float4(side[4],side[5],side[6],side[7])/all);
    // The iris makes no rays in moonlight, and none when nearly all of the disc is free.
    o.rays=(1.f-night)*(1.f-.45f*saturate(through*1.4f));
    o.clip=float4((middle+at*.46f)/float2(f.rightX.w,f.upY.w),.0001f,1);
    return o;
}
fragment half4 glarePixel(Glare i [[stage_in]],texture2d<float> noise [[texture(9)]]) {
    float r2=dot(i.at,i.at), rest=saturate(1.f-r2);
    if(rest<=0.f)return half4(0);
    float r=sqrt(r2);
    // A bright heart in a wide veil that ends without an edge.
    float c=rest*rest*rest*(.13f+.42f*exp2(-26.f*r2)+.55f*min(1.f,3.f*i.rays)*exp2(-190.f*r2));
    if(i.rays>0.f && r>.004f) {
        // Rays as an eye makes them: many, fine, no two alike, soft by the heart and lost further out.
        float2 way=i.at/r;
        float part=fract(atan2(way.y,way.x)*.15915494f)*8.f-.5f;
        int a=int(floor(part)), b=(a+1)&7;
        a&=7;
        float side=mix(a<4 ? i.one[a] : i.two[a-4],b<4 ? i.one[b] : i.two[b-4],smoothstep(0.f,1.f,fract(part)));
        float fine=noise.sample(soft,way*.17f+.37f,level(0)).r, finer=noise.sample(soft,way*.46f+.81f,level(0)).r;
        float ray=smoothstep(.50f,.93f,fine*.55f+finer*.45f+.12f), far=.10f+.34f*fine*side;
        c+=i.rays*rest*side*ray*.50f*exp(-r/far*2.6f)*smoothstep(.0f,.05f,r);
    }
    float grain=fract(52.9829189f*fract(dot(i.clip.xy+float2(37,17),float2(.06711056f,.00583715f))))-.5f;
    return half4(half3(max(i.tone*c+grain*min(.0045f,.0008f+.02f*max(i.tone.r,i.tone.b)*c)*min(1.f,40.f*c),0.f)),0);
}
