class_name ActionRules
extends RefCounted
## What somebody can do with their turn in a fight, read from their sheet, and what comes of it.
## Knows no class, spell or item by name: whatever the words of the rulebook say in a way it understands, it does by itself.
## Everything else is shown as words, for the table to play out.

## One thing somebody can do. `what` is attack, spell, item, skill, guard, hinder, study, objective or other.
## `against` is what the check has to reach: defense, magic_defense, a fixed `level`, somebody's check (opposed), or nothing (open).
## `price` is the Attribute whose die is rolled and lost as HP. `follow` is the free attack it grants (see FOLLOW), and `then` a second
## strike of the same action. A `free` one takes no action: `by` makes it, only on `at` if that is set, for the entry `id` in Battle.follows.
## `reach` is how many squares away, and how near is too near. x = -1 is anywhere in sight. `needs` and `many` count targets.
const NEW: Dictionary = {"what": "", "name": "", "text": "", "rolls": false, "first": "dexterity", "second": "insight", "free_dice": false,
		"bonus": 0, "against": "", "level": 10, "needs": 0, "many": 0, "reach": Vector2i(-1, 0), "apart": 0, "melee": false, "selfish": false, "helps": false,
		"deals": false, "flat": false, "damage": 0, "type": "", "types": [], "ignores": false, "drains": 0, "no_high": false,
		"statuses": [], "choose_status": [], "hp": 0, "back": 0, "cure": 0, "mp": 0, "each": false, "ip": 0, "then": {},
		"kind": "", "price": "", "follow": {}, "free": false, "by": "", "at": "", "id": 0}
## A free attack: who makes it (self, ally or target), what the weapon must be (melee, ranged or its kinds) and what is different about it.
## `rolled` adds the HP paid to the damage. `when` is what an ability that takes no action waits for: acted, guards, attacked, missed or falls.
const FOLLOW: Dictionary = {"who": "self", "weapon": [], "bonus": 0, "damage": 0, "rolled": false, "no_high": false, "harmless": false,
		"type": "", "types": [], "when": "", "even": false}
const NORMAL_LEVEL: int = 10
const CRITICAL_FROM: int = 6
const GUARD_BONUS: int = 2
## The check to learn about somebody, and what each result tells.
const STUDY: Array[int] = [10, 13, 16]


static func _new(what: String, title: String, more: Dictionary) -> Dictionary:
	var made := NEW.duplicate(true)
	made["what"] = what
	made["name"] = title
	made.merge(more, true)
	return made


# --- What somebody can do ---

static func attacks_of(sheet: CharacterSheet) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for one in NpcRules.all_attacks(sheet) if sheet.is_npc else _weapons_of(sheet):
		var many := RegEx.create_from_string("multi \\((\\d+)\\)").search(one["effects"])
		found.append(_new("attack", one["name"], {"text": one["effects"], "rolls": true, "first": one["first"], "second": one["second"], "bonus": one["hit"],
				"against": "defense", "needs": 1, "many": maxi(int(many.get_string(1)), 1) if many != null else 1, "reach": one["reach"], "melee": not one["ranged"], "kind": str(one.get("kind", "")),
				"deals": one["deals"], "damage": one["deal"], "type": one["type"], "statuses": statuses_in(one["effects"])}))
	var held := sheet.worn().filter(func(item: Dictionary) -> bool: return item["type"] == "weapon")
	if held.size() == 2 and held[0].get("kind", "") == held[1].get("kind", "") and str(held[0].get("kind", "")) != "":
		var pair := found.slice(-2) # Two alike: both strike, but the higher die counts for nothing.
		var second: Dictionary = pair[1].duplicate(true)
		var both: Dictionary = pair[0].duplicate(true)
		for one: Dictionary in [both, second]:
			one["many"] = 1
			one["no_high"] = true
			one["text"] = ("The higher die counts as 0. " + str(one["text"])).strip_edges()
		second["name"] = "%s, second strike" % second["name"]
		both["name"] = "Both: %s, then %s" % [pair[0]["name"], pair[1]["name"]]
		both["then"] = second
		found.append(both)
	return found


