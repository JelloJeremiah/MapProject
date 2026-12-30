"""Other people's modeling skills for Claude Code, all free (MIT). Downloads the chosen ones from GitHub into ~/.claude/skills/ on this computer.

  python make.py skills                      what there is, and what is installed here
  python make.py skills <name> <name> ...    installs those ("all" for every one)

Always the exact versions that were read through before they were recommended here. One that is already there is left alone.
What each is good for is in .claude/skills/new-character/OTHER_SKILLS.md."""
import sys, os, io, zipfile, urllib.request
CLAY = ('144151/clay-to-dance', 'da6cfce', 'skills/')
SKILLS = {      # name: where it is (repository, version, folder), what it is for
    'anime-head-style2': (CLAY, "a face's true shape, worked out from pictures of the head as white plaster"),
    'anime-outfit-3d': (CLAY, 'a body and layered clothes: ruffles, sleeves, shoes, gold chains'),
    'anime-rig-dance': (CLAY, 'shoulders that fold well, and skirts and hair in motion'),
    'art-director': (CLAY, 'reference pictures that agree, and strict checks after each stage'),
    'blender-anime-reconstruction': (('cclodty/blender-anime-reconstruction', 'c4f669b', ''), 'eyelids, lashes, expressions, single locks of hair, and a list of common mistakes'),
    'anime-character-in-code': (('andrewtdiz/anime-pilot', 'acd77b1', '.claude/skills/'), 'eyes, side views, cloth and measuring against a drawing'),
    'anime-character-studio': (('ycwdjb599-hub/anime-character-studio', '51093bd', 'skills/'), 'a head matched to a short video of it turning'),
    'blender-character-workflow': (('icesixgod/awesome-astra-blender-characters', '2b54222', 'skills/'), 'a general order of work with checks')}
HOME = os.path.expanduser('~/.claude/skills')


def main(wanted):
    if not wanted:
        for name, (_, what) in SKILLS.items(): print('installed ' if os.path.exists(f'{HOME}/{name}/SKILL.md') else 'not here  ', name + ':', what)
        return
    if wanted == ['all']: wanted = list(SKILLS)
    unknown = [name for name in wanted if name not in SKILLS]
    if unknown: sys.exit(f'STOPPED: no skill called {", ".join(unknown)}. There are: {", ".join(SKILLS)}')
    archives = {}
    for name in wanted:
        (repo, version, folder), _ = SKILLS[name]; home = f'{HOME}/{name}'
        if os.path.exists(home): print('already there:', name); continue
        if repo not in archives: archives[repo] = zipfile.ZipFile(io.BytesIO(urllib.request.urlopen(f'https://codeload.github.com/{repo}/zip/{version}', timeout=60).read()))
        z = archives[repo]; top = z.namelist()[0].split('/')[0] + '/'; inside = f'{top}{folder}{name}/'; files = [i for i in z.infolist() if i.filename.startswith(inside) and not i.is_dir()]
        if not any(i.filename == inside + 'SKILL.md' for i in files): sys.exit(f'STOPPED: {repo} does not hold {name} where it should be')
        if not any('LICENSE' in i.filename[len(inside):] for i in files): files += [i for i in z.infolist() if i.filename == top + 'LICENSE']
        for i in files:
            part = i.filename[len(inside):] if i.filename.startswith(inside) else 'LICENSE'; at = os.path.abspath(f'{home}/{part}')
            if not at.startswith(os.path.abspath(home) + os.sep): sys.exit(f'STOPPED: {repo} holds a file with an unsafe name')
            os.makedirs(os.path.dirname(at), exist_ok=True); open(at, 'wb').write(z.read(i))
        open(home + '/SOURCE.txt', 'w').write(f'https://github.com/{repo} at {version}\n'); print('installed:', name)
    print('Start a new chat in Claude Code, so that it sees them.')


if __name__ == '__main__': main(sys.argv[1:])
