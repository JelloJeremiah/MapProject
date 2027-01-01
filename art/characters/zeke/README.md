# Zeke

The first character dressed on a finished body (Base Man). In the game: F5, Tab, Character, "Zeke". How anybody is made this way: `.claude/skills/new-character/BASES.md`. Everything here may be changed; pull first, in case somebody else changed him too.

| To change | Edit | Then run |
|---|---|---|
| Clothes, strap, shoulders | the taste settings at the top of `build/shape.py`; where the jeans are torn: `build/tears.py` | see below |
| The jacket: length, shoulders | `HEM_Z`, `BROAD`, `PAD`, `CORNER` in `build/shape.py` | see below |
| A broader or slimmer upper body | `torso` of the man in `art/characters/bases/make_base.py`, for everybody on that base; only his shoulders: `BROAD` in `build/shape.py` | `make_base.py` as its first lines say, then see below |
| Colors, seams, wear | `build/paint.py` | the same |
| Hair | `build/hair.py` (the lists of strands), its color `build/hair_streaks.py` | the same, then `build/scalp.py`; for the color only `hair_streaks.py` |
| Scar, tan | `scar.py`, then hand its `skin.png` on as `skin_no_scalp.png` | `scar.py`, then `build/scalp.py` |
| Moves, habits, jumps | `moves/` | the first lines of `make_moves.py` say how |
| Face, mood | `planes.json` | `make.py face zeke` |
| How long his legs are, how strong hips and legs | `proportions.json`, which is laid over the finished figure. Heights in `build/shape.py` are from before that | `make.py face zeke` |
| Bat | `BAT0`, `BAT1` in `build/shape.py`, its look in `build/gear.py` | the first lines of `gear.py` say how |

Look first, in an open Blender (10 seconds): `exec(open(r'<shape.py>').read(), {'__file__': r'<shape.py>'})`. Then once: `make.py outfit zeke` (1:45), `python build/scalp.py`, and Godot's import. It starts from `art/characters/bases/work/man_first.blend`, which is in the project, and ends with `proportions.json`.

How it works: `Form` in `build/garments.py` feels all around the body, a leg or an arm. Each garment starts from that surface, adds its own room, bridges hollows (`hull`), hangs, and only then gets folds. Cloth asks the skin below it which bones to follow (`asks`). Throat, hands and knees are the body's own skin; the holes in the jeans are real holes.

Known to be weak: the hair. About 190 thin strands in one brown, without large shapes. The guide says what to do instead.
