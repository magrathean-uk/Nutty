// Fire. What burns about the squirrel, about a branch that it goes through and about the clot of resin on the bark is
// followed through a small body of hot gas for every point of a small picture, ahead of the wood. Fire.swift says what
// burns and lays that picture into the wood. The light it throws on everything else is `fireLight`.
#pragma once
#include "Common.h"

// MARK: Its light

// Light that the camera takes in as much of by night as by day would drown the wood there. This is the share of the
// longer exposure that a flame gets.
inline float fireShown(constant Frame& f) {return 1.f/sqrt(max(.05f,f.ground.w));}

// A flame of soot, about 1,900 K.
constant float3 fireTint=float3(1.f,.40f,.105f);
// So far it reaches, squared: a small flame lights nothing at ten metres, and there it need not be worked out. The light
// of a clot is nearly all that a clot costs, so it ends where daylight drowns it, and further out by night.
inline float fireReach(constant Frame& f) {return min(144.f,mix(9.f,50.f,smoothstep(.05f,.068f,f.flame.w))*f.flame.w*clamp(f.ground.w,1.f,6.f));}
// What a place with this colour, looking towards N, sends to the eye from the light of the fire. The fire is as large
// as the animal, so its light comes from a little all round and goes softly over an edge. `rough` as in Surface.
// Costs nothing where nothing burns.
inline float3 fireLight(float3 p,float3 N,float3 V,float3 base,float rough,constant Frame& f) {
    if(f.flame.w<=0.f)return float3(0);
    float3 d=f.flame.xyz-p;
    float d2=dot(d,d), most=fireReach(f);
    if(d2>most)return float3(0);
    float far=sqrt(d2), wide=saturate(.10f/max(far,.01f));
    float3 L=d/max(far,1e-3f), H=normalize(L+V);
    float lit=saturate((dot(N,L)+.35f*wide)/(1.f+.35f*wide));
    // A wide light gives a wide glint.
    float a=saturate(rough*rough+.35f*wide), a2=a*a, NoH=saturate(dot(N,H));
    float spec=.04f*a2/(4.f*pow(NoH*NoH*(a2-1.f)+1.f,2.f));
    float fade=1.f-smoothstep(.4f*most,most,d2);
    return fireTint*(f.flame.w*fade*min(1.f,fireShown(f))*1.35f/(d2+.095f))*lit*(base+min(spec,1.5f));
}
// The same for a leaf, through which a part goes on.
inline float3 fireLeaf(float3 p,float3 N,float3 top,float3 through,constant Frame& f) {
    if(f.flame.w<=0.f)return float3(0);
    float3 d=f.flame.xyz-p;
    float d2=dot(d,d), most=fireReach(f);
    if(d2>most)return float3(0);
    float c=dot(N,d)*rsqrt(d2+1e-5f);
    return fireTint*(f.flame.w*min(1.f,fireShown(f))*(1.f-smoothstep(.4f*most,most,d2))*1.35f/(d2+.095f))*(top*saturate(c)+through*saturate(-c)+.12f*top);
}
// What small and pale things in the air scatter of it: flakes, drops, smoke. Per corner.
inline float3 fireAir(float3 p,constant Frame& f) {
    if(f.flame.w<=0.f)return float3(0);
    float3 d=f.flame.xyz-p;
    float d2=dot(d,d), most=fireReach(f);
    return fireTint*(f.flame.w*min(1.f,fireShown(f))*(1.f-smoothstep(.4f*most,most,d2))*.60f/(d2+.095f));
}
// The colour of what glows at so many Kelvin, and how bright beside 1,900.
inline float3 fireColour(float T) {
    float x=max(0.f,(T-900.f)*.001f);
    return float3(1.f,.012f+.075f*x+.085f*x*x,.001f+.020f*x*x*x);
}
inline float fireGlow(float T) {return exp(17000.f*(1.f/1900.f-1.f/T));}
// How far hot air shifts what is seen through it, in heights of the picture. It lies round the flame and rises from it.
inline float2 fireShimmer(float2 screen,constant Frame& f) {
    float3 d=f.flame.xyz-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    if(z<.15f)return float2(0);
    float2 at=screen*float2(f.rightX.w,f.upY.w)-onView(d,f), up=onView(d+f.zenith.xyz*.1f,f)-onView(d,f);
    float along=dot(at,up)/max(1e-6f,dot(up,up))*.1f, aside=length(at-up*along*10.f)*z;
    float hot=smoothstep(.17f+.12f*saturate(along),.05f,aside)*smoothstep(-.30f,-.05f,along)*smoothstep(.55f,.10f,along);
    if(hot<=0.f)return float2(0);
    float t=f.eyeTime.w;
    float2 p=float2(aside*60.f,along*34.f-t*21.f);
    return float2(sin(at.x*z*75.f+2.3f*sin(p.y*.7f)+t*9.f)*sin(p.y),cos(at.x*z*58.f-p.y*1.3f)*.6f)*(.00085f*hot*saturate(f.flame.w*5.f));
}

// MARK: The gas

// Matches FireModel.Job in Fire.swift. All of it is in the space in which the eye is given.
struct FireJob {
    // The middle of the box and what burns there: 0 the squirrel, 1 a clot of resin, 2 a branch that bursts, 3 its stump.
    float4 middle;
    // The box: three ways and half its size along each.
    float4 x, y, z;
    // Which way the gas goes, in the box, and how far it has gone. Then what a second takes it on.
    float4 flow;
    // The part of the picture, as onView has it: left, bottom, right, top.
    float4 view;
    // The trunk: a place on its middle line with its radius there, and its way.
    float4 post, postWay;
    // How hot, how long it burns, how long it still will, a number of its own.
    float4 state;
    // The clock, how much smoke, how bright, the steps.
    float4 clock;
    float4 eye, look, right, up;
    // Where in the picture of the flames it goes: left, top, width, height.
    uint4 tile;
};
// A piece of the burning body, in the box: its ends, its radius and how well it burns.
struct FireBone { float4 a, b; };

