// The robin and the twig it sits on. RobinBody.swift sculpts it, Robin.swift poses it.
#pragma once
#include "Squirrel.h"

// Rows of the rig: one with the state of the plumage, three for each of eleven bones, five for each
// long feather, then one for each clump of barbs that is drawn.
constant uint robinBones=11, robinQuills=1+3*robinBones;

inline SquirrelBone robinBone(uint a,uint b,float w,device const float4* rig) {return squirrelBone(a,b,w,rig+1);}
// Breath, song and the way the feathers stand, on top of the bones. `rest` is a place on the resting bird.
inline float3 robinSwell(float3 rest,float3 n,float4 state,float loose) {
    float breast=smoothstep(-.012f,.020f,rest.z+.55f*rest.y)*smoothstep(.028f,.012f,rest.y);
    float3 throat=rest-float3(0,.0245f,.0215f);
    return n*(state.y*breast+state.z*exp(-dot(throat,throat)*22000.f)+(state.x-1.f)*.0021f*loose*smoothstep(.040f,.018f,rest.y));
}
// The sun on it. It is so small that what falls on it from elsewhere is asked for a little way towards the
// light, past its own body; how it shades itself follows from the way each place looks.
inline float robinSun(float3 p,constant Frame& f,texture2d<float> sky,depth2d<float> shadows,texture3d<float> field) {
    float3 q=p+f.light.xyz*.052f;
    return underCrown(homeward(p,f),f,sky,field)*visibility(q,f,shadows);
}
// Feathers are soft and matt. `N` is the way the plumage looks there and `T` the way the barb lies.
// `deep` is how much light gets down to this part of it, `thin` how much comes through.
inline float3 robinLight(float3 base,float3 N,float3 T,float3 V,float deep,float open,float thin,float3 p,SquirrelLight l,constant Frame& f) {
    float3 L=f.light.xyz;
    float facing=saturate((dot(N,L)+.22f)/1.22f), TL=dot(T,L);
    facing*=mix(1.f,sqrt(max(0.f,1.f-TL*TL)),.35f);
    float3 c=base*l.sun*(facing*deep*mix(.55f,1.f,open));
    // Light that went through its neighbours comes out warmer and deeper.
    c+=base*sqrt(max(base,0.f))*l.sun*((1.f-deep)*.22f*facing);
    // Seen from below against the sky, the lit wood round about still shows its colours.
    c+=base*squirrelAmbient(normalize(N+float3(0,.35f,0)),p,l)*(1.22f*deep*open);
    c+=base*lowSun(N,f)*(deep*open);
    float rim=saturate(1.f-abs(dot(N,V)));
    float behind=saturate(-dot(V,L)*.5f+.5f);
    c+=sqrt(max(base,0.f))*base*l.sun*(thin*rim*rim*behind*behind*behind*2.1f);
    c+=(base*.5f+.012f)*squirrelAmbient(-V,p,l)*(rim*rim*rim*.38f*thin);
    float3 H=normalize(L+V);
    float TH=dot(T,H);
    c+=l.sun*sqrt(max(base,0.f))*(pow(max(0.f,1.f-TH*TH),24.f)*.030f*facing*deep);
    if(f.skylight.w>0.f)c+=base*f.sun.xyz*(1.4f*moonSide(N,f)*f.skylight.w*deep);
    return c;
}
// Violet and copper light must not make the breast glow, and rain darkens it all.
inline float3 robinTint(float3 base,constant Frame& f) {
    float grey=dot(base,float3(.25f,.62f,.13f));
    // The film adds colour of its own.
    base=mix(float3(grey),base,mix(.80f,.60f,reddening(f)))*.86f;
    return base*(1.f-.22f*f.weather.y);
}
inline float3 robinFinish(float3 c,float3 p,constant Frame& f) {
    if(f.skylight.w>0.f)c=moonlit(c,.42f,f);
    float4 air=airAt(p,f);
    return finishLight(c*air.w+air.rgb,f.ground.w);
}