## The weapons in a player's hands, like NpcRules.all_attacks. Without any, whatever is typed on the sheet.
static func _weapons_of(sheet: CharacterSheet) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item in sheet.worn():
		if item["type"] != "weapon":
			continue
		var kind := Rulebook.kind(str(item.get("kind", "")))
		var words: Array[String] = [str(kind.get("text", "")), str(NpcRules.quality_of(item).get("text", "")), str(item.get("quality_text", ""))]
		var is_ranged: bool = item.get("ranged", false)
		found.append({"name": item["name"], "kind": item.get("kind", ""), "ranged": is_ranged, "first": item["accuracy_first"], "second": item["accuracy_second"], "deals": true,
				"hit": int(item["accuracy_bonus"]) + sheet._from_skills("ranged" if is_ranged else "melee"), "deal": int(item["damage_bonus"]), "type": item.get("damage_type", ""),
				"reach": NpcRules._reach(sheet, kind) if not kind.is_empty() else Vector2i(1, 0), "effects": " ".join(words.filter(func(part: String) -> bool: return part != ""))})
	if found.is_empty():
		found.append({"name": sheet.weapon, "ranged": false, "first": sheet.accuracy_first, "second": sheet.accuracy_second, "deals": true,
				"hit": sheet.attack_bonus(), "deal": sheet.attack_damage(), "type": "", "reach": sheet.reach(), "effects": ""})
	for one in found:
		if one["type"] == "" and not Rulebook.npc_list("types").is_empty():
			one["type"] = Rulebook.npc_list("types")[0]
	return found


static func spells_of(sheet: CharacterSheet) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for one in NpcRules.all_spells(sheet):
		found.append(_spell(sheet, one))
	for list: String in sheet.learned:
		if list in Rulebook.npc_list("spells_from"):
			for one: Dictionary in Rulebook.abilities(list):
				if sheet.knows(list, one["name"]):
					found.append(_spell(sheet, Rulebook.npc_spell(one)))
	return found


static func _spell(sheet: CharacterSheet, one: Dictionary) -> Dictionary:
	var text := str(one.get("effects", one["text"]))
	var target := str(one["target"]).to_lower()
	var many := 3 if "three" in target else (1 if target == "one creature" else (99 if target.begins_with("any creature") else 0))
	var drained := RegEx.create_from_string("^It loses higher die \\+ (\\d+) MP").search(text)
	var statuses: Array = (one.get("statuses", []) as Array).duplicate()
	for status in statuses_in(text):
		if not status in statuses:
			statuses.append(status)
	return _new("spell", one["name"], {"text": text, "rolls": one["offensive"], "first": one.get("first", "insight"), "second": "willpower", "bonus": one.get("hit", 0),
			"against": "magic_defense" if one["offensive"] else "", "needs": mini(many, 1), "many": many, "reach": Vector2i(sheet.die("willpower"), 0),
			"apart": sheet.die("insight") if many > 1 else 0, "selfish": target == "self", "helps": not one["offensive"] and not one.get("deals", false),
			"deals": one.get("deals", false), "flat": one.get("flat", false), "damage": one.get("deal", one.get("damage", 0)), "type": one.get("type", ""),
			"ignores": text.to_lower().begins_with("ignoring resistances"), "drains": int(drained.get_string(1)) if drained != null else 0,
			"statuses": statuses, "hp": healing_in(text, sheet.level), "cure": 99 if text.begins_with("Recover from all status effects") else 0,
			"mp": one["mp"], "each": one["each"], "follow": follow_in(text)})


## Skills that take an action, and abilities from lists that are no spells.
static func skills_of(sheet: CharacterSheet) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for title: String in sheet.classes:
		for skill: Dictionary in Rulebook.skills_of(title):
			var level := sheet.skill_level(title, skill["name"])
			if level > 0 and str(skill["text"]).contains("Action"):
				found.append(_skill(skill["name"], Rulebook.words(skill["text"], level)))
	for one: Dictionary in sheet.npc_skills:
		if Rulebook.npc_part("skills", one["name"]).get("page", "") == "action":
			found.append(_skill(one["title"] if one["title"] != "" else one["name"], one["text"]))
	for list: String in sheet.learned:
		if not list in Rulebook.npc_list("spells_from"):
			for one: Dictionary in Rulebook.abilities(list):
				if sheet.knows(list, one["name"]):
					var made := _skill(one["name"], one["text"])
					made["mp"] = one["mp"]
					found.append(made)
	return found