constexpr sampler fireNoise(filter::linear,address::repeat);
constexpr sampler fireRoom(filter::linear,address::clamp_to_edge);

inline float3 fireCorner(int3 c,int period,uint salt) {
    c=((c%period)+period)%period;
    float4 h=chance(uint(c.x+c.y*period+c.z*period*period),salt);
    float z=h.x*2.f-1.f, a=h.y*6.2831853f, r=sqrt(max(0.f,1.f-z*z));
    return float3(r*cos(a),r*sin(a),z);
}
inline float fireLump(float3 p,int period,uint salt) {
    p*=float(period);
    int3 c=int3(floor(p));
    float3 t=p-float3(c), u=t*t*t*(t*(t*6.f-15.f)+10.f);
    float v[8];
    for(int k=0;k<8;k++) {
        int3 o=int3(k&1,(k>>1)&1,k>>2);
        v[k]=dot(fireCorner(c+o,period,salt),t-float3(o));
    }
    return 1.55f*mix(mix(mix(v[0],v[1],u.x),mix(v[2],v[3],u.x),u.y),mix(mix(v[4],v[5],u.x),mix(v[6],v[7],u.x),u.y),u.z);
}
// Once, when the first fire is drawn: large lumps, two for the way they push each other about, and fine ones.
kernel void fireGrain(texture3d<float,access::write> out [[texture(0)]],uint3 at [[thread_position_in_grid]]) {
    float3 p=(float3(at)+.5f)/float(out.get_width());
    out.write(float4(fireLump(p,4,3)+.45f*fireLump(p,8,4),fireLump(p,4,5)+.4f*fireLump(p,8,6),fireLump(p,4,7)+.4f*fireLump(p,8,8),
                     .7f*fireLump(p,8,9)+.5f*fireLump(p,16,10)),at);
}

// How much there is to burn round the body: x from 1 at the skin down to 0 where the flame ends if the air were still,
// y the metres to the skin and z the metres that the gas has come from it.
kernel void fireField(texture3d<float,access::write> out [[texture(0)]],constant FireJob& j [[buffer(0)]],constant FireBone* bones [[buffer(1)]],
                      constant uint& count [[buffer(2)]],uint3 at [[thread_position_in_grid]]) {
    float3 size=float3(out.get_width(),out.get_height(),out.get_depth());
    float3 p=((float3(at)+.5f)/size*2.f-1.f)*float3(j.x.w,j.y.w,j.z.w), w=j.flow.xyz;
    // In its last second the fire has less and less to give, and its tongues grow short.
    constexpr float thick=.014f;
    float drawn=mix(.62f,.17f,smoothstep(.0f,1.1f,j.state.z));
    float Z=-3.f, skin=1.f, down=0.f, all=1e-4f;
    for(uint k=0;k<count;k++) {
        float3 a=bones[k].a.xyz, ab=bones[k].b.xyz-a, pa=p-a;
        float r=bones[k].a.w, fuel=bones[k].b.w;
        skin=min(skin,length(pa-ab*saturate(dot(pa,ab)/dot(ab,ab)))-r);
        if(fuel<=0.f)continue;
        // The nearest place on the bone when the wake is drawn together.
        float3 qa=pa-w*(dot(pa,w)*(1.f-drawn)), qb=ab-w*(dot(ab,w)*(1.f-drawn));
        float3 d=pa-ab*saturate(dot(qa,qb)/max(1e-7f,dot(qb,qb)));
        float along=dot(d,w), aside=length(d-w*along);
        float e=length(float2(aside,along>0.f ? along*drawn : -along*2.8f))-r;
        float z=1.f-e/thick-2.2f*(1.f-fuel);
        // Neighbours burn together.
        Z=max(Z,z)+.25f*max(0.f,.5f-abs(Z-z))*max(0.f,.5f-abs(Z-z));
        float much=exp(4.f*min(z,1.5f));
        down+=max(0.f,along)*much;
        all+=much;
    }
    out.write(float4(Z,skin,down/all,0),at);
}

