// The soft shade that another animal lays on the wood under it. VisitorModel.swift works out its corners;
// the rest is as for the player's own squirrel in Shade.h.
#pragma once
#include "Shade.h"

vertex BodyShade visitorShadeVertex(constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]],
                                    device const float4* corner [[buffer(4)]],uint i [[vertex_id]]) {
    BodyShade o;
    float4 c=corner[i];
    o.dark=c.w;
    o.shown=at.origin.w;
    float3 d=c.xyz-f.eyeTime.xyz;
    float z=dot(d,f.look.xyz);
    o.clip=float4(dot(d,f.rightX.xyz)/f.rightX.w,dot(d,f.upY.xyz)/f.upY.w,z*1.0002f-.008f,z);
    // Further off than the player's own, so it needs a little more to lie clear of the furrows.
    o.clip.z-=.00030f*z;
    return o;
}
