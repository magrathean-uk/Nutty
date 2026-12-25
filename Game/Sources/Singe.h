// The squirrel on fire, burnt, and growing its coat again. `Blaze` in World.swift says when, `f.fire` brings it here:
// heat, how burnt, embers, and seconds since it caught. Every hair answers at a moment of its own, by its own numbers
// and by its place on the resting body, so nothing fades from one picture into another. The skin below asks with the
// same place. Without a fire none of this runs. Flames, sparks and the light on the bark are in Fire.h.
#pragma once
#include "Fur.h"
#include "Fire.h"

// How bright the hottest hair is by day and by night, as the camera takes it.
#ifndef SINGED
#define SINGED true
#endif
constant float singeDay=2.6f, singeNight=2.2f;
// Seconds from whole burnt to whole again, as Blaze.at has them: 9 less the 1.2 in which it only smokes.
constant float singeHeals=7.8f;

// What is the same for the whole animal. `back` goes evenly with time from 0, all burnt, to 1, all healed.
struct Singe { bool on; float back, heat, embers, age, out, rush, now; };
// Running, the air comes down the trunk. In a leap it comes from ahead too.
inline float singeRush(constant Frame& f) {return saturate(max(f.focus.w,.7f*f.skyShift.w));}
// The straight way back out of x*x*(3-2*x).
inline float unsoft(float y) {return .5f-sin(asin(clamp(1.f-2.f*y,-1.f,1.f))/3.f);}
inline Singe singeNow(bool own,constant Frame& f) {
    Singe s={false,1.f,0.f,0.f,0.f,9.f,0.f,f.eyeTime.w};
    if(!own || max3(f.fire.x,f.fire.y,f.fire.z)<=0.f)return s;
    s.on=true;
    s.back=unsoft(1.f-f.fire.y);
    s.heat=f.fire.x;s.embers=f.fire.z;s.age=f.fire.w;
    // Seconds since the last flame, while there are embers.
    s.out=s.heat>0.f || s.embers<=0.f ? 0.f : 2.5f*unsoft(1.f-f.fire.z);
    s.rush=singeRush(f);
    return s;
}

// What belongs to a place on the body: when the front gets there, and how late the new coat comes, 0 to 1.
struct SingePlace { float caught, late, patchy, tuft; };
// `p` is a place on the resting body in metres, `tail` 1 on the brush.
inline SingePlace singePlace(float3 p,bool tail) {
    SingePlace o;
    float3 q=float3(abs(p.x),p.y,p.z);
    float rough=squirrelNoise(p*110.f+5.f), wide=squirrelNoise(p*42.f+19.f);
    float limb=min(distance(q,float3(.050f,.082f,-.014f)),distance(q,float3(.090f,.004f,-.012f)));
    // From the paws up the legs, and from the tip of the tail along the back, where it runs fastest.
    float along=(p.y+.237f)*1.9f+(tail ? 0.f : max(0.f,.060f-p.z)*4.5f);
    o.caught=min(limb*6.2f,along)+.20f*(rough-.5f)+.16f*(wide-.5f);
    // From the shoulders outwards, the tail after all the rest.
    float tip=saturate((-.062f-p.y)/.175f);
    o.late=saturate((tail ? .42f+.52f*tip : .40f*smoothstep(0.f,.125f,distance(q,float3(.012f,.044f,.050f))))+.14f*(wide-.5f));
    // Where the skin shows. The end of the tail keeps a tuft.
    o.tuft=tail ? smoothstep(.80f,.95f,tip) : 0.f;
    o.patchy=smoothstep(.42f,.68f,wide*.7f+rough*.3f)*(1.f-.8f*o.tuft);
    return o;
}
// The same for an arm in first person, whose rest has the wrist near 0 and the shoulder 11 cm below it.
inline SingePlace singeArm(float3 p) {
    float rough=squirrelNoise(p*150.f+5.f), wide=squirrelNoise(p*60.f+19.f), up=saturate((.012f-p.y)/.120f);
    return {.62f*up+.16f*(rough-.5f)+.14f*(wide-.5f),saturate(.40f*(1.f-up)+.14f*(wide-.5f)+.03f),smoothstep(.48f,.74f,wide*.7f+rough*.3f)*.6f,.45f};
}
// The front has gone over a place, 0 to 1, and how near it is just now.
inline float singeCaught(Singe s,float when) {return s.heat>0.f ? smoothstep(0.f,.20f,s.age-when)*saturate(s.heat*5.f) : 0.f;}
inline float singeFront(Singe s,float when) {float d=(s.age-when-.012f)/.015f;return s.heat>0.f ? exp(-d*d)*saturate(s.age*12.f) : 0.f;}