struct FireGas { float Z, skin, down, warm; };
// Hot gas at a place of the box.
inline FireGas fireGas(float3 p,constant FireJob& j,texture3d<float> field,texture3d<float> grain) {
    float3 half_=float3(j.x.w,j.y.w,j.z.w), w=j.flow.xyz;
    int kind=int(j.middle.w);
    FireGas g={-3.f,1.f,0.f,0.f};
    float scale=.13f, much=1.f, stretch=.24f;
    float3 q=p;
    if(kind==0) {
        float4 v=field.sample(fireRoom,p/half_*.5f+.5f);
        g={v.x,v.y,v.z,0.f};
        much=mix(.80f,1.75f,smoothstep(0.f,.08f,g.down));
        // Behind the body the wind tears the gas into thin sheets with dark gaps between them, fewer and fewer. Without
        // this limit the wake is one slab.
        g.Z=min(g.Z,mix(1.7f,-.75f,smoothstep(.0f,.17f,g.down)));
        scale=.088f;
        stretch=.25f;
    } else if(kind==1) {
        float3 d=p-float3(0,-half_.y*.62f,-.027f);
        float r=.021f, along=dot(d,w), aside=length(d-w*along);
        g.skin=length(d)-r;
        g.Z=1.f-(length(float2(aside,along>0.f ? along*.17f : -along*1.6f))-r)/.012f;
        g.down=max(0.f,along)*2.1f;
        scale=.070f;
        much=mix(.55f,1.55f,smoothstep(.005f,.055f,along));
    } else if(kind==2) {
        float t=j.state.y, out=1.f-exp(-9.f*t);
        float3 c=float3(0,.22f*(1.f-exp(-4.f*t)),-half_.z*.55f+.26f*(1.f-exp(-5.f*t)));
        float r=.05f+.19f*out;
        // A few great lobes, so that it is no ball.
        float3 d=p-c, push=grain.sample(fireNoise,d*.75f+j.state.w*float3(.31f,.17f,.43f)-w*(t*.12f),level(0)).rgb;
        d+=push*(.05f+.20f*out);
        float far=length(d*float3(1,.80f,1));
        g.Z=1.1f*(1.f-far/r)+.25f-2.6f*t-.9f*smoothstep(.03f,.20f,t)*saturate(1.f-far/r);
        // It is torn open almost at once, so that the way ahead shows through it.
        g.Z=min(g.Z,mix(1.2f,-.35f,smoothstep(.02f,.22f,t)));
        g.down=.03f+.62f*t+.13f*far/r;
        q=d/(.55f+1.5f*out);
        scale=.15f;
        stretch=.34f;
        much=1.55f;
    } else {
        float3 d=p-float3(0,-half_.y*.55f,-half_.z*.72f);
        float R=j.state.w, along=max(0.f,dot(d,w));
        // Two or three places of the torn wood burn, each of them narrower the higher it goes.
        float tongues=.5f+.5f*cos(d.x/max(R,.02f)*4.3f+j.state.w*90.f+1.7f*sin(j.flow.w*2.3f)), gone=smoothstep(0.f,.17f,along);
        g.Z=.62f-length(float2(max(0.f,abs(d.x)-R*mix(.60f,.15f,gone))+.8f*abs(d.z),along*mix(.42f,.13f,tongues)+max(0.f,-dot(d,w)-R)))/.045f-1.1f*(1.f-j.state.x);
        g.Z=min(g.Z,mix(.80f,-.45f,gone))-.45f*(1.f-tongues);
        g.down=along;
        // Narrow tongues with gaps, and no wall of fire.
        scale=.075f;
        much=mix(1.2f,2.0f,smoothstep(0.f,.10f,along));
    }
    // Too far from all that burns for any lump to reach: most of the box.
    if(g.Z<-1.25f-1.2f*much)return g;
    // The gas takes its lumps with it. The fine ones go faster and are pushed about by the large ones.
    float along=dot(q,w);
    float3 s=(q-w*(along*(1.f-stretch)))/scale;
    float4 one=grain.sample(fireNoise,s-w*(j.flow.w*stretch/scale)+j.state.w*float3(3.7f,1.3f,5.1f),level(0));
    float4 two=grain.sample(fireNoise,s*1.9f+one.gbr*.30f-w*(j.flow.w*1.35f*1.9f*stretch/scale)+.37f,level(0));
    g.Z+=much*(.85f*one.r+.50f*two.r+.45f*two.a);
    g.warm=one.g*.7f+two.g*.5f;
    // Nothing is cut off by the box.
    float3 rim=abs(p)/half_;
    g.Z-=3.f*smoothstep(.80f,1.f,max(rim.x,max(rim.y,rim.z)));
    return g;
}
// The mean over a step in which Z goes evenly from a to b, of a thin bright sheet about `c`. So a sheet stays sharp and
// whole however few the steps are.
inline float fireSheet(float a,float b,float c,float w) {
    float d=b-a;
    if(abs(d)<.02f) {float t=tanh(((a+b)*.5f-c)/w);return 1.f-t*t;}
    return (tanh((b-c)/w)-tanh((a-c)/w))*w/d;
}
kernel void fireMarch(texture2d<float,access::write> out [[texture(0)]],texture3d<float> field [[texture(1)]],texture3d<float> grain [[texture(2)]],
                      constant FireJob& j [[buffer(0)]],uint2 at [[thread_position_in_grid]]) {
    float2 st=(float2(at)+.5f)/float2(j.tile.zw);
    float2 view=mix(j.view.xw,j.view.zy,st);
    float3 way=normalize(j.look.xyz+view.x*j.right.xyz+view.y*j.up.xyz);
    float3 half_=float3(j.x.w,j.y.w,j.z.w), from=j.eye.xyz-j.middle.xyz;
    float3 o=float3(dot(from,j.x.xyz),dot(from,j.y.xyz),dot(from,j.z.xyz)), d=float3(dot(way,j.x.xyz),dot(way,j.y.xyz),dot(way,j.z.xyz));
    d=select(d,float3(1e-5f),abs(d)<1e-5f);
    float3 a=(-half_-o)/d, b=(half_-o)/d, lo=min(a,b), hi=max(a,b);
    float t0=max(.035f,max(lo.x,max(lo.y,lo.z))), t1=min(hi.x,min(hi.y,hi.z));
    // The wood ends it. Before the box the trunk may bend away from this straight piece, and there the depth of the picture decides.
    if(j.post.w>0.f) {
        float3 e=j.eye.xyz-j.post.xyz, m=e-j.postWay.xyz*dot(e,j.postWay.xyz), n=way-j.postWay.xyz*dot(way,j.postWay.xyz);
        float A=dot(n,n), B=dot(m,n), C=dot(m,m)-j.post.w*j.post.w, D=B*B-A*C;
        if(D>0.f && A>1e-8f) {float t=(-B-sqrt(D))/A;if(t>t0)t1=min(t1,t);}
    }
    float3 light=0.f;
    float through=1.f, closest=1.f;
    if(t1>t0) {
        int kind=int(j.middle.w);
        // A sheet is whole however long a step is, so fifteen show the same as nineteen.
        int steps=kind==0 ? min(int(j.clock.w),15) : int(j.clock.w);
        float dt=(t1-t0)/float(steps);
        // One start for all of a square of four, turned from point to point: it hides what steps there are.
        float shift=fract(52.9829189f*fract(dot(float2(at),float2(.06711056f,.00583715f))));
        float t=t0+dt*(shift-1.f)*.15f;
        FireGas g=fireGas(o+d*max(t,t0),j,field,grain);
        for(int k=0;k<steps && through>.03f;k++) {
            float next=min(t1,t+dt);
            FireGas h=fireGas(o+d*next,j,field,grain);
            float ds=next-t;
            bool end=h.skin<0.f;
            closest=min(closest,h.skin+.020f*h.warm);
            if(end)ds*=saturate(g.skin/max(1e-5f,g.skin-h.skin));
            if(g.Z>-1.2f || h.Z>-1.2f) {
                float down=.5f*(g.down+h.down), Z=.5f*(g.Z+h.Z), mid=t+.5f*ds;
                // The sheet in which it burns, and the glowing soot inside of it. Further on both are thinner.
                float sheet=fireSheet(g.Z,h.Z,.42f,.10f), soot=smoothstep(.40f,1.15f,Z);
                float T=2010.f-(kind==0 ? 2700.f : 1900.f)*max(0.f,down-.02f)-260.f*saturate(.55f-Z)+110.f*soot+210.f*(g.warm+h.warm)*.5f;
                T=max(T,1000.f);
                float close=kind==2 ? smoothstep(.22f,.75f,mid) : smoothstep(.045f,.12f,mid), dens=ds*100.f*close;
                float glow=fireGlow(T);
                // Soot burns away at the end of a tongue, and the last of it is deep red. What stayed longer would look
                // like brown glass.
                glow*=smoothstep(.02f,.26f,glow);
                float3 e=fireColour(T)*glow*(sheet*1.5f+soot*.22f)*(kind==2 ? .55f : kind==0 ? .82f : 1.f);
                // At the root it is clear and blue: there is air enough and no soot yet.
                float root=kind==2 ? 0.f : exp(-max(0.f,g.skin)*(kind==1 ? 420.f : 170.f))*saturate(1.f-down*(kind==1 ? 25.f : 22.f));
                e=mix(e,float3(.020f,.045f,.15f)*(sheet+.4f*soot),.62f*root);
                float smoke=j.clock.y*smoothstep(-1.1f,-.2f,Z)*(1.f-soot)*smoothstep(.08f,.30f,down);
                // What glows also covers: it is soot. So no blue of the sky mixes into it. Once cool it is only thin smoke.
                float tau=dens*(.40f*sheet+.075f*soot)*(1.f-.93f*root)*(.04f+.96f*saturate(1.5f*glow))+dens*.022f*smoke;
                light+=through*(e*dens+float3(.10f,.097f,.094f)*(j.look.w*dens*.022f*smoke));
                through*=exp(-tau);
            }
            if(end)break;
            t=next;
            g=h;
            if(t>=t1)break;
        }
    }
    // The animal itself stays to be seen through it: over its back the flame is a thin veil.
    float veil=j.middle.w==0.f ? mix(.04f+.41f*smoothstep(1.0f,6.f,light.r*j.clock.z*.42f),1.f,smoothstep(-.006f,.030f,closest)) : 1.f;
    light*=j.clock.z*.36f*veil;
    through=mix(1.f,through,veil);
    out.write(float4(light,1.f-through),at+j.tile.xy);
}

