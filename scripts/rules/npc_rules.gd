class_name NpcRules
extends RefCounted
## How the sheet of an NPC adds up: species, skills, rank, vulnerabilities, attacks and spells.
## Species, skills and so on come from the Rulebook, so nothing here knows any of them by name. CharacterSheet holds what was chosen.

const NEW_SKILL: Dictionary = {"name": "", "option": 0, "types": [], "statuses": [], "source": "", "title": "", "text": ""}
## `damage` is added to the higher die. `kind` is a kind of weapon that says how far it reaches, or nothing, and then `squares` does.
const NEW_ATTACK: Dictionary = {"name": "New attack", "ranged": false, "first": "dexterity", "second": "might", "bonus": 0,
		"deals": true, "damage": 5, "type": "", "kind": "", "squares": 1, "text": ""}
## `from` is the spell it was made of. `flat` damage has no die. `status_many` of `status_from` are to be chosen.
const NEW_SPELL: Dictionary = {"name": "New spell", "from": "", "offensive": false, "mp": 10, "each": false, "first": "insight", "target": "One creature", "lasts": "Instantaneous",
		"deals": false, "flat": false, "damage": 0, "type": "", "status_many": 0, "status_from": [], "statuses": [], "needs_level": 0, "needs_rank": false, "text": ""}
const NAME: Dictionary = {}
## The lists of a sheet that belong to this, and what each thing in them looks like. NAME: only words.
const LISTS: Dictionary[StringName, Dictionary] = {&"npc_skills": NEW_SKILL, &"attacks": NEW_ATTACK, &"spells": NEW_SPELL, &"vulnerable": NAME, &"species_picks": NAME, &"statuses": NAME}
## From weak to strong. The strongest one counts, but being vulnerable and resistant at once is neither.
const HOW: Array[String] = ["vulnerable", "resistant", "immune", "absorbs"]
const LOWEST_LEVEL: int = 5
const BASE_DAMAGE: int = 5
const TRAITS: int = 4
const RANGED_SQUARES: int = 8


# --- Keeping it whole ---

## Everything in a list as it should be, so a damaged or older file cannot break a sheet. Also turns the numbers of a file back into whole ones.
static func whole_list(list: Array, like: Dictionary) -> Array:
	var made: Array = []
	for one: Variant in list:
		if like.is_empty():
			if one is String:
				made.append(one)
		elif one is Dictionary:
			made.append(_whole(one, like))
	return made


static func _whole(one: Dictionary, like: Dictionary) -> Dictionary:
	var made := {}
	for key: String in like:
		var value: Variant = one.get(key)
		if like[key] is int and (value is int or value is float):
			made[key] = int(value)
		elif like[key] is Array and value is Array:
			made[key] = whole_list(value, NAME)
		elif typeof(value) == typeof(like[key]) and not (key in ["first", "second"] and not value in CharacterSheet.ATTRIBUTES):
			made[key] = value
		else:
			made[key] = like[key].duplicate() if like[key] is Array else like[key]
	return made


## The one weapon of an older sheet, or of a player character, as an attack.
static func attack_from(saved: Dictionary) -> Dictionary:
	var is_bare: bool = saved.get("weapon", "Unarmed") == "Unarmed" and int(saved.get("damage_bonus", 0)) == 0
	return _whole({"name": saved.get("weapon", "Unarmed"), "first": saved.get("accuracy_first"), "second": saved.get("accuracy_second"),
			"bonus": saved.get("accuracy_bonus", 0), "damage": BASE_DAMAGE if is_bare else saved.get("damage_bonus", BASE_DAMAGE)}, NEW_ATTACK)


# --- What was chosen ---

static func species_of(sheet: CharacterSheet) -> Dictionary:
	return Rulebook.npc_part("species", sheet.species)


## The lowest rank, unless another was chosen.
static func rank_of(sheet: CharacterSheet) -> Dictionary:
	var found := Rulebook.npc_part("ranks", sheet.rank)
	return found if not found.is_empty() or Rulebook.npc_list("ranks").is_empty() else Rulebook.npc_list("ranks")[0]


static func is_lowest_rank(sheet: CharacterSheet) -> bool:
	return Rulebook.npc_list("ranks").is_empty() or rank_of(sheet) == Rulebook.npc_list("ranks")[0]


