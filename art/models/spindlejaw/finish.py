"""Paints the Spindlejaw and saves what the game uses: creatures/spindlejaw/body.glb and paint.png. Run after build.py and moves.py."""
import os

exec(compile(open(os.path.join(PROJECT, "art", "models", "creature_kit.py"), encoding="utf8").read(), "creature_kit", "exec"))

finish("Spindlejaw", os.path.join(PROJECT, "creatures", "spindlejaw"), pale_edge=(0.30, 0.20, 0.08, 1), cracks=(0.86, 0.44, 0.05, 1))