// MARK: Barbs

struct RobinStrand { ushort v[14]; };
inline float3 robinSigned(ushort x,ushort y,ushort z) {return float3(as_type<short>(x),as_type<short>(y),as_type<short>(z))/32767.f;}
inline uint robinWord(ushort a,ushort b) {return uint(a)|(uint(b)<<16);}

vertex StrandRaster robinBarbVertex(device const RobinStrand* strands [[buffer(0)]],constant Frame& f [[buffer(1)]],
                                    constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                                    texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                    texture3d<float> field [[texture(8)]],
                                    uint i [[vertex_id]],uint instance [[instance_id]]) {
    StrandRaster o;
    o.clip=float4(0,0,-1,1);
    o.colour=0;
    uint steps=uint(at.spin.x), row=2*steps+1, k=i/row, corner=i%row;
    float4 clump=rig[at.part.y+instance], state=rig[0];
    float there=saturate(clump.y-float(k));
    if(there<=0.f)return o;
    RobinStrand s=strands[uint(clump.x)*64+k];
    if(s.v[7]==0)return o;
    uint bones=robinWord(s.v[8],s.v[9]), near=robinWord(s.v[10],s.v[11]), far=robinWord(s.v[12],s.v[13]);
    uint a=bones&15;
    SquirrelBone m=robinBone(a,(bones>>4)&15,float((bones>>8)&127)/127.f,rig);
    float open=float((bones>>15)&127)/127.f, own=float((bones>>22)&255)/255.f, wet=f.weather.y;
    float3 n=squirrelWay(float2(as_type<char2>(s.v[3]))/127.f);
    float3 place=robinSigned(s.v[0],s.v[1],s.v[2])*.08f, rest=robinSigned(s.v[4],s.v[5],s.v[6])*.02f;
    float long_=length(rest);
    // Puffed up they stand off, sleeked down or wet they lie.
    rest+=n*(long_*((state.x-1.f)*.42f-.16f*wet));
    float3 N=normalize(squirrelTurn(m,n)), root=squirrelMove(m,place+(a<5 ? robinSwell(place,n,state,1.f) : float3(0)));
    float3 tip=squirrelTurn(m,rest);
    float t=float(corner/2)/float(steps), now=f.eyeTime.w;
    float3 bend=float3(.83f,.1f,.56f)*((gustAt(now,root)*.10f+.018f*sin(now*3.1f+own*40.f))*long_*smoothstep(.004f,.010f,long_));
    bend-=N*(long_*.16f);
    float3 p=root+tip*t+bend*(t*t);
    float3 T=normalize(tip+bend*(2.f*t)), view=normalize(f.eyeTime.xyz-p);
    float width=float(s.v[7])/65535.f*.002f*clump.z*there;
    float side=corner==2*steps ? 0.f : (corner&1) ? 1.f : -1.f;
    float taper=t<=0.f ? .8f : 1.f-.35f*t;
    o.clip=squirrelClip(p+normalize(cross(T,view))*(side*.5f*width*taper),f);

    float3 lit=root+N*.002f;
    SquirrelLight l=squirrelLamps(robinSun(lit,f,sky,shadows,field),lit,f);
    float3 cn=squirrelColour(float3(near&255,(near>>8)&255,(near>>16)&255)/255.f);
    float3 cf=squirrelColour(float3(far&255,(far>>8)&255,(far>>16)&255)/255.f);
    float3 base=robinTint(mix(cn,cf,smoothstep(0.f,.55f,t)),f);
    // From afar one stands for several, so there they come closer to each other.
    float apart=mix(1.f,.45f,saturate((clump.z-1.f)*.7f));
    base*=1.f+apart*(.30f*fract(own*7.31f)-.15f);
    float deep=mix(1.f-.34f*apart,1.f,smoothstep(0.f,.50f,t));
    // Each barb leans the light its own way, so that the feathers show as such.
    float3 L=normalize(N+T*.22f+normalize(cross(T,N))*((own-.5f)*.20f));
    float3 c=robinLight(base,L,T,view,deep,open,.35f+.65f*t,p,l,f);
    if(wet>0.f)c+=f.skylight.xyz*(wet*.05f*pow(1.f-saturate(dot(N,view)),3.f)*t);
    o.colour=half3(robinFinish(c,p,f));
    return o;
}

