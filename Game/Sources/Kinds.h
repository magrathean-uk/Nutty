// The pixels of the wood of every kind of tree but the oak. Each is sceneLight with a KIND of its own and
// its own pictures in the place of the oak's. Bark.h says what a KIND changes. A new kind adds a pair here,
// with slots of its own, and its name to KindModel.
//
// `bark` is the oak's broad colour chart, which no close bark reads. A pine hands in its paper there, and
// the form of the paper in the place of bare wood, for it never has a scar.
#pragma once
#define KIND_PIXEL(NAME,KIND,SOLID,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
fragment half4 NAME(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
    texture2d<float> second [[texture(SECOND)]],texture2d<float> grain [[texture(1)]], \
    texture2d<float> detail [[texture(2)]],texture2d<float> coat [[texture(5)]], \
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]], \
    texture2d<float> plates [[texture(PLATES)]],texture2d<float> form [[texture(FORM)]], \
    texture2d<float> cushion [[texture(CUSHION)]],texture2d<float> secondForm [[texture(SECONDFORM)]], \
    texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]], \
    texture2d<float> crown [[texture(3)]],texture2d_array<float> rinds [[texture(HIGH(38))]], \
    texture2d_array<float> rindForms [[texture(HIGH(39))]],texture2d<float> growths [[texture(HIGH(40))]]) { \
    return sceneLight<KIND>(i,f,at,second,grain,detail,coat,shadows,field,plates,form,cushion,secondForm,lapSky,lapSun,crown,rinds,rindForms,growths,SOLID); \
}
#ifdef __APPLE_EMBEDDED_SIMULATOR__
// No tree there asks for these, but the renderer makes them all.
KIND_PIXEL(pinePixel,0,false,13,14,0,12,15)
KIND_PIXEL(pineSolidPixel,0,true,13,14,0,12,15)
KIND_PIXEL(birchPixel,0,false,13,14,0,12,15)
KIND_PIXEL(birchSolidPixel,0,true,13,14,0,12,15)
KIND_PIXEL(cherryPixel,0,false,13,14,0,12,15)
KIND_PIXEL(cherrySolidPixel,0,true,13,14,0,12,15)
#else
KIND_PIXEL(pinePixel,1,false,22,23,24,25,15)
KIND_PIXEL(pineSolidPixel,1,true,22,23,24,25,15)
// A birch keeps the plates of the oak for its black foot. Its marks, its paper and the form of the paper come
// in the places of the broad chart, of bare wood and of moss.
KIND_PIXEL(birchPixel,2,false,13,14,28,26,27)
KIND_PIXEL(birchSolidPixel,2,true,13,14,28,26,27)
// A cherry has the form and the marks of the birch under a skin of its own, and the oak's furrows for its
// rugged foot. Its moss is that of the oak.
KIND_PIXEL(cherryPixel,3,false,41,27,28,14,15)
KIND_PIXEL(cherrySolidPixel,3,true,41,27,28,14,15)
#endif
#undef KIND_PIXEL
