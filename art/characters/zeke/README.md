# Zeke: how to change him

He is unfinished, and anybody working on this project may improve him. Play him with F5, Tab, then Character. His drawing is not shared, so ask the owner for it if you need it. Tell Claude Code what should change; the `new-character` skill explains the kit, and these files are his:

| To change | Edit | Then run |
|---|---|---|
| Face, head size, mood | `planes` in `character.json` | `make.py face zeke` |
| Body and clothes | tables at the top of `build/shape.py`, colors in `build/paint.py` | `make.py poses zeke` to look, `make.py outfit zeke` once it is right |
| Hair | `hair_strands.py` (its first lines say how places work), colors in `hair_streaks.py` | from this folder: `python hair_strands.py work/hair.glb work/hair.npz`, `python hair_streaks.py`, `python hair_game.py`, then `make.py face zeke` |
| Bat | `build/gear.py` | its first lines say how |
| Moves and habits | `moves/make_moves.py`, `habits.py`, `jumps.py` | the first lines of `make_moves.py` say how |
| Scar and skin color | `scar.py` | `python scar.py` |

`make.py` is `python tools/character_kit/make.py`, run from the project's folder. The hair scripts also need `pip install trimesh scipy`. `hair_look.py` draws hair in Blender without opening the game.

What the owner wants: a tough young man, lean and broad-shouldered, never slim and girlish nor bulky; full shaggy hair in overlapping locks; plain, heavy walks. `DEAD_ENDS.md` beside the skill lists what was already tried and rejected, much of it on him.