// MARK: In the picture

struct FireRaster { float4 clip [[position]]; float2 at; };
// `origin` is the part of the picture, `spin` where its flames are in the small one, `tone.x` how far off they stand.
vertex FireRaster fireVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]]) {
    float2 q=float2(v&1,v>>1);
    FireRaster o;
    o.clip=seen(mix(at.origin.xy,at.origin.zw,q),at.tone.x,f);
    o.at=mix(at.spin.xw,at.spin.zy,q);
    return o;
}
fragment half4 firePixel(FireRaster i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> flames [[texture(HIGH(42))]]) {
    float4 c=flames.sample(fireRoom,i.at);
    return half4(half3(finishLight(c.rgb*fireShown(f),f.ground.w)),half(c.a));
}

// A splinter that burns as it flies: black where it has burnt, and its edges glow until the air has cooled them.
inline Surface fireSplinter(Surface s,float3 local,float own,float age,constant Frame& f,texture2d<float> detail) {
    float n=detail.sample(tile,local.xy*4.f+own,bias(1.f)).z*.6f+detail.sample(tile,local.zx*9.f+own*3.f,bias(1.f)).z*.4f;
    float burnt=smoothstep(.74f,.44f,n-.25f*own-.30f*min(age*2.f,1.f)), rim=exp(-pow((n-.25f*own-.30f*min(age*2.f,1.f)-.45f)*16.f,2.f));
    float T=1720.f-430.f*age-160.f*own;
    // Char is dull. It flies through the middle of the fire, whose glint would turn it to pale wood.
    s.rough=1.f;s.ao*=.12f;
    s.base=mix(s.base*.30f,float3(.012f,.010f,.009f),burnt);
    s.glow+=fireColour(T)*(fireGlow(T)*(.36f*rim*rim+.05f*burnt*smoothstep(.46f,.64f,n))*fireShown(f));
    return s;
}

// MARK: Sparks

