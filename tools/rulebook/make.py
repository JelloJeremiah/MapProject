"""Turns the lists in rules/making into rules/rulebook.json, which the game reads (scripts/rules/rulebook.gd).

    python tools/rulebook/make.py            (from the project's folder)
    python tools/rulebook/make.py FROM TO    (other places)

The lists hold a game's classes, abilities and items, so they stay in rules/, which Git ignores.
Each file explains its own columns at the top. tests/rulebook_sample is a small made-up example.
npcs.txt says what NPCs are made of, and monsters.json (which may be missing) what the monsters of creatures/ start with.
"""
import json
import os
import re
import sys

START = sys.argv[1] if len(sys.argv) > 2 else "rules/making"
GOAL = sys.argv[2] if len(sys.argv) > 2 else "rules/rulebook.json"


def lines(name):
    with open(f"{START}/{name}.txt", encoding="utf-8") as file:
        for number, line in enumerate(file, 1):
            if line.strip() and not line.startswith("#"):
                yield f"{name}.txt line {number}", line.rstrip("\n")


def parts(where, line, count):
    found = [part.strip() for part in line.split("|")]
    if len(found) != count:
        sys.exit(f"{where}: {count} columns are needed, not {len(found)}")
    return found


book = {"classes": {}, "abilities": {}, "weapons": [], "armor": [], "shields": [], "supplies": [], "kinds": {}}
now = None
for where, line in lines("classes"):
    if line.startswith("- "):
        name, most, text = parts(where, line[2:], 3)
        now["skills"].append({"name": name, "most": int(most), "text": text})
    elif line.startswith("+ "):
        key, value = line[2:].split("=", 1)
        if key == "learns":
            title, first, more = re.fullmatch(r"(.+) (\d+) (\d+)", value).groups()
            now["skills"][-1]["learns"] = {"list": title, "first": int(first), "more": int(more)}
        else:
            now["skills"][-1][key] = int(value)
    else:
        name, free, grid = parts(where, line, 3)
        now = {"free": {"hp": 0, "mp": 0, "ip": 0, "choose": 0}, "martial": [], "also": [], "grid": grid, "skills": []}
        for one in free.split(";"):
            words = one.replace(",", "").split()
            if words[0] == "martial":
                now["martial"] = words[1:]
            elif words[0] in now["free"]:
                now["free"][words[0]] = int(words[1])
            else:
                now["also"].append(one.strip())
        book["classes"][name] = now

for where, line in lines("abilities"):
    if line.startswith("= "):
        now = book["abilities"].setdefault(line[2:].strip(), [])
        continue
    name, cost, target, lasts, text = parts(where, line, 5)
    number = re.fullmatch(r"(\d+)(xT)?", cost)
    now.append({"name": name.rstrip("*"), "offensive": name.endswith("*"), "cost": cost.replace("xT", " per target"),
                "mp": int(number[1]) if number else 0, "each": bool(number and number[2]), "target": target, "lasts": lasts, "text": text})

for where, line in lines("items"):
    what = line.split("|")[0].strip()
    if what == "weapon":
        _, name, kind, cost, first, second, hit, damage, hands, way, martial = parts(where, line, 11)
        book["weapons"].append({"type": "weapon", "name": name, "kind": kind, "cost": int(cost), "accuracy_first": first, "accuracy_second": second,
                                "accuracy_bonus": int(hit), "damage_bonus": int(damage), "hands": int(hands), "ranged": way == "ranged", "martial": bool(martial)})
    elif what in ("armor", "shield"):
        _, name, cost, fixed, defense, magic, initiative, martial = parts(where, line, 8)
        book["armor" if what == "armor" else "shields"].append({"type": what, "name": name, "cost": int(cost), "fixed": int(fixed), "defense": int(defense),
                                                               "magic_defense": int(magic), "initiative": int(initiative), "martial": bool(martial)})
    elif what == "supply":
        if line.count("|") == 3: # From before it could say what the game does by itself.
            line += "|"
        _, name, cost, text, gives = parts(where, line, 5)
        now = {"name": name, "cost": int(cost), "text": text, "reach": "", "types": []}
        for word in gives.split():
            key, _, value = word.partition("=")
            if word in ("near", "far"):
                now["reach"] = word
            elif value:
                now[key] = int(value)
            else:
                now["types"].append(word)
        book["supplies"].append(now)
    elif what == "kind":
        _, name, reach, die, least, text = parts(where, line, 6)
        book["kinds"][name] = {"reach": int(reach), "die": die, "least": int(least), "text": text}



def numbers(text):
    """hp=10 mp=5"""
    return {key: int(value) for key, value in (one.split("=") for one in text.split())}


npcs = {"types": [], "statuses": [], "status_dice": {}, "spells_from": [], "arrays": [], "species": {}, "ranks": [], "villains": [], "villain_uses": [],
        "skills": [], "spells": [], "qualities": [], "starts": {}}
HOW = ("vulnerable", "resistant", "immune", "absorbs")


def known(where, words, kind):
    for word in words:
        if word not in npcs[kind]:
            sys.exit(f"{where}: {word} is not one of the {kind}")
    return words


