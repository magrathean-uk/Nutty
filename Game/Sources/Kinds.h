// The pixels of the wood of every kind of tree but the oak. Each is sceneLight with a KIND of its own and
// its own pictures in the place of the oak's. Bark.h says what a KIND changes. A new kind adds a pair here,
// with slots of its own, and its name to KindModel.
//
// `bark` is the oak's broad colour chart, which no close bark reads. A pine hands in its paper there, and
// the form of the paper in the place of bare wood, for it never has a scar.
#pragma once
#define DAY_PIXEL(NAME,KIND,SOLID,PLAIN,TRUNK,LESS,MARKS,DAY,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
fragment half4 NAME(Raster i [[stage_in]],constant Frame& f [[buffer(1)]],constant Place& at [[buffer(2)]], \
    texture2d<half> second [[texture(SECOND)]],texture2d<float> grain [[texture(1)]], \
    texture2d<float> detail [[texture(2)]],texture2d<float> coat [[texture(5)]], \
    depth2d<float> shadows [[texture(6)]],texture3d<float> field [[texture(8)]], \
    texture2d<half> plates [[texture(PLATES)]],texture2d<half> form [[texture(FORM)]], \
    texture2d<half> cushion [[texture(CUSHION)]],texture2d<half> secondForm [[texture(SECONDFORM)]], \
    texture2d_array<float> lapSky [[texture(HIGH(36))]],texture2d_array<float> lapSun [[texture(HIGH(37))]], \
    texture2d<float> crown [[texture(3)]],texture2d_array<half> rinds [[texture(HIGH(38))]], \
    texture2d_array<half> rindForms [[texture(HIGH(39))]],texture2d<half> growths [[texture(HIGH(40))]]) { \
    return sceneLight<KIND,PLAIN,TRUNK,LESS,MARKS,DAY>(i,f,at,second,grain,detail,coat,shadows,field,plates,form,cushion,secondForm,lapSky,lapSun,crown,rinds,rindForms,growths,SOLID); \
}
#define CASE_PIXEL(NAME,KIND,SOLID,PLAIN,TRUNK,LESS,MARKS,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
DAY_PIXEL(NAME,KIND,SOLID,PLAIN,TRUNK,LESS,MARKS,7,PLATES,FORM,SECOND,SECONDFORM,CUSHION)
#define KIND_PIXEL(NAME,KIND,SOLID,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
CASE_PIXEL(NAME,KIND,SOLID,false,false,0,true,PLATES,FORM,SECOND,SECONDFORM,CUSHION)
// Whole wood on a dry day: the trunk by itself, and the limbs.
#define PLAIN_PIXELS(TRUNKNAME,LIMBNAME,KIND,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
CASE_PIXEL(TRUNKNAME,KIND,true,true,true,0,true,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
CASE_PIXEL(LIMBNAME,KIND,true,true,false,0,true,PLATES,FORM,SECOND,SECONDFORM,CUSHION)
// The same with less, see sampleWood: more than three metres off, and near by on a hot phone.
#define LESS_PIXELS(TRUNKNAME,LIMBNAME,KIND,LESS,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
CASE_PIXEL(TRUNKNAME,KIND,true,true,true,LESS,true,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
CASE_PIXEL(LIMBNAME,KIND,true,true,false,LESS,true,PLATES,FORM,SECOND,SECONDFORM,CUSHION)
PLAIN_PIXELS(oakDryTrunkSolidPixel,oakDrySolidPixel,0,13,14,0,12,15)
// A piece of the trunk without burrs and scars, as most are.
CASE_PIXEL(oakCleanTrunkSolidPixel,0,true,true,true,0,false,13,14,0,12,15)
LESS_PIXELS(oakFarTrunkSolidPixel,oakFarSolidPixel,0,2,13,14,0,12,15)
LESS_PIXELS(oakFlatTrunkSolidPixel,oakFlatSolidPixel,0,1,13,14,0,12,15)
// The same two savings in rain, snow, frost and by night: a pixel of the trunk need not know what a limb is, and what lies
// more than three metres off has no grain. `damp` in KindModel names them.
#define DAMP_PIXELS(NAME,KIND,DAY,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
DAY_PIXEL(NAME##TrunkSolidPixel,KIND,true,false,true,0,true,DAY,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
DAY_PIXEL(NAME##FarTrunkSolidPixel,KIND,true,false,true,2,true,DAY,PLATES,FORM,SECOND,SECONDFORM,CUSHION)
#define DAMP_LIMBS(NAME,KIND,PLATES,FORM,SECOND,SECONDFORM,CUSHION) \
CASE_PIXEL(NAME##FarSolidPixel,KIND,true,false,false,2,true,PLATES,FORM,SECOND,SECONDFORM,CUSHION)
#define OAK_PIXELS(NAME,DAY) \
DAMP_PIXELS(NAME,0,DAY,13,14,0,12,15) \
DAY_PIXEL(NAME##CleanTrunkSolidPixel,0,true,false,true,0,false,DAY,13,14,0,12,15)
OAK_PIXELS(oakDamp,7)
DAMP_LIMBS(oakDamp,0,13,14,0,12,15)
// Most of the picture is oak, and few days have both snow and wet. A pixel pays for the one that it only might have:
// 0.2 ms in the picture for the wet, 0.1 for the snow. One without a moon saved nothing.
OAK_PIXELS(oakWhite,6)
OAK_PIXELS(oakBare,5)
#undef OAK_PIXELS
#ifdef __APPLE_EMBEDDED_SIMULATOR__
DAMP_PIXELS(pineDamp,0,7,13,14,0,12,15)
DAMP_LIMBS(pineDamp,0,13,14,0,12,15)
// No tree there asks for these, but the renderer makes them all.
KIND_PIXEL(pinePixel,0,false,13,14,0,12,15)
KIND_PIXEL(pineSolidPixel,0,true,13,14,0,12,15)
KIND_PIXEL(birchPixel,0,false,13,14,0,12,15)
KIND_PIXEL(birchSolidPixel,0,true,13,14,0,12,15)
KIND_PIXEL(cherryPixel,0,false,13,14,0,12,15)
KIND_PIXEL(cherrySolidPixel,0,true,13,14,0,12,15)
PLAIN_PIXELS(pineDryTrunkSolidPixel,pineDrySolidPixel,0,13,14,0,12,15)
LESS_PIXELS(pineFarTrunkSolidPixel,pineFarSolidPixel,0,2,13,14,0,12,15)
LESS_PIXELS(pineFlatTrunkSolidPixel,pineFlatSolidPixel,0,1,13,14,0,12,15)
PLAIN_PIXELS(birchDryTrunkSolidPixel,birchDrySolidPixel,0,13,14,0,12,15)
PLAIN_PIXELS(cherryDryTrunkSolidPixel,cherryDrySolidPixel,0,13,14,0,12,15)
#else
KIND_PIXEL(pinePixel,1,false,22,23,24,25,15)
KIND_PIXEL(pineSolidPixel,1,true,22,23,24,25,15)
PLAIN_PIXELS(pineDryTrunkSolidPixel,pineDrySolidPixel,1,22,23,24,25,15)
LESS_PIXELS(pineFarTrunkSolidPixel,pineFarSolidPixel,1,2,22,23,24,25,15)
LESS_PIXELS(pineFlatTrunkSolidPixel,pineFlatSolidPixel,1,1,22,23,24,25,15)
DAMP_PIXELS(pineDamp,1,7,22,23,24,25,15)
DAMP_LIMBS(pineDamp,1,22,23,24,25,15)
// A birch keeps the plates of the oak for its black foot. Its marks, its paper and the form of the paper come
// in the places of the broad chart, of bare wood and of moss.
KIND_PIXEL(birchPixel,2,false,13,14,28,26,27)
KIND_PIXEL(birchSolidPixel,2,true,13,14,28,26,27)
PLAIN_PIXELS(birchDryTrunkSolidPixel,birchDrySolidPixel,2,13,14,28,26,27)
// A cherry has the form and the marks of the birch under a skin of its own, and the oak's furrows for its
// rugged foot. Its moss is that of the oak.
KIND_PIXEL(cherryPixel,3,false,41,27,28,14,15)
KIND_PIXEL(cherrySolidPixel,3,true,41,27,28,14,15)
PLAIN_PIXELS(cherryDryTrunkSolidPixel,cherryDrySolidPixel,3,41,27,28,14,15)
#endif
#undef DAMP_LIMBS
#undef DAMP_PIXELS
#undef PLAIN_PIXELS
#undef LESS_PIXELS
#undef KIND_PIXEL
#undef CASE_PIXEL
#undef DAY_PIXEL
