// The pixels of the wood of every kind of tree but the oak. Each is sceneLight with a KIND of its own and
// its own pictures in the place of the oak's. Bark.h says what a KIND changes. A new kind adds a pair here,
// with slots of its own, and its name to KindModel.
//
// `bark` is the oak's broad colour chart, which no close bark reads. A pine hands in its paper there, and
// the form of the paper in the place of bare wood, for it never has a scar.
#pragma once
#define KIND_PIXEL(NAME,KIND,SOLID,PLATES,FORM,SECOND,SECONDFORM) \
fragment half4 NAME(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
    texture2d<float> second [[texture(SECOND)]],texture2d<float> grain [[texture(1)]], \
    texture2d<float> detail [[texture(2)]],texture2d<float> coat [[texture(5)]], \
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]], \
    texture2d<float> plates [[texture(PLATES)]],texture2d<float> form [[texture(FORM)]], \
    texture2d<float> cushion [[texture(15)]],texture2d<float> secondForm [[texture(SECONDFORM)]], \
    texture2d_array<float> lapSky [[texture(36)]],texture2d_array<float> lapSun [[texture(37)]], \
    texture2d<float> crown [[texture(3)]]) { \
    return sceneLight<KIND>(i,f,at,second,grain,detail,coat,shadows,field,plates,form,cushion,secondForm,lapSky,lapSun,crown,SOLID); \
}
KIND_PIXEL(pinePixel,1,false,22,23,24,25)
KIND_PIXEL(pineSolidPixel,1,true,22,23,24,25)
#undef KIND_PIXEL
