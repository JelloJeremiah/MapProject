# Patch notes

## Version 1.4 (27 December 2026)

Everything since Jericho's first model.

### Characters
- **Jericho is playable.** A jaded gunslinger with rusty copper hair, an eyepatch and an embroidered scarf. He blinks, sometimes smirks, and his coat and scarf swing as he moves.
- **Choose your character** in the Tab menu, under Character. The hooded ranger is still the default.
- **A new look for characters:** watercolor and pencil, with fine hatching in the shade.
- **Character kit:** give Claude Code a full-body picture and it can sculpt, paint and rig a playable character. See `README.md`.

### New maps
- **The Waking**, by Cinnjamin: a black island in a black sea, where the land looks back.
- **Undercity**, by Cinnjamin: slums under a giant steel plate, with a garage, a workshop and an inn you can walk into.
- **The Moor** has a traveler's camp beside its fire.

### World and looks
- **Real materials** in place of brush streaks: rock, worn stone, soil, turf, pebbles, bark, wood, planks, metal that can rust, cloth and bone.
- **Depth up close:** stone, rock and planks have hollows that shift as you move past.
- **Thicker grass** that matches the ground it grows from and thins out with distance.
- **Grand scenery far away:** painted woods, towns with windows that light up at night, castles and a last ring of peaks.
- **Windows with rooms behind them,** and dust, cracks, boards, moss, frost and snow to suit the place.
- **Water that meets the land:** rivers lap softly at their banks, small waves break into foam, and whatever the water touches looks soaked.
- **Fine, granular soil** on banks and bare ground.

### Speed
- Faster on every quality level, thanks to Cinnjamin's work on shadows, distant grass and the far forest. On an RTX 5060 laptop at 2560x1600, the valley went from 224 to 253 frames per second on Low, 93 to 111 on Medium and 61 to 77 on High, even with everything added above.

### Fixes
- `Play safely.bat` also finds Godot in the main project folder.
- Distant grass no longer causes errors when the tests run without graphics.

### For map makers
- The map check and the smoke test now fail when a map cannot load or breaks while it is built. Before, such a map was skipped and counted as a pass.
- New settings: `lushness`, `grass_type`, `ground_surface`, `bank_surface` and a group for windows. The `new-map` guide explains them.
- New picture sheets for checking materials, windows, grass and the water's edge.

### Known issues
- Choosing a map that is broken leaves the game stuck on "Loading".
- Far lakes, the sea of The Waking and the undercity's puddles do not lap at their edges yet.
