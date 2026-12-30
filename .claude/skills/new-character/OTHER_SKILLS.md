# Other people's character skills, and when to open them

Eight free skills (MIT) by other people, for parts of a character our own kit does less well. `<kit> skills` shows which are installed on this computer, and `<kit> skills <names>` downloads them into `~/.claude/skills/` (about 1.5 MB in all, the exact versions we read through; a new chat then sees them).

**Offer them.** When somebody starts a character, or is unhappy with a face, clothes, shoulders or expressions, and the skill for that is not installed, say so in one or two plain sentences: what it could improve, what they would have to do, and that it is not yet proven here. Download only after they say yes. Do not offer again in the same chat once they have passed.

What to tell them:
- **A better face** (`anime-head-style2`, with `art-director` for the checks): the strongest candidate. They make five pictures in Gemini: the head from three sides, the same as white plaster, the same smiling, the eyes up close, and the face half in shadow. It was made around a young woman's face, so a man needs all new measurements, and expressions must be redone. It makes no hair.
- **Richer clothes and jewelry** (`anime-outfit-3d`): about nine pictures from Gemini.
- **Expressions, lashes, single locks of hair** (`blender-anime-reconstruction`): no extra pictures.
- **Shoulders and swinging cloth** (`anime-rig-dance`): no extra pictures.
- **A head from a video** (`anime-character-studio`): they need a short clip of the head turning.

So far only ideas from `anime-character-in-code` were used, for the eyes. The full runs of the others are untried.

**This project's own guide leads.** Take a method or a script from these, not their whole route: their orders of work, questions at the start, checkpoints and house style do not apply here. The skeleton, `body.glb`, picture names and look must stay as `SKILL.md` says. The owner's rules (`SKILL.md`, `DEAD_ENDS.md`) win, above all for men: most of these were made with young women with round, smooth faces.

Open the page that fits before the work starts, not only once something has gone wrong. That we already have half of something is no reason to skip a better version of it.

| When | Open |
|---|---|
| Measuring a drawing, comparing, a list of proportions | `anime-character-in-code/references/iterate.md`, `face.md` |
| A face that is right from the front and wrong from three-quarter | `anime-character-studio/references/craft.md` (cross sections), `blender-anime-reconstruction/references/sections.md` and `scripts/sections.py`, which works out how full a face is from its far outline |
| A new head from scratch, close to our target look | `anime-head-style2`: asks for five pictures, among them the head as white plaster, and solves the face's surface from their shading. The strongest method here for faces. Its twelve checks are in `references/acceptance.md` |
| Lashes, brows, blinks and smiles that keep their drawn shape | `blender-anime-reconstruction/references/strokes.md`, `aperture.md`, `expression.md` |
| Hair that looks like a wig, floats, or ends in stumps | The hair table in `blender-anime-reconstruction/references/pitfalls.md`; `scripts/tress.py` sweeps one lock with a real cross-section |
| Tight clothes, ruffles, sleeves, chains, skin showing through | `anime-outfit-3d` (`references/outfit.md`, `assembly.md`) |
| Shoulders that fold badly when an arm goes up | `anime-rig-dance/references/anatomy.md`. Joint first, then the shoulder blade, only then weights |
| Skirts, long coats and hair in motion | `anime-character-in-code/references/body.md` (last part), `anime-rig-dance/references/motion.md` |
| Checking a result strictly, or asking for reference pictures that agree | `art-director`, `blender-character-workflow/references/production-workflow.md` |
| Jewelry, chains, buckles, gems | Write a small generator for that kind of thing first (a chain from a curve, a gem from its cuts) and make the piece with it, instead of shaping one by hand. From a post by @slot_asuna_ai |

Most are written in Chinese; read them and answer in the person's language. `anime-head-style2`, `anime-outfit-3d` and `anime-rig-dance` run from Git Bash and need `PY` (a Python with numpy, scipy, scikit-image, opencv-python, pillow, shapely, matplotlib, numba, libigl, pymeshlab, trimesh, embreex, and PyTorch with an NVIDIA card) and `BLENDER` (the path of blender.exe). On the project owner's computer that Python is `D:/ModelSkills/venv/Scripts/python.exe`, which borrows PyTorch from `D:/HairDeck`. They were made with Blender 5.2; ours is 5.3.