// Fire that breathes: patches as large as a thumb that travel along the body the way the air goes, and small ones
// that flicker. From 0 to a little over 1.
inline float singeBreath(float3 p,float now,float rush) {
    float3 q=p*float3(75.f,48.f,75.f)+float3(0,now*mix(-1.6f,3.4f,rush),0);
    float a=squirrelNoise(q), b=squirrelNoise(q*2.7f+float3(now*2.3f,0,-now*1.7f));
    float beat=.88f+.12f*sin(now*17.f+5.f*sin(now*7.3f));
    return smoothstep(.22f,.86f,a*.68f+b*.32f)*1.15f*beat;
}
// Glowing keratin and carbon: `v` 0 is dark, .4 deep red, .7 orange, 1 white-yellow.
inline float3 singeColour(float v) {
    v=max(0.f,v);
    float e=v*v*v;
    return e*float3(1.f,mix(.030f,.50f,smoothstep(.25f,1.25f,v)),mix(.001f,.15f,smoothstep(.85f,1.30f,v)));
}
// The same as light for the camera. It comes after the coat's own curve, which would take its strength.
inline float3 singeLight(float3 c,constant Frame& f) {
    c*=mix(singeDay,singeNight,f.skylight.w);
    return f.laid.w<0.f ? c : 1.f-exp(-c);
}
constant float3 singeChar=float3(.0140f,.0108f,.0090f), singeAsh=float3(.300f,.290f,.280f), singeSkin=float3(.170f,.106f,.092f);

// MARK: One hair

// `fresh` is the share of its length that is new hair; all above that is burnt. `kink` bends the burnt part, to `side`.
struct SingeHair { bool on; float share, fresh, lit, front, breath, ember, spot, kink, phase, ash, wide; float3 side; };