## Whether the rank stands for as many soldiers as the DM chooses.
static func counts_soldiers(sheet: CharacterSheet) -> bool:
	return int(rank_of(sheet).get("turns", 1)) < 0


static func from_rank(sheet: CharacterSheet, what: String) -> int:
	var many := int(rank_of(sheet).get(what, 0))
	return sheet.replaces if many < 0 else many


## By how much the rank multiplies HP or MP.
static func times(sheet: CharacterSheet, what: String) -> int:
	return maxi(from_rank(sheet, what), 1)


static func rank_name(sheet: CharacterSheet) -> String:
	var title := str(rank_of(sheet).get("name", ""))
	return "%s %d" % [title, sheet.replaces] if counts_soldiers(sheet) else title


## The names of all its skills, also those the species gives for free.
static func has_skill(sheet: CharacterSheet, title: String) -> bool:
	return title in species_of(sheet).get("free", []) or sheet.npc_skills.any(func(one: Dictionary) -> bool: return one["name"] == title)


## The numbers one skill gives, with the option that was chosen.
static func gives_of(one: Dictionary) -> Dictionary:
	var rule := Rulebook.npc_part("skills", one["name"])
	var options: Array = rule.get("options", [])
	return options[clampi(one["option"], 0, options.size() - 1)]["gives"] if not options.is_empty() else rule.get("gives", {})


static func quality_of(item: Dictionary) -> Dictionary:
	return Rulebook.npc_part("qualities", str(item.get("quality", "")))


## Everything that skills and the qualities of worn things add to one number. Nothing for players.
static func total(sheet: CharacterSheet, what: String) -> int:
	if not sheet.is_npc:
		return 0
	var sum := 0
	for one: Dictionary in sheet.npc_skills:
		if Rulebook.npc_part("skills", one["name"]).get("for", "") == "": # The others belong to one attack or spell.
			sum += int(gives_of(one).get(what, 0))
	for title: String in species_of(sheet).get("free", []):
		sum += int(Rulebook.npc_part("skills", title).get("gives", {}).get(what, 0))
	for item in sheet.worn():
		sum += int(quality_of(item).get("gives", {}).get(what, 0))
	return sum


## What skills add to one attack or spell alone.
static func _total_for(sheet: CharacterSheet, source: String, what: String) -> int:
	var sum := 0
	for one: Dictionary in sheet.npc_skills:
		if one["source"] == source and Rulebook.npc_part("skills", one["name"]).get("for", "") != "":
			sum += int(gives_of(one).get(what, 0))
	return sum


# --- How many skills ---

static func skills_allowed(sheet: CharacterSheet) -> int:
	return int(species_of(sheet).get("skills", 0)) + floori(sheet.level / 10.0) + from_vulnerabilities(sheet) + from_rank(sheet, "skills")


## Every vulnerability buys a skill, and the one to the most common damage type two.
static func from_vulnerabilities(sheet: CharacterSheet) -> int:
	var sum := 0
	for type: String in sheet.vulnerable:
		sum += 2 if type == Rulebook.npc_list("types").front() else 1
	return sum


static func skills_used(sheet: CharacterSheet) -> int:
	return sheet.npc_skills.size() + sheet.levels_used()


static func spells_allowed(sheet: CharacterSheet) -> int:
	return total(sheet, "spells")


# --- Damage types and status effects ---

## How it takes each type of damage: one of HOW, or nothing.
static func affinities(sheet: CharacterSheet) -> Dictionary[String, String]:
	var found := _affinities_from(sheet, true)
	var made: Dictionary[String, String] = {}
	for type: String in Rulebook.npc_list("types"):
		made[type] = ""
		for how in HOW:
			if type in found[how]:
				made[type] = how
		if made[type] == "resistant" and type in found["vulnerable"]:
			made[type] = ""
	return made