static func _skill(title: String, text: String) -> Dictionary:
	var made := _new("skill", title, {"text": text, "follow": follow_in(text)})
	if made["follow"].get("who", "") == "ally":
		made.merge({"needs": 1, "many": 1, "helps": true}, true)
	var price := RegEx.create_from_string("roll your (\\w+) die and lose that much HP").search(text)
	if price != null and price.get_string(1).to_lower() in CharacterSheet.ATTRIBUTES:
		made["price"] = price.get_string(1).to_lower()
	var cost := RegEx.create_from_string("Action[^:.]*?, (\\d+) MP").search(text)
	if cost != null:
		made["mp"] = int(cost.get_string(1))
	var dice := RegEx.create_from_string("(DEX|INS|MIG|WLP) \\+ (DEX|INS|MIG|WLP)(?: with \\+(\\d+))?").search(text)
	if dice != null:
		made["rolls"] = true
		made["first"] = CharacterSheet.SHORT.find_key(dice.get_string(1))
		made["second"] = CharacterSheet.SHORT.find_key(dice.get_string(2))
		made["bonus"] = int(dice.get_string(3))
		made["against"] = "opposed" if "opposed" in text else ("magic_defense" if "against Magic Defense" in text else ("defense" if "against Defense" in text else ""))
		if made["against"] != "":
			made["needs"] = 1
			made["many"] = 1
		made["statuses"] = statuses_in(text)
	return made


# --- Free attacks ---

## The free attack these words grant, like FOLLOW, or nothing.
static func follow_in(text: String) -> Dictionary:
	var found := RegEx.create_from_string("(?i)(?:\\bmakes? |: |^)(?:a|one last) free (?:(\\w+(?: or \\w+)*) )?attack\\b(?! with one disabled)").search(text)
	if found == null:
		return {}
	var made := FOLLOW.duplicate(true)
	if found.get_string(1) != "":
		made["weapon"] = Array(found.get_string(1).to_lower().split(" or "))
	if RegEx.create_from_string("(?i)\\bally\\b[^.]*\\bmakes a free").search(text) != null:
		made["who"] = "ally"
	elif "The target makes a free" in text:
		made["who"] = "target"
	var after := text.substr(found.get_start())
	var bonus := RegEx.create_from_string("^[^.]*? with \\+(\\d+)").search(after)
	made["bonus"] = int(bonus.get_string(1)) if bonus != null else 0
	var more := RegEx.create_from_string("extra damage equal to the roll(?: plus (\\d+))?").search(after)
	if more != null:
		made["rolled"] = true
		made["damage"] = int(more.get_string(1))
	made["no_high"] = "counting the higher die as 0" in after
	made["harmless"] = "deals no damage" in after
	var dealt := RegEx.create_from_string("(?:The weapon deals ([\\w, ]+?) damage|All its damage is (\\w+))").search(text)
	if dealt != null:
		for word in (dealt.get_string(1) + dealt.get_string(2)).replace(",", "").split(" ", false):
			if word in Rulebook.npc_list("types"):
				made["types"].append(word)
		made["type"] = made["types"][0] if not made["types"].is_empty() else ""
	if text.begins_with("After an enemy's melee attack"):
		made["when"] = "attacked"
		made["even"] = "even result" in text
	elif text.begins_with("After a melee attack misses"):
		made["when"] = "missed"
	elif text.begins_with("At 0 HP"):
		made["when"] = "falls"
	elif text.begins_with("Guarding "):
		made["when"] = "guards"
	elif text.begins_with("After ") and not text.begins_with("After an "):
		made["when"] = "acted"
	return made


