// The rim of a trunk. Where the bark turns away from the eye, the pixels of Bark.h can no longer feign its relief, and
// the rough mesh of the trunk would draw a line as if cut with a knife. There a strip of fine mesh takes over that
// has the plates and cracks in truth, out of the same pictures that the pixels read.
//
// Every corner of the strip has its own fixed place on the bark. Only its depth grows from nothing as the bark turns
// to the rim. The rough mesh sinks under it by the same share, so both are one surface where the strip begins.
// Rim.swift says which rows are drawn, and how finely.
#pragma once
#include "Bark.h"
#include "FarWood.h"
#include "Snow.h"

// Metres that the rough mesh gives way at the rim. Nothing in the strip lies deeper.
constant float rimRoom=.032f;
// How much deeper than in the pixels a crack is cut here. They hold theirs back, for they cannot hide one plate
// behind the next.
constant float rimDeep=2.2f;
// Up to so many metres from the eye the finest rows go, and twice as far with each step. Rim.swift has both.
constant float rimNear=.45f, rimLast=6.f;
constant uint rimRows=16;

// How free a corner is to move: 0 at the foot of a limb and at a torn top, 1 on open bark. The numbers lie
// behind the corners, of which there are `at.part.w`.
inline float rimFree(device const TrunkPoint* v,uint i,constant Place& at) {
    uint n=at.part.w;
    return n==0 ? 0.f : float(((device const uchar*)(v+n))[i])/255.f;
}
// The eye as the straight tree has it at a height of its own. Y is how far up the trunk it is from there.
inline float3 rimEye(float y,constant Frame& f,constant Place& at) {
    float high=y+at.origin.y;
    if(at.grow.x==0)return f.eyeTime.xyz-float3(at.origin.x,high,at.origin.z);
    uint k=at.grow.x-1;
    float4 l=trunkLine(k,high,f);
    return upright(l.zw,f.eyeTime.xyz-float3(f.stem[k].x+l.x,high,f.stem[k].z+l.y));
}
// 1 at the rim and behind it, 0 where the bark is seen squarely enough for the relief of the pixels, which comes in
// as this goes. Only the way round the trunk counts: up the trunk all bark is seen at a low angle.
// On the start screen, where the trunk stands beside the animal at rest, the rim is `wide`. It costs more there.
inline float rimShare(float2 out,float r,float3 eye,float wide) {
    float2 to=eye.xz-out*r;
    float turned=(dot(out,eye.xz)-r)/max(.02f,length(to));
    return (1.f-smoothstep(mix(.08f,.14f,wide),mix(.32f,.44f,wide),turned))*(1.f-smoothstep(.75f*rimLast,.95f*rimLast,length(eye)));
}
// The rough mesh makes room. `p` is on the straight tree, measured from its foot.
inline float3 rimSunk(float3 p,uint i,constant Frame& f,constant Place& at,device const TrunkPoint* v) {
    float room=rimFree(v,i,at);
    if(room<=0.f)return p;
    float r=length(p.xz);
    float2 out=p.xz/max(r,1e-4f);
    p.xz-=out*(rimRoom*room*rimShare(out,r,rimEye(p.y,f,at),f.look.w));
    return p;
}