## Every type named by anything, under each of HOW.
static func _affinities_from(sheet: CharacterSheet, with_skills: bool) -> Dictionary:
	var kind := species_of(sheet)
	var found := {}
	for how in HOW:
		found[how] = (kind.get(how, []) as Array).duplicate()
	var choose: Dictionary = kind.get("choose", {})
	if not choose.is_empty():
		found[choose["how"]].append_array(sheet.species_picks)
	found["vulnerable"].append_array(sheet.vulnerable)
	if with_skills:
		for one: Dictionary in sheet.npc_skills:
			var types: Dictionary = Rulebook.npc_part("skills", one["name"]).get("types", {})
			if not types.is_empty():
				found[types["how"]].append_array(one["types"])
	for item in sheet.worn():
		var quality := quality_of(item)
		for how in HOW:
			found[how].append_array(quality.get(how, []))
		if not (quality.get("types", {}) as Dictionary).is_empty():
			found[quality["types"]["how"]].append_array(item.get("quality_types", []))
	return found


## The status effects it cannot suffer.
static func immunities(sheet: CharacterSheet) -> Array[String]:
	var found: Array = (species_of(sheet).get("statuses", []) as Array).duplicate()
	for one: Dictionary in sheet.npc_skills:
		if int(Rulebook.npc_part("skills", one["name"]).get("statuses", 0)) > 0:
			found.append_array(one["statuses"])
	for item in sheet.worn():
		var many := int(quality_of(item).get("statuses", 0))
		if many > 0:
			found.append_array(Rulebook.npc_list("statuses") if many >= Rulebook.npc_list("statuses").size() else item.get("quality_statuses", []))
	var made: Array[String] = []
	for status: String in Rulebook.npc_list("statuses"):
		if status in found:
			made.append(status)
	return made


# --- Attacks and spells, with everything counted ---

static func _level_bonus(sheet: CharacterSheet) -> int:
	return floori(sheet.level / 10.0)


static func _level_damage(sheet: CharacterSheet) -> int:
	return mini(floori(sheet.level / 20.0), 3) * 5


## What was typed for each attack, and then what it comes to: `hit`, `deal`, `reach` and `effects`. Weapons in its hands are attacks too.
static func all_attacks(sheet: CharacterSheet) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for one: Dictionary in sheet.attacks:
		var made := one.duplicate(true)
		var kind := Rulebook.kind(one["kind"])
		made["reach"] = _reach(sheet, kind) if not kind.is_empty() else Vector2i(one["squares"], 0)
		made["armed"] = false
		found.append(made)
	for item in sheet.worn():
		if item["type"] == "weapon":
			var kind := Rulebook.kind(str(item.get("kind", "")))
			var words: Array[String] = [str(kind.get("text", "")), str(quality_of(item).get("text", "")), str(item.get("quality_text", ""))]
			found.append({"name": item["name"], "ranged": item.get("ranged", false), "first": item["accuracy_first"], "second": item["accuracy_second"],
					"bonus": int(item["accuracy_bonus"]), "deals": true, "damage": int(item["damage_bonus"]), "type": item.get("damage_type", ""),
					"text": " ".join(words.filter(func(part: String) -> bool: return part != "")), "reach": _reach(sheet, kind) if not kind.is_empty() else Vector2i(1, 0), "armed": true})
	for one in found:
		if one["type"] == "" and not Rulebook.npc_list("types").is_empty():
			one["type"] = Rulebook.npc_list("types")[0]
		var way := "ranged" if one["ranged"] else "melee"
		one["hit"] = one["bonus"] + _level_bonus(sheet) + total(sheet, "accuracy") + sheet._from_skills(way)
		one["deal"] = one["damage"] + _level_damage(sheet) + _total_for(sheet, one["name"], "damage") + (total(sheet, way + "_damage") if one["armed"] else 0)
		one["effects"] = _effects(sheet, one)
	return found


static func _reach(sheet: CharacterSheet, kind: Dictionary) -> Vector2i:
	return Vector2i(int(kind["reach"]) + (sheet.die(kind["die"]) if kind["die"] in CharacterSheet.ATTRIBUTES else 0), int(kind["least"]))


## Its own words, and those of the skills that belong to it.
static func _effects(sheet: CharacterSheet, one: Dictionary) -> String:
	var words: Array[String] = [one["text"]]
	for skill: Dictionary in sheet.npc_skills:
		if skill["source"] == one["name"] and Rulebook.npc_part("skills", skill["name"]).get("for", "") != "":
			words.append(skill["text"])
	return " ".join(words.filter(func(part: String) -> bool: return part != ""))