// The growth of one hair by its own numbers `r`: x is what is new, y what is left of the burnt end, both in shares of
// the whole length. z is when the burnt end lets go.
inline float3 singeGrowth(float back,float late,float keeps,float4 r) {
    constexpr float grows=.34f;
    float from=.015f+.45f*late+.150f*r.x, g=saturate((back-from)/grows);
    // First a short dense velvet, all at once, and then the length.
    float fresh=.30f*smoothstep(0.f,.32f,g)+.70f*smoothstep(.26f,1.f,g);
    float falls=from+grows*(.22f+.55f*r.y);
    return float3(fresh,keeps*(1.f-smoothstep(falls,falls+.022f,back)),falls);
}
// How much of a hair is left after the fire: none of about every second one, and of the others a third to a half.
inline float singeKeeps(float patchy,float tuft,float4 r) {
    return r.z<.40f+.42f*patchy-.25f*tuft ? 0.f : mix(.26f,.50f,r.w)*(1.f+.35f*tuft);
}
// What is left of the hair makes the brush look thicker than it is, so its core draws in as well.
inline float3 singeSlim(float3 p,bool tail,Singe s) {
    if(!tail)return p;
    float tip=saturate((-.062f-p.y)/.175f), from=.02f+.45f*(.42f+.52f*tip);
    float thin=(1.f-smoothstep(from,from+.30f,s.back))*smoothstep(.02f,.22f,tip);
    p.xz=float2(0,.046f)+(p.xz-float2(0,.046f))*(1.f-.48f*thin);
    return p;
}
inline float3 singeSide(float3 way,float phase) {
    float3 a=normalize(cross(way,float3(.31f,.17f,.94f)));
    return a*cos(phase)+cross(normalize(way),a)*sin(phase);
}
// `share` comes back as how much of its length is there, and `tip` as the way it goes now. A few of the burnt ends
// fly off as flakes of ash; for these the root moves too.
inline SingeHair singeHair(Strand s,SingePlace at,float3 place,SquirrelBone m,bool lone,bool brush,bool seen,Singe fire,constant Frame& f,thread float3& root,float3 N,
                           thread float3& tip,thread float& share) {
    SingeHair h;
    uint id=uint(ushort(s.root[0]))|(uint(ushort(s.root[1]))<<16);
    float4 r=chance(id,77+uint(ushort(s.root[2]))), q=chance(id,78+uint(ushort(s.root[2])));
    // Side by side they do not catch at the same moment either.
    at.caught+=.07f*(r.y-.5f);
    float caught=singeCaught(fire,at.caught), now=fire.now;
    float keeps=singeKeeps(at.patchy,at.tuft,r), total, fresh, wide=1.f;
    if(lone) {
        // A whisker burns down to half and grows out again.
        total=mix(.5f,1.f,smoothstep(.25f+.3f*r.x,.60f+.3f*r.x,fire.back));
        fresh=total>=1.f ? 1.f : .72f;
        share=total;
        caught*=.6f;
    } else {
        const bool flake=r.w<.030f && at.late<.60f;
        if(flake)keeps=.42f;
        float3 g=singeGrowth(fire.back,at.late,keeps,r);
        float after=(fire.back-g.z)*singeHeals;
        if(flake) {
            float late=g.z+.145f, grown_=saturate((fire.back-late)/.24f);
            g.x=.30f*smoothstep(0.f,.32f,grown_)+.70f*smoothstep(.26f,1.f,grown_);
            if(after<=0.f)g.y=keeps;
            else if(after<1.1f && fire.heat<=0.f) {
                // Gone with the air: out of the coat, then with the wind, or left behind by the run.
                float a=after*after;
                g.y=keeps*mix(1.f,.45f,smoothstep(0.f,.12f,after))*(1.f-smoothstep(.65f,1.1f,after));
                root+=N*(.022f*after+.010f*sin(after*9.f+r.y*6.f))+bearing*(.10f*a*(.5f+r.y))
                     +float3(0,(.05f+.06f*r.x)*after-.16f*a-3.2f*fire.rush*a,0);
                float turn=after*(7.f+9.f*r.y)+r.x*6.28f;
                tip=length(tip)*normalize(float3(sin(turn),cos(turn*.7f),cos(turn)));
                wide=1.7f;
            }
        }
        total=min(1.f,g.x+g.y);
        fresh=total>0.f ? g.x/max(1e-4f,g.x+g.y) : 1.f;
        // The fire eats it from the tip, each at its own time.
        float eaten=mix(1.f,keeps,smoothstep(.22f+.38f*r.y,.62f+.38f*r.y,1.f-fire.back));
        share=mix(total,eaten,caught);
    }
    h.on=true;
    h.fresh=mix(fresh,0.f,caught);
    h.lit=caught*fire.heat;
    h.front=singeFront(fire,at.caught);
    h.ember=fire.embers*(1.f-fire.heat)*(fire.heat>0.f ? caught : 1.f);
    // Who only asks where the hair is need not know how it glows.
    h.breath=seen && max(h.lit,h.ember)>0.f ? singeBreath(place,now,fire.rush) : .7f;
    // In some of them one spark wanders down to the root and dies on the way.
    h.spot=q.x<.13f ? 1.f-fire.out/(.9f+1.8f*q.y) : -9.f;
    // Hair that is about to catch draws itself into a curl.
    float before=fire.heat>0.f ? smoothstep(-.12f,.02f,fire.age-at.caught) : 0.f;
    h.kink=(.07f+.25f*q.z)*max(smoothstep(0.f,.4f,1.f-h.fresh)*(1.f-.45f*h.lit),before*(1.f-caught));
    h.phase=q.w*6.2831853f;
    h.ash=(wide>1.f ? .7f : smoothstep(.30f,.95f,q.y))*(1.f-h.lit)*(1.f-.7f*h.ember);
    h.wide=wide*(1.f+.30f*(1.f-h.fresh)*(1.f-h.lit));
    // On end, and with the air: up when it sits, down the trunk when it runs.
    float long_=length(tip);
    float3 way=tip/max(long_,1e-6f);
    way+=N*(.30f*saturate(1.f-share)*(wide>1.f ? 0.f : 1.f)+(.30f+.35f*r.x)*h.lit);
    way+=f.zenith.xyz*(h.lit*mix(.55f,-.70f,fire.rush));
    way+=float3(sin(now*13.f+place.y*70.f+r.x*2.f),0,cos(now*11.f+place.y*60.f+r.y*2.f))*(.20f*h.lit);
    if(h.lit<=0.f) {tip=normalize(way)*(long_*share);h.side=singeSide(way,h.phase);h.share=share;return h;}
    // Fire draws hair together into tongues, each with a length and a beat of its own.
    float size=brush ? .0115f : .0080f;
    // Its edges are frayed, or they would show as squares.
    float3 cell=floor(place/size+.7f*(q.xyz-.5f));
    float4 tongue=chance(uint(int(cell.x)+512)|(uint(int(cell.y)+512)<<10)|(uint(int(cell.z)+512)<<20),79);
    float3 middle=(cell+.2f+.6f*tongue.xyz)*size-place;
    float leap=.62f+.75f*tongue.w+.22f*sin(now*(9.f+7.f*tongue.x)+tongue.y*6.28f);
    tip=normalize(way)*(long_*share*mix(1.f,leap*(.75f+.55f*h.breath),h.lit))+squirrelTurn(m,middle)*(.85f*h.lit*share*min(1.f,.9f*long_/size));
    h.breath*=mix(1.f,.62f+.62f*tongue.w,h.lit);
    h.side=singeSide(way,h.phase);
    h.share=share;
    return h;
}
// Burnt ends are bent and crooked, for the hair swells and shrinks as it chars.
inline void singeKink(SingeHair h,float t,float long_,thread float3& p,thread float3& T) {
    float a=5.4f*t+h.phase;
    p+=h.side*(long_*h.kink*t*sin(a));
    T=normalize(T+h.side*(h.kink*(sin(a)+5.4f*t*cos(a))));
}
// How much of this step is burnt, and how far it is towards the burnt end.
inline float singeBurnt(SingeHair h,float t) {float low=mix(-.20f,1.f,h.fresh);return smoothstep(low,low+.14f,t);}
inline float3 singeBase(SingeHair h,float3 base,float t,float own) {
    float burnt=singeBurnt(h,t);
    if(burnt<=0.f)return base;
    float end=saturate((t-h.fresh)/max(.05f,1.f-h.fresh));
    float3 c=mix(singeChar*(.6f+1.4f*own),singeAsh*(.6f+.6f*own),h.ash*smoothstep(.30f,1.f,end));
    return mix(base,c,burnt);
}
// Dark at the root and brightest at the very end. `edge` is 1 at the outline.
inline float3 singeGlow(SingeHair h,float t,float edge,float own) {
    float3 c=0;
    if(h.lit>0.f) {
        float v=(.30f+.90f*t*t)*mix(.42f,1.16f,h.breath)*mix(.60f,1.22f,edge)+.22f*(own-.5f)*t;
        c+=singeColour(v)*h.lit;
    }
    if(h.front>0.f)c+=float3(1.f,.27f,.030f)*(h.front*(.06f+.80f*t*t));
    if(h.ember>0.f) {
        float d=(t-h.spot)/.20f;
        c+=singeColour(.74f)*(h.ember*exp(-d*d)*(.25f+1.f*h.breath));
        c+=singeColour((.10f+.42f*t)*h.breath*h.ember);
    }
    return c;
}