// What stands where on the bark. The sums for places and kinds are those of patchAt, oakLie and pineTrunk in Bark.h
// without what only a pixel can know. Change both together.
struct Relief {
    // Slopes round and down the trunk, then height.
    float2 slope;
    float high, depth;
};
struct RimBark { texture2d<float> form; texture2d_array<float> rinds; texture2d<float> pine, paper, birch; };
inline Patch rimPatch(float x,float y) {
    float slow=sin(1.3f*y);
    float f=3.2f+.62f*sin(x+1.9f*y+.8f*slow)+.42f*sin(2.f*x-3.1f*y+1.7f)+.3f*sin(3.f*x+4.7f*y+slow)+.035f*sin(9.f*x+31.f*y);
    float i=round(f), next=f<i ? i-1.f : i+1.f;
    float2 stride=float2(.3719f,.6180f);
    return {fract(i*stride),fract(next*stride),.5f*saturate(1.f-(.5f-abs(f-i))/.09f),0,0};
}
inline float4 rimForm(RimBark b,int kind,float2 at,float seen) {
    if(kind>0)return b.rinds.sample(soft,at,uint(kind-1),level(max(0.f,seen-formLess)));
    return b.form.sample(soft,at,level(seen));
}
inline float4 rimMet(float4 a,float4 b,float share) {return mix(a,b,winner(share,a.z,b.z));}
// `seen` is the level of a picture of 4096 points that suits the spacing of the corners.
inline Relief rimOak(RimBark b,float turn,float y,float4 habit,float seen) {
    const int kind=int(habit.y*.125f);
    float rest=habit.y-8.f*float(kind), tiles=floor(rest), own=2.f*fract(rest), wave=6.2831853f*own;
    float x=turn*6.2831853f, tall=tiles/(2.f*tileWidth);
    float lean=habit.x/1.885f, bent=.0105f*sin(.83f*y+wave)+.0050f*sin(2.1f*y+2.f*wave);
    float fall=exp(-max(y,-3.f)/13.f), s0=sin(1.31f*y+wave);
    float run=.74f*y-5.72f*fall+.075f*s0;
    float2 q=float2((turn+lean*y+bent)*tiles,-run*tall);
    Patch pick=rimPatch(x,y+37.f*own);
    float stray=.55f*sin(x+.19f*y+wave)+.40f*sin(2.f*x-.61f*y+2.f*wave)+.28f*sin(5.f*x+2.3f*y+2.f*s0)+.12f*sin(12.f*x-5.3f*y+2.f*s0);
    float up=smoothstep(12.f,150.f,y+30.f*own), d=mix(-1.45f,.05f,up)+stray;
    if(kind>0 || own>0.f)become(pick,d,.05f,kind,young);
    float4 g=rimForm(b,pick.kind,pick.from+q,seen);
    if(pick.share>0.f)g=rimMet(g,rimForm(b,pick.otherKind,pick.other+q,seen),pick.share);
    float z0=.5f+.5f*sin(x+.71f*y+wave), z1=.5f+.5f*sin(2.f*x-1.13f*y+2.f*wave+1.1f*s0);
    float z2=.5f+.5f*sin(x-.37f*y+3.f*wave+3.f*z0), z3=.5f+.5f*sin(3.f*x+1.9f*y+wave+1.3f*s0);
    float foot=1.f-smoothstep(-.2f,4.5f,y), high=smoothstep(3.f,30.f,y);
    float worn=smoothstep(.86f,.99f,z1*(.55f+.45f*z2)+.12f*z3);
    float deep=(1.f+.32f*foot-.10f*high)*(.90f+.28f*z2)*(1.f-.38f*worn);
    return {g.xy*2.f-1.f,g.z,furrowDepth*deep*2.f/tiles};
}
inline Relief rimPine(RimBark b,float turn,float y,float4 habit,float seen) {
    float x=turn*6.2831853f, start=habit.w, up=(y-start)/(.34f*start), tall=habit.y/(2.f*tileWidth);
    float stray=.55f*sin(x+.21f*y)+.45f*sin(2.f*x-.83f*y+1.f)+.35f*sin(5.f*x+2.9f*y+2.f*sin(1.7f*y))+.22f*sin(11.f*x-6.1f*y+1.5f*sin(3.f*x+4.f*y));
    float turned=up+.62f*stray;
    float2 q=float2((turn+habit.x/1.885f*y)*habit.y,-y*tall);
    Patch pick=rimPatch(x,y);
    float4 g=b.pine.sample(soft,pick.from+q,level(seen));
    if(pick.share>0.f)g=rimMet(g,b.pine.sample(soft,pick.other+q,level(seen)),pick.share);
    float share=turned<.45f ? smoothstep(-.10f,.10f,turned+.9f*(.62f-g.z)) : 1.f;
    Relief r{g.xy*2.f-1.f,g.z,.017f};
    if(share<=0.f)return r;
    // The paper lies as deep as the furrows did, so where plates are left they stand up from it. Its own sheets lift.
    float2 more=float2(3.f,2.f);
    float4 p=b.paper.sample(soft,q*more+fract(pick.from*2.f+.31f),level(max(0.f,seen-.4f)));
    float ground=mix(gripLevel,.30f,1.f-smoothstep(-.4f,.9f,turned));
    Relief o{(p.xy*2.f-1.f),ground+(p.z-.6f)*.42f,.017f};
    return {mix(r.slope,o.slope,share),mix(r.high,o.high,share),.017f};
}
// Birch, cherry and beech have a skin. It is rugged only at the foot, and at a birch where `black` says so.
inline Relief rimSmooth(RimBark b,float turn,float y,float4 habit,float black,bool birch,float seen) {
    float x=turn*6.2831853f, tall=1.f/tileWidth;
    float2 q=float2((turn+habit.x/1.885f*y)*2.f,-y*tall);
    Patch pick=rimPatch(x,birch ? y : y+31.f*habit.w);
    float4 g=b.birch.sample(soft,pick.from+q,level(max(0.f,seen-1.f)));
    float wave=.5f*sin(x+.43f*y+9.f*habit.w)+.5f*sin(2.f*x-.29f*y);
    float rugged=birch ? smoothstep(.10f,.55f,black) : 1.f-smoothstep(-.5f,3.6f+1.1f*wave+.6f*sin(3.f*x+1.3f*y),y);
    Relief r{g.xy*2.f-1.f,gripLevel+(g.z-.6f)*.30f,.010f};
    if(rugged<=.01f)return r;
    float4 o=b.form.sample(soft,pick.from+q,level(seen));
    return {mix(r.slope,o.xy*2.f-1.f,rugged),mix(r.high,o.z,rugged),mix(.010f,birch ? .016f : .011f,rugged)};
}

