#pragma once
#include "Fur.h"

// The red squirrel, seen from behind or waiting beside the trunk. Squirrel.swift poses it: three
// rows for each bone. Its skin is a mesh with a picture of hair on it, lit as hair. Tufts of
// Locks.ktx stand out of it for depth and outline, each laid out here from a root, the way to its
// tip and an arch. It stands in the light of the wood, as the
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
    // For the coat: the tips of its hair, and the way it lies at rest and as the body stands.
    float3 far, restWay, way;
    float open;
    // For an eye: the way to the viewer in head space, and how far the lid is down.
    float4 gaze;
    // Skin of an ear: light comes through it.
    float ear;
    float direct;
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

// The colour of a coat as it is lit. A low sun or a violet sky must not turn russet into red. Rain darkens it.
inline float3 squirrelTint(float3 base,constant Frame& f) {
    float grey=dot(base,float3(.25f,.62f,.13f));
    base=mix(float3(grey),base,.63f)*float3(.80f,.80f,.76f);
    base=mix(base,grey*float3(1.44f,.96f,.55f),.75f*reddening(f));
    return base*(1.f-.36f*f.weather.y);
}
// Under the moon colour goes, and what light there is lies on the fur rather than on the bark.
inline float3 squirrelFinish(float3 c,constant Frame& f) {
    c*=mix(1.f,.86f,f.look.w);
    float night=f.skylight.w;
    if(night>0.f)c=mix(c,dot(c,float3(.21f,.72f,.07f))*float3(.80f,.98f,1.36f),.82f*night)*(1.f+.48f*night*night);
    // Full sun must not bleach the coat: what is brightest is held back and keeps its colour.
    constexpr float knee=.15f;
    float grey=dot(c,float3(.21f,.72f,.07f)), over=max(0.f,grey-knee);
    c*=(min(grey,knee)+over/(1.f+2.4f*over))/max(grey,1e-5f);
    return finishLight(c,f.ground.w);
}

struct StrandRaster {
    float4 clip [[position]];
    half3 colour;
    // Place in the picture of a tuft; for a whisker, how far across it.
    float2 uv;
    half t;
    half away;
    half lone [[flat]];
    float shown [[flat]];
};

