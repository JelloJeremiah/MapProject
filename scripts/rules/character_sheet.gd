class_name CharacterSheet
extends Resource
## The numbers of one character or monster, and the sums that follow from them.
## Holds only what somebody chose or typed. Everything else is worked out when asked, so it is never out of date.
## A model's own sheet (`sheet.tres` beside its scene) is where a new one starts.

const ATTRIBUTES: Array[String] = ["dexterity", "insight", "might", "willpower"]
const SHORT: Dictionary[String, String] = {"dexterity": "DEX", "insight": "INS", "might": "MIG", "willpower": "WLP"}
const DICE: Array[int] = [6, 8, 10, 12]
## Everything that is saved and that undo brings back.
const FIELDS: Array[StringName] = [
	&"level", &"dexterity", &"insight", &"might", &"willpower", &"hp_lost", &"mp_lost",
	&"hp_bonus", &"mp_bonus", &"defense_bonus", &"magic_defense_bonus", &"initiative_bonus", &"move_bonus",
	&"weapon", &"accuracy_first", &"accuracy_second", &"accuracy_bonus", &"damage_bonus", &"notes",
	&"ip_lost", &"ip_bonus", &"zenit", &"classes", &"learned", &"gear",
	&"species", &"species_picks", &"rank", &"replaces", &"villain", &"up_lost", &"traits", &"vulnerable", &"npc_skills", &"attacks", &"spells", &"statuses",
]
const WEAPON_FIELDS: Array[StringName] = [&"accuracy_first", &"accuracy_second", &"accuracy_bonus", &"damage_bonus"]
## Levels in one class before it is mastered.
const CLASS_LIMIT: int = 10

@export_range(1, 60) var level: int = 5
@export_group("Attributes")
## The size of each die. Dexterity also decides how far somebody can move.
@export_enum("d6:6", "d8:8", "d10:10", "d12:12") var dexterity: int = 8
@export_enum("d6:6", "d8:8", "d10:10", "d12:12") var insight: int = 8
@export_enum("d6:6", "d8:8", "d10:10", "d12:12") var might: int = 8
@export_enum("d6:6", "d8:8", "d10:10", "d12:12") var willpower: int = 8
@export_group("From class, armor and gear")
@export var hp_bonus: int = 0
@export var mp_bonus: int = 0
@export var ip_bonus: int = 0
@export var defense_bonus: int = 0
@export var magic_defense_bonus: int = 0
@export var initiative_bonus: int = 0
## Squares on top of what Dexterity gives.
@export var move_bonus: int = 0
@export_group("Weapon")
@export var weapon: String = "Unarmed"
@export_enum("dexterity", "insight", "might", "willpower") var accuracy_first: String = "dexterity"
@export_enum("dexterity", "insight", "might", "willpower") var accuracy_second: String = "might"
@export var accuracy_bonus: int = 0
## Added to the higher of the two dice.
@export var damage_bonus: int = 0
@export_group("")
## Money.
@export var zenit: int = 0
## What somebody carries: a `type` ("weapon", "armor", "shield" or "other"), a `name`, whether it is `worn`, and its numbers.
@export var gear: Array = []
## Each class with its `skills` and their levels, by the names in the rulebook.
@export var classes: Dictionary = {}
## The abilities learned from each list of the rulebook.
@export var learned: Dictionary = {}
@export_multiline var notes: String = ""
@export_group("Only for NPCs")
## The names here are those of the rulebook. NpcRules knows what follows from them.
@export var species: String = ""
## The damage types chosen for it, if the species leaves a choice.
@export var species_picks: Array = []
@export var rank: String = ""
## For ranks that stand for as many of the lowest rank as you choose.
@export_range(1, 10) var replaces: int = 3
@export var villain: String = ""
## Four words or so, with commas between them.
@export var traits: String = ""
## Damage types it is Vulnerable to in exchange for skills.
@export var vulnerable: Array = []
## Each like NpcRules.NEW_SKILL, and the others like NEW_ATTACK and NEW_SPELL.
@export var npc_skills: Array = []
@export var attacks: Array = []
@export var spells: Array = []

## Monsters and everybody else the DM runs are worked out a little differently from players.
var is_npc: bool = false
## Kept as what is missing, so a higher level or more Might raises both the most and what is left.
var hp_lost: int = 0
var mp_lost: int = 0
var ip_lost: int = 0
var up_lost: int = 0
## The status effects somebody suffers, by their names in the rulebook.
var statuses: Array = []