// A place on the triangles of the rough mesh, by its row and column.
struct RimPlace { Vertex o; half4 light; float room; };
constant uint rimColumns=144;
inline RimPlace rimPlace(float row,float col,device const TrunkPoint* v,device const float4* weights,constant Place& at) {
    constexpr uint stride=rimColumns+1;
    uint j=uint(row), k=min(uint(col),rimColumns-1u), base=j*stride+k;
    float a=col-float(k), b=row-float(j);
    uint4 corner=uint4(base,base+1,base+stride,base+stride+1);
    float4 w=a+b<1.f ? float4(1.f-a-b,a,b,0.f) : float4(0.f,1.f-b,1.f-a,a+b-1.f);
    RimPlace r{Vertex{float4(0),float4(0),float4(0)},0.h,0.f};
    for(uint q=0;q<4;q++) {
        if(w[q]<=0.f)continue;
        Vertex one=unpacked(v[corner[q]]);
        r.o.p+=one.p*w[q];r.o.n+=one.n*w[q];r.o.uv+=one.uv*w[q];
        r.light+=openLight(((device const uint*)weights)[4+corner[q]])*half(w[q]);
        r.room+=rimFree(v,corner[q],at)*w[q];
    }
    return r;
}
// How far the plates and cracks carry that place from the rough mesh. `gone` is how far off the eye is.
inline float4 rimRise(RimPlace r,float gone,RimBark bark,constant Place& at,constant Frame& f) {
    float3 p=r.o.p.xyz;
    float2 out=normalize(p.xz);
    float seen=max(2.3f,2.9f+log2(clamp(gone,.3f,rimLast)/rimNear)), swell=r.o.p.w*4.f, turn=r.o.uv.x;
    uint kind=at.part.y>>4;
    Relief s=kind==0u ? rimOak(bark,turn,p.y,at.spin,seen) : kind==1u ? rimPine(bark,turn,p.y,at.spin,seen)
        : rimSmooth(bark,turn,p.y,at.spin,swell,kind==2u,seen);
    float calm=1.f;
    if(kind==0u) {
        // Burrs, hollows and the bare strip of a scar have shapes of their own.
        s.depth*=1.f-.8f*smoothstep(.05f,.4f,swell);
        float bare=length(r.o.uv.zw);
        if(bare>.001f) {
            float2 way=r.o.uv.zw/bare;
            if(dot(p.xz,way)>0.f)calm=smoothstep(bare+.006f,bare+.045f,abs(dot(p.xz,float2(way.y,-way.x))));
            s.depth*=calm;
        }
    }
    // Whole groups of plates stand further out than others.
    float x=turn*6.2831853f, wild=.6f*wander(p.y*5.3f+.9f*sin(2.f*x+.7f*p.y),3.f)+.4f*wander(p.y*13.7f+1.7f*sin(3.f*x-1.1f*p.y),7.f);
    // Bark comes off in scales. Each one of them stands off by an amount of its own, most at its lower end, and ends
    // there in a step. That is what makes an edge against the light a torn one and not a wave.
    float rough=kind<2u ? 1.f : kind==2u ? .20f+.8f*smoothstep(.10f,.55f,swell) : .15f, step=0.f;
    // The wood of a scar is smooth, and so are its lips.
    rough*=calm;
    wild*=calm;
    for(uint k=0;k<2;k++) {
        float tall=k==0 ? 15.f : 43.f, wide=k==0 ? 19.f : 53.f;
        float line=turn*wide+.35f*sin(p.y*(k==0 ? 4.1f : 11.f)+float(k)), column=floor(line), lot=fract(sin(fmod(column+wide,wide)*127.1f+float(k)*31.7f)*43758.5453f);
        float up=p.y*tall*(.8f+.4f*lot)+lot*17.f+.55f*sin(line*6.2831853f)+.22f*sin(turn*171.f+p.y*61.f), cell=floor(up), own=fract(sin(dot(float2(fmod(column+wide,wide),cell),float2(127.1f,311.7f)))*43758.5453f);
        float side=smoothstep(0.f,.24f,min(line-column,column+1.f-line));
        float low=up-cell, end=smoothstep(0.f,.10f,low)*(1.f-.7f*low);
        step+=(k==0 ? .0072f : .0066f)*((own*own*1.5f+.15f)*end-.30f)*side;
    }
    // Crumbs, for the last hand's width.
    float crumb=(bark.form.sample(soft,float2(turn*2.f,-p.y/tileWidth)*3.7f+.23f,level(max(1.8f,seen+1.2f))).z-.6f)*.0085f*(1.f-smoothstep(1.f,2.5f,gone));
    float deep=s.depth*rimDeep, rise=clamp((s.high-gripLevel)*deep+(kind<2u ? .0045f : .0022f)*wild+rough*(step+crumb),-rimRoom+.004f,rimRoom);
    // Where a hand lies nothing may rise through it. There the bark is as high as the hand has found it.
    for(uint k=0;k<2;k++) {
        float3 d=p+at.origin.xyz-float3(sin(f.paw[k].x)*f.paw[k].z,f.paw[k].y,cos(f.paw[k].x)*f.paw[k].z);
        rise=min(rise,.0015f+.045f*smoothstep(.028f,.065f,length(d)));
    }
    // What stands high leans out over the crack beside it.
    float over=max(0.f,s.high-.45f)*deep*1.1f;
    // On a steep step the picture of the bark would be drawn out into streaks. It runs on over it, by so many rounds.
    // Of the furrows only a part, or their dark ground would leave its place.
    float free=(s.high-gripLevel)*deep, on=(rise-.4f*clamp(free,-rimRoom+.004f,rimRoom))*.85f/1.885f;
    return float4(float3(out.x,0,out.y)*rise+(float3(out.y,0,-out.x)*s.slope.x-float3(0,1,0)*s.slope.y)*over,on);
}
// How small a row looks from there, as metres away from which one would see it square. Up a trunk the rows close up into
// slivers, and there coarser ones do. Rim.swift has the same sum.
inline float rimSmall(float3 eye) {return dot(eye,eye)/max(.3f,length(eye.xz));}
// The column at which the strip begins at a height: well in front of the rim. It goes on well behind it. In front it
// is as narrow as can be, for its small triangles cost twice as much a pixel as the rough ones. The sum is for
// the thickest trunk. On a thicker one the rough mesh would sink before the strip begins, and leave a gap.
inline float rimStart(float3 eye,float hand,float wide) {
    float far=max(.305f,length(eye.xz));
    float turned=atan2(eye.x,eye.z)+hand*(mix(1.2239f,1.0472f,wide)-asin(min(1.f,.345f*mix(.9403f,.8660f,wide)/far)));
    return (turned/6.2831853f+.5f)*float(rimColumns);
}
inline float rimRound(float col) {return col-float(rimColumns)*floor(col/float(rimColumns));}
#define RIM_BARK texture2d<float> form [[texture(14)]],texture2d<float> pine [[texture(23)]],texture2d<float> paper [[texture(25)]], \
    texture2d<float> birch [[texture(27)]],texture2d_array<float> rinds [[texture(HIGH(39))]]

