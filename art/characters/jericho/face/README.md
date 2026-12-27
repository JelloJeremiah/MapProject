# Jericho's face

Rebuilds his head from `../jericho_sculpt.glb`. Run the four steps in order, each ending with the same empty work folder (written with forward slashes, for example `C:/temp/jericho`):

1. `blender -b --factory-startup -P 1_open_sculpt.py -- <work>`
2. `blender -b --factory-startup -P 2_remove_hoop.py -- <work>`
3. `python 3_paint_face.py <work>` (needs OpenCV, in `D:/ComfyUI-3D/opencv`)
4. `blender -b --factory-startup -P 4_build_head.py -- <work>`

The result is `<work>/j3.blend`. The eye picture holds four lid positions in a 2 by 2 sheet (open, lowered, nearly shut, shut). To blink, move the `Eye` object's UVs by half a sheet.

## The built face (replaces the painted one, which the owner rejected)

The painted head above is still needed as a starting point for its hair and body. Copy `../jericho_face_base.vrm` (exported from VRoid Studio; only its face, ears and neck are used) into the same work folder as `base.glb`, then run:

5. `blender -b --factory-startup -P 5_open_face.py -- <work>`
6. `blender -b --factory-startup -P 6_keep_face_only.py -- <work>`
7. `blender -b --factory-startup -P 7_save_face_pictures.py -- <work>`
8. `python 8_paint_pictures.py <work>` (green eye, brow, headband and hair pictures)
9. `blender -b --factory-startup -P 9_join_face_and_hair.py -- -.0865 <work>`

The result is `<work>/h2.blend`, kept as `../jericho_built_face.blend`. The `Face` object has 57 expression settings (blinking, mouth shapes, moods).

## The grown-up version (current)

After step 9, with its `h2.blend` in the work folder:

10. Photograph the front and back: `blender -b --factory-startup -P pencil_1_passes.py -- <work>/h2.blend <work>/sheet_0 0 sheet`, and again with `sheet_180 180 sheet`. Then `python 10_paint_coat_and_scarf.py <work>` paints the coat back and the scarf's gold stitching.
11. `blender -b --factory-startup -P 11_grown_up_and_painted.py -- -.0865 <work>` gives him a longer, leaner face, narrower eye, smaller head and tidier hair, and puts the painting on.

The result is `<work>/h3.blend`, kept as `../jericho_mature.blend`. The proportions are in the `grown` function, and `HS` is the head size.

## The pencil and watercolor look

A trial of the Valkyria Chronicles look, to be rebuilt as a Godot shader:

- `blender -b --factory-startup -P pencil_1_passes.py -- <file.blend> <out> <angle> head` (or `body`)
- `python pencil_2_draw.py <out> <picture.png>`