// MARK: Skin, eye, bill and legs

struct RobinRaster {
    float4 clip [[position]];
    float3 world, normal, rest;
    half3 colour;
    float2 uv;
    float open, direct;
    // For the eye: the way it looks and what is up on the head.
    float3 up;
    float kind [[flat]];
};
inline float3 robinSkinPlace(Vertex v,device const float4* rig,thread SquirrelBone& m) {
    uint b=uint(v.uv.x), a=b&15;
    m=robinBone(a,(b>>4)&15,float((b>>8)&127)/127.f,rig);
    return squirrelMove(m,v.p.xyz+(a<5 && v.p.w<21.f ? robinSwell(v.p.xyz,v.n.xyz,rig[0],1.f) : float3(0)));
}
vertex RobinRaster robinVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],
                               constant Place& at [[buffer(2)]],device const float4* rig [[buffer(4)]],
                               texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                               texture3d<float> field [[texture(8)]],uint i [[vertex_id]]) {
    Vertex v=vertices[i];
    SquirrelBone m;
    RobinRaster o;
    float3 p=robinSkinPlace(v,rig,m);
    o.world=p;
    o.rest=v.p.xyz;
    o.normal=squirrelTurn(m,v.n.xyz);
    o.colour=half3(squirrelColour(v.uv.y));
    o.uv=v.uv.zw;
    o.open=v.n.w;
    o.kind=v.p.w;
    o.up=squirrelTurn(m,float3(0,1,0));
    o.direct=robinSun(p,f,sky,shadows,field);
    o.clip=squirrelClip(p,f);
    return o;
}
vertex float4 robinDepth(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],
                         device const float4* rig [[buffer(4)]],uint i [[vertex_id]]) {
    SquirrelBone m;
    return float4(shadowNdc(robinSkinPlace(vertices[i],rig,m),f),1);
}