## The same for spells: `hit` is added to the Magic Check.
static func all_spells(sheet: CharacterSheet) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for one: Dictionary in sheet.spells:
		var made := one.duplicate(true)
		made["hit"] = _level_bonus(sheet) + total(sheet, "magic")
		made["deal"] = one["damage"] + _level_damage(sheet) + total(sheet, "spell_damage") + _total_for(sheet, one["name"], "damage")
		made["effects"] = _effects(sheet, one)
		found.append(made)
	return found


static func most_up(sheet: CharacterSheet) -> int:
	return int(Rulebook.npc_part("villains", sheet.villain).get("points", 0))


static func up(sheet: CharacterSheet) -> int:
	return clampi(most_up(sheet) - sheet.up_lost, 0, most_up(sheet))


## Everything an attack or spell can be called on this sheet, for skills that belong to one of them. `what` is "attack", "spell" or "any".
static func sources(sheet: CharacterSheet, what: String) -> Array[String]:
	var names: Array[String] = []
	if what != "spell":
		for one in all_attacks(sheet):
			names.append(one["name"])
	if what != "attack":
		for one: Dictionary in sheet.spells:
			names.append(one["name"])
	return names


# --- What does not follow the rules ---

static func problems(sheet: CharacterSheet) -> Array[String]:
	var found: Array[String] = []
	if Rulebook.npcs().is_empty():
		return found
	var kind := species_of(sheet)
	if sheet.level < LOWEST_LEVEL:
		found.append("NPCs are at least level %d." % LOWEST_LEVEL)
	if kind.is_empty():
		found.append("No Species chosen yet.")
	_check_picks(found, sheet.species, kind.get("choose", {}), sheet.species_picks)
	if not dice_fit(sheet):
		found.append("The four dice are not one of the arrays%s." % (", with %d raised by one size for the level" % floori(sheet.level / 20.0) if sheet.level >= 20 else ""))
	if not kind.is_empty() and skills_used(sheet) > skills_allowed(sheet):
		found.append("%d skills, but %d allowed." % [skills_used(sheet), skills_allowed(sheet)])
	_check_skills(found, sheet, kind)
	_check_affinities(found, sheet, kind)
	if sheet.spells.size() != spells_allowed(sheet):
		found.append("%d spells, but its skills teach %d." % [sheet.spells.size(), spells_allowed(sheet)])
	for one: Dictionary in sheet.spells:
		if one["statuses"].size() != one["status_many"] and one["status_many"] > 0:
			found.append("%s: choose %d status effects." % [one["name"], one["status_many"]] if one["status_many"] > 1 else "%s: choose a status effect." % one["name"])
		if one["deals"] and one["type"] == "":
			found.append("%s: choose a damage type." % one["name"])
		if sheet.level < one["needs_level"] or (one["needs_rank"] and is_lowest_rank(sheet)):
			found.append("%s is only for %s from level %d." % [one["name"], "higher ranks" if one["needs_rank"] else "NPCs", one["needs_level"]])
	for one: Dictionary in sheet.attacks:
		if one["deals"] and one["damage"] > BASE_DAMAGE:
			found.append("%s: attacks start at +%d damage. More comes from skills." % [one["name"], BASE_DAMAGE])
		if one["bonus"] > 0:
			found.append("%s: bonuses to hit come from level and skills." % one["name"])
	var can_wear := total(sheet, "equip") > 0
	for item in sheet.worn():
		if item["type"] != "other" and not can_wear:
			found.append("It has no skill to use the %s." % item["name"])
		elif is_lowest_rank(sheet) and (not quality_of(item).is_empty() or str(item.get("quality_text", "")) != ""):
			found.append("The %s is a rare item. Those are for higher ranks." % item["name"])
		_check_picks(found, item["name"], quality_of(item).get("types", {}), item.get("quality_types", []))
		var many := int(quality_of(item).get("statuses", 0))
		if many > 0 and many < Rulebook.npc_list("statuses").size() and (item.get("quality_statuses", []) as Array).size() != many:
			found.append("%s: choose %d of the status effects." % [item["name"], many])
	var words := Array(sheet.traits.split(",", false)).filter(func(one: String) -> bool: return one.strip_edges() != "")
	if words.size() != TRAITS:
		found.append("%d Traits instead of %d." % [words.size(), TRAITS])
	return found


