#pragma once
#include "Fur.h"

// The red squirrel, seen from behind or waiting beside the trunk. Squirrel.swift poses it: three
// rows for each bone. Its skin is a mesh; every hair of its coat is a ribbon of its own, laid out
// here from a root, the way to its tip and an arch. It stands in the light of the wood, as the
// bark beside it does.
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
    o.kind=v.p.w;
    o.rim=0;
    o.air=half4(0,0,0,1);
    o.broad=1.h;
    o.clip=squirrelClip(p,f);
    return o;
}

// The materials of the bare parts: 20 skin under the coat, 22 eye, 23 nose, 27 claw. The eye's
// measures, in millimetres, are those of SquirrelRig.swift and Tools/SquirrelBake.swift.
constant float squirrelEyeRadius=4.4f;
struct SquirrelRaster {
    float4 clip [[position]];
    float3 world;
    float3 normal;
    float3 rest;
    float3 restNormal;
    float3 colour;
    float open;
    // For an eye: the way to the viewer in head space, and how far the lid is down.
    float4 gaze;
    // Skin of an ear: light comes through it.
    float ear;
    float kind [[flat]];
    float shown [[flat]];
};

// How far the lids are down, 0 open to 1 shut: a blink every few seconds, now and then two.
inline float squirrelBlink(float t) {
    float phase=fmod(t+3.5f,5.3f);
    float shut=saturate(1.f-abs(phase-.09f)/.085f);
    float again=fmod(t+3.5f,15.9f);
    shut=max(shut,saturate(1.f-abs(again-.34f)/.08f));
    return shut*shut*(3.f-2.f*shut);
}
// Eye space of Tools/SquirrelBake.swift: across, up and out of the opening, for a way in head space.
inline float3 squirrelEye(float3 d,float side) {
    float3 g=normalize(float3(side*.86f,.12f,.50f)), up=normalize(float3(0,1,0)-g*g.y);
    return float3(dot(d,cross(up,g)),dot(d,up),dot(d,g));
}

struct StrandRaster {
    float4 clip [[position]];
    half3 colour;
    // Across the ribbon and half its width, in pixels; how much of it is there at all.
    float across;
    float half_ [[flat]];
    float shown [[flat]];
    float thick;
};