fragment half4 robinPixel(RobinRaster i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    float3 p=i.world, N=normalize(i.normal), V=normalize(f.eyeTime.xyz-p), L=f.light.xyz, H=normalize(L+V);
    SquirrelLight l=squirrelLamps(i.direct,p,f);
    float3 base=float3(i.colour), c;
    float kind=i.kind;
    if(kind<20.5f) {
        // Down between the feathers, streaked the way they lie. Little of it is ever seen.
        float3 q=i.rest*1000.f;
        float grain=squirrelNoise(q*float3(3.1f,1.1f,1.1f))*.6f+squirrelNoise(q*2.7f)*.4f;
        base=robinTint(base*(.42f+.45f*grain),f);
        c=robinLight(base,N,normalize(cross(N,float3(1,.2f,0))),V,.75f,i.open,.3f,p,l,f);
    } else if(kind<21.5f) {
        // The rim of the lids: bare skin with the finest feathers on it.
        base=robinTint(base*(.75f+.5f*squirrelNoise(i.rest*5200.f)),f);
        c=base*(l.sun*(saturate(dot(N,L)*.8f+.2f)*.8f)+squirrelAmbient(N,p,l)*.8f);
    } else if(kind<22.5f) {
        // The eye, nearly black, with a brown iris that shows only when the sun is in it.
        float rho=length(i.uv);
        float iris=smoothstep(.52f,.62f,rho)*(1.f-smoothstep(.78f,.9f,rho));
        base=mix(float3(.0022f,.0018f,.0016f),float3(.016f,.0075f,.004f),iris);
        c=base*(l.sun*saturate(dot(N,L))+squirrelAmbient(N,p,l)*2.f);
        float3 R=reflect(-V,N);
        float fresnel=.030f+.97f*pow(1.f-saturate(dot(N,V)),5.f);
        // What it mirrors: gaps of sky above, trunks and leaves round about, the dark floor.
        float gaps=squirrelNoise(R*float3(5.f,4.f,5.f)+3.f)*.65f+squirrelNoise(R*12.f)*.35f;
        float3 above=l.sky*mix(float3(.16f,.24f,.10f),float3(2.6f,2.7f,2.7f),smoothstep(.55f,.85f,gaps*.7f+.5f*R.y));
        c+=mix(l.ground*.22f,above,smoothstep(-.05f,.45f,R.y))*(fresnel*.62f);
        float glint=saturate(dot(R,L));
        c+=f.sun.xyz*(smoothstep(.990f,.9975f,glint)*2.2f+pow(glint,70.f)*.05f)*(.30f+.70f*saturate(i.direct));
        // The brightest gap in the crown, high on the side that one sees.
        float3 window=normalize(V+float3(0,1,0)*.85f-f.rightX.xyz*.30f);
        c+=l.sky*float3(.85f,.95f,1.05f)*(smoothstep(.972f,.993f,dot(N,window))*1.05f+smoothstep(.88f,.99f,dot(N,window))*.05f);
    } else if(kind<24.5f) {
        bool inside=kind>23.5f;
        float3 q=i.rest*1000.f;
        float grain=squirrelNoise(float3(q.x*3.f,q.y*5.f,q.z*1.2f));
        base*=.82f+.36f*grain;
        if(!inside) {
            // The nostril, a slit near the brow.
            float2 slit=float2((q.z-31.6f)/1.5f,(q.y-31.75f-.12f*(q.z-31.6f))/.34f);
            base*=1.f-.85f*smoothstep(1.2f,.6f,length(slit));
        }
        float3 n=normalize(N+(grain-.5f)*.16f);
        float shine=pow(saturate(dot(n,H)),42.f), edge=pow(1.f-saturate(dot(n,V)),5.f);
        c=(base*(l.sun*saturate(dot(n,L))+squirrelAmbient(n,p,l))+l.sun*shine*(inside ? .02f : .10f)
           +squirrelAmbient(reflect(-V,n),p,l)*(.025f+.25f*edge))*i.open;
    } else {
        // Shields on the shank and toes: a fine ring every millimetre or so, and a thin shine.
        float rings=i.uv.y*.85f, near=saturate(1.f-fwidth(rings)*1.6f), saw=fract(rings);
        float front=smoothstep(-.4f,.5f,sin(i.uv.x*6.2831853f));
        float line=smoothstep(0.f,.13f,saw)*smoothstep(1.f,.92f,saw);
        base*=mix(1.f,mix(.55f,1.10f,line),near*(.35f+.65f*front));
        base*=.80f+.40f*squirrelNoise(i.rest*2400.f);
        float3 n=normalize(N+i.up*((saw-.5f)*.35f*near));
        c=base*(l.sun*saturate(dot(n,L)*.85f+.15f)+squirrelAmbient(n,p,l));
        c+=l.sun*(pow(saturate(dot(n,H)),36.f)*.07f)+squirrelAmbient(reflect(-V,n),p,l)*(.02f+.18f*pow(1.f-saturate(dot(n,V)),5.f));
    }
    return half4(half3(robinFinish(c,p,f)),1);
}

// MARK: Long feathers

