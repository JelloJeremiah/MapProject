# Heads: measure one, do not dial one in

Read this before making or repairing any face. Written 30 December 2026, after the owner compared a finished man with heads other people made with the same model (Opus 5.6) and found ours wrong in shape, not in light: skull misshapen, proportions off, features "glued on".

**Status: the diagnosis is measured. The new route below has not yet been run here from start to end.** Say so to whoever asks, and write down what happened when it has.

## What was wrong, in numbers

Taken from a front view of the man, and from two front-facing heads by other creators. Those two are young women, so the last column says how far to trust each number for a man. All are ratios, so the picture's size does not matter.

| Measure | Ours | The two others | For a man |
|---|---|---|---|
| Middle of the eyes above the chin, as a share of chin to top of hair | 47 to 49 % | 36 and 38 % | A little higher than theirs is fine, 47 % is not: the top of the skull is missing |
| Gap between the eyes, in eye widths (lashes included in both) | 0.70 | 1.24 and 1.3 | About 1. Below that he looks cross-eyed or pinched |
| Nose tip below the eyes, as a share of eyes to chin | 0.48 | 0.31 and 0.34 | Men's noses are longer. Take it from his own reference |
| Nose to mouth, same share | 0.17 | about 0.3 | Take it from his own reference |
| Neck width, as a share of the face's width at the eyes | 0.63 | 0.37 (one could be measured) | Thicker than hers, but clearly narrower than the jaw. Ours was as wide as the jaw at the mouth |

Seen without measuring: eyes as long flat slits with the iris cut in half; no bridge between brow and nose tip, so the middle of the face is a blank plate; a nose of two nostril marks, as if seen from below; no edge or shade between chin and neck; gray smudges at the temples.

## Why our kit makes such heads

1. **Every face is the same ready-made face, stretched by about 20 numbers.** `smooth` then irons it flat and keeps only its rim, the lids, the lips and one line down the middle. Nothing describes brow bone, eye sockets, cheekbones or the turn of the jaw, so painted features lie on an empty surface. That is what "glued on" means.
2. **The numbers were changed one complaint at a time.** Each answered one remark and pushed something else out of place. Example: a hairline that sat too high made the forehead look huge, so `forehead` 0.77 squashed the *skull*. The hair should have come down. Another: `eyes_in` moved the eyes together to look manly, past any real face.
3. **Nothing was compared with a picture of that head.** The four-sided drawing is a whole figure, where the face is a few dozen pixels wide.

The posts the owner found say the same: asking for small corrections over and over made the result worse, and deciding the shape once, in numbers, from a reference solved it.

## The route to use instead

Use the installed skill `anime-head-style2` for the head (`OTHER_SKILLS.md` says how it runs). It works out the whole face as one surface from the shading of a plaster picture, seen from three sides.

1. **Pictures first, no modeling without them.** The person makes them in Gemini; the prompts are in that skill's `references/refs-request.md`. The first is the head alone, front, 45 degrees and side, hair pulled back, all features on the same lines. The second is the same head as bald gray plaster, and it is the one that decides the shape. The rest come from the first, once the person likes it.
2. **For a man, change the prompts.** They were written for a young woman. Ask for: a grown man in his twenties in the manner of Honkai Star Rail; a straight nose with a visible bridge; brow bone and shallow eye sockets; flat cheeks and an angular jaw; eyes about one eye width apart; a neck narrower than the jaw. Attach a picture of a man in that style that the person likes.
3. **Measure every table anew.** Any number left over from the example quietly pulls him back to her face.
4. **Bare head before anything else.** No hair, color or lashes. Lay it over the plaster picture in all three views with a long lens (field of view 10 degrees or less: a near camera shrinks the skull and swells the nose). The person says yes to this picture before work goes on.
5. **Skull first, then hair.** Find the hairline on the finished skull. If the forehead looks tall, lower the hair, never the skull.
6. **Features belong to the shape.** Lids have thickness, the eye lies behind them, the brow sits on the brow bone, the nose has a bridge, the chin casts a clean shade on the neck. Only then paint.
7. **When two corrections in a row do not help, stop.** Go back to the reference, measure again, and rebuild that part from numbers.

Fitting it into the game is still work: the head must get our skeleton, material names and picture layout, and the ten expressions must be made again, because they belong to the old face. Settle the bare head before starting on that.

## Hair

Each lock: one curve with 4 points, a table of widths, a thin crescent as cross-section (rounded outside, flat inside), and width and thickness both 0 at the tip, so it ends in one point. Broad locks, few of them, each starting under another or at the parting. To change a lock, change its points; never thicken or patch the finished mesh.

Shine is a band at a chosen height with pointed peaks, larger and smaller from lock to lock, with gaps. Not streaks.