## A fresh sheet that starts like `like`, or with plain numbers.
static func starting(like: CharacterSheet, npc: bool) -> CharacterSheet:
	var made := CharacterSheet.new()
	made.is_npc = npc
	if like != null:
		made.apply(like.state())
	if npc and (like == null or not like.is_npc) and made.attacks.is_empty() and made.main_weapon().is_empty():
		made.attacks = [NpcRules.attack_from(made.state())]
	return made


## The size of an Attribute's die right now: status effects make it smaller, but never below a d6.
func die(attribute: String) -> int:
	var size := int(get(attribute))
	for status: String in statuses:
		if attribute in Rulebook.status_dice(status):
			size -= 2
	return maxi(size, DICE[0])


## Squares in one move: the Dexterity die minus 2. Nothing worn changes it (a rule from Cinnjamin).
func movement() -> int:
	return maxi(die("dexterity") - 2 + move_bonus, 1)


func most_hp() -> int:
	if is_npc:
		return maxi((level * 2 + might * 5 + _from_classes("hp") + NpcRules.total(self, "hp")) * NpcRules.times(self, "hp") + hp_bonus, 1)
	return maxi(level + might * 5 + hp_bonus + _from_classes("hp"), 1)


func most_mp() -> int:
	if is_npc:
		return maxi((level + willpower * 5 + _from_classes("mp") + NpcRules.total(self, "mp")) * NpcRules.times(self, "mp") + mp_bonus, 0)
	return maxi(level + willpower * 5 + mp_bonus + _from_classes("mp"), 0)


func most_ip() -> int:
	return maxi(6 + ip_bonus + _from_classes("ip"), 0)


func hp() -> int:
	return clampi(most_hp() - hp_lost, 0, most_hp())


func mp() -> int:
	return clampi(most_mp() - mp_lost, 0, most_mp())


func ip() -> int:
	return clampi(most_ip() - ip_lost, 0, most_ip())


func in_crisis() -> bool:
	return hp() <= floori(most_hp() / 2.0)


## Martial armor has a fixed Defense of its own. Lighter armor adds to the die.
func defense() -> int:
	var fixed := 0
	var is_light := true
	for item in worn():
		fixed = maxi(fixed, int(item.get("fixed", 0)))
		if item["type"] == "shield" or (item["type"] == "armor" and item.get("martial", false)):
			is_light = false
	return (fixed if fixed > 0 else die("dexterity")) + _worn_total("defense") + defense_bonus + NpcRules.total(self, "defense") + (_from_skills("dodge") if is_light else 0)


func magic_defense() -> int:
	return die("insight") + _worn_total("magic_defense") + magic_defense_bonus + NpcRules.total(self, "magic_defense")


func initiative() -> int:
	return (floori((dexterity + insight) / 2.0) + NpcRules.total(self, "initiative") + NpcRules.from_rank(self, "initiative") if is_npc else 0) + _worn_total("initiative") + initiative_bonus


## What is added to the two dice of an attack.
func attack_bonus() -> int:
	return accuracy_bonus + (floori(level / 10.0) if is_npc else 0) + _from_skills("ranged" if main_weapon().get("ranged", false) else "melee")


## What is added to the higher of those dice when it hits.
func attack_damage() -> int:
	return damage_bonus + (mini(floori(level / 20.0), 3) * 5 if is_npc else 0)


## Squares the weapon reaches, and how near is too near. Weapons typed by hand reach 1.
func reach() -> Vector2i:
	var kind := Rulebook.kind(str(main_weapon().get("kind", "")))
	if kind.is_empty():
		return Vector2i(1, 0)
	return Vector2i(int(kind["reach"]) + (die(kind["die"]) if kind["die"] in ATTRIBUTES else 0), int(kind["least"]))


# --- Classes ---

func skill_level(title: String, skill: String) -> int:
	return int((classes.get(title, {}) as Dictionary).get("skills", {}).get(skill, 0))


## Every level in a class buys one skill, so they are the same number.
func class_level(title: String) -> int:
	var sum := 0
	for skill: String in (classes.get(title, {}) as Dictionary).get("skills", {}):
		sum += skill_level(title, skill)
	return sum


func levels_used() -> int:
	var sum := 0
	for title: String in classes:
		sum += class_level(title)
	return sum


## The lists somebody can learn from, and how many from each. -1 means all of it.
func learns() -> Dictionary[String, int]:
	var lists: Dictionary[String, int] = {}
	for title: String in classes:
		for skill: Dictionary in Rulebook.skills_of(title):
			var have := skill_level(title, skill["name"])
			if have > 0 and skill.has("learns"):
				var how: Dictionary = skill["learns"]
				var many := int(how["first"]) + int(how["more"]) * (have - 1)
				lists[how["list"]] = many if many > 0 else -1
	return lists


