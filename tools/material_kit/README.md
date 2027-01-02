# Material kit

Makes the materials every map is built from: rock, worn stone, earth, turf, pebbles, bark, wood, planks, metal, cloth and bone. Each has its own pattern, bumps, shine and hollows. `make_materials.gd` holds the recipes and runs them through [Material Maker](https://github.com/RodZill4/material-maker) (MIT license).

You only need this to change a material or add one. The finished pictures are in `art/materials/` and come with the project.

## Setting up, once

Run these from the project folder. The `MaterialMaker` folder is ignored by Git and Godot.

```powershell
git clone --depth 1 --branch 1.8 https://github.com/RodZill4/material-maker.git MaterialMaker
```
```powershell
New-Item -ItemType File MaterialMaker/.gdignore
```
```powershell
.\Godot\Godot_v4.8-stable_win64_console.exe --headless --path MaterialMaker --import
```

Use the source as above, not the downloadable program: its command line crashed here in versions 1.7 and 1.8.

## Making materials

```powershell
.\Godot\Godot_v4.8-stable_win64_console.exe --path MaterialMaker --resolution 320x200 -s C:/MapProject/tools/material_kit/make_materials.gd -- C:/MapProject small
```

- Write both paths in full, with your own project folder.
- `small` only draws a preview, `test_output/small/materials.jpg`, in a few seconds. Each row shows height, roughness, tint, hollows, and the surface lit from the top left. Add names, such as `rock small`, for only some.
- Leave out `small` and names to write the game's files. Then import the project as usual.
- Red lines about Steam, `gen_graph.gd` and threads are harmless. It worked if it says `Made`.

## Fabrics

Cloth is woven by its own small script, thread by thread, and needs only Python with NumPy:

```powershell
python tools/material_kit/make_fabrics.py C:/MapProject
```

It writes `art/materials/fabric.png` (linen, canvas, twill, wool, knit, satin) and a preview, `test_output/small/fabrics.jpg`. Then import the project. The top of the file says how to add one.

## Walls and stone floors

Plaster, clay, cut blocks, fieldstone, brick and flagstones have a script too. It needs Python with NumPy and OpenCV:

```powershell
python tools/material_kit/make_walls.py C:/MapProject
```

Add `small` for only the preview, `test_output/small/walls_kit.jpg`. It writes the layers after the ones from Material Maker in `surface.png` and `bumps.png`; each script leaves the other's layers alone. Then import the project. If the number of Material Maker layers ever changes, change `FIRST` at its top and run it again.

## Adding a material

1. Write a recipe function that returns height, roughness and tint, and add its name to `ORDER` and `DEPTH`.
2. Set `slices/vertical` in both `.import` files in `art/materials/` to the new count.
3. Add it to `PaintKit.Surface`, and its width and depth in metres to `SURFACE_WIDTH` and `SURFACE_RELIEF` in `shaders/paint_surface.gdshaderinc` (which also have the arrays' length). Keep the same order everywhere.

Grain must run up and down. Recipes that are easier to write lying down go in `LYING`, which turns them.

Tips: grain finer than about 100 lumps across turns to static. `_bend` stops patterns looking like a grid. Tint is only light and dark, because each map brings its own colors.

## Leaves

`make_leaves.py` draws the leaf sprays of the graphic trees into `art/leaves.png` (a few seconds, command in its header). Import afterward.

`make_field.py` draws a meadow seen from above into `art/field.png` (a few seconds, command in its header), which the ground wears beyond the real grass. Import afterward.

## Broken rock

`make_crags.py` breaks rock along its layers and joints into `art/materials/crag.png`, `crag_lean.png` and `crag_shape.png` (10 seconds, command in its header; add `small` for only the preview). The first two are what `shaders/cliff.gdshaderinc` draws, the last is what `scripts/map_kit/rock_form.gd` shapes cliffs from, so always make them together. Import afterward.
