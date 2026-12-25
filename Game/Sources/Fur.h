// What the squirrel's arms and its body share: bones, the light round about, and light in hair.
#pragma once
#include "Common.h"
#include "Stage.h"

struct SquirrelBone { float4 x, y, z; };
inline SquirrelBone squirrelBone(uint a,uint b,float w,device const float4* rig) {
    SquirrelBone m;
    m.x=mix(rig[a*3],rig[b*3],w);
    m.y=mix(rig[a*3+1],rig[b*3+1],w);
    m.z=mix(rig[a*3+2],rig[b*3+2],w);
    return m;
}
inline SquirrelBone squirrelBone(float packed,device const float4* rig) {
    float whole=floor(packed);
    return squirrelBone(uint(fmod(whole,32.f)),uint(whole/32.f),saturate((packed-whole)/.9f),rig);
}
inline float3 squirrelTurn(SquirrelBone m,float3 d) {return float3(dot(m.x.xyz,d),dot(m.y.xyz,d),dot(m.z.xyz,d));}
inline float3 squirrelMove(SquirrelBone m,float3 p) {return float3(dot(m.x,float4(p,1)),dot(m.y,float4(p,1)),dot(m.z,float4(p,1)));}
inline float4 squirrelClip(float3 p,constant Frame& f) {
    float3 delta=p-f.eyeTime.xyz;
    float depth=dot(delta,f.look.xyz);
    return float4(dot(delta,f.rightX.xyz)/f.rightX.w,dot(delta,f.upY.xyz)/f.upY.w,depth*1.0002f-.008f,depth);
}
inline float3 squirrelColour(float3 s) {
    return mix(s/12.92f,pow((s+.055f)/1.055f,float3(2.4f)),step(.04045f,s));
}
inline float3 squirrelColour(float packed) {
    uint c=uint(packed);
    return squirrelColour(float3(float(c&255),float((c>>8)&255),float(c>>16))/255.f);
}
// The coat that was chosen: CoatPaint in SquirrelRig.swift, behind the bones of a body or an arm. Only what
// is russet or brown takes it. Cream and grey hair stays as it is, and with the chestnut coat so does all.
// `brush` is 1 on the tail, `flank` where winter turns the coat grey.
constant uint coatRow=87;
inline float3 coatDye(float3 base,float brush,float flank,device const float4* rig) {
    float4 grey=rig[coatRow+2];
    float most=max(base.x,max(base.y,base.z)), least=min(base.x,min(base.y,base.z));
    float russet=saturate((most-least)/max(most,1e-4f)*2.4f-.55f);
    float3 dyed=base*mix(float3(1),mix(rig[coatRow].xyz,rig[coatRow+1].xyz,brush),russet);
    return mix(dyed,dot(dyed,float3(.25f,.62f,.13f))*grey.xyz,grey.w*flank*russet);
}
// How far a place of the body is flank rather than back, belly or head. `n` is its way out at rest.
inline float coatPart(uint bone) {return bone<3 ? 1.f : bone<5 ? .45f : (bone>=13 && bone<19) ? .8f : .25f;}
inline float coatFlank(uint a,uint b,float w,float3 n) {
    // It goes over with the skin, or the grey would end in a seam at the shoulder.
    float part=mix(coatPart(a),coatPart(b),w);
    return part*mix(.45f,1.f,smoothstep(.15f,.70f,abs(n.x)));
}
// The coat's own pattern, worked out from the place on the resting body and not read from the file: so it can be judged
// beside a photograph and changed within seconds, and a body of another shape takes it on. Linear colours, as measured
// in photographs of the red coat in open shade. A marten keeps what lies in its file.
constant float3 coatSlate=float3(.052f,.036f,.030f), coatBack=float3(.235f,.066f,.0255f), coatSide=float3(.222f,.069f,.0320f),
                coatRidge=float3(.135f,.0465f,.0250f), coatFoot=float3(.205f,.067f,.0265f), coatBrow=float3(.225f,.092f,.0460f),
                coatSnout=float3(.190f,.112f,.072f), coatCream=float3(.800f,.690f,.540f), coatCreamRoot=float3(.430f,.360f,.290f),
                coatBrush=float3(.250f,.066f,.0240f), coatTuft=float3(.072f,.028f,.0145f);
