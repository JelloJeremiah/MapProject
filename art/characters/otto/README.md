# Otto

A doctor and alchemist, dressed on `man_slim` (Jericho's lean body). In the game: F5, Tab, Character, "Otto". How anybody is made this way: `.claude/skills/new-character/BASES.md`.

| To change | Edit | Then run |
|---|---|---|
| Clothes, tie, goggles, holder | the taste settings at the top of `build/shape.py`; further down `SHIRT_TIP`, `SHIRT_FOLD`, `SHIRT_DROP`, `SHIRT_RUN`, `SHIRT_ROLL` (shirt collar), `NOTCH`, `LAPEL_TIP`, `COLLAR_TIP`, `LAPEL_ROLL`, `COLLAR_FOLD`, `COLLAR_LEAF`, `COLLAR_ROLL` (lapels and jacket collar; their painted light is `ROLL` in `build/paint.py`), `VEST_LAP`, `VEST_LIFT` (how far the vest overlaps) | all, below |
| His proportions: length of trunk and legs, width of hips, waist and legs | `proportions.json` (`trunk` is how much his shoulders come down, `hip` the height of his hip joints, both in metres) | all, below |
| His frame: shoulders, chest, hem, legs | `BROAD`, `PAD`, `CHEST_ROOM`, `HIP_ROOM`, `FLARE`, `LEG_ROOM`, `FRONT_HIPS` (how much the jacket's front goes with the hips) at the top of `build/shape.py`; `build/live_clothes.py` shows him live in Blender in his real stance beside Jericho and measures both | all, below |
| Colors, tweed, seams | `build/paint.py` (`HERRING`, `CHECK`) | all, below |
| Hair: fullness, length | the points of each lock (`t(x, y, h)`, traced from the front picture) `panel` for the folded M of the parting, `fray` for the layers of sides, crown and back (`out`: how far the tips stand away), `SWING` (how far the front swings from his face); `THICK` (the solid body of hair on the scalp), `LONG`, `WAVY`, `HOOK` in `build/hair.py`; single locks in `MASSES` and `CURLS` | the first lines of `build/rehair.py` (1 minute), then `build/scalp.py` and the import |
| How much every lock catches light of its own | `hair_form` in `planes.json` | `make.py face otto` |
| Hair color | `build/hair_paint.py` | only that, then Godot's import |
| Eye and brow color | `build/face_colors.py` | only that, then Godot's import |
| Size of his head, length of his neck | `head_size`, `head_down` in `planes.json` | `make.py face otto` |
| Face, mood | `planes.json` | `make.py face otto` |
| Potions | `build/gear.py` | its first lines say how |
| Walk, stance, habits | `moves/` | the first lines of `make_moves.py` say how |

All: `make.py outfit otto` (about 2 minutes), then `python build/scalp.py` and `build/gear.py`, then Godot's import.

He runs and jumps as everyone does. In a fight his potions do nothing yet.