func knows(list: String, ability: String) -> bool:
	return ability in learned.get(list, [])


## What does not follow the rules. Only told, never forbidden: the table decides.
func problems() -> Array[String]:
	var found: Array[String] = []
	if not Rulebook.is_there():
		return found
	if is_npc:
		found = NpcRules.problems(self)
	elif levels_used() > level:
		found.append("%d levels in classes, but the character is level %d." % [levels_used(), level])
	var lists := learns()
	for list: String in learned:
		var many: int = lists.get(list, 0)
		if many >= 0 and (learned[list] as Array).size() > many:
			found.append("%s: %d learned, %d allowed." % [list, (learned[list] as Array).size(), many])
	if is_npc: # Whatever they can hold, they may use.
		return found
	var allowed: Array = []
	for title: String in classes:
		if class_level(title) > 0:
			allowed.append_array((Rulebook.classes().get(title, {}) as Dictionary).get("martial", []))
	for item in worn():
		var needs := "armor" if item["type"] == "armor" else ("shields" if item["type"] == "shield" else ("ranged" if item.get("ranged", false) else "melee"))
		if item.get("martial", false) and not needs in allowed:
			found.append("No class here allows the %s." % item["name"])
	return found


## Skills that add a number for good, such as more HP for every level.
func _from_skills(what: String) -> int:
	var sum := 0
	for title: String in classes:
		for skill: Dictionary in Rulebook.skills_of(title):
			sum += int(skill.get(what, 0)) * skill_level(title, skill["name"])
	return sum


## The same, and what each class gives at once.
func _from_classes(what: String) -> int:
	var sum := _from_skills(what)
	if is_npc: # They take single skills, not the class.
		return sum
	for title: String in classes:
		var free: Dictionary = (Rulebook.classes().get(title, {}) as Dictionary).get("free", {})
		if class_level(title) > 0:
			sum += int(free.get(what, 0))
			if classes[title].get("choice", "hp") == what:
				sum += int(free.get("choose", 0))
	return sum


# --- Gear ---

func worn() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for item: Dictionary in gear:
		if item.get("worn", false):
			found.append(item)
	return found


## The weapon the numbers of the sheet belong to, or nothing.
func main_weapon() -> Dictionary:
	for item in worn():
		if item.get("main", false):
			return item
	return {}


func _worn_total(what: String) -> int:
	var sum := 0
	for item in worn():
		sum += int(item.get(what, 0))
	return sum


## Equips something, and puts away what is in its place. Two hands hold two things, or one big one.
func _wear(item: Dictionary, on: bool) -> void:
	item["worn"] = false
	if on:
		var hands := 2 - _hands_for(item)
		var others := worn()
		others.reverse()
		for other in others:
			var same: bool = other["type"] == item["type"]
			if _hands_for(item) == 0:
				if same and item["type"] in ["armor", "accessory"]:
					other["worn"] = false
			elif _hands_for(other) > 0:
				hands -= _hands_for(other)
				if hands < 0 or (same and item["type"] == "shield" and _from_skills("two_shields") == 0):
					hands += _hands_for(other)
					other["worn"] = false
		item["worn"] = true
	var main: Dictionary = item if on and item["type"] == "weapon" else main_weapon()
	if main.is_empty():
		for other in worn():
			if other["type"] == "weapon":
				main = other
	for other: Dictionary in gear:
		other["main"] = false
	if not main.is_empty():
		main["main"] = true
		weapon = main["name"]
		for field in WEAPON_FIELDS:
			set(field, main[String(field)] if main[String(field)] is String else int(main[String(field)]))
	elif item["type"] == "weapon": # Bare hands.
		var plain := CharacterSheet.new()
		weapon = plain.weapon
		for field in WEAPON_FIELDS:
			set(field, plain.get(field))


static func _hands_for(item: Dictionary) -> int:
	return int(item.get("hands", 1)) if item["type"] == "weapon" else (1 if item["type"] == "shield" else 0)


# --- Changing ---