// `white` is 1 on the pale underside. `band` is the dark part of a hair below its tip.
struct CoatDye { float3 root, end; float white, band; };
// A soft uneven field from 0 to 1 with patches of about 3 mm, longer along the body. Four waves that bend each other: a coat
// asks it for each hair, and true noise is six times the work.
inline float coatWave(float3 p) {
    return .5f+.25f*(sin(dot(p,float3(905.f,310.f,640.f))+1.9f*sin(dot(p,float3(-420.f,505.f,730.f))))
                    +sin(dot(p,float3(-710.f,420.f,980.f))+1.7f*sin(dot(p,float3(1130.f,260.f,-350.f)))));
}
// `p` in metres and `n` the way out, both at rest; `own` the hair's own number, .5 for skin.
inline CoatDye coatPattern(float3 p,float3 n,uint a,uint b,float w,float own,float wave) {
    CoatDye o;
    float white;
    o.band=1.f;
    if(a>=19) {
        // The brush: paler and darker bands across it, a little darker towards its end.
        float t=saturate((-.062f-p.y)/.175f);
        white=0.f;
        o.root=coatBrush*.42f;
        o.end=coatBrush*mix(1.f,.78f,smoothstep(.55f,1.f,t))*(.80f+.40f*(.5f+.5f*sin(p.y*260.f+2.2f*sin(p.y*97.f+p.x*60.f))));
        o.white=0.f;
        return o;
    }
    // A hair differs from the next by its own number.
    float fine=own==.5f ? .5f : .15f+.70f*fract(own*13.7f);
    if(a==5 || a==6) {
        // Its hollow is greyer and paler than its back.
        float hollow=smoothstep(.05f,.45f,dot(n,float3(p.x>0.f ? .62f : -.62f,.78f,0)));
        o.root=mix(coatTuft*.55f,float3(.085f,.055f,.040f),hollow);
        o.end=mix(coatTuft*1.15f,float3(.185f,.105f,.064f),hollow)*(.75f+.5f*fine);o.white=0.f;o.band=1.f-.7f*hollow;
        return o;
    }
    float wide=wave;
    // The line is sharp, but the hairs on either side of it reach over.
    float ragged=(wide-.5f)*.26f+(fine-.5f)*.20f+(own-.5f)*.18f, side=n.z+ragged;
    if(a==4) {
        // The head in millimetres, as Tools/SquirrelBake.swift has it.
        float3 q=float3(-p.x,p.z-.060f,p.y-.109f)*1000.f;
        float ax=abs(q.x), fore=smoothstep(3.f,17.f,q.z);
        float chin=q.y+ragged*9.f-.10f*(q.z-4.f)*smoothstep(4.f,14.f,q.z)+1.2f*smoothstep(6.f,12.f,ax);
        white=smoothstep(-9.6f,-13.6f,chin);
        o.end=mix(coatBrow,coatSnout,fore);
        // The cheek pales downwards into the white, or the eye would sit in a mask.
        o.end=mix(o.end,float3(.370f,.200f,.115f),.80f*smoothstep(1.f,-8.f,q.y)*(1.f-white));
        o.end=mix(o.end,coatSide,.45f*smoothstep(7.f,12.f,ax)*smoothstep(-5.f,2.f,q.y)*(1.f-fore));
        // The brow is ticked: pale tips among dark ones.
        o.end*=.62f+.76f*fine;
        o.root=mix(coatSlate,coatSlate*1.4f,fore);
        // The pale ring round the eye, and the upper lip.
        float ring=smoothstep(7.2f,5.4f,length(float3(ax-9.f,q.yz))+(fine-.5f)*.9f);
        float lip=smoothstep(-7.6f,-9.6f,q.y)*smoothstep(12.f,17.f,q.z);
        o.end=mix(o.end,float3(.44f,.275f,.170f),max(.42f*ring,.60f*lip));
        o.root=mix(o.root,float3(.16f,.085f,.050f),.8f*smoothstep(1.f,-8.f,q.y));
        // Where the ear begins it goes over into the dark of the ear.
        if(b==5 || b==6) {o.end=mix(o.end,coatTuft*(.9f+.6f*fine),smoothstep(.1f,.8f,w));o.root=mix(o.root,coatTuft*.55f,w);}
        o.band=(1.f-ring)*mix(1.f,.45f,smoothstep(1.f,-8.f,q.y));
    } else {
        bool leg=a>=13 || b>=13, arm=!leg && (a>=7 || b>=7);
        // How far the hair belongs to the limb.
        float limb=a>=7 ? 1.f : (arm || leg) ? w : 0.f;
        uint joint=leg ? (max(a,b)-13)%3 : arm ? (max(a,b)-7)%3 : 0;
        // Of the body all that looks down or inwards is white, of a limb only its inner side, and no hand or foot is.
        float line=mix(-.18f,-.06f,smoothstep(.030f,.060f,p.y))-.22f*smoothstep(.066f,.090f,p.y);
        float far=joint==0 ? -.46f : joint==1 ? -.66f : -1.6f;
        if(leg && joint==1)far=-.90f;
        if(a>=7 && joint>0)far=mix(joint==1 ? -.46f : leg ? -.90f : -.66f,far,w);
        line=mix(line,far,limb);
        // A limb is narrow, and its line has less room to wander.
        white=smoothstep(line+.07f,line-.07f,side-.6f*limb*(wide-.5f)*.26f);
        float back=smoothstep(.05f,.85f,n.z);
        float3 body=mix(coatSide,coatBack,back);
        body=mix(body,coatRidge,.75f*back*smoothstep(.016f,.002f,abs(p.x)+(wide-.5f)*.008f)*(1.f-limb));
        // A little grey where flank and belly meet.
        body=mix(body,dot(body,float3(.25f,.62f,.13f))*float3(1.30f,1.f,.80f),.30f*(1.f-back)*smoothstep(.35f,-.1f,n.z)*(1.f-limb));
        float3 legs=mix(coatSide,coatBack,.2f)*float3(1.05f,1.08f,.95f);
        legs=mix(legs,coatFoot,joint==2 ? (a>=7 ? w : 0.f)*.9f+.1f : 0.f);
        if(a>=7 && joint==2 && a==b)legs=coatFoot;
        o.end=mix(body,legs,limb)*(.80f+.40f*mix(wide,fine,.45f));
        o.root=coatSlate;
    }
    o.end=mix(o.end,coatCream*(.86f+.24f*fine),white);
    o.root=mix(o.root,coatCreamRoot,white);
    o.band*=1.f-.8f*white;
    o.white=white;
    return o;
}
// One hair from root to tip: grey, then dark, then red, and at the very end pale in some and black in others.
inline float3 coatHair(CoatDye d,float high,float tone) {
    float3 mid=d.end*mix(float3(1),float3(.52f,.42f,.36f),d.band);
    float3 c=mix(mix(d.root,mid,smoothstep(.0f,.32f,high)),d.end,smoothstep(.26f,.72f,high));
    float tip=smoothstep(.62f,1.f,high);
    // Pale tips are sandy and not a brighter red.
    if(tone>.68f)return mix(c,c*1.15f+float3(.070f,.046f,.027f),tip*mix(.2f,1.f,d.band));
    return tone<.16f ? c*mix(1.f,.42f,tip*mix(.2f,1.f,d.band)) : c;
}
// How arm, thigh and head keep the sky from the rest of the body: each is a rod, and hides as much as one sees of it.
// `rest` says on which side a place is. The limbs over there are behind the body and are not asked.
inline float coatRod(float3 p,float3 N,uint k,float3 from,float3 to,float thick,device const float4* rig) {
    SquirrelBone m;
    m.x=rig[k*3];m.y=rig[k*3+1];m.z=rig[k*3+2];
    float3 u=squirrelMove(m,from)-p, e=squirrelTurn(m,to-from), g=u+e*saturate(-dot(u,e)/dot(e,e));
    float dd=max(dot(g,g),1e-9f), s=min(1.f,thick*thick/dd);
    return 1.f-.85f*s*saturate(.35f+.90f*dot(g,N)*rsqrt(dd));
}
inline float coatShade(float3 rest,float3 out,float3 p,float3 N,uint a,device const float4* rig) {
    // The back, the brush and the head stand clear of them all.
    if(a>=19 || (a>=4 && a<7) || out.z>.62f)return 1.f;
    uint side=rest.x>0.f ? 1 : 0;
    float x=side==1 ? 1.f : -1.f, open=1.f;
    if(a>=7)return coatRod(p,N,1,float3(0,-.026f,.046f),float3(0,.040f,.045f),.0200f,rig);
    if(rest.y>-.010f) {
        open=coatRod(p,N,7+3*side,float3(x*.0135f,.044f,.036f),float3(x*.0289f,.0468f,.0128f),.0100f,rig)
            *coatRod(p,N,8+3*side,float3(x*.0289f,.0468f,.0128f),float3(x*.0464f,.0685f,-.0082f),.0070f,rig);
        if(rest.y>.040f)open*=coatRod(p,N,4,float3(0,.103f,.050f),float3(0,.120f,.054f),.0150f,rig);
    }
    // From one to the other without a line.
    float low=smoothstep(.030f,-.010f,rest.y);
    if(low>0.f)open=mix(open,1.f,low)*mix(1.f,coatRod(p,N,13+3*side,float3(x*.022f,-.036f,.038f),float3(x*.0428f,-.0139f,.0243f),.0130f,rig),low);
    return mix(open,1.f,smoothstep(.30f,.62f,out.z));
}
inline float3 squirrelWay(float2 e) {
    float z=1.f-abs(e.x)-abs(e.y);
    if(z<0.f)e=(1.f-abs(e.yx))*select(float2(1),float2(-1),e<0.f);
    return normalize(float3(e,z));
}
// The loose skin of the flanks. Where the spine draws together it lies in soft folds across the body, and
// where it stretches it is smooth. `slack` is above zero drawn together and below it stretched. The skin and
// the roots of its hair ask here with the same place, so that they stay on each other.
struct SkinFold { float slack, out, slope; };
inline SkinFold squirrelFold(uint a,uint b,float w,float3 rest,float3 n,SquirrelBone m) {
    SkinFold o={0,0,0};
    if(a>3)return o;
    float body=b>4 ? 1.f-w : 1.f;
    o.slack=clamp((1.f-length(float3(m.x.y,m.y.y,m.z.y)))*4.f,-1.f,1.f)*body;
    float side=smoothstep(.25f,.75f,abs(n.x))*max(0.f,o.slack);
    if(side<=0.f)return o;
    float x=rest.y*520.f+1.6f*sin(rest.z*150.f+rest.x*40.f)+1.1f*sin(rest.y*170.f-rest.z*90.f);
    o.out=.00075f*side*sin(x);
    o.slope=.00075f*520.f*side*cos(x);
    return o;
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
// What falls on a place: the sun through the crown, and the wood's own soft light, which is
// pale from the sky, green from the leaves round about and dim towards the trunk.
struct SquirrelLight { float3 sun, sky, side, ground; float wood; float3 bark=0; };
inline float squirrelSun(float3 p,float3 N,constant Frame& f,texture2d<float> sky,
                         depth2d<float> shadows,texture3d<float> field) {
    float direct=underCrown(p,f,sky,field);
    if(f.look.w<=0.f)return direct*visibility(p+N*.0030f+f.light.xyz*.0035f,f,shadows);
    // On the start screen a gap in the leaves lets the morning sun through to it. It is close enough there to see that
    // light creeps round a limb into the fur: its own shade has a wide soft edge, and the sharp one is not asked for.
    float3 q=p+N*.0060f+f.light.xyz*.0050f, A=normalize(cross(f.zenith.xyz,f.light.xyz))*.0075f, B=cross(f.light.xyz,A);
    float own=(glimpse(q+A,f,shadows)+glimpse(q-.5f*A+.866f*B,f,shadows)+glimpse(q-.5f*A-.866f*B,f,shadows))/3.f;
    direct*=own;
    direct=mix(direct,own*(.72f+.28f*direct),f.look.w*.85f);
    direct*=stageDrift(p,f);
    return direct;
}
inline SquirrelLight squirrelLamps(float direct,float3 p,constant Frame& f) {
    SquirrelLight l;
    l.sun=sunlit(f)*(mix(.90f,1.05f,saturate(f.look.w))*direct);
    // Violet dusk on russet hair would turn it crimson, so less of the sky's colour reaches it.
    // At night it keeps more of what light there is, as the forepaws do, or it is lost on the bark.
    float grey=dot(f.skylight.xyz,float3(.25f,.62f,.13f));
    l.sky=mix(float3(grey)*float3(1.05f,1.f,.90f),f.skylight.xyz,.20f+.05f*f.skylight.w)*(1.f+.95f*f.skylight.w*f.skylight.w);
    // What the lit wood round about scatters fills its shade as it fills that of the bark, or in autumn and
    // towards evening it sinks into the trunk. Under cloud and late in the day it takes a little more sky.
    float day=(1.f-f.look.w)*(1.f-f.skylight.w);
    l.sky*=1.f+day*(.38f*f.weather.x+.22f*warmth(f.sun.xyz));
    l.sky+=f.sun.xyz*float3(.050f,.043f,.033f)*day;
    l.ground=f.ground.xyz;
    l.side=mix(l.sky*mix(float3(.74f,.70f,.48f),float3(.92f,.76f,.54f),f.look.w)+f.sun.xyz*.03f,l.sky,f.skylight.w);
    // What stands over the tree here keeps the sky from the animal as it does from the bark, and sends its own light.
    l.sky=l.sky*mix(float3(.55f,.52f,.47f),float3(1),saturate(1.18f*f.about.x))+f.sun.xyz*(barkGlow*f.about.y+leafGlow*f.about.z);
    float clear=length(homeward(p,f).xz)-f.feedback.y;
    l.wood=f.look.w>0.f || f.skyShift.w<.5f ? smoothstep(-.02f,.075f,clear) : 1.f;
    return l;
}
// What the sunlit bark right under the animal hands on to its belly and flanks. See warmUnder in Tracing.h.
inline float3 squirrelBark(float3 p,constant Frame& f,texture2d_array<float> under) {
    if(f.laid.z<=0.f)return float3(0);
    float4 lap=f.lap[2];
    float x=atan2(p.x,p.z)-lap.x;
    float2 st=float2((x-6.2831853f*round(x/6.2831853f))/lap.z,(p.y-lap.y)/lap.w)*.5f+.5f;
    float near=1.f-smoothstep(.03f,.12f,length(p.xz)-f.feedback.y);
    return f.sun.xyz*float3(.230f,.165f,.105f)*(under.sample(leafSampler,clamp(st,.02f,.98f)*.5f,3,level(0)).r*near*f.laid.z);
}
// Soft light on a surface that looks towards N.
inline float3 squirrelAmbient(float3 N,float3 p,SquirrelLight l) {
    float3 out=normalize(float3(p.x,0,p.z));
    float up=N.y*.5f+.5f;
    float3 c=mix(l.ground,l.side,smoothstep(0.f,.55f,up));
    c=mix(c,l.sky,smoothstep(.45f,1.f,up));
    // The trunk takes its share of the sky and gives back a little brown.
    float towards=saturate(.5f-.5f*dot(N,out));
    return c*mix(1.f,.30f+.45f*l.wood,towards)+(float3(.055f,.040f,.026f)*l.sky+l.bark)*towards;
}

// How far a low sun, a violet sky or rain would turn russet into red.
inline float reddening(constant Frame& f) {
    float violet=saturate((f.skylight.x/max(1e-4f,f.skylight.y)-1.02f)*4.f);
    // The last light before the night is the worst of all, though the sun itself is no longer golden.
    float night=f.skylight.w, last=min(1.f,4.f*night*(1.f-night));
    return max(max(max(warmth(f.sun.xyz),last),violet),.6f*f.weather.x)*(1.f-night*night);
}

// One hair: Strand in SquirrelRig.swift.
struct Strand { short root[3]; ushort normal; short tip[3]; ushort width; uint bones, near, far; };
inline float3 strandSigned(short x,short y,short z) {return float3(x,y,z)/32767.f;}

// The light in one hair. It takes the sun along its length: a broad glow from the side, a pale
// first shine that sits towards the tip, a second one in the hair's own colour towards the root
// (Kajiya and Kay, with the two shifted lobes of Scheuermann), and what comes through it when the
// sun is behind. `deep` is how much of the light gets down to this part of the hair.
// `guard` is 1 for the long smooth hairs that stand over the wool. They catch the light one by one.
struct FurPlace { float3 way, out, view; float t, deep, open, own, thin; float guard=0; };
inline float3 furLight(FurPlace h,float3 base,float3 p,SquirrelLight l,constant Frame& f) {
    // At the outline a sample lies beside its triangle, and a dark colour runs on below zero there. Its root was a bright
    // blue point.
    base=max(base,0.f);
    float3 L=f.light.xyz, H=normalize(L+h.view);
    float TL=dot(h.way,L), across=sqrt(max(0.f,1.f-TL*TL));
    float facing=saturate((dot(h.out,L)+.30f)/1.30f);
    float a=dot(h.way,H)+(h.own-.5f)*.26f;
    float first=a+.09f, second=a-.15f;
    float one=pow(max(0.f,1.f-first*first),70.f), two=pow(max(0.f,1.f-second*second),14.f);
    float rim=saturate(1.f-abs(dot(h.out,h.view))*1.25f);
    float through=pow(saturate(dot(-h.view,L)*.5f+.5f),5.f)*rim;
    // Every hair that light has gone through takes its share once more: what lies deep is darker and of a deeper red.
    float3 own=saturate(base/max(max3(base.x,base.y,base.z),1e-4f)), deepened=base*(.35f+.65f*own);
    float3 worn=mix(base*(.30f+.70f*own),base,smoothstep(.35f,1.f,h.deep));
    float3 c=worn*l.sun*(across*facing*mix(.50f,.84f,facing))*h.deep;
    // The first shine is pale but never white: the hair is thin and the next one shows through it.
    c+=l.sun*(one*(sqrt(base)*(.040f+.085f*h.guard))+base*two*(.30f+.14f*h.guard))*(facing*h.deep*h.deep*(.4f+1.2f*h.own));
    // Light that has been through its neighbours comes back in a deeper colour.
    // Through a single hair the colour stays that of the hair. Only where many lie behind each other does it get deeper.
    c+=l.sun*(deepened*((1.f-h.deep)*.16f*facing)+mix(deepened,base*.55f+.020f,h.t)*(through*1.9f*mix(.2f,1.f,h.t)*h.thin));
    float3 soft=normalize(h.out+h.way*(.35f*dot(h.way,h.view)));
    c+=worn*squirrelAmbient(soft,p,l)*(h.deep*h.open);
    // At the outline one looks through single tips at the light behind them.
    c+=(base*.9f+float3(.030f,.019f,.010f))*(squirrelAmbient(-h.view,p,l)+.10f*l.sun)*(rim*rim*1.15f*h.t*h.t*h.open);
    c+=base*lowSun(soft,f)*(h.deep*h.open);
    if(f.skylight.w>0.f) {
        // The moon: a dim light on the side where it stands, in the coat's own brown, and a cold line along the outline.
        float moon=moonSide(soft,f)*f.skylight.w;
        // Between dark wood the eye takes the moon for white, and russet for a brown that has lost its red.
        float3 pale=mix(f.sun.xyz,float3(dot(f.sun.xyz,float3(.25f,.62f,.13f))),.72f);
        c+=base*pale*(1.75f*moon*h.deep*mix(h.open,1.f,.4f));
        c+=(base*.8f+.026f)*f.sun.xyz*(moon*rim*rim*h.t);
    }
    return c;
}
