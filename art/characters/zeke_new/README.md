# Zeke New: Zeke on a finished body

A second Zeke, built on Base Man beside the first (`art/characters/zeke`), so the two can be compared. In the game: F5, Tab, Character, "Zeke New". He borrows the first Zeke's moves, habits, face pictures and the plan of his hair.

| To change | Edit | Then run |
|---|---|---|
| Clothes, strap, shoulders | the taste settings at the top of `build/shape.py`; where the jeans are torn: `build/tears.py` | see below |
| The jacket: length, shoulders | `HEM_Z`, `BROAD`, `PAD`, `CORNER` in `build/shape.py` | see below |
| A broader or slimmer upper body | `torso` of the man in `art/characters/bases/make_base.py`, for everybody on that base; only his shoulders: `BROAD` in `build/shape.py` | `make_base.py` as its first lines say, then see below |
| Colors, seams, wear | `build/paint.py` | the same |
| Hair | `build/hair.py` (the lists of strands) | the same, then `build/scalp.py` |
| Face, mood | `planes.json` | `make.py face zeke_new` |
| Bat | `BAT0`, `BAT1` in `build/shape.py`, its look in `build/gear.py` | the first lines of `gear.py` say how |

Look first, in an open Blender (10 seconds): `exec(open(r'<shape.py>').read(), {'__file__': r'<shape.py>'})`. Then once: `make.py outfit zeke_new` (1:45), `python build/scalp.py`, and Godot's import. It needs `art/characters/bases/work/man.blend` from `make_base.py -- man`.

How it works: `Form` in `build/garments.py` feels all around the body, a leg or an arm. Each garment starts from that surface, adds its own room, bridges hollows (`hull`), hangs, and only then gets folds. Cloth asks the skin below it which bones to follow (`asks`). Throat, hands and knees are the body's own skin; the holes in the jeans are real holes.