// One corner of the strip. `at.part.z` is the step of fineness and in its fifth bit the side, `at.grow.z` the first
// row of the mesh, `at.grow.w` the lowest row and from the seventeenth bit on the highest. `at.dress.x` is the height
// of row 0.
vertex Raster rimVertex(device const TrunkPoint* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                        device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],RIM_BARK,
                        uint id [[vertex_id]],uint n [[instance_id]]) {
    const uint fine=at.part.z&15u;
    const float hand=at.part.z&16u ? 1.f : -1.f;
    // Steps across, two to a column of the mesh for the finest strip and one for all others. More of them are slivers
    // at the rim, and with four samples to a pixel those cost more than all the rest.
    const uint thin=uint(max(0,1-int(fine))), across=16u<<thin;
    uint r=id/(across+1u), c=id%(across+1u);
    const float band=float(1u<<fine), step=band/float(rimRows);
    float row0=float(at.grow.z)+float(n)*band, lowest=float(at.grow.w&65535u), highest=float(at.grow.w>>16);
    float start=rimStart(rimEye((row0+.5f*band)/f.grid.w+at.dress.x,f,at),hand,f.look.w);
    start=hand>0.f ? floor(start) : ceil(start);
    // As the eye goes away every second corner slides into its neighbour, until only those of the next strip are left.
    float whole=clamp(row0+float(r)*step,lowest,highest);
    float3 eye=rimEye(whole/f.grid.w+at.dress.x,f,at);
    float gone=length(eye), small=rimSmall(eye);
    float end=fine>=6u ? 1e9f : rimNear*float(1u<<fine), slid=smoothstep(.62f*end,.93f*end,small);
    float row=clamp(row0+(float(r)-(r&1u ? slid : 0.f))*step,lowest,highest-.001f);
    float along=float(c)-(thin>0u && (c&1u) ? slid : 0.f);
    RimPlace there=rimPlace(row,rimRound(start+hand*along/float(1u<<thin)),v,weights,at);
    float3 p=there.o.p.xyz;
    float radius=length(p.xz), share=rimShare(p.xz/max(radius,1e-4f),radius,rimEye(p.y,f,at),f.look.w)*there.room;
    if(share>0.f) {
        float4 rise=rimRise(there,gone,RimBark{form,rinds,pine,paper,birch},at,f);
        if(seasonSnow(f)>0.f)rise=driftOver(rise,p,at.grow.x,at.origin.xyz,f);
        rise*=share;
        p+=rise.xyz;
        // Steps that face the eye rise towards the rim, on either side of the trunk.
        there.o.uv.x+=hand*rise.w;
    }
    float3 own=p+at.origin.xyz, N=normalize(there.o.n.xyz);
    float2 lean;
    float3 on=grown(own,at.grow.x,f,lean);
    Raster t=seenAt(on,leant(lean,N),Vertex{float4(own,there.o.p.w),float4(N,there.o.n.w),there.o.uv},f);
    t.local=own;
    t.lean=half2(lean);
    t.light=there.light;
    t.air=half4(airAt(t.world,f));
    t.broad=half(crownBroad(inCrown(t.local,at),f,sky));
    // The slow waves of the bark, which sceneVertex hands on as well.
    t.slow=at.part.y>>4==0 ? half4(oakWaves(t.uv.x,t.local.y-at.origin.y,oakOwn(at.spin))) : half4(0);
    return t;
}