// `at.spin` is the number of steps along a tuft, how many to pass over for each one drawn,
// how much wider that makes it, and the height of the picture in pixels. `at.part.z` is how many
// tufts there are. Close to, `at.part.w` is 1 and a tuft takes half a picture, with fewer and thicker hairs.
vertex StrandRaster strandVertex(device const Strand* strands [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                 constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                 texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                 texture3d<float> field [[texture(8)]],
                                 uint i [[vertex_id]],uint instance [[instance_id]]) {
    StrandRaster o;
    o.clip=float4(0,0,-1,1);
    o.colour=0;
    o.uv=0;
    o.t=o.away=o.lone=0;
    o.shown=at.origin.w;
    uint steps=uint(at.spin.x), row=2*(steps+1), number=(instance*64+i/row)*uint(at.spin.y);
    if(number>=at.part.z)return o;
    Strand s=strands[number];
    uint a=s.bones&31, b=(s.bones>>5)&31;
    bool lone=(s.bones>>29)&1;
    SquirrelBone m=squirrelBone(a,b,float((s.bones>>10)&127)/127.f,rig);
    float3 N=normalize(squirrelTurn(m,squirrelWay(float2(as_type<char2>(s.normal))/127.f)));
    float3 place=strandSigned(s.root[0],s.root[1],s.root[2])*.32f, root=squirrelMove(m,place);
    float facing=dot(N,normalize(f.eyeTime.xyz-root));
    // Hair on the far side is behind the body. Where the coat is seen from above, the picture on the skin
    // does most of the work: there some tufts grow thin and go, and the outline keeps them all.
    if(!lone && facing<-.30f)return o;
    float needed=1.f;
    if(!lone && a<19) {
        needed=saturate((mix(1.15f,at.part.w>0 ? .16f : .48f,smoothstep(.25f,.75f,facing))-fract(float(number)*.61803f))*7.f);
        if(needed<=0.f)return o;
    }
    SquirrelBone end=squirrelBone(a,b,float((s.bones>>17)&127)/127.f,rig);
    float own=float(s.far>>24)/255.f, wet=lone ? 0.f : f.weather.y;
    float3 rest=strandSigned(s.tip[0],s.tip[1],s.tip[2])*.08f;
    float3 tip=squirrelMove(end,place+rest)-root;
    // A tuft that points at the eye shrinks to a dark dot. On the open coat the skin does better without it.
    if(!lone && a<19) {
        float across=length(cross(normalize(tip),normalize(f.eyeTime.xyz-root)));
        needed*=mix(1.f,smoothstep(.30f,.62f,across),smoothstep(.15f,.45f,facing));
        if(needed<=.05f)return o;
    }
    float long_=length(rest), arch=float((s.bones>>24)&31)/31.f*.02f*(1.f-.6f*wet), t=float((i%row)/2)/float(steps);
    // Where a tuft lies on the coat its root is not seen, so it is not drawn.
    // It starts in the coat's own colour, or it would show as a dark spot.
    float laid=lone || a>=19 ? 0.f : smoothstep(.30f,.80f,facing), buried=.13f*laid;
    t=mix(buried,1.f,t);
    // Rain draws the coat on to the skin.
    tip-=N*(dot(tip,N)*(a>=19 ? .35f : .55f)*wet);
    // Loose ends stir in the air.
    float now=f.eyeTime.w, gust=gustAt(now,root);
    float3 air=float3(.83f,.1f,.56f)*(gust*.16f+.03f*sin(now*2.7f+own*40.f+root.y*60.f));
    float free=saturate(long_*28.f)*(1.f-.6f*wet);
    float3 bend=(air*free+f.rightX.xyz*(lone ? .030f*sin(now*9.f+own*6.f)*step(fract((now+.6f)/4.3f),.16f) : 0.f))*long_;
    // The long ones sag.
    bend.y-=long_*long_*(1.2f+1.2f*wet);
    float3 p=root+tip*t+N*(arch*4.f*t*(1.f-t))+bend*(t*t);
    float3 T=normalize(tip+N*(arch*4.f*(1.f-2.f*t))+bend*(2.f*t));

    float3 view=normalize(f.eyeTime.xyz-p);
    float width=float(s.width)/65535.f*.005f*at.spin.z*needed*(1.f-.40f*wet);
    // Seen end on, a flat strip would look like a scale.
    if(!lone)width*=mix(.30f,1.f,smoothstep(.05f,.75f,length(cross(T,view))));
    float side=(i&1) ? 1.f : -1.f, taper=lone ? 1.f-.80f*t : mix(.62f,1.f,smoothstep(0.f,.35f,t))*(1.f-(at.part.w>0 ? .68f : .45f)*smoothstep(.50f,1.f,t));
    o.clip=squirrelClip(p+normalize(cross(T,view))*(side*.5f*width*taper),f);
    o.uv=lone ? float2(side,0) : float2((floor(own*7.99f)+(at.part.w>0 && a<19 ? .27f+.46f*fract(own*37.f)+side*.23f : .5f+side*.46f))*.125f,t);
    o.lone=lone;
    o.t=half(t);
    // Seen from above a tuft is one with the coat. Seen from the side it is the outline.
    o.away=a>=19 ? .35h : half(smoothstep(.85f,.35f,facing));

    float3 lit=root+N*min(.006f,long_*.3f);
    SquirrelLight l=squirrelLamps(squirrelSun(lit,N,f,sky,shadows,field),lit,f);
    float3 near=squirrelColour(float3(float(s.near&255),float((s.near>>8)&255),float((s.near>>16)&255))/255.f);
    float3 far=squirrelColour(float3(float(s.far&255),float((s.far>>8)&255),float((s.far>>16)&255))/255.f);
    float open=float(s.near>>24)/255.f;
    // It leaves the coat in the coat's own mean colour. The tail has no coat below it and starts dark.
    float3 base=squirrelTint(mix(near,far,lone ? t : a>=19 ? smoothstep(.05f,.65f,t) : mix(mix(.26f,.56f,laid),1.f,smoothstep(.08f,.75f,t))),f);
    float deep=lone ? 1.f : mix(a>=19 ? .46f : mix(.62f,.88f,laid),1.f,smoothstep(.05f,.7f,t))*mix(.62f,1.f,open)*mix(1.f,.88f,laid);
    FurPlace h={T,N,view,t,deep,open*.9f,own,saturate(long_*60.f)};
    float3 c=furLight(h,base,p,l,f);
    // Water on the coat holds a cold line of sky, and the moon an edge.
    if(wet>0.f)c+=f.skylight.xyz*(wet*.06f*pow(saturate(1.f-abs(dot(T,normalize(view+f.upY.xyz)))),18.f)*step(.62f,own)*t);
    float edge=1.f-saturate(abs(facing));
    c+=float3(.014f,.022f,.034f)*(edge*edge*t*f.skylight.w);
    o.colour=half3(c);
    return o;
}
fragment half4 strandPixel(StrandRaster i [[stage_in]],constant Frame& f [[buffer(1)]],
                           texture2d<float> locks [[texture(19)]]) {
    squirrelArrive(i.clip,i.shown);
    // With one sample there is nothing to share out, and the picture must stay solid.
    bool many=f.feedback.w<0.f;
    if(i.lone>0.h)return half4(half3(squirrelFinish(float3(i.colour),f)),many ? half(saturate(1.3f-abs(i.uv.x))) : 1.h);
    float4 hair=locks.sample(leafSampler,i.uv);
    // It grows out of the coat without a seam. Coverage goes to the samples of the pixel, not into a blend.
    float cover=saturate(hair.a*1.30f)*smoothstep(.02f,.42f,float(i.t)+.30f*float(i.away));
    if(cover<(many ? .14f : .5f))discard_fragment();
    float3 c=float3(i.colour)*(.20f+1.50f*hair.r)*(.74f+.46f*fract(hair.b*7.3f)+.30f*smoothstep(.75f,.95f,hair.b));
    return half4(half3(squirrelFinish(c,f)),many ? half(cover) : 1.h);
}

constexpr sampler squirrelHair(filter::linear,mip_filter::linear,address::repeat);
// Coat.ktx laid so that its hair runs the way the coat lies here. The picture is turned in steps of a
// sixteenth, and of the two nearest the hair that stands higher is seen, so nothing is smeared.
inline float4 squirrelFibre(texture2d<float> coat,float2 p,float2 way,float2 dx,float2 dy,bool close) {
    constexpr float2 size=1.f/float2(36.f,54.f);
    float turn=atan2(way.x,-way.y)*(16.f/6.28318531f), low=floor(turn);
    // From afar single hairs are too fine to show where one step meets the next.
    if(!close) {
        float a=(low+step(.5f,turn-low))*(6.28318531f/16.f), s=sin(a), c=cos(a);
        float2 along=float2(s,-c), across=float2(c,s);
        return coat.sample(squirrelHair,float2(dot(p,across),dot(p,along))*size,
                           gradient2d(float2(dot(dx,across),dot(dx,along))*size,float2(dot(dy,across),dot(dy,along))*size));
    }
    float4 sum=0;
    float all=0;
    for(int k=0;k<2;k++) {
        // One that hardly counts is not looked up. It has faded out by then, so no line shows.
        float w=saturate((k==0 ? 1.f-(turn-low) : turn-low)*2.f-.5f);
        if(w<=0.f)continue;
        float a=(low+k)*(6.28318531f/16.f), s=sin(a), c=cos(a);
        float2 along=float2(s,-c), across=float2(c,s), shift=float2(.37f,.61f)*(low+k);
        float4 one=coat.sample(squirrelHair,float2(dot(p,across),dot(p,along))*size+shift,
                               gradient2d(float2(dot(dx,across),dot(dx,along))*size,float2(dot(dy,across),dot(dy,along))*size));
        w=w*w*exp(5.f*(one.a+.5f*one.r));
        sum+=one*w;
        all+=w;
    }
    return sum/max(all,1e-4f);
}
// The same on all sides: a picture for each way the skin can face.
inline float4 squirrelCoat(texture2d<float> coat,float3 rest,float3 n,float3 way,bool close) {
    float3 q=rest*1000.f, dx=dfdx(q), dy=dfdy(q), w=n*n;
    // Where the hair runs straight at a picture, that one cannot say which way it lies.
    w*=.03f+1.f-way*way;
    if(!close) {
        if(w.z>=max(w.x,w.y))return squirrelFibre(coat,q.xy,way.xy,dx.xy,dy.xy,false);
        if(w.x>=w.y)return squirrelFibre(coat,q.zy+5.3f,way.zy,dx.zy,dy.zy,false);
        return squirrelFibre(coat,q.xz+3.1f,way.xz,dx.xz,dy.xz,false);
    }
    w*=w;
    w/=w.x+w.y+w.z;
    float4 sum=0;
    float all=0;
    if(w.z>.20f) {float4 one=squirrelFibre(coat,q.xy,way.xy,dx.xy,dy.xy,true);float k=(w.z-.20f)*exp(4.f*one.a);sum+=one*k;all+=k;}
    if(w.x>.20f) {float4 one=squirrelFibre(coat,q.zy+5.3f,way.zy,dx.zy,dy.zy,true);float k=(w.x-.20f)*exp(4.f*one.a);sum+=one*k;all+=k;}
    if(w.y>.20f) {float4 one=squirrelFibre(coat,q.xz+3.1f,way.xz,dx.xz,dy.xz,true);float k=(w.y-.20f)*exp(4.f*one.a);sum+=one*k;all+=k;}
    return sum/max(all,1e-4f);
}

vertex SquirrelRaster squirrelVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                     constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                     texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                     texture3d<float> field [[texture(8)]],uint i [[vertex_id]]) {
    Vertex v=vertices[i];
    SquirrelBone m=squirrelBone(v.uv.x,rig);
    float3 rest=v.p.xyz, p=squirrelMove(m,rest), n=normalize(squirrelTurn(m,v.n.xyz));
    SquirrelRaster o;
    o.kind=v.p.w;
    o.shown=at.origin.w;
    o.rest=rest;
    o.restNormal=v.n.xyz;
    o.colour=squirrelColour(v.uv.y);
    o.far=o.restWay=o.way=0;
    if(o.kind<21.f) {
        float q=floor(v.uv.z/4096.f);
        o.restWay=squirrelWay(float2(v.uv.z-q*4096.f,q)/4095.f*2.f-1.f);
        o.way=squirrelTurn(m,o.restWay);
        o.colour=squirrelTint(o.colour,f);
        o.far=squirrelTint(squirrelColour(v.uv.w),f);
    }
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
    // The corners lie so close together that the sun need not be asked for at every pixel.
    o.direct=dot(n,f.eyeTime.xyz-p)>-.3f*distance(f.eyeTime.xyz,p) ? squirrelSun(p,n,f,sky,shadows,field) : 0.f;
    o.clip=squirrelClip(p,f);
    return o;
}