## Whether the dice are one of the arrays, each die raised as often as the level says.
static func dice_fit(sheet: CharacterSheet) -> bool:
	var dice: Array[int] = []
	var sum := 0
	for attribute in CharacterSheet.ATTRIBUTES:
		dice.append(int(sheet.get(attribute)))
		sum += dice[-1]
	dice.sort()
	dice.reverse()
	for one: Dictionary in Rulebook.npc_list("arrays"):
		var start := 0
		var fits := true
		for index in 4:
			start += int(one["dice"][index])
			fits = fits and dice[index] >= int(one["dice"][index])
		if fits and sum == start + floori(sheet.level / 20.0) * 2:
			return true
	return Rulebook.npc_list("arrays").is_empty()


static func _check_picks(found: Array[String], who: String, choose: Dictionary, picks: Array) -> void:
	if not choose.is_empty() and picks.size() != int(choose["many"]):
		found.append("%s: choose %s it %s." % [who, "a damage type" if int(choose["many"]) == 1 else "%d damage types" % int(choose["many"]),
				{"vulnerable": "is Vulnerable to", "resistant": "resists", "immune": "is immune to", "absorbs": "absorbs"}[choose["how"]]])


static func _check_skills(found: Array[String], sheet: CharacterSheet, kind: Dictionary) -> void:
	var count: Dictionary[String, int] = {}
	var seen: Array = []
	for one: Dictionary in sheet.npc_skills:
		var rule := Rulebook.npc_part("skills", one["name"])
		if rule.is_empty(): # One of the DM's own.
			if one["title"] == "" and one["text"] == "":
				found.append("A skill of your own has no name yet.")
			continue
		var title: String = one["name"]
		count[title] = count.get(title, 0) + 1
		if int(rule["most"]) > 0 and count[title] == int(rule["most"]) + 1:
			found.append("%s can only be taken %s." % [title, "once" if int(rule["most"]) == 1 else "%d times" % int(rule["most"])])
		if title in kind.get("never", []):
			found.append("%s is not for this Species." % title)
		if title in kind.get("free", []):
			found.append("%s comes with the Species already." % title)
		if rule["for"] != "" and not one["source"] in sources(sheet, rule["for"]):
			found.append("%s: choose what it belongs to." % title)
		elif rule["differ"] and [title, one["option"], one["source"]] in seen:
			found.append("%s must be for something else each time." % title)
		seen.append([title, one["option"], one["source"]])
		_check_picks(found, title, rule["types"], one["types"])
		if int(rule["statuses"]) > 0 and one["statuses"].size() != int(rule["statuses"]):
			found.append("%s: choose %d status effects." % [title, int(rule["statuses"])])
		if rule["page"] != "" and one["text"] == "" and not (rule["ideas"] as Array).is_empty():
			found.append("%s: write what it does." % title)


static func _check_affinities(found: Array[String], sheet: CharacterSheet, kind: Dictionary) -> void:
	var before := _affinities_from(sheet, false)
	var all := _affinities_from(sheet, true)
	var own: Array = (kind.get("vulnerable", []) as Array).duplicate()
	if (kind.get("choose", {}) as Dictionary).get("how", "") == "vulnerable":
		own.append_array(sheet.species_picks)
	for type: String in sheet.vulnerable:
		if type in own:
			found.append("Its Species is Vulnerable to %s already, so that buys no skill." % type)
		elif type in all["resistant"] or type in all["immune"] or type in all["absorbs"]:
			found.append("A Vulnerability to %s buys no skill if something else takes it away." % type)
	for one: Dictionary in sheet.npc_skills:
		var types: Dictionary = Rulebook.npc_part("skills", one["name"]).get("types", {})
		if types.is_empty():
			continue
		for type: String in one["types"]:
			if types["how"] == "absorbs" and not (type in all["resistant"] or type in all["immune"]):
				found.append("To absorb %s it must resist it or be immune to it first." % type)
			elif types["how"] == "immune" and type in before["vulnerable"] and not type in sheet.vulnerable:
				found.append("It cannot be immune to %s, which it is Vulnerable to." % type)
			elif types["how"] == "resistant" and type in before["resistant"]:
				found.append("It resists %s already." % type)