// `at.spin` is the number of steps along a hair, how many hairs to pass over for each one drawn,
// how much wider that makes it, and the height of the picture in pixels. `at.part.y` is where the
// tuft starts and `at.part.z` how many hairs it has.
vertex StrandRaster strandVertex(device const Strand* strands [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                 constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                 texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                 texture3d<float> field [[texture(8)]],
                                 uint i [[vertex_id]],uint instance [[instance_id]]) {
    StrandRaster o;
    o.clip=float4(0,0,-1,1);
    o.colour=0;
    o.across=0;
    o.half_=0;
    o.thick=0;
    o.shown=at.origin.w;
    uint steps=uint(at.spin.x), row=2*(steps+1), number=(instance*64+i/row)*uint(at.spin.y);
    if(number>=at.part.z)return o;
    Strand s=strands[number];
    SquirrelBone m=squirrelBone(s.bones&31,(s.bones>>5)&31,float((s.bones>>10)&127)/127.f,rig);
    SquirrelBone end=squirrelBone(s.bones&31,(s.bones>>5)&31,float((s.bones>>17)&127)/127.f,rig);
    float own=float(s.far>>24)/255.f;
    bool lone=(s.bones>>29)&1;
    float3 N=normalize(squirrelTurn(m,squirrelWay(float2(as_type<char2>(s.normal))/127.f)));
    float3 place=strandSigned(s.root[0],s.root[1],s.root[2])*.32f, root=squirrelMove(m,place);
    float3 V=normalize(f.eyeTime.xyz-root);
    // Hair on the far side is behind the body. In a crease, half on one bone and half on the
    // other, the way out of the skin is lost; there it stands towards the eye.
    float shared=float((s.bones>>10)&127)/127.f, off_=dot(N,V);
    if(shared>.06f && shared<.94f && off_<.25f && (s.bones&31)!=((s.bones>>5)&31))N=normalize(N+V*(.35f-off_)*smoothstep(.06f,.20f,min(shared,1.f-shared)));
    if(!lone && dot(N,V)<(at.spin.y>1.5f && (s.bones&31)<19 ? -.12f : -.28f))return o;
    float3 rest=strandSigned(s.tip[0],s.tip[1],s.tip[2])*.08f;
    float width=float(s.width)/65535.f*.0005f*(lone ? 1.f : at.spin.z);
    float3 tip=squirrelMove(end,place+rest)-root;
    float long_=length(tip), arch=float((s.bones>>24)&31)/31.f*.02f, t=float((i%row)/2)/float(steps);
    // Loose ends stir in the air.
    float now=f.eyeTime.w, gust=gustAt(now,root);
    float3 air=float3(.83f,.1f,.56f)*(gust*.10f+.02f*sin(now*2.7f+own*40.f+root.y*60.f));
    float free=saturate(long_*28.f);
    tip+=(air*free+f.rightX.xyz*(lone ? .030f*sin(now*9.f+own*6.f)*step(fract((now+.6f)/4.3f),.16f) : 0.f))*long_;
    float3 p=root+tip*t+N*(arch*4.f*t*(1.f-t));
    // The sag of the long ones.
    p.y-=long_*long_*1.2f*t*t;
    float3 T=normalize(tip+N*(arch*4.f*(1.f-2.f*t))-float3(0,2.4f*long_*long_*t,0));

    float3 view=normalize(f.eyeTime.xyz-p);
    float depth=max(.02f,dot(p-f.eyeTime.xyz,f.look.xyz));
    // Pixels to a metre at this distance.
    float scale=at.spin.w*.5f/(f.upY.w*depth);
    float taper=lone ? 1.f-.85f*t : mix(.55f,1.f,smoothstep(0.f,.35f,t))*(1.f-.88f*smoothstep(.45f,1.f,t));
    float half_=width*.5f*taper*scale;
    float side=(i&1) ? 1.f : -1.f;
    float drawn=half_+.75f;
    float3 off=normalize(cross(T,view))*(side*drawn/scale);
    o.clip=squirrelClip(p+off,f);
    o.across=side*drawn;
    o.half_=max(.06f,width*.5f*scale*.8f);

    // The light. A hair takes it along its length: a broad glow from the side, a pale sheen, a
    // deeper one in its own colour, and what passes through it when the sun is behind.
    SquirrelLight l=squirrelLamps(root+N*min(.006f,long_*.3f),N,f,sky,shadows,field);
    float3 near=squirrelColour(float3(float(s.near&255),float((s.near>>8)&255),float((s.near>>16)&255))/255.f);
    float3 far=squirrelColour(float3(float(s.far&255),float((s.far>>8)&255),float((s.far>>16)&255))/255.f);
    float open=float(s.near>>24)/255.f;
    float3 base=mix(near,far,smoothstep(.05f,.55f,t));
    // A low sun or a violet sky must not turn russet into red.
    float grey=dot(base,float3(.25f,.62f,.13f));
    base=mix(float3(grey),base,.70f);
    // Seen from afar fewer hairs stand for many, so each comes closer to the mean of the coat.
    if(at.spin.y>1.5f && !lone)base*=mix(1.f,min(1.f,.12f/max(grey,.001f)),.55f);
    base=mix(base,grey*float3(1.44f,.96f,.55f),.75f*reddening(f));
    // Deep in the coat it is dark; tips stand in the open.
    float deep=lone ? 1.f : mix(mix(.40f,.62f,smoothstep(.014f,.026f,long_)),1.f,smoothstep(0.f,.68f,t));
    o.thick=lone ? mix(.85f,.25f,t) : mix(at.spin.y>1.5f || long_>.020f ? .97f : .80f,.45f,smoothstep(.55f,1.f,t));
    FurPlace h={T,N,view,t,deep,open,own,saturate(long_*60.f)};
    float3 c=furLight(h,base,p,l,f)*mix(1.f,1.12f,f.look.w);
    float edge=1.f-saturate(abs(dot(N,view)));
    if(f.weather.y>0.f && !lone)c*=1.f-.30f*f.weather.y;
    if(f.skylight.w>0.f) {
        // Under the moon colour goes, and the outline catches a cold light.
        c=mix(c,dot(c,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),.60f*f.skylight.w);
        c+=float3(.010f,.020f,.042f)*(edge*edge*t*f.skylight.w);
    }
    o.colour=half3(finishLight(c,f.ground.w));
    return o;
}
fragment half4 strandPixel(StrandRaster i [[stage_in]]) {
    squirrelArrive(i.clip,i.shown);
    // How much of the pixel it covers, thinner than one as well.
    float cover=saturate(i.half_+.5f-abs(i.across))*saturate(i.half_*2.f+.06f)*i.thick;
    // The faintest edges must not hide what is drawn after them.
    if(cover<.10f)discard_fragment();
    return half4(i.colour,half(cover));
}

vertex SquirrelRaster squirrelVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                     constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                     uint i [[vertex_id]]) {
    Vertex v=vertices[i];
    SquirrelBone m=squirrelBone(v.uv.x,rig);
    float3 rest=v.p.xyz, p=squirrelMove(m,rest), n=normalize(squirrelTurn(m,v.n.xyz));
    SquirrelRaster o;
    o.kind=v.p.w;
    o.shown=at.origin.w;
    o.rest=rest;
    o.restNormal=v.n.xyz;
    o.colour=squirrelColour(v.uv.y);
    o.gaze=0;
    float bones=floor(v.uv.x), first=fmod(bones,32.f), second=floor(bones/32.f);
    o.ear=(first==5.f || first==6.f) ? 1.f : (second==5.f || second==6.f) ? saturate((v.uv.x-bones)/.9f) : 0.f;
    o.open=v.n.w;
    if(o.kind==22.f) {
        float3 centre=p-n*(squirrelEyeRadius*.001f), g=normalize(f.eyeTime.xyz-centre);
        float3 d=m.x.xyz*g.x+m.y.xyz*g.y+m.z.xyz*g.z;
        o.gaze=float4(normalize(float3(-d.x,d.z,d.y)),squirrelBlink(f.eyeTime.w));
    }
    o.normal=n;
    o.world=p;
    o.clip=squirrelClip(p,f);
    return o;
}