struct FireSpark { float4 clip [[position]]; float2 uv; half4 tone [[flat]]; float2 look [[flat]]; };
inline FireSpark sparkNone() {FireSpark o={};o.clip=float4(0,0,-1,1);return o;}
// A bright point with the way it goes while the shutter is open.
inline FireSpark sparkSeen(float3 p,float3 speed,float size,float T,float much,uint v,constant Frame& f) {
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    if(z<.09f || much<=0.f)return sparkNone();
    FireSpark o;
    float2 q=float2(v&1,v>>1)*2.f-1.f, a=onView(d,f), way=onView(d+speed*.0075f,f)-a;
    // One that all but touches the lens would be a thick bar of light.
    much*=smoothstep(.12f,.70f,z);
    float far=min(length(way),.16f), pixel=f.upY.w*2.f/2622.f;
    float2 along=normalize(way+float2(1e-6f,0)), over=float2(along.y,-along.x);
    float r=size/max(z,.45f), drawn=max(r,pixel*.62f);
    o.clip=seen(a+along*(q.y*(drawn+far*.5f))+over*(q.x*drawn),z,f);
    o.uv=float2(q.x,q.y*(drawn+far*.5f)/drawn);
    o.look=float2((far*.5f)/drawn,0);
    // The light of a longer streak is spread over it.
    float share=r*r/(drawn*drawn)*mix(1.f,1.5f*drawn/(drawn+far*.5f),.75f);
    o.tone=half4(half3(finishLight(fireColour(T)*(fireGlow(T)*15.f*share*much*fireShown(f)),f.ground.w)),half(saturate(share*much)*.5f));
    return o;
}
// `origin` the middle of what burns, `spin` how fast it moves and how many of the sparks there are, `tone` the way that is
// up for it with its reach, `dress` the clock, the time since it began, a number of its own and what it is.
vertex FireSpark sparkVertex(constant Frame& wood [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    constant Frame& f=frameOf(at,wood);
    float4 own=chance(n,51u+at.part.y);
    int kind=int(at.dress.w);
    float long_=kind==1 ? .45f+.9f*own.x : .30f+.75f*own.x, clock=at.dress.x/long_+own.y, age=fract(clock)*long_;
    float4 h=chance(n+uint(int(floor(clock))&1023)*131u,52u+at.part.y), k=chance(n+uint(int(floor(clock))&1023)*131u,53u);
    // Those of a burst all begin with it.
    if(kind==2) {age=at.dress.y-.03f*own.y;long_=.35f+.9f*own.x;h=chance(n,54);k=chance(n,55);}
    if(age<=0.f || age>=long_ || own.z>at.spin.w || (kind!=2 && age>at.dress.y))return sparkNone();
    // What stands on the trunk has bent with it. The animal is in the straight space.
    float2 lean;
    float3 up=at.tone.xyz, V=at.spin.xyz, out=normalize(float3(at.origin.x,0,at.origin.z)+1e-5f), across=cross(up,out), origin=grown(at.origin.xyz,kind==0 ? 0u : 1u,f,lean);
    float a=h.x*6.2831853f, lift=h.y*2.f-1.f;
    float3 ball=float3(cos(a),sin(a),0)*sqrt(1.f-lift*lift)+float3(0,0,lift);
    float reach=at.tone.w;
    float3 p, speed;
    float3 wind=bearing*(.5f+.5f*k.w)+float3(0,.75f,0);
    float swirl=age*(7.f+9.f*k.x)+k.y*6.3f;
    float3 curl=(across*cos(swirl)+up*sin(swirl)*.6f+out*sin(swirl*.7f+k.z*6.f)*.7f);
    if(kind==2) {
        float3 throw_=out*(1.2f+2.6f*h.z)+across*(ball.x*2.3f)+up*(ball.y*1.6f+1.8f);
        float slow=(1.f-exp(-3.2f*age))/3.2f;
        p=origin+ball*reach*.4f+throw_*slow-float3(0,1.6f*age*age,0)+curl*.02f*age;
        speed=throw_*exp(-3.2f*age)-float3(0,3.2f*age,0);
    } else {
        // It leaves with the flame, and the air soon holds it where it is while the animal runs on.
        float tau=.10f+.10f*k.w, gone=1.f-exp(-age/tau);
        float3 with=V*(.75f*h.w), first=out*(.25f+.9f*h.z)+across*ball.x*.7f;
        float3 start=kind==0 ? across*(ball.x*.040f)+out*(.035f+.03f*ball.z)+up*(ball.y*reach) : ball*.012f+out*.015f;
        p=origin+start+(with+first)*(tau*gone)+wind*(age-tau*gone)+curl*(.035f*age)-V*age;
        speed=(with+first)*exp(-age/tau)+wind*gone+curl*.25f-V;
    }
    float left=1.f-age/long_, T=mix(1050.f,2050.f,pow(left,.7f));
    // It turns over as it flies, and so it glitters.
    float flash=.55f+.45f*sin(age*(30.f+50.f*k.y)+k.x*6.f);
    return sparkSeen(p,speed,(kind==2 ? .0011f+.0016f*k.y*k.y : kind==1 ? .00025f : .00026f)+.0008f*k.z*k.z*k.z,T,flash*smoothstep(0.f,.12f,left)*smoothstep(0.f,.02f,age),v,f);
}
// Sparks that have come down on the bark. They stay where they are, and only go out.
// `spin`: the angle and the height of the animal, its speed, and how many.
vertex FireSpark landedVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],device const float* radii [[buffer(3)]],
                              uint v [[vertex_id]],uint n [[instance_id]]) {
    int row=int(floor(at.spin.y/.016f))-int(n)+6;
    float4 h=chance(uint(row+4096),61), k=chance(uint(row+4096),62);
    float y=(float(row)+h.x)*.016f, angle=h.y*6.2831853f, off=angle-at.spin.x;
    off-=6.2831853f*round(off/6.2831853f);
    // Most fall near the way that it took. Each has its own reach, so none comes or goes as it turns.
    float age=(at.spin.y-y-.02f)/max(.6f,at.spin.z), near=smoothstep(.95f,.5f,abs(off));
    if(age<=0.f || near<=0.f || h.z>at.spin.w)return sparkNone();
    float life=.5f+2.2f*h.w*h.w, left=1.f-age/life;
    if(left<=0.f)return sparkNone();
    float2 lean;
    float r=surfaceRadius(at.spin.x+off,y,f,radii)+.0012f;
    float3 p=grown(float3(sin(angle)*r,y,cos(angle)*r),at.grow.x,f,lean);
    float breath=.7f+.3f*sin(f.eyeTime.w*(9.f+8.f*k.x)+k.y*6.f);
    return sparkSeen(p,float3(0),.0007f+.0011f*k.z*k.z,mix(950.f,1650.f,left),near*breath*smoothstep(0.f,.03f,age),v,f);
}
fragment half4 sparkPixel(FireSpark i [[stage_in]]) {
    float y=max(0.f,abs(i.uv.y)-i.look.x), r=i.uv.x*i.uv.x+y*y;
    half a=half(exp(-3.2f*r)*smoothstep(1.f,.55f,r)*mix(1.f,.35f+.65f*saturate(.5f+.5f*i.uv.y/(1.f+i.look.x)),saturate(i.look.x)));
    return half4(i.tone.rgb*a,i.tone.a*a);
}