struct QuillRaster {
    float4 clip [[position]];
    float3 world, normal, across, along;
    // Across in shares of the half width, along, and millimetres along.
    float3 uv;
    float direct;
    float4 own [[flat]];
};
struct QuillPlace { float3 p,n,side,along; float x,long_; };
// Half the width at `t`, for one side of the shaft.
inline float quillWidth(float t,float kind,bool outer) {
    float round=kind<.5f ? .52f : kind<2.5f ? .74f : kind<4.5f ? .55f : .80f;
    float end=saturate((t-round)/(1.f-round));
    float w=mix(.35f,1.f,smoothstep(0.f,kind<2.5f ? .30f : .22f,t))*sqrt(max(0.f,1.f-pow(end,kind<.5f ? 1.7f : 2.4f)));
    if(outer)w*=kind<.5f ? .42f : kind<1.5f ? .62f : kind>4.5f && kind<5.5f ? .72f : .9f;
    return w;
}
inline QuillPlace quillPlace(device const float4* q,float t,float s) {
    float4 a=q[0], b=q[1], c=q[2], n0=q[3], n1=q[4];
    QuillPlace o;
    float3 p=mix(mix(a.xyz,b.xyz,t),mix(b.xyz,c.xyz,t),t);
    o.along=normalize(mix(b.xyz-a.xyz,c.xyz-b.xyz,t));
    float3 n=normalize(mix(n0.xyz,n1.xyz,t));
    n=normalize(n-o.along*dot(n,o.along));
    o.side=cross(n,o.along);
    float w=quillWidth(t,b.w,s*n0.w>0.f)*a.w, x=s*w;
    // Both vanes fall away from the shaft.
    o.p=p+o.side*x-n*(x*x*22.f+abs(x)*.05f);
    o.n=normalize(n+o.side*(x*44.f+.05f*sign(s)));
    o.x=s;
    o.long_=distance(a.xyz,b.xyz)+distance(b.xyz,c.xyz);
    return o;
}
inline float2 quillCorner(uint i,constant Place& at) {
    uint wide=uint(at.spin.x), high=uint(at.spin.y);
    float t=float(i/wide)/float(high-1);
    // More rows at the tip, where it is round.
    return float2(1.f-pow(1.f-t,1.45f),float(i%wide)/float(wide-1)*2.f-1.f);
}
vertex QuillRaster robinQuillVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                    device const float4* rig [[buffer(4)]],
                                    texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                    texture3d<float> field [[texture(8)]],
                                    uint i [[vertex_id]],uint instance [[instance_id]]) {
    device const float4* q=rig+robinQuills+instance*5;
    float2 g=quillCorner(i,at);
    QuillPlace w=quillPlace(q,g.x,g.y);
    QuillRaster o;
    o.world=w.p;
    o.normal=w.n;
    o.across=w.side;
    o.along=w.along;
    o.uv=float3(g.y*q[3].w,g.x,g.x*w.long_*1000.f);
    o.own=float4(q[1].w,q[2].w,q[4].w,q[0].w*1000.f);
    o.direct=robinSun(w.p,f,sky,shadows,field);
    o.clip=squirrelClip(w.p,f);
    return o;
}
vertex float4 robinQuillDepth(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                              device const float4* rig [[buffer(4)]],uint i [[vertex_id]],uint instance [[instance_id]]) {
    float2 g=quillCorner(i,at);
    return float4(shadowNdc(quillPlace(rig+robinQuills+instance*5,g.x,g.y).p,f),1);
}
fragment half4 robinQuillPixel(QuillRaster i [[stage_in]],constant Frame& f [[buffer(1)]],bool front [[front_facing]]) {
    float kind=i.own.x, own=i.own.y, x=i.uv.x, t=i.uv.y, e=abs(x);
    bool outer=x>0.f;
    // Barbs leave the shaft at a slant and hold together, but for a slit here and there.
    float barb=i.uv.z*2.9f-e*i.own.w*1.55f+own*37.f, fine=fwidth(barb), near=saturate(1.3f-fine*.9f);
    float n=floor(barb), one=fract(sin(n*12.9898f+own*78.2f)*43758.547f);
    float rag=1.f-(.03f+.09f*one*one)*saturate(1.6f-fine);
    if(e>rag)discard_fragment();
    float lock=floor(barb/7.f+.3f*one), slit=fract(sin(lock*41.3f+own*19.7f)*2745.13f);
    float3 dark=float3(.040f,.032f,.025f), brown=float3(.082f,.060f,.038f), olive=float3(.142f,.110f,.066f), buff=float3(.38f,.25f,.13f);
    float3 base;
    if(kind<.5f)base=mix(dark,olive,outer ? smoothstep(.35f,.85f,e)*.85f : .10f+.1f*t);
    else if(kind<1.5f)base=mix(dark*1.1f,olive,outer ? smoothstep(.15f,.75f,e)*.95f : .15f);
    else if(kind<2.5f)base=mix(brown*.85f,olive,smoothstep(.10f,.95f,e));
    else if(kind<3.5f) {
        base=mix(brown*.9f,olive,smoothstep(.10f,.8f,e));
        // Small pale spots at the tips of the greater coverts.
        base=mix(base,buff,smoothstep(.90f,.97f,t)*smoothstep(.75f,.30f,e)*step(own,.62f)*.85f);
    } else if(kind<4.5f)base=mix(brown,olive*1.03f,smoothstep(0.f,.7f,e));
    else if(kind<5.5f)base=mix(brown*.75f,olive*float3(1.f,.88f,.80f),(outer ? smoothstep(.25f,.95f,e) : .18f)*.8f);
    else base=mix(float3(.33f,.23f,.135f),float3(.20f,.16f,.11f),smoothstep(.45f,1.f,t));
    base*=.88f+.24f*own;
    base*=mix(1.f,.80f+.40f*one,near*.8f);
    base*=1.f-.45f*near*step(.80f,slit)*smoothstep(.35f,1.f,e)*smoothstep(.35f,.05f,abs(fract(barb/7.f+.3f*one)-.5f));
    float shaft=1.f-smoothstep(.030f,.075f,e*(.35f+.65f*(1.f-t))/max(.2f,1.f-.55f*t));
    base=mix(base,float3(.060f,.038f,.024f),shaft*.75f);
    base=robinTint(base,f);

    float3 p=i.world, V=normalize(f.eyeTime.xyz-p), N=normalize(i.normal), S=normalize(i.across), A=normalize(i.along);
    bool under=dot(N,V)<0.f;
    if(under)N=-N;
    float hand=x*(dot(S,S)>0.f ? 1.f : 1.f);
    float3 T=normalize(A*.72f+S*(sign(hand)*.69f));
    N=normalize(N+A*((fract(barb)-.5f)*.30f*near)+S*(shaft*sign(hand)*.35f));
    SquirrelLight l=squirrelLamps(i.direct,p,f);
    // Its foot lies under the next row, and the rim throws a thin line of shade.
    float covered=kind<4.5f ? smoothstep(.02f,kind<2.5f ? .55f : .42f,t) : smoothstep(.0f,.35f,t);
    float open=mix(.42f,1.f,covered)*(1.f-.22f*i.own.z*step(4.5f,kind))*(outer ? 1.f : mix(1.f,.70f,smoothstep(.2f,1.f,e)));
    if(under){base=mix(base,float3(dot(base,float3(.3f,.6f,.1f)))*float3(1.35f,1.25f,1.15f),.55f);open*=.85f;}
    float3 c=robinLight(base,N,T,V,1.f,open,.5f,p,l,f);
    // A held-out feather lets the sun through, warm.
    float through=saturate(-dot(N,f.light.xyz));
    c+=sqrt(max(base,0.f))*base*float3(1.15f,1.f,.75f)*l.sun*(through*1.1f*(1.f-shaft)*(kind<2.5f || kind>4.5f ? 1.f : .5f));
    float3 H=normalize(V+f.light.xyz);
    c+=l.sun*(shaft*pow(saturate(dot(N,H)),30.f)*.05f)+squirrelAmbient(reflect(-V,N),p,l)*(.010f+.05f*pow(1.f-saturate(dot(N,V)),4.f));
    return half4(half3(robinFinish(c,p,f)),1);
}

