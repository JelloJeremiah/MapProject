# Jericho's face

Rebuilds his head from `../jericho_sculpt.glb`. Run the four steps in order, each ending with the same empty work folder (written with forward slashes, for example `C:/temp/jericho`):

1. `blender -b --factory-startup -P 1_open_sculpt.py -- <work>`
2. `blender -b --factory-startup -P 2_remove_hoop.py -- <work>`
3. `python 3_paint_face.py <work>` (needs OpenCV, in `D:/ComfyUI-3D/opencv`)
4. `blender -b --factory-startup -P 4_build_head.py -- <work>`

The result is `<work>/j3.blend`. The eye picture holds four lid positions in a 2 by 2 sheet (open, lowered, nearly shut, shut). To blink, move the `Eye` object's UVs by half a sheet.