// MARK: The rim of a limb

// A limb has a ring every hand's length. Over those near by lies a skin whose plates stand up from it towards the rim.
// `at.grow.z` is the first corner of the ring where it begins and `at.grow.w` how many sides a ring has. `at.part.z` is
// where the light of the corners begins, `at.part.w` 0 for the finer skin and 1 for the other.
constant float limbNear=.9f, limbLast=2.6f;
constant uint limbSides=64;
vertex Raster rimLimbVertex(device const Vertex* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                            device const float4* weights [[buffer(4)]],texture2d<float> sky [[texture(3)]],RIM_BARK,
                            uint id [[vertex_id]],uint n [[instance_id]]) {
    const uint sides=at.grow.w, first=at.grow.z+n*(sides+1u), rows=at.part.w ? 8u : 16u;
    uint r=id/(limbSides+1u), c=id%(limbSides+1u);
    float turn=float(c)/float(limbSides)*float(sides);
    uint k=min(uint(turn),sides-1u);
    float a=turn-float(k), b=float(r)/float(rows);
    uint4 corner=first+uint4(k,k+1u,k+sides+1u,k+sides+2u);
    float3 place[4];
    Vertex one[4];
    for(uint q=0;q<4;q++) {
        one[q]=v[corner[q]];
        place[q]=one[q].p.xyz+bendOak(weights[corner[q]],f.breeze)+at.origin.xyz;
    }
    // Every second row slides into its neighbour before the coarser skin takes over.
    float3 mean=mix(mix(place[0],place[1],a),mix(place[2],place[3],a),b);
    float gone=length(f.eyeTime.xyz-mean);
    if(at.part.w==0 && (r&1u))b-=smoothstep(.62f*limbNear,.93f*limbNear,gone)/float(rows);
    float4 w=a+b<1.f ? float4(1.f-a-b,a,b,0.f) : float4(0.f,1.f-b,1.f-a,a+b-1.f);
    float3 p=0.f;
    Vertex o{float4(0),float4(0),float4(0)};
    half4 light=0.h;
    for(uint q=0;q<4;q++) {
        p+=place[q]*w[q];
        o.p+=one[q].p*w[q];o.n+=one[q].n*w[q];o.uv+=one[q].uv*w[q];
        light+=openLight(((device const uint*)weights)[at.part.z+corner[q]])*half(w[q]);
    }
    float3 N=normalize(o.n.xyz);
    float2 lean;
    float3 on=grown(p,at.grow.x,f,lean);
    float3 V=normalize(f.eyeTime.xyz-on);
    // The foot of a limb is laid on the trunk to the millimetre and stays as it is.
    float foot=fract(o.p.w)*4.f, thick=clamp(o.uv.z,.002f,.3f);
    float share=(1.f-smoothstep(.06f,.46f,dot(leant(lean,N),V)))*(1.f-smoothstep(.65f*limbLast,.95f*limbLast,gone))*(1.f-smoothstep(0.f,.05f,foot))*smoothstep(.020f,.045f,thick);
    if(share>0.f) {
        // The places of plates are those of barkSurface for a limb.
        constexpr float turns=18.f/tileWidth;
        float2 q=float2(o.uv.x,o.uv.y*turns), x=q*6.2831853f;
        uint sort=at.part.y>>4;
        float old=smoothstep(.012f,.12f,thick), size=6.2831853f*thick/tileWidth, seen=max(3.2f,log2(max(6.2831853f*thick/64.f,.1f/float(rows))/(tileWidth*size)*4096.f)-.4f);
        float4 g;
        float ground=.40f, deep=furrowDepth;
        if(sort==0u) {
            Patch pick=Patch{float2(0),float2(0),0.f,0,0};
            if(at.spin.y>3.5f || fract(at.spin.y)>0.f)
                become(pick,.060f-thick+.012f*sin(x.x+1.7f*x.y)+.009f*sin(3.f*x.x-4.1f*x.y+sin(x.y)),.003f,int(at.spin.y*.125f),young);
            g=rimForm(RimBark{form,rinds,pine,paper,birch},pick.kind,q,seen);
        } else if(sort==1u) {g=paper.sample(soft,q*float2(3.f,2.f),level(max(0.f,seen-.4f)));deep=.008f;}
        else {g=birch.sample(soft,q,level(max(0.f,seen-1.f)));deep=.006f;}
        float rise=max(0.f,g.z-ground)*deep*size*(.35f+.65f*old)*1.9f;
        // It is never quite round either.
        rise+=.035f*thick*(.5f+.5f*wander(o.uv.y*230.f+1.3f*sin(x.x),5.f+floor(o.uv.w)));
        p+=N*(share*rise);
        on=grown(p,at.grow.x,f,lean);
    }
    Raster t=seenAt(on,leant(lean,N),Vertex{float4(p,o.p.w),float4(N,o.n.w),o.uv},f);
    t.local=p;
    t.lean=half2(lean);
    t.light=light;
    t.air=half4(airAt(t.world,f));
    t.broad=half(crownBroad(inCrown(t.local,at),f,sky));
    t.slow=0;
    return t;
}

