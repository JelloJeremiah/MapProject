# Project spec: 3D Tabletop

A downloadable multiplayer 3D tabletop for a DM and friends playing D&D and other TTRPGs. The DM narrates and runs custom encounters. The game supplies visuals, movement, dice and light rules. It is a sandbox, not a scripted story game. Personal use only.

## Working with the owner

- The owner has never used Claude Code or Godot and does not code. Explain steps in plain language, with exact clicks.
- Build one milestone at a time. Do not start the next until the owner has played the current one and said it works.
- After each change, run the project headless to check for errors, then give a short "how to test this" list.
- Commit to Git after each working step, with a plain-English message.
- Ask before adding any paid service, plugin or asset. Default to free. Record the source and license of every asset in `ASSETS.md`.
- Keep a short `CLAUDE.md` with run commands, conventions and the current milestone.
- When something is a matter of taste (look, feel, timing), expose it as an adjustable setting.

## Technology

- Engine: Godot 4.8, standard build (not .NET), GDScript with static typing.
- This version may be newer than your training data. Check the official 4.8 docs before using an API you are unsure of.
- Target: desktop computers, Windows and macOS. Include Low / Medium / High graphics settings.
- Prefer text formats (`.tscn`, `.tres`, `.gd`, JSON) over binary ones.

## Pillars

### 1. Look
- Cel-shaded and stylized, in the general spirit of painterly open-air adventure games. Original designs only.
- Lighting matters more than texture detail: banded toon light, rim light, outlines, colored fog, god rays, bloom, time of day, weather.
- Simple shapes and flat colors are fine. Consistency matters more than detail.

### 2. Free roam and combat
- Free roam: third-person movement with idle, walk, run and jump animations.
- The DM starts combat. Characters move to the nearest free tile, a grid fades in, and turn order appears.
- The DM ends combat and the grid fades out.
- Every map has hidden grid data (walkable, height, cover) from the start.
- Grid size and distance units are configurable, because different systems use different rules.

### 3. DM controls
- Start / end combat, spawn, move, hide, reveal and delete creatures, and control any NPC.
- Change HP, conditions and turn order. Override any result. Undo the last action.
- Change time of day, weather and lighting mood. Trigger effects.
- Switch maps for everyone.
- DM tools are never visible to players. Hidden information must not be sent to player computers.

### 4. Light rules
- Characters are data: name, HP, defenses, stats, bonuses, abilities, reactions.
- Dice expressions such as `1d20+7`, `2d6+4`, advantage / disadvantage, and two-dice-plus-modifier rolls.
- The log shows every roll and every bonus.
- The game does not enforce full rulebooks. The table decides anything unusual.
- Reactions: the game pauses at set moments (targeted, hit, damaged, enemy leaves reach, ally hit) and asks eligible players whether to react. Reactions are never automatic. The DM can skip the wait.
- Keep the rules core system-neutral. Do not copy rulebook text into the project.

### 5. Abilities and effects
- An ability is data: body animation + weapon trail + projectile + impact + color + sound + camera move + timing.
- Effects are made in-engine with shaders and particles.
- Body animations come from freely licensed libraries on one shared humanoid skeleton.
- Later: an in-game ability builder so players can design their own.

## Maps

- Many separate maps, each its own file in a DM library. No single large world.
- Grand visually, modest physically. Three layers:
  1. Play area: detailed, with collision and grid data.
  2. Midground: simple scenery nobody can reach.
  3. Backdrop: huge silhouettes, sky and clouds, fading into fog.
- Edges use natural barriers such as cliffs, rivers and ravines.
- Travel: DM picks a map, screen fades, all players load, then everyone fades in together. Wait for slow players.
- Each map remembers its state (creatures, HP, opened doors) across visits and between sessions.
- Later: Claude generates new map files from a written description, using a shared kit of pieces. Design the map format with this in mind.

## Multiplayer

- The DM hosts. The host's computer is the authority on positions, HP, dice and turns.
- Players send requests. The host checks them, resolves them and updates everyone.
- Use Godot's high-level multiplayer API over ENet first. Keep the connection code separate so a relay can replace it later.
- First test method for different houses: Tailscale, joining by the host's Tailscale IP address.
- Check that everyone has the same game version when joining, and show a clear message if not.
- A dropped player can rejoin and get their character back.

## Milestones

**1. Walk around.** One valley map with the three layers, cel shading, sunset lighting, one animated character, third-person camera.
Done when: the owner can run around and likes the look.

**2. Together.** Host and join screens, name entry, two or more players seeing each other move and animate.
Done when: two copies on one computer work, then two computers in different houses.

**3. Travel.** A second map (a ruin), DM travel button, maps that remember their state.
Done when: everyone travels there and back, and a moved object stays moved.

**4. First fight.** Combat toggle, grid, turn order, movement range, dice with bonuses, HP, one enemy type, one spectacular attack, one reaction prompt.
Done when: a full short fight works with two players and the DM.

**5. DM toolkit.** The rest of pillar 3, plus saving and loading a session.

**6. Player fantasy.** Character setup, more abilities, the ability builder.

**7. Map generation.** New maps from written descriptions.

## Out of scope for now

Full 5e automation, voice chat, mobile, public release, realistic graphics, AI narration.
