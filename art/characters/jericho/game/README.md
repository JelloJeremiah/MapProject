# Jericho in the game

Turns `../jericho_mature.blend` into the files in `characters/jericho/`. Use one empty work folder throughout:

1. `blender -b --factory-startup -P 1_light_and_painted.py -- <jericho_mature.blend> <work>` makes a light copy and paints everything but the face into one picture.
2. `blender -b --factory-startup -P 2_skeleton.py -- <work> <assets/quaternius/UAL1_Standard.glb> <characters/jericho/body.glb>` puts him on the shared skeleton, adds bones for the coat (8 pairs) and scarf (4), and keeps three expressions: blink, talk and smirk.
3. `python 3_pictures.py <work> <characters/jericho>` copies the pictures and draws the mouth line.

`4_more_expressions.py` added focus, grit and brows_up to the finished `body.glb` later on. Run it again if step 2 is ever repeated.

Last, `python tools/character_kit/finish_head.py characters/jericho` closes his skull, shapes his face (`../planes.json`) and cleans his light. Then run Godot's import. How he looks and moves in the game is in `scripts/ink_character.gd` and his scene.