// MARK: The rim of the trees round about

// Their trunks have fourteen sides and a joint every half metre. A narrow band along each side of such a trunk, as seen
// from here, has rows a finger apart and carries the plates out of the smooth line. One instance is one of three strips
// on one of the two sides. `at.part.w` is how many rows there are to its storey of eight metres.
vertex FarCorner ringRimVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],texture2d<float> noise [[texture(9)]],RIM_BARK,
                               uint id [[vertex_id]],uint n [[instance_id]]) {
    constexpr float3 aside[4]={float3(-.42f,-.008f,0),float3(-.16f,.0f,.55f),float3(-.02f,.0f,1.f),float3(.20f,-.012f,.6f)};
    const float hand=n&1 ? 1.f : -1.f;
    const float3 lies=aside[n/2u+(id&1u)];
    float y=float(id>>1)*8.f/float(at.part.w), floor=f.eyeTime.y-f.floor.x;
    float3 middle=farBend(at.spin.z+y,at.part.x)+at.origin.xyz;
    float2 to=f.eyeTime.xz-middle.xz;
    float far=max(length(to),.01f);
    // Where the smooth trunk ends for the eye, found once more with its true girth there.
    float girth=at.spin.w, turned=atan2(to.x,to.y), angle=turned;
    for(uint k=0;k<2;k++) {
        angle=turned+hand*acos(min(1.f,girth/far));
        girth=length(farTrunk(angle,y,floor,f,at).xz);
    }
    angle+=hand*lies.x;
    float3 p=farTrunk(angle,y,floor,f,at);
    // The same round chart as the pixels have. Sixteen metres hold a whole number of tiles.
    float high=at.spin.z+y, turn=angle/6.2831853f, wide=max(1.f,round(at.spin.w*3.6f));
    uint kind=at.part.y>>4&15u;
    float2 q=float2(turn*2.f+float(at.part.x)*.37f,-high*17.f/16.f);
    float seen=8000.f/float(at.part.w)>45.f ? 7.6f : 6.9f, rise;
    float foot=exp(-.5f*max(0.f,p.y+middle.y-floor));
    if(kind==0u)rise=.034f*form.sample(soft,q,level(seen)).z;
    else if(kind==1u)rise=mix(.012f,.030f,foot)*pine.sample(soft,q,level(seen)).z;
    else rise=.005f*birch.sample(soft,q,level(seen-1.f)).z+.024f*foot*form.sample(soft,q,level(seen)).z;
    // Groups of plates, and swellings as long as an arm.
    rise+=(kind==0u ? .016f : .011f)*(.5f+.5f*wander(high*4.7f+1.7f*sin(angle+high),float(at.part.x)))+(kind==0u ? .010f : .007f)*(.5f+.5f*wander(high*13.f+2.f*sin(2.f*angle),float(at.part.x)+31.f));
    float near=(1.f-smoothstep(10.f,13.5f,at.tone.w))*saturate(length(p.xz)*8.f);
    float3 N=float3(sin(angle),0,cos(angle));
    p+=N*(near*(rise*lies.z+lies.y));
    FarCorner corner;
    thread FarRaster& o=corner.at;
    o.world=p+middle;
    o.normal=N;
    o.uv=float2(turn*wide,-high/16.f)+float2(float(at.part.x)*.37f,0);
    o.above=at.tone.y-y;
    o.height=high;
    o.thick=1.f;
    FarLight l=farLight(float3(o.world.x+f.skyShift.x,high,o.world.z+f.skyShift.z),o.above,0.f,f,noise);
    o.sun=half3(l.sun);
    o.sky=half3(l.sky*.66f);
    o.air=half4(ringAir(o.world,f));
    o.clip=farClip(o.world,f);
    corner.over=o.world.y-floor;
    return corner;
}

// MARK: What stands off the bark