// MARK: Leaves of a limb that burst

struct FireLeafRaster { float4 clip [[position]]; float3 world, normal; float2 at; float2 own [[flat]]; };
constant uint fireLeafRows=6;
// The leaves that hung on the limb. The heat throws them up, they curl as they dry, and the fire eats them from the edge
// until nothing is left, so none has to vanish. Laid out like the sparks of a burst.
vertex FireLeafRaster fireLeafVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    float4 h=chance(n,81u+at.part.y), k=chance(n,82u+at.part.y), m=chance(n,83u+at.part.y);
    float age=at.dress.y, long_=.9f+.8f*h.w, gone=age/long_;
    FireLeafRaster o={};
    o.clip=float4(0,0,-1,1);
    if(gone>=1.f)return o;
    float3 out=normalize(float3(at.origin.x,0,at.origin.z)+1e-5f), across=cross(float3(0,1,0),out);
    float2 lean;
    // Drag soon ends the throw. Then hot air holds it for a while and it sinks, swaying.
    float slow=(1.f-exp(-3.5f*age))/3.5f, sway=age*(4.f+3.f*k.x)+k.y*6.3f;
    float3 p=grown(at.origin.xyz,at.grow.x,f,lean)+out*(.12f+.85f*h.x)+across*((h.y-.5f)*.75f)+float3(0,(h.z-.35f)*.45f,0);
    p+=(out*(.3f+1.1f*k.z)+across*((h.y-.5f)*3.2f)+float3(0,1.5f*k.w+.3f,0))*slow-float3(0,.55f*age*age/(1.f+.9f*age),0);
    p+=(across*sin(sway)+out*cos(sway*.8f))*(.05f*age)+float3(f.blowing.x,0,f.blowing.y)*(.35f*age*age/(.6f+age));
    // The camera follows through the gap. What flies right at the lens would fill the picture, so the heat of the fire that
    // goes ahead has eaten it by then.
    float clear=smoothstep(.16f,.50f,length(p-f.eyeTime.xyz));
    if(clear<=0.f)return o;
    // Its own three ways, turning as it tumbles.
    float a=m.x*6.3f+age*(m.y-.5f)*9.f, b=m.z*6.3f+age*(2.f+5.f*m.w);
    float3 U=float3(cos(a),0,sin(a)), W=float3(-sin(a)*cos(b),sin(b),cos(a)*cos(b)), N=cross(U,W);
    float x=(v&1) ? 1.f : -1.f, y=float(v>>1)/float(fireLeafRows), size=(.034f+.026f*k.y)*clear;
    float curl=.5f+3.6f*smoothstep(0.f,.7f,gone), t=(y-.5f)*curl;
    // Rolled up along its length and cupped across it.
    float3 q=W*(sin(t)/curl)+N*((1.f-cos(t))/curl+x*x*.10f*curl*.4f)+U*(x*.36f*(1.f-.35f*gone));
    o.world=p+q*size*2.f;
    o.normal=normalize(N*cos(t)-W*sin(t));
    float3 d=o.world-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    if(z<.05f)return o;
    o.clip=seen(onView(d,f),z,f);
    o.at=float2(x,y);
    o.own=float2(h.w*7.f+float(n),gone);
    return o;
}
fragment half4 fireLeafPixel(FireLeafRaster i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> detail [[texture(2)]]) {
    float y=i.at.y, x=abs(i.at.x);
    // The round lobes of an oak leaf, with a short stalk.
    float wide=(.30f+.62f*sin(3.14f*pow(saturate(y),1.35f)))*(1.f+.20f*sin(y*27.f))*smoothstep(1.02f,.90f,y)*smoothstep(.06f,.16f,y)+.05f;
    float inside=(wide-x)/max(fwidth(x)+fwidth(wide),1e-4f)+.5f;
    if(inside<=0.f)discard_fragment();
    float n=detail.sample(tile,i.at*float2(.10f,.16f)+i.own.x*.37f,bias(1.f)).z;
    // Left to burn: the edge goes first.
    float left=.55f*saturate((wide-x)/.8f)+.75f*n-1.25f*i.own.y+.05f, soft_=max(fwidth(left),.012f);
    float alpha=saturate(inside)*smoothstep(-soft_,soft_,left);
    if(alpha<=0.f)discard_fragment();
    float vein=exp(-x*26.f)+.4f*smoothstep(.75f,1.f,cos((y-x*.35f)*40.f))*step(.02f,x);
    float3 green=mix(float3(.055f,.105f,.022f),float3(.15f,.21f,.07f),saturate(vein)*.6f), brown=float3(.12f,.060f,.022f);
    float3 base=mix(float3(.012f,.010f,.009f),mix(brown,green,smoothstep(.30f,.62f,left)),smoothstep(.05f,.22f,left));
    float3 V=normalize(f.eyeTime.xyz-i.world), N=dot(i.normal,V)<0.f ? -i.normal : i.normal;
    float sun=dot(N,f.light.xyz);
    float3 c=base*(f.skylight.rgb*.6f+f.sun.rgb*.18f*max(sun,-.55f*sun))+fireLight(i.world,N,V,base,.6f,f);
    float T=1780.f-260.f*n;
    c+=fireColour(T)*(fireGlow(T)*9.f*exp(-pow((left-.03f)*22.f,2.f))*fireShown(f));
    return half4(half3(finishLight(c,f.ground.w))*half(alpha),half(alpha));
}