for where, line in lines("npcs"):
    what, rest = (part.strip() for part in (line + "|").split("|", 1))
    rest = rest[:-1].rstrip()
    if what in ("types", "statuses", "spells from"):
        npcs[what.replace(" ", "_")] = [part.strip() for part in rest.split("|")]
    elif what == "status":
        name, dice = parts(where, rest, 2)
        known(where, [name], "statuses")
        for attribute in dice.split():
            if attribute not in ("dexterity", "insight", "might", "willpower"):
                sys.exit(f"{where}: {attribute} is not an Attribute")
        npcs["status_dice"][name] = dice.split()
    elif what == "array":
        name, dice = parts(where, rest, 2)
        npcs["arrays"].append({"name": name, "dice": sorted(map(int, dice.split()), reverse=True)})
    elif what == "species":
        name, skills, rules, text = parts(where, rest, 4)
        now = {"skills": int(skills), "statuses": [], "choose": {}, "free": [], "never": [], "text": text, **{how: [] for how in HOW}}
        for rule in filter(None, (part.strip() for part in rules.split(";"))):
            word, about = rule.split(" ", 1)
            if word in HOW:
                now[word] = known(where, about.split(), "types")
            elif word == "status":
                now["statuses"] = known(where, about.split(), "statuses")
            elif word == "choose":
                how, many, *choice = about.split()
                now["choose"] = {"how": how, "many": int(many), "from": known(where, choice, "types")}
            elif word in ("free", "never"):
                now[word].append(about)
            else:
                sys.exit(f"{where}: nobody knows what {word} means")
        npcs["species"][name] = now
    elif what == "rank": # Each number may be n, for as many soldiers as it replaces, which the game reads as -1.
        name, *many, text = parts(where, rest, 7)
        hp, mp, skills, turns, initiative = (-1 if one == "n" else int(one) for one in many)
        npcs["ranks"].append({"name": name, "hp": hp, "mp": mp, "skills": skills, "turns": turns, "initiative": initiative, "text": text})
    elif what == "villain":
        name, points, text = parts(where, rest, 3)
        npcs["villains"].append({"name": name, "points": int(points), "text": text})
    elif what == "villain use":
        name, text = parts(where, rest, 2)
        npcs["villain_uses"].append({"name": name, "text": text})
    elif what.startswith("- "):
        most, text = parts(where, rest, 2)
        npcs["skills"].append({"name": what[2:].strip(), "most": int(most), "text": text, "gives": {}, "options": [], "types": {}, "statuses": 0,
                               "for": "", "differ": False, "page": "", "ideas": []})
    elif what == "+ option":
        name, gives = parts(where, rest, 2)
        npcs["skills"][-1]["options"].append({"name": name, "gives": numbers(gives)})
    elif what == "+ gives":
        npcs["skills"][-1]["gives"] = numbers(rest)
    elif what == "+ types":
        how, many = parts(where, rest, 2)
        npcs["skills"][-1]["types"] = {"how": how, "many": int(many)}
    elif what == "+ statuses":
        npcs["skills"][-1]["statuses"] = int(rest)
    elif what in ("+ for", "+ page"):
        npcs["skills"][-1][what[2:]] = rest
    elif what == "+ idea":
        npcs["skills"][-1]["ideas"].append(rest)
    elif what == "spell":
        name, cost, target, lasts, damage, statuses, text = parts(where, rest, 7)
        many, *choice = statuses.split() or ["0"]
        npcs["spells"].append({"name": name.rstrip("*"), "offensive": name.endswith("*"), "mp": int(cost.replace("xT", "")), "each": "xT" in cost,
                               "target": target, "lasts": lasts, "deals": bool(damage), "flat": damage.startswith("="), "damage": int(damage.lstrip("=") or 0),
                               "status_many": int(many), "status_from": known(where, choice, "statuses"), "text": text, "needs_level": 0, "needs_rank": False})
    elif what == "+ needs":
        least, ranked = parts(where, rest, 2)
        npcs["spells"][-1].update({"needs_level": int(least), "needs_rank": ranked == "ranked"})
    elif what == "quality":
        name, on, text, gives = parts(where, rest, 4)
        now = {"name": name, "on": on.split(), "text": text, "gives": {}, "types": {}, "statuses": 0, **{how: [] for how in HOW}}
        for one in gives.split():
            key, value = one.split("=")
            if key == "types":
                how, many = value.split(":")
                now["types"] = {"how": how, "many": int(many)}
            elif key == "statuses":
                now["statuses"] = len(npcs["statuses"]) if value == "all" else int(value)
            elif key in HOW:
                now[key] = known(where, value.split(","), "types")
            else:
                now["gives"][key] = int(value)
        npcs["qualities"].append(now)
    elif line.strip() == "+ differ":
        npcs["skills"][-1]["differ"] = True
    else:
        sys.exit(f"{where}: nobody knows what {what} means")
if os.path.exists(f"{START}/monsters.json"):
    with open(f"{START}/monsters.json", encoding="utf-8") as file:
        npcs["starts"] = json.load(file)
for title in npcs["spells_from"]:
    if title not in book["abilities"]:
        sys.exit(f"npcs.txt: there is no list called {title}")
book["npcs"] = npcs

for name, one in book["classes"].items():
    for skill in one["skills"]:
        if "learns" in skill and skill["learns"]["list"] not in book["abilities"]:
            sys.exit(f"{name}: there is no list called {skill['learns']['list']}")
for weapon in book["weapons"]:
    if weapon["kind"] not in book["kinds"]:
        sys.exit(f"{weapon['name']}: there is no kind called {weapon['kind']}")
with open(GOAL, "w", encoding="utf-8", newline="\n") as file:
    json.dump(book, file, ensure_ascii=False, indent=1)
print(f"{len(book['classes'])} classes, {sum(len(one['skills']) for one in book['classes'].values())} skills, "
      f"{sum(map(len, book['abilities'].values()))} abilities, {sum(len(book[k]) for k in ('weapons', 'armor', 'shields', 'supplies'))} items, "
      f"{len(npcs['species'])} species, {len(npcs['skills'])} NPC skills, {len(npcs['spells'])} NPC spells, {len(npcs['qualities'])} qualities")
