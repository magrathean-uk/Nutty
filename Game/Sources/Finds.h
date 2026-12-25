#pragma once
#include "Common.h"

// Finds: acorn, wild strawberry, winged seeds and a drop of resin.
// Albedo, normal and light of the small things on the bark. The charts are those of
// FindModels, and T runs towards rising uv.x. `glow` is added after the sun and sky.
// The light of the finds: gold for an acorn, red for the berry and a cool white green for the winged seeds.
inline float3 findTone(uint kind) {
    return kind==0 ? float3(1.f,.74f,.36f) : kind==1 ? float3(1.f,.50f,.36f) : kind==2 ? float3(.78f,1.f,.74f) : float3(1.f,.56f,.18f);
}
// Six breaths in ten seconds, none in step with another.
inline float findBreath(float time,float number) {return 1.f+.20f*sin(time*3.76991f+number*2.4f);}
// How strong their ray is: a good part of the sun, and never less than this by night and in fog.
inline float findPower(constant Frame& f) {
    float sun=dot(f.sun.xyz,float3(.25f,.65f,.10f)), sky=dot(f.skylight.xyz,float3(.25f,.65f,.10f));
    return max(.62f*sun,1.9f*sky)*mix(1.f,1.9f,f.skylight.w)+.10f;
}
// The same on the bark, in shares of the light that is there already.
inline float findGain(constant Frame& f) {return mix(3.4f,6.f,max(f.skylight.w,.6f*f.weather.x));}

struct FindLook { float3 base, normal, glow; float rough, transmission; };