// MARK: Smoke

struct FireSmoke { float4 clip [[position]]; float2 uv; half4 tone [[flat]]; float2 own [[flat]]; };
// Thin and dark, left behind by what burns, and pale when it has only just gone out. Laid out like the sparks.
vertex FireSmoke smokeVertex(constant Frame& wood [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]],uint n [[instance_id]]) {
    constant Frame& f=frameOf(at,wood);
    FireSmoke o={};
    o.clip=float4(0,0,-1,1);
    float4 own=chance(n,71);
    float long_=.7f+.8f*own.x, clock=at.dress.x/long_+own.y, age=fract(clock)*long_;
    float4 h=chance(n+uint(int(floor(clock))&1023)*37u,72);
    if(at.dress.w==2.f) {age=at.dress.y-.10f-.10f*own.y;long_=1.1f+.7f*own.x;}
    if(age<=0.f || age>=long_ || (at.dress.w!=2.f && age>at.dress.y))return o;
    float3 V=at.spin.xyz, out=normalize(float3(at.origin.x,0,at.origin.z)+1e-5f), up=at.tone.xyz, across=cross(up,out);
    float tau=.16f, gone=1.f-exp(-age/tau);
    float3 wind=float3(f.blowing.x,0,f.blowing.y)*.5f+bearing*.25f+float3(0,.55f,0);
    float2 lean;
    float3 p=grown(at.origin.xyz,at.dress.w==2.f ? 1u : 0u,f,lean)+across*((h.x-.5f)*.06f)+out*(.05f+.03f*h.y)+up*((h.z-.5f)*at.tone.w)+(V*.5f+out*.5f+across*(h.x-.5f))*(tau*gone)+wind*(age-tau*gone)-V*age;
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    if(z<.16f)return o;
    float size=.018f+.10f*sqrt(age)*(.7f+.6f*h.w), turn=h.y*6.28f+age*(h.x-.5f)*3.f, c=cos(turn), s=sin(turn);
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    o.clip=seen(onView(d,f)+float2(q.x*c-q.y*s,q.x*s+q.y*c)*(size/z),max(.1f,z-.02f),f);
    o.uv=q;
    o.own=float2(h.w*17.f,age);
    float left=1.f-age/long_;
    float thin=at.spin.w*smoothstep(0.f,.08f,age)*left*left*smoothstep(.16f,.50f,z);
    float3 lit=mix(float3(.040f,.036f,.033f),float3(.34f,.35f,.37f),at.origin.w)*(f.skylight.rgb*.6f+f.sun.rgb*.10f);
    lit+=fireLight(p,normalize(f.flame.xyz-p),float3(0,1,0),float3(.05f),1.f,f);
    o.tone=half4(half3(finishLight(lit,f.ground.w)),half(thin));
    return o;
}
fragment half4 smokePixel(FireSmoke i [[stage_in]],texture2d<float> detail [[texture(2)]]) {
    float r=dot(i.uv,i.uv);
    if(r>=1.f)discard_fragment();
    float2 p=i.uv*.13f+i.own.x;
    float fold=detail.sample(tile,p+i.own.y*.05f,level(3.f)).z*.6f+detail.sample(tile,p*2.3f-i.own.y*.07f,level(3.f)).z*.4f;
    float a=float(i.tone.a)*(1.f-r)*(1.f-r)*smoothstep(.22f,.75f,fold);
    return half4(i.tone.rgb*half(a),half(a));
}

// MARK: What it leaves on the bark

