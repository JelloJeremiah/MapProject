"""Turns the lists in rules/making into rules/rulebook.json, which the game reads (scripts/rules/rulebook.gd).

    python tools/rulebook/make.py            (from the project's folder)
    python tools/rulebook/make.py FROM TO    (other places)

The lists hold a game's classes, abilities and items, so they stay in rules/, which Git ignores.
Each file explains its own columns at the top. tests/rulebook_sample is a small made-up example.
"""
import json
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
        _, name, cost, text = parts(where, line, 4)
        book["supplies"].append({"name": name, "cost": int(cost), "text": text})
    elif what == "kind":
        _, name, reach, die, least, moves, text = parts(where, line, 7)
        book["kinds"][name] = {"reach": int(reach), "die": die, "least": int(least), "moves": int(moves), "text": text}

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
      f"{sum(map(len, book['abilities'].values()))} abilities, {sum(len(book[k]) for k in ('weapons', 'armor', 'shields', 'supplies'))} items")