inline FindLook findLook(float kind,float4 uv,float3 local,float3 N,float3 T,float3 V,float3 sun,float time,
                         texture2d<float> detail,constant Frame& f,constant Place& at) {
    FindLook o={float3(.2f),N,float3(0),.7f,0};
    T-=N*dot(T,N);
    T=T*rsqrt(max(dot(T,T),1e-12f));
    float3 B=cross(N,T);
    // Three planar samples of the shared detail, free of chart seams.
    float4 grit=(detail.sample(tile,local.xy*9.f)+detail.sample(tile,local.yz*9.f+.37f)
                 +detail.sample(tile,local.zx*9.f+.71f))/3.f;
    if(kind<8.5f){
        // A ripe shell: pale where the cup held it, honey and chestnut below, with fine lines from end to end and a small
        // dark point.
        float wander=detail.sample(tile,float2(uv.x*2.f,uv.y*.11f)).z;
        float fine=detail.sample(tile,float2(uv.x*9.f,uv.y*.05f+.3f)).z;
        float seen=1.f-smoothstep(.15f,.5f,min(fwidth(uv.x),.1f)*48.f);
        float line=(.5f+.5f*sin(uv.x*301.593f+1.5f*sin(uv.x*43.98f+uv.y*2.f)))*seen;
        float ripe=smoothstep(.34f,.52f,uv.y+(wander-.5f)*.22f);
        o.base=mix(float3(.60f,.43f,.17f),float3(.46f,.200f,.045f),ripe);
        o.base*=mix(1.f,.70f,line*(.35f+.65f*fine))*(.86f+.28f*wander);
        o.base=mix(o.base,float3(.10f,.045f,.020f),smoothstep(.90f,.95f,uv.y));
        o.normal=normalize(N+T*(fine-.5f)*.07f);
        o.rough=.30f;
        o.glow=o.base*(.07f+.16f*pow(1.f-saturate(dot(N,V)),3.f));
    } else if(kind<9.5f){
        // Dry grey-brown cup.
        float3 scale=mix(float3(.19f,.092f,.040f),float3(.38f,.225f,.108f),uv.z);
        o.base=mix(scale*.45f,scale*1.25f,smoothstep(.05f,.95f,uv.y));
        o.normal=N;
        if(uv.z>1.5f) {
            // Small scales that lie over each other like slates, root to the stalk and point to the rim, all in grey-green
            // felt. One row covers the roots of the next, so the row above is asked first.
            float v=uv.y*9.f, row=floor(v), seen=1.f-smoothstep(.25f,.8f,max(fwidth(v),min(fwidth(uv.x),.1f)*26.f));
            float2 q=0;float width=1, age=0;
            for(int k=1;k>=0;k--) {
                float r=row-float(k), many=round(9.f+17.f*smoothstep(-1.f,5.f,r)), x=uv.x*many+.5f*fmod(r+2.f,2.f);
                float along=(v-r)/1.75f;
                q=float2(fract(x)-.5f,along);
                width=.60f*sqrt(saturate(1.f-along*along*along));
                age=fract(sin(fmod(floor(x),many)*12.9898f+r*78.233f)*43758.5453f);
                if(abs(q.x)<width)break;
            }
            float side=saturate(abs(q.x)/max(width,.05f)), edge=smoothstep(.62f,1.f,side)+smoothstep(.80f,1.f,q.y);
            o.base=mix(float3(.235f,.200f,.125f),float3(.345f,.325f,.215f),age);
            o.base*=mix(.86f,mix(.40f,1.12f,smoothstep(.45f,.95f,q.y))*(1.f-.45f*saturate(edge)),seen);
            o.base=mix(o.base,float3(.20f,.105f,.050f),.55f*seen*smoothstep(.72f,.95f,q.y)*(1.f-side));
            o.normal=normalize(N+(T*(q.x/max(width,.2f)*.75f)+B*(.55f*smoothstep(.70f,1.f,q.y)-.16f))*seen);
        }
        o.base*=clamp(1.f+(grit.z-.5f)*1.1f,.6f,1.4f);
        float2 slope=grit.xy*2.f-1.f;
        o.normal=normalize(o.normal+(T*slope.x+B*slope.y)*.35f);
        o.rough=.90f;
        o.glow=o.base*(.04f+.16f*pow(1.f-saturate(dot(N,V)),2.f));
    } else if(kind<10.5f){
        // Ripe flesh: red through and through, paler under the calyx, each pip in a pit of its own.
        // No two pips stand quite in line.
        float high=uv.y*15.f, row=floor(high), many=round(6.f+19.f*sin(3.14159f*clamp((row+.5f)/15.f,.04f,.96f)));
        float round_=uv.x*many+.5f*fmod(row,2.f), number=fmod(floor(round_),many)+row*37.f;
        float2 stray=fract(sin(number*float2(12.9898f,78.233f)+1.7f)*43758.5453f)-.5f;
        float2 q=float2(fract(round_)-.5f,fract(high)-.5f)-stray*float2(.36f,.42f);
        // From afar the pips are finer than a pixel and only their mean colour is left.
        float seen=1.f-smoothstep(.25f,.7f,max(fwidth(uv.y)*15.f,min(fwidth(uv.x),.1f)*many));
        float d=length(q*float2(1.f,1.05f)), pit=1.f-smoothstep(.10f,.31f,d), pip=1.f-smoothstep(.70f,1.15f,length(q*float2(12.f,7.f)));
        pit*=seen;pip*=seen;
        o.base=mix(float3(.24f,.005f,.007f),float3(.40f,.012f,.011f),saturate(grit.z*.6f+.5f*smoothstep(.1f,.8f,uv.y)));
        o.base=mix(o.base,float3(.60f,.23f,.10f),.75f*smoothstep(.88f,1.f,uv.y));
        // Two places that the sun has not reached yet.
        float2 pale=float2(uv.x-.66f,(uv.y-.80f)*.55f), late=float2(uv.x-.86f,(uv.y-.57f)*.55f);
        o.base=mix(o.base,float3(.56f,.150f,.070f),.34f*exp2(-dot(pale,pale)*420.f)+.34f*exp2(-dot(late,late)*420.f));
        // Round, darker towards its point, and dark round each pip.
        o.base*=(1.f-.60f*pit)*mix(.50f,1.f,saturate(dot(N,V)*1.25f))*mix(.60f,1.f,smoothstep(.02f,.42f,uv.y));
        o.base=mix(o.base,mix(float3(.56f,.36f,.085f),float3(.36f,.15f,.035f),fract(number*.61f)),pip);
        // The wet skin is never quite even.
        float2 swell=detail.sample(tile,float2(uv.x*2.f,uv.y*.9f)).xy-.5f;
        o.normal=normalize(N-(T*q.x+B*q.y)*(3.6f*pit*(1.f-pip)*smoothstep(.0f,.2f,d))+(T*swell.x+B*swell.y)*.22f+(T*(grit.x-.5f)+B*(grit.y-.5f))*.07f);
        // Light goes into the flesh and comes back red, so that it is never black in the shade.
        float edge=pow(1.f-saturate(dot(N,V)),3.f);
        o.glow=o.base*(.05f+.70f*edge)*smoothstep(-.05f,.5f,uv.y)+float3(.012f,.0004f,.0003f)+float3(.10f,.004f,.002f)*edge;
        o.rough=.26f;
        // The bright sky on its skin, soft and broken up by the pits.
        float3 away=normalize(V*dot(sun,V)-sun+1e-4f);
        o.glow+=float3(.15f,.115f,.10f)*smoothstep(.93f,1.f,dot(o.normal,normalize(V-away*.70f)));
        o.transmission=.16f;
    } else if(kind<11.5f){
        if(uv.y<-.5f){
            o.base=mix(float3(.11f,.075f,.022f),float3(.36f,.27f,.085f),saturate(grit.z*1.6f-.3f));
            o.normal=normalize(N+(T*(grit.x-.5f)+B*(grit.y-.5f))*.7f);
            o.rough=.55f;
            o.transmission=.08f;
        } else {
            // Paper wing: a stout rib on the thick edge and veins curving off it.
            float along=uv.x-.34f*uv.y*uv.y-.16f*uv.y+.018f*sin(uv.y*17.f+uv.x*23.f);
            float wave=abs(fract(along*11.f)-.5f)*2.f;
            float vein=smoothstep(.55f,1.f,wave)*smoothstep(.98f,.45f,uv.y)*(.5f+.8f*detail.sample(tile,float2(uv.x*3.f,uv.y*2.f)).z);
            float rib=1.f-smoothstep(.08f,.2f,uv.y);
            float fibre=detail.sample(tile,float2(uv.x*.8f,uv.y*2.6f)).z;
            o.base=mix(float3(.40f,.25f,.075f),float3(.66f,.50f,.19f),saturate(uv.y+(fibre-.5f)));
            o.base=mix(o.base,float3(.16f,.075f,.022f),max(.42f*vein,rib));
            o.normal=normalize(N+B*(wave-.5f)*.14f);
            o.rough=.52f;
            o.transmission=mix(.75f,.15f,max(vein,rib));
            // The light of the sky comes through from the other side.
            o.glow=o.base*mix(.22f,.05f,max(vein,rib));
        }
    } else if(kind<12.5f){
        o.base=float3(.55f,.58f,.60f);
        o.glow=float3(.04f);
        o.rough=.35f;
    } else if(kind<13.5f){
        // Clear resin. What is seen is the light that has gone through it: yellow where it is thin, deep
        // orange through the middle, and brightest on the side away from the sun, where the drop gathers it.
        float breath=.5f+.5f*sin(time*1.5f), thick=saturate(dot(N,V));
        // The coat of the drop bends what lies behind it, so the clouds and specks inside are seen askew.
        float3 in=local-N*.0035f+refract(-V,N,.65f)*.006f;
        float cloud=detail.sample(tile,in.xz*11.f+in.y*5.f).z, dust=detail.sample(tile,in.xy*31.f+in.z*17.f).w;
        // Across the picture, away from the sun: there the light that the drop gathers comes out again, in a
        // bright crescent. The middle is deep and dark, and a small sharp window lies on the near side.
        float3 away=normalize(V*dot(sun,V)-sun+1e-4f);
        float across=dot(N,away), crescent=smoothstep(.05f,.80f,across);
        float deep=.25f+1.10f*thick*(.80f+.40f*cloud)*(1.f-.55f*crescent);
        float3 clear=exp(-float3(.45f,1.70f,5.0f)*deep);
        o.base=float3(.075f,.022f,.004f);
        o.glow=clear*(.20f+1.25f*crescent*crescent+.10f*breath);
        o.glow*=1.f-.60f*smoothstep(.62f,.80f,dust);
        float window=dot(N,normalize(V-away*.62f));
        o.glow+=float3(1.f,.93f,.80f)*(smoothstep(.988f,.996f,window)*.85f+smoothstep(.90f,1.f,window)*.05f);
        float3 R=reflect(-V,N);
        o.glow+=float3(.20f,.20f,.17f)*(pow(1.f-thick,4.f)*smoothstep(.2f,.9f,R.y)*.35f);
        o.rough=.14f;
        o.transmission=.25f;
    } else if(kind>14.5f){
        float x=abs(uv.x*2.f-1.f), wave=abs(fract(uv.y*8.f-x*1.7f)-.5f)*2.f;
        float vein=max(smoothstep(.70f,.98f,wave)*(1.f-x),1.f-smoothstep(.04f,.12f,x));
        o.base=mix(float3(.048f,.118f,.020f),float3(.115f,.225f,.042f),.55f*grit.z+.45f*x)*mix(1.f,1.35f,uv.z);
        o.base=mix(o.base,float3(.24f,.33f,.10f),.55f*vein);
        o.normal=normalize(N+(T*(uv.x>.5f ? 1.f : -1.f)*(wave-.5f)+B*(grit.y-.5f))*.22f);
        o.rough=.55f;
        o.transmission=.50f*(1.f-.6f*vein);
        o.glow=o.base*.05f;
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
    // One ray of light through the crown lies on each of them. It comes from high up and from outside, so that it
    // draws the shape, and breathes a little.
    if(kind<11.5f || kind>14.5f) {
        // Close to the bark there is little room for light to get in. One that hangs in the air has none under it.
        float open=at.grow.x>0 && kind<10.9f || kind>11.5f ? mix(.22f,1.f,smoothstep(.0005f,.013f,local.z)) : 1.f;
        bool about_=kind>14.5f;
        float3 out=float3(sin(at.spin.x),0,cos(at.spin.x)), side=float3(out.z,0,-out.x);
        float3 ray=normalize(out*.80f+float3(0,.52f,0)+side*.30f), H=normalize(ray+V);
        float power=findPower(f)*findBreath(f.eyeTime.w,at.spin.z)*open;
        float3 tone=findTone(at.part.y);
        float lit=saturate(dot(o.normal,ray)*.86f+.14f), NoV=saturate(dot(o.normal,V)), rim=pow(1.f-NoV,3.f);
        // The far side stays in its own shade, or the thing would look like wax.
        o.glow+=o.base*mix(float3(1),tone,at.part.y==1 ? 1.f : .6f)*(power*(about_ ? .06f+.10f*lit : .05f+.62f*lit*lit));
        if(!about_) {
            float gloss=mix(90.f,14.f,saturate(o.rough*1.4f));
            o.glow+=mix(tone,float3(1),.35f)*(power*(.022f*rim+.10f*pow(saturate(dot(o.normal,H)),gloss)*(1.f-.7f*o.rough)));
        }
        if(!about_) {
            // Light of its own along the edge that looks to the ray, more than white paper has in the sun, so that the lens
            // lets it bloom. And every two or three seconds a quick glint runs over it from below.
            float beam=pow(1.f-NoV,3.f)*(.25f+.75f*lit), every=time/2.6f+at.spin.z*.37f;
            float run=dot(local,float3(.45f,.75f,.55f))+.030f-fract(every)*.40f;
            float glint=exp2(-run*run*110000.f);
            // It has the colour of the thing, or it would bleach it.
            float3 own=at.part.y==0 ? float3(1.f,.62f,.20f) : at.part.y==1 ? float3(1.f,.085f,.040f) : float3(.90f,1.f,.55f);
            o.glow+=own*(power*1.0f*beam)+mix(own,float3(1),.25f)*(power*.40f*glint*(.3f+.7f*lit));
        }
        // The light goes into the paper wings and the flesh and comes out on the other side.
        o.glow+=o.base*tone*(power*o.transmission*.35f*saturate(-dot(o.normal,ray)+.35f));
    }
    return o;
}

// MARK: The light about them

// What falls on the bark round a find. It is laid over the finished bark and multiplies it, as more light would: snow
// under it shines, a furrow stays dark. The alpha is the shade right under the thing.
struct FindShine { float4 clip [[position]]; float2 at; half3 light [[flat]]; half4 foot [[flat]]; };
vertex FindShine findShineVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]],uint k [[instance_id]]) {
    FindShine o={};
    float wide=at.tone.x, back=at.tone.y;
    float2 q=float2((float(k)+float(v&1))/7.f,float(v>>1))*2.f-1.f;
    // Round the trunk, as the bark goes. The middle of the trunk lies behind the find.
    float3 out0=float3(sin(at.spin.x),0,cos(at.spin.x));
    float bark=.30f, angle=at.spin.x+q.x*wide/bark;
    float3 p=at.origin.xyz+out0*back+(float3(sin(angle),0,cos(angle))-out0)*bark+float3(0,q.y*wide,0);
    float2 lean;
    p=grown(p,at.grow.x,f,lean);
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=seen(float2(dot(d,f.rightX.xyz),dot(d,f.upY.xyz))/max(z,1e-3f),z,f);
    // Nearer than it is, so that the plates of the bark do not cut it. The find is drawn after it.
    float near=max(.06f,z-min(.11f*z+.012f,.35f));
    o.clip.z=(near*1.0002f-.008f)*z/max(z,near)*max(1.f,z/near);
    if(z<.07f)o.clip=float4(0,0,-1,1);
    o.at=q*wide;
    o.light=half3(findTone(at.part.y)*(findGain(f)*findBreath(f.eyeTime.w,at.spin.z)*at.tone.z*smoothstep(.10f,.40f,z)));
    // Half the size of the foot, how deep the shade is and the edge of the patch.
    float foot=at.part.y==0 ? .034f : at.part.y==1 ? .036f : .055f;
    o.foot=half4(half(1.f/(foot*foot)),half((at.part.y==2 ? .22f : .62f)*at.tone.z),half(1.f/(wide*wide)),0);
    return o;
}
fragment half4 findShinePixel(FindShine i [[stage_in]]) {
    float d=dot(i.at,i.at), r=d*float(i.foot.z);
    if(r>=1.f)return half4(0,0,0,1);
    // The light stands a hand's breadth out from the bark.
    float edge=(1.f-r)*(1.f-r), far=1.f/(1.f+d*(1.f/(.075f*.075f)));
    float under=exp2(-1.6f*d*float(i.foot.x));
    return half4(i.light*half(far*sqrt(far)*edge*(1.f-.65f*under)),1.h-i.foot.y*half(under));
}

