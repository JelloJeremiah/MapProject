# 3D Tabletop

A painterly 3D world to walk around in while your table plays its own tabletop RPG. It has moods, weather, rivers and winding streams, a lake to row, sail and swim in, caves and firelight, and a kit that lets Claude Code build new maps from a description.

## Set it up

1. Get a copy of this project folder.
2. Download **Godot 4.8** (the standard version, free) from https://godotengine.org/download.
3. On Windows, unzip it into a folder called `Godot` inside this one, so that `Godot\Godot_v4.8-stable_win64_console.exe` exists. On Mac or Linux, install it anywhere and tell Claude where.
4. Open Godot, click **Import**, and choose `project.godot` in this folder. The first time takes a minute.
5. Press **F5** to play. Press **Tab** for maps, moods, weather, sound and look, **C** for your character sheet (on Windows, "Import picture" fills it from a picture saved in Fultimator), and **G** for the DM screen, where you put monsters and people on the map, prepare encounters and start combat.

You need a graphics card that supports Vulkan (or Metal on a Mac). There are Low, Medium and High settings in the Tab menu. So far it has only been tried on one Windows computer.

**If the game crashes or the graphics card times out** on Windows, close Godot and double-click `Play safely.bat` in this folder. It uses Direct3D 12 instead of Vulkan, on Low, in a window. If that crashes too, `safe_log.txt` says what happened. To help find the cause, double-click `Find the crash.bat`: it can switch effects off one at a time and saves a report in `crash_reports`.

## Make a map

Open this folder in [Claude Code](https://claude.com/claude-code) and describe a place:

> Make a map of a frozen lake at the bottom of a canyon, with a camp on the shore and blue crystals in the ice walls.

Claude follows the guide in `.claude/skills/new-map/SKILL.md`: it copies a small map, reshapes it, checks that nobody can fall out, looks at pictures of it and improves it. Then press **F5**, press **Tab** and click your map's name.

## Make a character

1. Give Claude Code a full-body picture of your character and say "make this character".
2. Claude gives you words to paste into Gemini (or another image AI) together with your picture. It draws the character from four sides. Save that drawing and hand it to Claude.
3. Claude gives one of four finished bodies their face, hair and clothes, checks them in the game, and tells you when to look. Press **F5**, press **Tab** and click their name under **Character**.

This needs some free programs once: see `tools/character_kit/SETUP.md`. Only somebody whose figure fits none of the finished bodies has to be sculpted. That step also needs an NVIDIA graphics card with 8 GB; a friend who has one can run it for you.

How it works, step by step: `.claude/skills/new-character/BASES.md`.

Want a better face, richer clothes or livelier expressions? Ask Claude "which other modeling skills could help?". It knows eight free ones and installs those you choose.

`Zeke` is the first one made this way, and open to anyone: `art/characters/zeke/README.md` says how to change him.

To share a character, copy their folder from `characters/` into someone else's copy of the project.

## What is new

See the patch notes in [CHANGELOG.md](CHANGELOG.md).

## Share a map

A map is one folder in `maps/`. Copy that folder into someone else's copy of the project, and it appears in their Tab menu.

A map contains code that runs on your computer, so only add maps from people you trust.

## Where things are

- `maps/`: each map. New ones start as a copy of `tools/map_template`. `tests/places` holds small examples of a cave, of buildings with several floors and of a village that grows from its story; they do not show up in the game.
- `scripts/map_kit/`: what builds every map.
- `characters/`: everyone you can play as. `tools/character_kit/`: what builds them.
- `moods/`, `weather/`, `surroundings/`: light, sky and air.
- `sounds/`: everything heard, made by `tools/sound_kit`.
- `CLAUDE.md`: how the project works. `ROADMAP.md`: what comes next. `SPEC.md`: the whole vision.
- `ASSETS.md`: where models and textures come from. All are CC0, free for any use.