struct FireMark { float4 clip [[position]]; float3 world, normal; float2 at; };
constant uint markSide=14;
// A patch that lies on the bark. `spin`: its angle, its height, half its size in metres and its age. `part.y`: 1 where a
// branch was, 2 under a clot that burns.
vertex FireMark markVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],device const float* radii [[buffer(3)]],
                           uint v [[vertex_id]],uint n [[instance_id]]) {
    float2 q=float2(float(v>>1),float(n+(v&1)))/float(markSide)*2.f-1.f;
    float size=at.spin.z, y=at.spin.y+q.y*size, angle=at.spin.x+q.x*size/.30f;
    float r=surfaceRadius(angle,y,f,radii)+.0030f;
    FireMark o;
    float2 lean;
    o.world=grown(float3(sin(angle)*r,y,cos(angle)*r),at.grow.x,f,lean);
    o.normal=leant(lean,float3(sin(angle),0,cos(angle)));
    float3 d=o.world-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,(z-.012f)*1.0002f-.008f,z);
    o.at=q*size;
    return o;
}
fragment half4 markPixel(FireMark i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],texture2d<float> detail [[texture(2)]]) {
    float2 p=i.at;
    float4 a=detail.sample(tile,p*1.6f+at.spin.x,bias(1.5f)), b=detail.sample(tile,p*4.f+at.spin.y,bias(1.f));
    float rag=(a.z-.5f)*.7f+(b.z-.5f)*.5f, age=at.spin.w, size=at.spin.z;
    float3 V=normalize(f.eyeTime.xyz-i.world);
    float3 glow=0.f;
    float dark=0.f, char_=1.f;
    if(at.part.y==1u) {
        // The wood is torn out: fibres that stand on end, black and glowing along the rim. Soot runs up from it.
        float R=at.tone.x, r=length(p*float2(1.f,.85f))/R;
        // Torn along its edge only. Further out the noise would tear holes that belong to no branch.
        r+=(rag*1.1f+.30f*(detail.sample(tile,p*1.1f+at.spin.y,bias(2.f)).z-.5f))*smoothstep(1.75f,1.05f,r);
        float inside=smoothstep(1.15f,.70f,r), rim=exp(-pow((r-.95f)*5.f,2.f));
        float up=smoothstep(2.3f,.4f,length(float2(p.x*1.25f,p.y-(p.y>0.f ? 0.f : 0.f))/R*(p.y>0.f ? float2(1,.62f) : float2(1,1.5f)))+rag*.8f);
        dark=max(inside*.90f,up*.75f);
        float fibre=detail.sample(tile,float2(p.x*11.f,p.y*.9f)+at.spin.x).z;
        // Embers sit in the ends of the fibres and in a few nests along the rim, not evenly all over.
        float nest=smoothstep(.50f,.72f,a.z+.35f*(fibre-.5f));
        float hot=nest*(.55f*rim*smoothstep(.45f,.80f,fibre)+.10f*inside*smoothstep(.66f,.92f,fibre))*smoothstep(-.35f,.45f,b.z-.12f*age+.2f);
        char_=.25f+1.9f*fibre*fibre;
        float T=1640.f-90.f*age+120.f*sin(f.eyeTime.w*7.f+a.z*20.f)*.5f;
        glow=fireColour(T)*(fireGlow(T)*9.f*hot*saturate(1.f-age/7.f));
    } else if(at.part.y==3u) {
        // A burning paw was here: scorched, with a few points that still glow.
        float r=length(p*float2(1.15f,.85f))/.018f+rag*1.5f, T=1560.f-900.f*age;
        dark=.72f*at.tone.x*smoothstep(1.35f,.45f,r);
        glow=fireColour(max(T,950.f))*(fireGlow(max(T,950.f))*9.f*at.tone.x*smoothstep(.52f,.72f,b.z)*smoothstep(1.2f,.5f,r));
    } else {
        // Resin has run down and caught. Round it the bark is scorched.
        float r=length(p*float2(1.f,p.y>0.f ? .55f : .9f))/.030f+rag*.9f;
        dark=.88f*smoothstep(1.7f,.6f,r);
        float crack=smoothstep(.62f,.80f,b.z+.25f*(a.z-.5f));
        float T=1210.f+90.f*sin(f.eyeTime.w*5.f+a.w*18.f);
        glow=fireColour(T)*(fireGlow(T)*12.f*crack*smoothstep(1.3f,.5f,r));
    }
    float edge=smoothstep(1.f,.8f,max(abs(p.x),abs(p.y))/size), fade=at.part.y==1u ? saturate((8.f-age)*.5f) : 1.f;
    dark*=edge*fade;
    float3 c=float3(.012f,.010f,.009f)*char_*(f.skylight.rgb+f.ground.rgb)*.5f;
    c+=fireLight(i.world,normalize(i.normal+float3(b.xy-.5f,0)*.8f),V,float3(at.part.y==1u ? .0022f : .009f)*char_,.90f,f)*(at.part.y==1u ? .5f : 1.f);
    // Right under the eye an ember would be a streak as wide as a finger.
    if(at.part.y==1u)glow*=smoothstep(.12f,.75f,distance(f.eyeTime.xyz,i.world));
    return half4(half3(finishLight(c*dark+glow*edge*fireShown(f),f.ground.w)),half(dark));
}

// The clot itself, a kind of Finds.h: a black crust that has cracked over boiling resin.
struct FireClot { float3 base, normal, glow; float rough; };
inline FireClot fireClot(float3 local,float3 N,float3 V,float time,float exposure,texture2d<float> detail) {
    FireClot o;
    float3 q=local*2.4f;
    float n=(detail.sample(tile,q.xy,bias(1.f)).z+detail.sample(tile,q.yz+.31f).z+detail.sample(tile,q.zx+.67f).z)/3.f;
    float m=(detail.sample(tile,q.xy*2.7f+.2f).z+detail.sample(tile,q.yz*2.7f+.5f).z+detail.sample(tile,q.zx*2.7f+.8f).z)/3.f;
    float crack=1.f-smoothstep(.0f,.075f,abs(n-.5f)+.35f*abs(m-.5f));
    float breath=.5f+.5f*sin(time*3.1f+local.y*160.f+2.f*sin(time*1.7f+local.x*200.f));
    float T=1500.f+330.f*crack+90.f*breath;
    o.base=mix(float3(.018f,.014f,.012f),float3(.10f,.035f,.010f),crack);
    o.normal=normalize(N+(n-.5f)*.8f*normalize(cross(N,float3(.3f,.9f,.2f)))+(m-.5f)*.7f*normalize(cross(N,float3(.9f,.1f,.4f))));
    // Below the crust it glows, and most where one looks straight at it.
    o.glow=fireColour(T)*(fireGlow(T)*(.45f+3.2f*crack)*(.55f+.45f*saturate(dot(N,V))))*1.6f/sqrt(max(.05f,exposure));
    o.rough=mix(.42f,.20f,crack);
    return o;
}