fragment half4 squirrelSkin(SquirrelRaster i [[stage_in]],constant Frame& f [[buffer(1)]],
                            texture2d<float> coat [[texture(5)]]) {
    squirrelArrive(i.clip,i.shown);
    float3 p=i.world, N=normalize(i.normal), V=normalize(f.eyeTime.xyz-p), L=f.light.xyz, H=normalize(L+V);
    if(i.kind<21.f && dot(N,V)<.2f)N=normalize(N+V*(.25f-dot(N,V)));
    SquirrelLight l=squirrelLamps(i.direct,p,f);
    float kind=i.kind;
    float3 c;
    if(kind<21.f) {
        float4 hair=squirrelCoat(coat,i.rest,normalize(i.restNormal),i.restWay,f.look.w>0.f);
        float t=hair.a, tone=clamp(.58f+1.5f*(hair.r-.60f),.17f,1.f), own=hair.b;
        float3 T=normalize(i.way-N*dot(i.way,N)+1e-5f), B=cross(N,T);
        // Its tip stands up a little from the skin; its round side leans the light to left and right.
        T=normalize(T+N*(.10f+.22f*t)+B*((own-.5f)*.16f));
        float3 out=normalize(N+B*((hair.g-.5f)*.8f));
        float3 base=mix(i.colour,i.far,smoothstep(.05f,.62f,t));
        base*=mix(.62f,1.16f,smoothstep(.02f,.45f,own));
        // The tufts above keep some of the light from it.
        float deep=saturate(1.55f*tone-.06f)*mix(.62f,.92f,smoothstep(0.f,.6f,t));
        FurPlace h={T,out,V,t,deep*mix(.62f,1.f,i.open),i.open*mix(.52f,.88f,tone),own,.40f};
        c=furLight(h,base,p,l,f);
        c*=1.f-.30f*i.ear;
        // The ear is thin: against the light the blood in it glows.
        c+=float3(.20f,.066f,.034f)*(l.sun*(.12f*saturate(dot(-N,L)*.6f+.4f)+.30f*pow(saturate(dot(-V,L)),4.f))+l.side*.05f)*(.6f*i.ear*(.6f+.6f*tone));
        return half4(half3(squirrelFinish(c,f)),1);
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
