# How the clouds are made

The two skies in `Assets/Clouds.ktx` are path traced once, on a machine with many cores, and only blended in the game.

1. `shape.cpp OUT SEED COVER HALF VOXEL SIZE` makes a field of cumulus as raw floats. Fair weather is `7 .21 8 .010 -2.0`, the broken grey `41 .95 8 .014 -0.7`. `cirrus.cpp OUT 3` makes the high ice clouds.
2. `trace.py -- FOLDER SIZE SAMPLES THREADS THICK PARTS` lights the field in Blender 5 (Cycles) as a full half dome seen from below, once evenly from all sides and once by the sun alone at 68, 45, 25, 12, 4 and -3 degrees. Thickness 30 for cumulus, 14 for the grey sky, and 2.1 with `BASE=8.5` for the ice clouds.
3. `lay.py -- LOW HIGH OUT` lays the low clouds before the high ones.
4. `../clouds.sh FOLDER` packs both skies into the texture.