// MARK: The twig

struct TwigRaster { float4 clip [[position]]; float3 world, normal; float2 uv; float direct, open; };
// `at.tone` is how far its free end is out of place. The bend grows with the square of the way out.
inline float3 robinTwigPlace(Vertex v,constant Place& at,constant Frame& f,thread float2& lean) {return grown(v.p.xyz+at.origin.xyz+at.tone.xyz*v.p.w,at.grow.x,f,lean);}
vertex TwigRaster robinTwigVertex(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                  texture2d<float> sky [[texture(3)]],depth2d<float> shadows [[texture(6)]],
                                  texture3d<float> field [[texture(8)]],uint i [[vertex_id]]) {
    Vertex v=vertices[i];
    TwigRaster o;
    float2 lean;
    float3 p=robinTwigPlace(v,at,f,lean), N=leant(lean,v.n.xyz);
    o.world=p;
    o.normal=N;
    o.uv=v.uv.xy;
    o.open=v.n.w;
    o.direct=underCrown(inCrown(v.p.xyz+at.origin.xyz,at),f,sky,field)*visibility(p+N*.002f+f.light.xyz*.006f,f,shadows);
    o.clip=squirrelClip(p,f);
    return o;
}
vertex float4 robinTwigDepth(device const Vertex* vertices [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint i [[vertex_id]]) {
    float2 lean;
    return float4(shadowNdc(robinTwigPlace(vertices[i],at,f,lean),f),1);
}
fragment half4 robinTwigPixel(TwigRaster i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    float3 p=i.world, N=normalize(i.normal), V=normalize(f.eyeTime.xyz-p), L=f.light.xyz;
    // Dead oak: grey brown, cracked along its length, with crusts of lichen. In millimetres.
    float3 q=float3(cos(i.uv.x*6.2831853f)*3.f,sin(i.uv.x*6.2831853f)*3.f,i.uv.y);
    float fine=saturate(1.5f-length(fwidth(q))*.8f);
    float crack=squirrelNoise(q*float3(2.2f,2.2f,.22f)), grit=squirrelNoise(q*3.6f), broad=squirrelNoise(q*float3(.35f,.35f,.12f)+7.f);
    float crust=smoothstep(.50f,.62f,squirrelNoise(q*.55f+3.f)*.65f+grit*.35f*fine+.10f*N.y);
    float3 base=mix(float3(.088f,.070f,.054f),float3(.190f,.155f,.118f),crack*.6f+broad*.4f);
    base*=mix(1.f,smoothstep(.10f,.42f,crack)*.6f+.5f,fine);
    base=mix(base,mix(float3(.25f,.28f,.22f),float3(.36f,.37f,.27f),grit),crust*.8f);
    base*=1.f-.35f*f.weather.y;
    float e=.22f;
    float3 bump=float3(squirrelNoise(q*float3(2.2f,2.2f,.22f)+float3(e,0,0))-crack,squirrelNoise(q*float3(2.2f,2.2f,.22f)+float3(0,e,0))-crack,0);
    float3 n=normalize(N-bump*(1.6f*fine)+(grit-.5f)*.25f*fine);
    SquirrelLight l=squirrelLamps(i.direct,p,f);
    float3 c=base*(l.sun*saturate(dot(n,L))+squirrelAmbient(n,p,l)*mix(.6f,1.f,crack)+lowSun(n,f))*i.open;
    if(f.skylight.w>0.f)c+=base*f.sun.xyz*(moonSide(n,f)*f.skylight.w);
    c+=f.skylight.xyz*(f.weather.y*.10f*pow(1.f-saturate(dot(n,V)),4.f));
    return half4(half3(robinFinish(c,p,f)),1);
}