fragment half4 squirrelSkin(SquirrelRaster i [[stage_in]],constant Frame& f [[buffer(1)]],
                            texture2d<float> sky [[texture(3)]],texture2d<float> coat [[texture(5)]],
                            depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    squirrelArrive(i.clip,i.shown);
    float3 p=i.world, N=normalize(i.normal), V=normalize(f.eyeTime.xyz-p), L=f.light.xyz, H=normalize(L+V);
    if(i.kind<21.f && dot(N,V)<.2f)N=normalize(N+V*(.25f-dot(N,V)));
    SquirrelLight l=squirrelLamps(p,N,f,sky,shadows,field);
    float kind=i.kind;
    float3 c;
    if(kind<21.f) {
        // Hair below hair: the coat's own colour, deep in shade.
        // Coat.ktx is drawn on it, from the back and from the side. At rest nearly all hair runs to the tail.
        float3 q=i.rest*1000.f;
        float4 a=coat.sample(tile,float2(q.x,-q.y)/float2(16.f,24.f)), b=coat.sample(tile,float2(q.z+5.3f,9.1f-q.y)/float2(16.f,24.f));
        float4 hair=mix(a,b,smoothstep(-.2f,.2f,abs(i.restNormal.x)-abs(i.restNormal.z)));
        // Where the skin looks along the body, as the front of a thigh does, a third one is needed.
        if(abs(i.restNormal.y)>.5f && i.rest.y<.09f)
            hair=mix(hair,coat.sample(tile,float2(q.x+3.1f,-q.z)/float2(16.f,24.f)),smoothstep(.5f,.75f,abs(i.restNormal.y)));
        // It lies in the shade of the hair above, so it is a little greyer and darker than that.
        float3 base=mix(i.colour,float3(dot(i.colour,float3(.25f,.62f,.13f))),.46f)*float3(1.f,.95f,.86f)*((.02f+1.45f*hair.r)*(.55f+.75f*hair.a));
        c=base*l.sun*saturate(dot(N,L)*.7f+.3f)*.40f+base*squirrelAmbient(N,p,l)*.60f*i.open;
        c*=1.f-.40f*i.ear;
        // The ear is thin: against the light the blood in it glows.
        c+=float3(.20f,.066f,.034f)*(l.sun*(.12f*saturate(dot(-N,L)*.6f+.4f)+.30f*pow(saturate(dot(-V,L)),4.f))+l.side*.05f)*(.6f*i.ear*(.6f+.6f*hair.r));
    } else if(kind<22.5f) {
        // The eye: one dark bead. What one sees is the wood mirrored in it.
        float side=i.rest.x>0.f ? -1.f : 1.f;
        float3 e=normalize(float3(-i.restNormal.x,i.restNormal.z,i.restNormal.y));
        float3 q=squirrelEye(e,side);
        // Iris and pupil are all but one brown-black.
        float rho=acos(clamp(q.z,-1.f,1.f));
        float iris=smoothstep(.40f,.52f,rho)*(1.f-smoothstep(.74f,.86f,rho));
        float around=atan2(q.y,q.x);
        float3 base=mix(float3(.0030f,.0022f,.0018f),float3(.014f,.0065f,.0035f)*(.6f+.8f*squirrelNoise(float3(around*9.f,rho*6.f,3.f))),iris);
        c=base*(l.sun*saturate(dot(N,L))+squirrelAmbient(N,p,l)*2.f);
        float3 R=reflect(-V,N);
        float fresnel=.035f+.965f*pow(1.f-saturate(dot(N,V)),5.f);
        // Sky through gaps in the leaves above, trees round about, the dark floor below.
        float gaps=squirrelNoise(R*float3(5.f,4.f,5.f)+7.f)*.65f+squirrelNoise(R*13.f)*.35f;
        float3 above=l.sky*mix(float3(.16f,.24f,.10f),float3(2.4f,2.5f,2.5f),smoothstep(.62f,.86f,gaps*.7f+.55f*R.y));
        float3 world=mix(l.ground*.25f,above,smoothstep(-.05f,.45f,R.y));
        c+=world*(fresnel*.55f);
        // The sun itself, small and sharp, and its wider bloom on the wet skin.
        float glint=saturate(dot(R,L));
        c+=f.sun.xyz*(smoothstep(.9955f,.9985f,glint)*1.6f+pow(glint,90.f)*.05f)*(.35f+.65f*saturate(l.sun.x/f.sun.x));
        // One soft catchlight where the wood is open, high on the side of the sky.
        float3 window=normalize(V+f.upY.xyz*.80f-f.rightX.xyz*.38f);
        c+=l.sky*float3(.80f,.92f,1.05f)*(smoothstep(.980f,.997f,dot(N,window))*.50f+smoothstep(.90f,.99f,dot(N,window))*.05f);
        // The bare dark rim, wet where it meets the ball, and the lids in a blink.
        float tip=.20f, x=q.x*cos(tip)-q.y*sin(tip)*side, y=q.x*sin(tip)*side+q.y*cos(tip);
        float egg=length(float2(x/3.85f,y/3.30f))*squirrelEyeRadius;
        float rim=smoothstep(.90f,.985f,egg);
        c=mix(c,float3(.010f,.0065f,.005f)*squirrelAmbient(N,p,l)*2.f,rim*.85f);
        float lid=mix(1.2f,-.30f,i.gaze.w), low=mix(-1.2f,-.34f,i.gaze.w);
        float shut=max(smoothstep(lid-.02f,lid+.02f,y),smoothstep(low+.02f,low-.02f,y))*step(.001f,i.gaze.w);
        if(shut>0.f) {
            float3 hair=mix(float3(.12f,.055f,.026f),float3(.24f,.125f,.066f),squirrelNoise(float3(x*60.f,y*16.f,side)));
            hair*=mix(.18f,1.f,smoothstep(.0f,.10f,min(abs(y-lid),abs(y-low))));
            c=mix(c,hair*(l.sun*saturate(dot(N,L))*.9f+squirrelAmbient(N,p,l)),shut);
        }
    } else if(kind<25.f) {
        // The nose: fine leather, satin rather than wet.
        float3 q=i.rest*4300.f;
        float3 bump=float3(squirrelNoise(q),squirrelNoise(q+11.f),squirrelNoise(q+23.f))-.5f;
        float3 n=normalize(N+bump*.55f);
        float3 base=i.colour*(.80f+.40f*squirrelNoise(i.rest*2100.f));
        c=base*(l.sun*saturate(dot(n,L))+squirrelAmbient(n,p,l))*i.open;
        float shine=pow(saturate(dot(n,H)),26.f), edge=pow(1.f-saturate(dot(n,V)),4.f);
        c+=(l.sun*shine*.035f+squirrelAmbient(reflect(-V,n),p,l)*(.012f+.05f*edge))*i.open;
    } else {
        // Claws: brown horn, paler where light gets through the tip.
        c=i.colour*(l.sun*saturate(dot(N,L)*.8f+.2f)+squirrelAmbient(N,p,l));
        c+=l.sun*pow(saturate(dot(N,H)),70.f)*.45f+squirrelAmbient(reflect(-V,N),p,l)*.045f;
    }
    if(f.skylight.w>0.f)c=mix(c,dot(c,float3(.21f,.72f,.07f))*float3(.72f,.98f,1.55f),.45f*f.skylight.w);
    return half4(half3(finishLight(c,f.ground.w)),1);
}