# --- Changing ---

## The changes only NPCs know. False if it is none of them.
static func change(sheet: CharacterSheet, what: StringName, value: Variant) -> bool:
	match what:
		&"up":
			sheet.up_lost = most_up(sheet) - int(value)
		&"species":
			if value != sheet.species:
				sheet.species = value
				sheet.species_picks = []
		&"species_pick": # Damage type, and whether.
			_put(sheet.species_picks, value[0], value[1])
		&"vulnerable_to": # The same.
			_put(sheet.vulnerable, value[0], value[1])
		&"use_array": # Four dice, for the attributes from first to last.
			for index in 4:
				sheet.set(CharacterSheet.ATTRIBUTES[index], int(value[index]))
		&"add_npc_skill": # Its name, or its name and the attack or spell it is for. No name is a skill of the DM's own.
			var is_pair := value is Array
			sheet.npc_skills.append(_whole({"name": value[0] if is_pair else value, "source": value[1] if is_pair else ""}, NEW_SKILL))
		&"add_attack":
			sheet.attacks.append(_named(sheet, _whole(value, NEW_ATTACK)))
		&"add_spell":
			sheet.spells.append(_named(sheet, _whole(value, NEW_SPELL)))
		&"drop_npc_skill":
			_drop(sheet.npc_skills, value)
		&"drop_attack":
			_drop(sheet.attacks, value)
		&"drop_spell":
			_drop(sheet.spells, value)
		&"edit_npc_skill": # Which, what about it, and its new value.
			_edit(sheet, sheet.npc_skills, NEW_SKILL, value)
		&"edit_attack":
			_edit(sheet, sheet.attacks, NEW_ATTACK, value)
		&"edit_spell":
			_edit(sheet, sheet.spells, NEW_SPELL, value)
		&"edit_item": # The same, for making something carried into a rare item.
			if int(value[0]) < sheet.gear.size():
				var item: Dictionary = sheet.gear[int(value[0])]
				item[value[1]] = value[2]
				if value[1] == "quality":
					item.erase("quality_types")
					item.erase("quality_statuses")
				if item.get("main", false) and StringName(value[1]) in CharacterSheet.WEAPON_FIELDS:
					sheet.set(value[1], value[2])
		_:
			return false
	return true


static func _put(list: Array, one: String, on: bool) -> void:
	list.erase(one)
	if on:
		list.append(one)


static func _drop(list: Array, index: int) -> void:
	if index >= 0 and index < list.size():
		list.remove_at(index)


static func _edit(sheet: CharacterSheet, list: Array, like: Dictionary, value: Array) -> void:
	var index := int(value[0])
	if index < 0 or index >= list.size() or not (like.has(value[1]) or value[1] == "way"):
		return
	var now: Dictionary = list[index]
	var before: String = now["name"]
	var next := now.duplicate(true)
	if value[1] == "way": # How a spell deals damage: 0 not at all, 1 with the higher die, 2 always the same.
		next["deals"] = value[2] > 0
		next["flat"] = value[2] == 2
	else:
		next[value[1]] = value[2]
	next = _whole(next, like)
	if value[1] == "ranged" and next.has("squares") and next["kind"] == "": # A start. The books leave it to the table.
		next["squares"] = RANGED_SQUARES if next["ranged"] else 1
	if value[1] == "name" and not is_same(list, sheet.npc_skills):
		if next["name"] == "" or next["name"] == before:
			return
		now["name"] = ""
		_named(sheet, next)
		rename_source(sheet, before, next["name"])
	list[index] = next


## Skills point at attacks and spells by their names, so no two have the same.
static func _named(sheet: CharacterSheet, one: Dictionary) -> Dictionary:
	var taken := sources(sheet, "any")
	var plain: String = one["name"]
	var count := 1
	while one["name"] in taken:
		count += 1
		one["name"] = "%s %d" % [plain, count]
	return one


static func rename_source(sheet: CharacterSheet, before: String, after: String) -> void:
	for one: Dictionary in sheet.npc_skills:
		if one["source"] == before:
			one["source"] = after
