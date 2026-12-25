#pragma once
#include "Common.h"

// Finds: acorn, wild strawberry, winged seeds and a drop of resin.
// Albedo, normal and light of the small things on the bark. The charts are those of
// FindModels, and T runs towards rising uv.x. `glow` is added after the sun and sky.
struct FindLook { float3 base, normal, glow; float rough, transmission; };

inline FindLook findLook(float kind,float4 uv,float3 local,float3 N,float3 T,float3 V,float3 sun,float time,
                         texture2d<float> detail) {
    FindLook o={float3(.2f),N,float3(0),.7f,0};
    T-=N*dot(T,N);
    T=T*rsqrt(max(dot(T,T),1e-12f));
    float3 B=cross(N,T);
    // Three planar samples of the shared detail, free of chart seams.
    float4 grit=(detail.sample(tile,local.xy*9.f)+detail.sample(tile,local.yz*9.f+.37f)
                 +detail.sample(tile,local.zx*9.f+.71f))/3.f;
    if(kind<8.5f){
        // A ripe shell, brown at the point and still green where the cup held it, with darker lines from
        // end to end.
        float wander=detail.sample(tile,float2(uv.x*2.f,uv.y*.11f)).z;
        float fine=detail.sample(tile,float2(uv.x*7.f,uv.y*.06f+.3f)).z;
        float line=smoothstep(.30f,.75f,.5f+.5f*sin(uv.x*138.2301f+2.f*sin(uv.x*18.849556f+uv.y*1.5f)));
        float ripe=smoothstep(.18f,.62f,uv.y+(wander-.5f)*.5f);
        o.base=mix(float3(.235f,.240f,.055f),float3(.40f,.185f,.050f),ripe);
        o.base*=mix(1.f,.55f,line*(.35f+.65f*fine))*(.82f+.36f*wander);
        o.base=mix(o.base,float3(.44f,.27f,.12f),.6f*smoothstep(.73f,.86f,uv.y));
        o.base=mix(o.base,float3(.12f,.052f,.022f),smoothstep(.885f,.93f,uv.y));
        o.normal=normalize(N+T*(fine-.5f)*.12f);
        o.rough=mix(.38f,.6f,smoothstep(.72f,.9f,uv.y));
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
        // Ripe flesh: red through and through, paler under the calyx, each pip in a pit of its own.
        float high=uv.y*13.f, row=floor(high), many=round(5.f+17.f*sin(3.14159f*clamp((row+.5f)/13.f,.04f,.96f)));
        float round_=uv.x*many+.5f*fmod(row,2.f);
        float2 q=float2(fract(round_)-.5f,fract(high)-.5f);
        // From afar the pips are finer than a pixel and only their mean colour is left.
        float seen=1.f-smoothstep(.25f,.7f,max(fwidth(uv.y)*13.f,min(fwidth(uv.x),.1f)*many));
        float d=length(q*float2(1.f,1.05f)), pit=1.f-smoothstep(.16f,.46f,d), pip=1.f-smoothstep(.75f,1.15f,length(q*float2(8.5f,4.6f)));
        pit*=seen;pip*=seen;
        o.base=mix(float3(.30f,.006f,.008f),float3(.44f,.016f,.012f),saturate(grit.z*.6f+.5f*smoothstep(.1f,.8f,uv.y)));
        o.base=mix(o.base,float3(.60f,.23f,.10f),.75f*smoothstep(.86f,1.f,uv.y));
        // Round, and darker towards the moss that it stands in.
        o.base*=(1.f-.45f*pit)*mix(.50f,1.f,saturate(dot(N,V)*1.25f))*mix(.50f,1.f,smoothstep(.02f,.42f,uv.y));
        o.base=mix(o.base,mix(float3(.62f,.40f,.085f),float3(.42f,.16f,.03f),fract(row*.37f+floor(round_)*.61f)),pip);
        o.normal=normalize(N-(T*q.x+B*q.y)*(2.6f*pit*(1.f-pip)*smoothstep(.0f,.25f,d))+(T*(grit.x-.5f)+B*(grit.y-.5f))*.10f);
        // Light goes into the flesh and comes back red, so that it is never black in the shade.
        float edge=pow(1.f-saturate(dot(N,V)),3.f);
        o.glow=o.base*(.05f+.16f*edge)*smoothstep(-.05f,.5f,uv.y)+float3(.012f,.0004f,.0003f);
        o.rough=.33f;
        // The bright sky on its skin, soft and broken up by the pits.
        float3 away=normalize(V*dot(sun,V)-sun+1e-4f);
        o.glow+=float3(.085f,.060f,.050f)*smoothstep(.86f,1.f,dot(o.normal,normalize(V-away*.70f)));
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
    } else if(kind>15.5f){
        // Moss: dark and brown at the foot, and the tips take the light.
        o.base=mix(float3(.045f,.050f,.014f),mix(float3(.16f,.25f,.035f),float3(.27f,.36f,.06f),uv.z),smoothstep(0.f,.95f,uv.y));
        o.rough=.85f;
        o.transmission=.35f*uv.y;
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
    return o;
}

// The light about a find: a faint warm air on the bark round it, and a glint in the middle that comes and
// goes as the eye passes. It keeps its size from afar, so that a find is seen before its shape can be read.
struct FindGlow { float4 clip [[position]]; half2 at; half3 tone [[flat]]; half glint [[flat]]; };
vertex FindGlow findGlowVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],uint v [[vertex_id]]) {
    FindGlow o={};
    o.clip=float4(0,0,-1,1);
    float2 lean;
    float3 out=float3(sin(at.spin.x),0,cos(at.spin.x)), p=grown(at.origin.xyz+out*.030f,at.grow.x,f,lean), d=p-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz), close=smoothstep(.16f,.45f,z);
    if(z<.16f)return o;
    float2 q=float2(v&1,v>>1)*2.f-1.f;
    float dim=max(f.skylight.w,.45f*f.weather.x), t=f.eyeTime.w;
    // Red for the berry, straw for the seeds, amber for the resin, and least for an acorn, of which there are many.
    float3 tone=at.part.y==0 ? float3(.95f,.62f,.26f)*.55f : at.part.y==1 ? float3(1.f,.42f,.24f) : at.part.y==2 ? float3(1.f,.80f,.38f)*.85f : float3(1.f,.50f,.10f)*1.3f;
    o.tone=half3(tone*(mix(.075f,.060f,dim)*close*(f.laid.w<0.f ? .5f : 1.f)));
    float beat=.5f+.5f*sin(t*2.1f+at.spin.z*2.4f);
    beat*=beat;
    o.glint=half(beat*beat*(.9f+1.6f*smoothstep(1.f,5.f,z)));
    o.at=half2(q);
    // Nearer than it is, so that the bark below does not cut through it. The lower half fades out before that.
    float half_=max(.105f,.017f*z), near=max(.09f,z-min(.40f*z,.45f));
    o.clip=seen(onView(d,f)+q*(half_/z),z,f);
    o.clip.z=(near*1.0002f-.008f)*z/near;
    return o;
}
fragment half4 findGlowPixel(FindGlow i [[stage_in]]) {
    half r=dot(i.at,i.at), rest=saturate(1.h-r);
    half low=smoothstep(-.70h,.05h,i.at.y);
    return half4(i.tone*(low*rest*rest*rest*(1.2h*(exp2(-3.5h*r)-.80h*exp2(-15.h*r))+i.glint*2.8h*exp2(-150.h*r))),0);
}