## Abilities that take no action but grant a free attack once something has happened: {title, text, rule}.
static func waiting_for(sheet: CharacterSheet, when: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for title: String in sheet.classes:
		for skill: Dictionary in Rulebook.skills_of(title):
			var level := sheet.skill_level(title, skill["name"])
			if level > 0:
				found.append({"title": skill["name"], "text": Rulebook.words(skill["text"], level)})
	for one: Dictionary in sheet.npc_skills:
		found.append({"title": one["title"] if one["title"] != "" else one["name"], "text": one["text"]})
	for one in found:
		one["rule"] = follow_in(one["text"])
	return found.filter(func(one: Dictionary) -> bool: return one["rule"].get("when", "") == when)


## The attacks somebody can choose from for a free attack. Never both weapons at once: that belongs to the Attack action.
static func free_attacks(sheet: CharacterSheet, rule: Dictionary, title: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for one in attacks_of(sheet):
		var weapon: Array = rule["weapon"]
		if not one["then"].is_empty() or not (weapon.is_empty() or ("melee" if one["melee"] else "ranged") in weapon or str(one["kind"]).to_lower() in weapon):
			continue
		one["name"] = "%s (%s)" % [one["name"], title]
		one["bonus"] += int(rule["bonus"])
		one["damage"] += int(rule["damage"])
		one["no_high"] = one["no_high"] or rule["no_high"]
		one["deals"] = one["deals"] and not rule["harmless"]
		if rule["type"] != "":
			one["type"] = rule["type"]
			one["types"] = rule["types"].duplicate()
		one["free"] = true
		found.append(one)
	return found


static func supplies() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for one: Dictionary in Rulebook.book().get("supplies", []):
		var reach := str(one.get("reach", ""))
		var damage := int(one.get("damage", 0))
		var types: Array = one.get("types", [])
		found.append(_new("item", one["name"], {"text": one["text"], "ip": int(one["cost"]), "needs": 0 if reach == "" else 1, "many": 0 if reach == "" else 1,
				"reach": Vector2i(1 if reach == "near" else -1, 0), "helps": damage == 0, "deals": damage > 0, "flat": true, "damage": damage,
				"types": types, "type": types[0] if not types.is_empty() else "", "hp": int(one.get("hp", 0)), "back": int(one.get("mp", 0)), "cure": int(one.get("cure", 0))}))
	return found


static func guard(sheet: CharacterSheet) -> Dictionary:
	var has_shield := sheet.worn().any(func(item: Dictionary) -> bool: return item["type"] == "shield")
	return _new("guard", "Guard", {"text": "Until your next turn you resist all damage and get +%d to Opposed Checks. You may also cover somebody beside you: no melee attack can be aimed at them." % GUARD_BONUS,
			"many": 1, "reach": Vector2i(2 if has_shield else 1, 0), "helps": true})


static func hinder() -> Dictionary:
	var simple := Rulebook.npc_list("statuses").filter(func(status: String) -> bool: return Rulebook.status_dice(status).size() == 1)
	return _new("hinder", "Hinder", {"text": "Say how: a feint, a distraction, a cutting remark. The DM chooses the dice that fit.", "rolls": true, "free_dice": true,
			"against": "fixed", "needs": 1, "many": 1, "choose_status": simple})


static func study() -> Dictionary:
	return _new("study", "Study", {"text": "Say what you want to know. The better the result, the more you learn: from %d, %d and %d." % STUDY, "rolls": true, "free_dice": true,
			"first": "insight", "second": "insight", "many": 1})


static func objective() -> Dictionary:
	return _new("objective", "Objective", {"text": "Work toward a goal: sneak past, talk them down, bring down the bridge. Choose somebody if they stand in your way; otherwise the DM says how hard it is.",
			"rolls": true, "free_dice": true, "against": "fixed", "many": 1})


static func other() -> Dictionary:
	return _new("other", "Something else", {"text": "Say what you do. The DM says which dice fit and how hard it is.", "rolls": true, "free_dice": true, "against": "fixed"})


## The status effects these words plainly cause. "slow or weak" is a choice, so it is left to the table.
static func statuses_in(text: String) -> Array[String]:
	var found: Array[String] = []
	var pattern := RegEx.create_from_string("(?:^|[.:] )(?:The target|Each target|The targets|The loser) (?:suffers?|is|are) (\\w+)(?: and (\\w+))?(?=[.,]|$| and)")
	for one in pattern.search_all(text):
		for index: int in [1, 2]:
			if one.get_string(index) in Rulebook.npc_list("statuses"):
				found.append(one.get_string(index))
	return found


## "Recover 40 HP, 50 from level 20."
static func healing_in(text: String, level: int) -> int:
	var first := RegEx.create_from_string("^Recovers? (\\d+) HP[^.]*").search(text)
	if first == null:
		return 0
	var heals := int(first.get_string(1))
	for more in RegEx.create_from_string("(\\d+) (?:from|at) level (\\d+)").search_all(first.get_string()):
		if level >= int(more.get_string(2)):
			heals = int(more.get_string(1))
	return heals


# --- What comes of it ---

## Two dice and a bonus. The same number twice, from 6 up, always succeeds, and two ones never do.
static func judge(rolls: Array[Vector2i], bonus: int) -> Dictionary:
	var one := rolls[0].y
	var two := rolls[1].y
	return {"total": one + two + bonus, "high": maxi(one, two), "critical": one == two and one >= CRITICAL_FROM, "fumble": one == 1 and two == 1}


static func reaches(result: Dictionary, level: int) -> bool:
	return result["critical"] or (not result["fumble"] and result["total"] >= level)


## Whether the first beats the second. 0 is a draw, which is rolled again.
static func compare(one: Dictionary, two: Dictionary) -> int:
	var worth := func(result: Dictionary) -> int: return 1000 if result["critical"] else (-1000 if result["fumble"] else int(result["total"]))
	return signi(worth.call(one) - worth.call(two))


## How somebody takes a type of damage: one of NpcRules.HOW, or nothing. Guarding resists everything.
static func takes(sheet: CharacterSheet, type: String, guards: bool, ignores: bool = false) -> String:
	var how: String = NpcRules.affinities(sheet).get(type, "")
	if guards:
		how = "resistant" if how == "" else ("" if how == "vulnerable" else how)
	return "" if ignores and how == "resistant" else how


## The HP lost, or won if it is below 0.
static func suffered(amount: int, how: String) -> int:
	match how:
		"vulnerable":
			return amount * 2
		"resistant":
			return floori(amount / 2.0)
		"immune":
			return 0
		"absorbs":
			return -amount
	return amount


## How far a goal comes along: one section of a Clock, and more for beating what was needed by 3 or 6.
static func progress(beaten_by: int) -> int:
	return 1 + clampi(floori(beaten_by / 3.0), 0, 2)


## What a Study check tells about somebody.
static func learned_from(sheet: CharacterSheet, total: int) -> Array[String]:
	var found: Array[String] = []
	if total >= STUDY[0]:
		var who: Array[String] = ["Level %d" % sheet.level]
		for part: String in [NpcRules.rank_name(sheet), sheet.species]:
			if part.strip_edges() != "":
				who.append(part)
		found.append("%s. At most %d HP and %d MP." % [", ".join(who), sheet.most_hp(), sheet.most_mp()])
	if total >= STUDY[1]:
		var dice: Array[String] = []
		for attribute in CharacterSheet.ATTRIBUTES:
			dice.append("%s d%d" % [CharacterSheet.SHORT[attribute], int(sheet.get(attribute))])
		found.append("%s. Defense %d, Magic Defense %d." % [", ".join(dice), sheet.defense(), sheet.magic_defense()])
		var known: Array[String] = []
		var affinities := NpcRules.affinities(sheet)
		for how in NpcRules.HOW:
			var types := affinities.keys().filter(func(type: String) -> bool: return affinities[type] == how)
			if not types.is_empty():
				known.append("%s: %s" % [{"vulnerable": "Vulnerable to", "resistant": "Resists", "immune": "Immune to", "absorbs": "Absorbs"}[how], ", ".join(types)])
		if sheet.traits != "":
			known.append("Traits: " + sheet.traits)
		if not known.is_empty():
			found.append(". ".join(known) + ".")
	if total >= STUDY[2]:
		var names: Array[String] = []
		for one in attacks_of(sheet) + spells_of(sheet):
			names.append(one["name"])
		found.append("Attacks and spells: %s." % ", ".join(names))
	return found