// In the air about a find: a breath of glow that is little more than the haze lit up, a glint in the middle that makes a
// point of light of it from far off, a thin shaft of sun that falls on it, and a few motes that drift through that. One that was just taken goes out in
// a small burst, and its motes fly to the side where the counter stands.
struct FindGlow { float4 clip [[position]]; half2 at; half3 tone [[flat]]; half glint [[flat]]; half mote [[flat]]; };
vertex FindGlow findGlowVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]],uint k [[instance_id]]) {
    FindGlow o={};
    o.clip=float4(0,0,-1,1);
    float2 lean, q=float2(v&1,v>>1)*2.f-1.f;
    float3 out=float3(sin(at.spin.x),0,cos(at.spin.x)), side=float3(out.z,0,-out.x);
    float t=f.eyeTime.w, power=findPower(f);
    bool gone=at.part.z==1;
    float age=at.tone.w;
    float4 h=fract(sin((float(k)+at.spin.z*17.f+1.f)*float4(12.9898f,78.233f,37.719f,53.17f))*43758.5453f);
    float3 tone=findTone(at.part.y);
    float3 p=at.origin.xyz+out*.040f;
    float size=.001f, shown=at.tone.z;
    if(k==1 && !gone) {
        // The shaft comes down from the crown and from outside. It is broad and soft and has no end that one sees.
        float s=q.y*.5f+.5f;
        float3 way=normalize(out*.60f+float3(0,.75f,0)+side*(.12f+.30f*h.x)), foot=at.origin.xyz+out*.022f;
        foot=grown(foot+way*(s*.38f),at.grow.x,f,lean);
        float3 e=foot-f.eyeTime.xyz;
        float far=dot(e,f.look.xyz);
        if(far<.14f)return o;
        foot+=normalize(cross(way,e))*(q.x*mix(.034f,.060f,s));
        e=foot-f.eyeTime.xyz;
        o.clip=seen(onView(e,f),far,f);
        o.at=half2(q);
        o.mote=-1.h;
        float haze=max(f.weather.x,saturate(f.skylight.w)*.5f);
        o.tone=half3(mix(tone,float3(1,.93f,.80f),.45f)*(power*mix(.050f,.065f,haze)*(1.f-.55f*smoothstep(1.5f,6.f,far))*shown*findBreath(t,at.spin.z)*smoothstep(.25f,.8f,far)));
        return o;
    }
    if(k>0 && !gone) {
        // Up through the ray, each on a slow way of its own, there and gone again.
        float life=fract(t*(.16f+.10f*h.x)+h.y);
        p+=out*(.01f+.06f*h.z)+side*((h.w-.5f)*.17f+.012f*sin(t*1.3f+h.x*6.f))+float3(0,(life-.35f)*.20f,0);
        size=.0011f+.0010f*h.x;
        shown*=smoothstep(0.f,.25f,life)*smoothstep(1.f,.6f,life);
    }
    p=grown(p,at.grow.x,f,lean);
    float3 d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.at=half2(q);
    if(gone && k>0) {
        // From where it lay to the upper left of the picture, first apart and then together.
        float go=saturate((age-.18f*h.x)/(1.f-.18f*h.x)), ease=go*go*(3.f-2.f*go);
        float2 from=z>.05f ? onView(d,f)/float2(f.rightX.w,f.upY.w) : float2(0,-.8f);
        from=clamp(from,float2(-1.1f),float2(1.1f));
        float2 spread=(h.yz-.5f)*float2(.62f,.34f)*sin(3.1416f*sqrt(go));
        float2 c=mix(from,float2(-.80f,.90f),ease)+spread, way=normalize(float2(-.80f,.90f)-from+spread*.5f+1e-3f);
        float2 r=float2(.0055f,.0055f*f.rightX.w/f.upY.w)*(.6f+.8f*h.w);
        float2 across=float2(way.y,-way.x);
        c+=(way*(q.y*(1.f+3.5f*sin(3.1416f*go)))+across*q.x)*r;
        o.clip=float4(c,.02f,1.f);
        o.mote=1.h;
        o.tone=half3(mix(tone,float3(1),.10f)*(power*1.5f*smoothstep(0.f,.08f,age)*smoothstep(1.f,.86f,age)));
        return o;
    }
    float close=smoothstep(.14f,.42f,z);
    if(gone) {
        z=max(z,.20f);
        close=1.f;
    }
    if(z<.14f)return o;
    if(k>0) {
        // Never thinner than a pixel or so. What it gains in size it loses in light.
        float drawn=max(size/z,.0009f);
        shown*=min(1.f,size/z/drawn);
        o.clip=seen(onView(d,f)+q*drawn,z,f);
        o.mote=1.h;
        o.tone=half3(mix(tone,float3(1),.1f)*(power*.42f*shown*close));
        return o;
    }
    float breath=findBreath(t,at.spin.z), mist=max(f.weather.x,saturate(f.skylight.w)*.6f);
    o.tone=half3(tone*(power*shown*close*breath*mix(.006f,.070f,max(mist,smoothstep(3.f,11.f,z)))));
    // From far off the thing itself is a few pixels, and the glint is what says: here.
    o.glint=half(mix(0.f,3.2f,smoothstep(2.f,11.f,z)));
    float half_=max(.115f,.014f*z);
    if(gone) {
        float flash=exp2(-7.f*age)*smoothstep(0.f,.05f,age);
        half_=.10f+.12f*age;
        o.tone=half3(tone*(power*.22f*flash));
        o.glint=1.h;
    }
    // Nearer than it is, so that the bark below does not cut through it. The lower half fades out before that.
    float near=max(.09f,z-min(.40f*z,.45f));
    o.clip=seen(onView(d,f)+q*(half_/z),z,f);
    o.clip.z=(near*1.0002f-.008f)*z/near;
    return o;
}
fragment half4 findGlowPixel(FindGlow i [[stage_in]],constant Frame& f [[buffer(1)]]) {
    half r=dot(i.at,i.at), rest=saturate(1.h-r);
    half3 c;
    if(i.mote<0.h) {
        half across=1.h-i.at.x*i.at.x;
        c=i.tone*(across*across*exp2(-2.2h*i.at.x*i.at.x)*smoothstep(-1.h,-.75h,i.at.y)*smoothstep(1.h,-.55h,i.at.y));
    } else if(i.mote>0.h)c=i.tone*(rest*rest);
    else {
        half low=smoothstep(-.70h,.05h,i.at.y);
        c=i.tone*(low*rest*rest*rest*(1.1h*exp2(-3.5h*r)+i.glint*2.6h*exp2(-130.h*r)));
    }
    return half4(half3(finishLight(float3(c),f.ground.w)),0);
}