## Changes one thing: a field by its name, or one of the actions below. Anything that makes no sense does nothing.
func change(what: StringName, value: Variant) -> void:
	if what == &"import": # The state of another sheet, which replaces everything on this one.
		var plain := CharacterSheet.new()
		plain.is_npc = is_npc
		apply(plain.state())
		apply(value)
		return
	if is_npc and NpcRules.change(self, what, value):
		return
	match what:
		&"hp":
			hp_lost = most_hp() - int(value)
		&"mp":
			mp_lost = most_mp() - int(value)
		&"ip":
			ip_lost = most_ip() - int(value)
		&"pay_mp":
			if mp() >= int(value):
				mp_lost = most_mp() - mp() + int(value)
		&"pay_ip":
			if ip() >= int(value):
				ip_lost = most_ip() - ip() + int(value)
		&"status": # Its name, and whether.
			statuses.erase(value[0])
			if value[1] and not value[0] in NpcRules.immunities(self):
				statuses.append(value[0])
		&"add_class":
			if Rulebook.classes().has(value) and not classes.has(value):
				classes[value] = {"skills": {}, "choice": "hp"}
		&"drop_class":
			classes.erase(value)
			_forget_lists()
		&"class_choice": # Class, and "hp" or "mp".
			if classes.has(value[0]):
				classes[value[0]]["choice"] = value[1]
		&"skill": # Class, skill, and its new level.
			var rule := Rulebook.skill(value[0], value[1])
			if classes.has(value[0]) and not rule.is_empty():
				var others := class_level(value[0]) - skill_level(value[0], value[1])
				var now := clampi(int(value[2]), 0, mini(int(rule["most"]), CLASS_LIMIT - others))
				classes[value[0]]["skills"][value[1]] = now
				if now == 0:
					classes[value[0]]["skills"].erase(value[1])
				_forget_lists()
		&"learn": # List, ability, and whether.
			var known: Array = learned.get(value[0], [])
			known.erase(value[1])
			if value[2]:
				known.append(value[1])
			learned[value[0]] = known
		&"add_item":
			gear.append((value as Dictionary).duplicate(true))
		&"drop_item":
			if int(value) < gear.size():
				_wear(gear[int(value)], false)
				gear.remove_at(int(value))
		&"wear": # Which item, and whether.
			if int(value[0]) < gear.size():
				_wear(gear[int(value[0])], value[1])
		&"name_item":
			if int(value[0]) < gear.size() and value[1] != "":
				NpcRules.rename_source(self, gear[int(value[0])]["name"], value[1])
				gear[int(value[0])]["name"] = value[1]
				if gear[int(value[0])].get("main", false):
					weapon = value[1]
		_:
			apply({String(what): value})
			var main := main_weapon()
			if not main.is_empty(): # What is typed belongs to the weapon in hand, so it is still there after a swap.
				main["name"] = weapon
				for field in WEAPON_FIELDS:
					main[String(field)] = get(field)


## Abilities go with the skill that taught them.
func _forget_lists() -> void:
	var lists := learns()
	for list: String in learned.keys():
		if not lists.has(list):
			learned.erase(list)


func state() -> Dictionary:
	var all := {}
	for field in FIELDS:
		var value: Variant = get(field)
		all[String(field)] = value.duplicate(true) if value is Dictionary or value is Array else value
	return all


## Takes over what was saved. Anything missing or damaged stays as it is.
func apply(saved: Dictionary) -> void:
	if is_npc and saved.has("weapon") and not saved.has("attacks") and (saved["weapon"] != weapon or int(saved.get("damage_bonus", 0)) != damage_bonus):
		attacks = [NpcRules.attack_from(saved)] # From before NPCs had attacks: one weapon was typed over the one it started with.
	for field in FIELDS:
		var value: Variant = saved.get(String(field))
		if value == null:
			continue
		var now: Variant = get(field)
		if now is int:
			if not (value is int or value is float) or (String(field) in ATTRIBUTES and not int(value) in DICE):
				continue
			set(field, int(value))
		elif typeof(value) == typeof(now):
			if field in [&"accuracy_first", &"accuracy_second"] and not value in ATTRIBUTES:
				continue
			if field == &"gear" and not (value as Array).all(func(item: Variant) -> bool: return item is Dictionary and item.has_all(["type", "name"])):
				continue
			if field == &"classes" and not (value as Dictionary).values().all(func(one: Variant) -> bool: return one is Dictionary and one.get("skills") is Dictionary):
				continue
			if field == &"learned" and not (value as Dictionary).values().all(func(one: Variant) -> bool: return one is Array):
				continue
			if NpcRules.LISTS.has(field):
				value = NpcRules.whole_list(value, NpcRules.LISTS[field])
			set(field, value.duplicate(true) if value is Dictionary or value is Array else value)