// Flakes that come loose, leaves of lichen, tufts of moss and now and then the stub of a dead shoot. Each has its place
// in a cell of the bark. On the face of the trunk it lies flat and is only a mark in the pixels of Bark.h. It rises as
// the bark turns to the rim, where alone it is seen for what it is.
constant uint growthSteps=6, growthAcross=10;
constant int looseFlake=0, lichenLeaf=1, mossTuft=2, deadShoot=3;
struct RimGrowth {
    float4 clip [[position]];
    float3 world;
    half3 normal;
    // Along it from 0 to 1, and across it from -1 to 1.
    half2 uv;
    half own, open, grey;
    half4 air;
    int sort [[flat]];
};
vertex RimGrowth rimGrowthVertex(device const TrunkPoint* v [[buffer(0)]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                 device const float4* weights [[buffer(4)]],RIM_BARK,uint id [[vertex_id]],uint n [[instance_id]]) {
    RimGrowth o={};
    o.clip=float4(0,0,-1,1);
    const float hand=at.part.z&16u ? 1.f : -1.f;
    const uint line=at.grow.z+n/growthAcross, kind=at.part.y>>4;
    float3 eye=rimEye((float(line)+.5f)/f.grid.w+at.dress.x,f,at);
    // Cells two columns wide that stay where they are on the bark.
    int cell=int(floor(rimStart(eye,hand,f.look.w)*.5f))+int(hand)*int(n%growthAcross);
    uint place=uint((cell%72+72)%72);
    // One lot for the whole cell, so that nothing about it changes while the eye goes by.
    float4 a=chance(line*72u+place,401u+uint(at.spin.y*64.f)), b=chance(line*72u+place,977u);
    float y=(float(line)+a.y)/f.grid.w+at.dress.x;
    float turn=(float(place)*2.f+2.f*a.z)/float(rimColumns), x=(turn-.5f)*6.2831853f;
    // Moss keeps to the damp side and lichens to the light one. They come in crowds.
    float side=mossSide(float2(sin(x),cos(x))), crowd=.5f+.5f*wander(y*2.3f+3.f*sin(2.f*x),11.f+floor(turn*6.f));
    float moss=kind==1u ? .10f*(1.f-smoothstep(2.f,14.f,y)) : saturate(.10f+3.6f*side)*(kind==0u ? .9f : .35f);
    float loose=kind==0u ? .16f : kind==1u ? .26f : kind==2u ? .08f : 0.f, leafy=(kind==1u ? .05f : kind==0u ? .26f : .06f)*saturate(1.f-3.f*side);
    moss*=smoothstep(.45f,.70f,crowd);leafy*=smoothstep(.60f,.35f,crowd)*1.6f;
    float lot=a.x;
    int sort;
    if(lot<loose)sort=looseFlake;
    else if((lot-=loose)<moss)sort=mossTuft;
    else if((lot-=moss)<leafy)sort=lichenLeaf;
    else return o;
    // On the start screen the gap under the animal is in full view, and a pale leaf in it is a white speck.
    if(f.look.w>0.f && sort!=mossTuft)return o;
    float row=(float(line)+a.y);
    if(row>=float(at.grow.w>>16)-10.f)return o;
    RimPlace there=rimPlace(row,rimRound(turn*float(rimColumns)),v,weights,at);
    float3 p=there.o.p.xyz;
    float2 out=normalize(p.xz);
    eye=rimEye(p.y,f,at);
    float gone=length(eye), share=rimShare(out,length(p.xz),eye,f.look.w)*there.room;
    // From here on it is smaller than five pixels, and before that it has sunk back into the bark.
    float size=(sort==deadShoot ? .018f+.030f*b.x*b.x : sort==mossTuft ? .005f+.007f*b.x : sort==lichenLeaf ? .0035f+.0055f*b.x : kind==1u ? .006f+.012f*b.x*b.x : .006f+.010f*b.x*b.x);
    float last=clamp(size*110.f,.9f,2.6f), up=share*(1.f-smoothstep(.55f*last,last,gone));
    if(up<=.02f || loadAt(p+at.origin.xyz,f)>.3f)return o;
    p+=share*rimRise(there,gone,RimBark{form,rinds,pine,paper,birch},at,f).xyz;
    float3 R=float3(out.x,0,out.y), T=float3(out.y,0,-out.x), U=float3(0,1,0);
    // Which way it points along the bark, and how it rises and rolls.
    float swing=6.2831853f*b.y;
    if(sort==looseFlake)swing=(b.y<.7f ? -1.5708f : 1.5708f)+1.4f*(b.z-.5f);
    if(sort==mossTuft)swing=1.5708f+2.2f*(b.y-.5f);
    float3 way=T*cos(swing)+U*sin(swing), flat=cross(R,way);
    float lift=sort==deadShoot ? 1.15f : sort==mossTuft ? 1.0f : sort==lichenLeaf ? .55f+.5f*b.w : .16f+.36f*b.w;
    float roll=sort==deadShoot ? 1.6f*(b.z-.5f) : sort==mossTuft ? .5f*(b.z-.5f) : (b.z-.35f)*1.5f;
    // The thin ones stir in the air.
    if(sort!=deadShoot)lift+=(sort==mossTuft ? .07f : .045f)*sin(f.breeze.x*(2.7f+3.f*b.z)+40.f*b.w)*(.25f+gustAt(f.breeze.x/1.13f,p+at.origin.xyz));
    float s=float(id>>1)/float(growthSteps-1), hold=id&1 ? 1.f : -1.f, angle=lift+roll*s;
    // The sum of its bent length up to here, in the middle of the way.
    float3 along=way*cos(lift+.5f*roll*s)+R*sin(lift+.5f*roll*s);
    float wide=sort==deadShoot ? .055f*(1.f-.72f*s) : sort==mossTuft ? .62f : (sort==lichenLeaf ? .55f : .42f)*(.55f+.75f*sin(3.14159f*saturate(.12f+.80f*s)));
    p+=(along*(s*size)+flat*(hold*wide*size))*up-R*(.0015f*(1.f-s));
    float3 N=normalize(R*cos(angle)-way*sin(angle)+flat*(.35f*hold));
    float2 lean;
    o.world=grown(p+at.origin.xyz,at.grow.x,f,lean);
    float3 d=o.world-f.eyeTime.xyz;
    o.clip=seen(onView(d,f),dot(d,f.look.xyz),f);
    o.normal=half3(leant(lean,N));
    o.uv=half2(half(s),half(hold));
    o.own=half(b.w);
    // Below its paper a pine has grey flakes.
    o.grey=kind==1u ? half(1.f-smoothstep(-.3f,.9f,(p.y-at.spin.w)/(.34f*at.spin.w))) : 0.h;
    o.open=there.light.x*half(.45f+.55f*s);
    o.air=half4(airAt(o.world,f));
    // The colour goes by the kind of tree.
    o.sort=sort+4*int(kind);
    return o;
}
fragment half4 rimGrowthPixel(RimGrowth i [[stage_in]],constant Frame& f [[buffer(1)]],texture2d<float> sky [[texture(3)]],
                              texture2d<float> detail [[texture(2)]],depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]]) {
    #if defined(CHECK_CULLING)
    if(f.feedback.w>0)return half4(0);
    #endif
    int sort=i.sort&3, kind=i.sort>>2;
    float s=i.uv.x, u=i.uv.y, own=i.own;
    float4 g=detail.sample(soft,float2(u*.012f+own*7.f,s*.030f+own*3.f)*1.f);
    float cover=1.f;
    float3 face, through;
    if(sort==mossTuft) {
        // Single shoots side by side, each with a height of its own.
        float q=(u+1.f)*4.5f, k=floor(q), h=fract(sin(k*12.9898f+own*78.233f)*43758.5453f), t=(q-k-.5f)*2.f+.8f*(h-.5f)*s;
        float edge=(1.f-s/(.45f+.55f*h))*1.15f-abs(t)*(.35f+1.0f*s);
        cover=smoothstep(-fwidth(edge)*.5f,fwidth(edge)*.5f+1e-4f,edge);
        face=mix(float3(.028f,.040f,.012f),float3(.056f,.074f,.020f),s*(.5f+.5f*h));
        through=float3(.060f,.080f,.016f);
    } else if(sort==deadShoot) {
        face=float3(.105f,.090f,.072f)*(.6f+.8f*g.z);
        through=0.f;
    } else {
        // A torn or lobed edge, all the way round but at its root.
        float ragged=.20f*(g.z-.5f)+(sort==lichenLeaf ? .16f*sin(s*17.f+own*30.f+2.f*u) : .10f*sin(s*9.f+own*40.f));
        float edge=min(1.f-abs(u),(1.f-s)*2.2f)-.12f+ragged;
        cover=smoothstep(-fwidth(edge)*.5f,fwidth(edge)*.5f+1e-4f,edge);
        if(sort==lichenLeaf) {
            face=mix(float3(.105f,.118f,.080f),float3(.185f,.196f,.142f),s)*(.6f+.8f*g.z);
            through=float3(.12f,.13f,.060f);
        } else {
            face=(kind==1 ? float3(.300f,.150f,.075f) : kind==2 ? float3(.42f,.36f,.30f) : float3(.135f,.108f,.080f))*(.5f+g.z);
            face=mix(face,float3(.150f,.122f,.098f)*(.5f+g.z),float(i.grey));
            through=kind==1 ? mix(float3(.52f,.20f,.050f),float3(.20f,.115f,.060f),float(i.grey)) : kind==2 ? float3(.50f,.215f,.070f) : float3(.20f,.105f,.040f);
        }
    }
    if(cover<=.02f)discard_fragment();
    float3 p=i.world, V=normalize(f.eyeTime.xyz-p), N=normalize(float3(i.normal)), L=f.light.xyz;
    float3 F=dot(N,V)>0.f ? N : -N;
    float sun=underCrown(homeward(p,f),f,sky,field)*visibility(p+F*.0012f+L*.0025f,f,shadows), NoL=dot(F,L);
    float3 ambient=mix(f.ground.rgb,f.skylight.rgb,saturate(.55f+.5f*F.y));
    float3 strewn=mix(float3(dot(f.sun.xyz,float3(.25f,.62f,.13f))),f.sun.xyz,.62f);
    ambient=ambient*float3(.92f,.95f,.96f)+strewn*float3(.033f,.032f,.022f)*((1.f-.6f*f.weather.x)*(.50f+.68f*saturate(.5f+.5f*NoL)))+lowSun(F,f);
    face*=1.f-.35f*f.weather.y;
    float3 lit=face*(ambient*(.30f+.70f*float(i.open))+sunlit(f)*(sun*max(0.f,NoL)));
    // Thin as it is, it glows with the light behind it.
    lit+=through*(sunlit(f)*(sun*max(0.f,-NoL)*.75f)+ambient*(.16f*float(i.open)));
    lit=moonlit(lit,.45f,f);
    lit+=fireLeaf(p,F,face,through*.6f,f);
    lit=lit*float(i.air.w)+float3(i.air.rgb);
    return half4(half3(finishLight(lit,f.ground.w)),half(cover));
}
#undef RIM_BARK