// MARK: Skin

// At a corner of the skin: how sooty, how it glows, its embers, and how bare the place is.
inline float4 singeSkinAt(SingePlace at,Singe fire) {
    float caught=singeCaught(fire,at.caught), from=.015f+.45f*at.late;
    return float4(max(1.f-smoothstep(from,from+.26f,fire.back),caught),caught*fire.heat,fire.embers*(1.f-fire.heat)*(fire.heat>0.f ? caught : 1.f),at.patchy);
}
// Skin with stubble on it: `t`, `own` and `tone` are those of the picture of hair. It turns and heals hair by hair.
inline float3 singeHide(float3 base,float4 s,float3 rest,float t,float own,float tone) {
    float done=smoothstep(own-.15f,own+.15f,s.x*1.30f-.15f);
    if(done<=0.f)return base;
    float grain=squirrelNoise(rest*1900.f), smear=squirrelNoise(rest*340.f)*.32f+squirrelNoise(rest*900.f+3.f)*.40f+grain*.28f;
    float3 skin=singeSkin*(.55f+.6f*grain)*mix(.30f,1.f,smoothstep(.30f,.72f,smear));
    // A hair of the picture is there or not, so that the edge of a bare place is made of hairs.
    float bare=smoothstep(.62f,.30f,own+.5f*(smear-.5f)+.35f-.62f*s.w)*(1.f-.85f*s.y);
    float3 c=mix(singeChar*(.7f+1.1f*own),skin,bare*smoothstep(.95f,.45f,tone*.9f));
    return mix(base,c*(1.f-.50f*s.y),done);
}
// Charcoal that one blows on: the glow sits in the creases.
inline float3 singeCoal(float4 s,float breath,float3 rest,float t,float tone) {
    if(max(s.y,s.z)<=0.f)return float3(0);
    float a=squirrelNoise(rest*float3(640.f,430.f,640.f)), b=squirrelNoise(rest*1500.f+7.f);
    float crease=smoothstep(.72f,.97f,(1.f-abs(2.f*a-1.f))*.75f+(1.f-abs(2.f*b-1.f))*.25f);
    // Broken up, and lost under what stubble there is.
    crease*=smoothstep(.30f,.80f,breath)*mix(.35f,1.f,1.f-tone);
    float3 c=singeColour((.17f+.28f*crease+.74f*t*t*tone)*mix(.40f,1.20f,breath))*s.y;
    return c+singeColour((.22f+.30f*crease)*breath)*s.z;
}
// Eyes, nose and claws, `c` as the camera would take it. The fire stands before the eye and shines in it.
inline float3 singeBare(float3 c,float kind,float4 s,float3 R,float facing,constant Frame& f) {
    float now=f.eyeTime.w;
    if(kind<22.5f) {
        if(s.y<=0.f)return c;
        float tongue=squirrelNoise(float3(R.x*6.f,R.y*3.2f-now*4.2f,R.z*6.f))*.65f+squirrelNoise(float3(R.x*14.f,R.y*7.f-now*7.f,R.z*14.f))*.35f;
        float high=smoothstep(.36f,.70f,tongue+.22f*(.25f-R.y));
        return c+singeLight(singeColour(.34f+.66f*high)*(s.y*(.30f+.70f*high)*mix(1.f,.55f,facing)),f);
    }
    c*=1.f-.55f*s.x;
    return c+singeLight(singeColour(.45f)*(.22f*s.y),f);
}
