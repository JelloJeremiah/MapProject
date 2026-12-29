class_name Rulebook
extends RefCounted
## The classes, abilities and items of the game being played, read from a file made by tools/rulebook/make.py.
## The file belongs to whoever owns the books and is never part of the project. Without it, sheets are filled in by hand.

const PLACES: Array[String] = ["res://rules/rulebook.json", "user://rules/rulebook.json"]

static var _book: Dictionary = {}
static var _is_read: bool = false


static func book() -> Dictionary:
	if not _is_read:
		_is_read = true
		for place in PLACES:
			if FileAccess.file_exists(place) and read(place):
				break
	return _book


## Uses the book in this file. Tests bring a small one of their own.
static func read(place: String) -> bool:
	_is_read = true
	var found: Variant = JSON.parse_string(FileAccess.get_file_as_string(place))
	if found is not Dictionary or not (found as Dictionary).has_all(["classes", "abilities", "weapons", "armor", "shields", "supplies", "kinds"]):
		push_warning("The rulebook %s could not be read." % place)
		return false
	_book = found
	return true


static func is_there() -> bool:
	return not book().is_empty()


static func classes() -> Dictionary:
	return book().get("classes", {})


static func skills_of(title: String) -> Array:
	return (classes().get(title, {}) as Dictionary).get("skills", [])


static func skill(title: String, wanted: String) -> Dictionary:
	for one: Dictionary in skills_of(title):
		if one["name"] == wanted:
			return one
	return {}


static func abilities(list: String) -> Array:
	return (book().get("abilities", {}) as Dictionary).get(list, [])


static func kind(title: String) -> Dictionary:
	return (book().get("kinds", {}) as Dictionary).get(title, {})


# --- NPCs ---

## What NPCs are made of. A rulebook from before that has nothing here.
static func npcs() -> Dictionary:
	return book().get("npcs", {})


static func npc_list(what: String) -> Array:
	return npcs().get(what, [])


## One species, rank, skill, spell or quality by its name, or nothing.
static func npc_part(what: String, title: String) -> Dictionary:
	if what == "species":
		return (npcs().get(what, {}) as Dictionary).get(title, {})
	for one: Dictionary in npc_list(what):
		if one["name"] == title:
			return one
	return {}


## The Attributes a status effect makes one die size smaller.
static func status_dice(status: String) -> Array:
	return (npcs().get("status_dice", {}) as Dictionary).get(status, [])


## What a monster of the folder creatures/ starts with, on top of its sheet.tres.
static func start_of(monster: String) -> Dictionary:
	return (npcs().get("starts", {}) as Dictionary).get(monster.to_lower(), {})


## A spell as an NPC knows it: a copy, so it can be renamed and changed. `from` is a spell for NPCs, or one from a list that players learn.
static func npc_spell(from: Dictionary) -> Dictionary:
	var made := from.duplicate(true)
	made["from"] = from["name"]
	if from.has("deals"):
		return made
	if int(from["mp"]) == 0 and from["cost"] != "":
		made["text"] = "Costs %s MP. %s" % [from["cost"], from["text"]]
	var dealt := RegEx.create_from_string("^Higher die \\+ (\\d+) (\\w+) damage[.,]?\\s*").search(from["text"])
	if dealt != null and dealt.get_string(2) in npc_list("types"): # The sheet adds what level and skills give, so the number cannot stay in the words.
		made["deals"] = true
		made["damage"] = int(dealt.get_string(1))
		made["type"] = dealt.get_string(2)
		var rest := str(from["text"]).substr(dealt.get_end())
		made["text"] = rest.left(1).to_upper() + rest.substr(1)
	return made


## A weapon, armor or shield as somebody carries it.
static func item(from: Dictionary) -> Dictionary:
	var made := from.duplicate(true)
	made["worn"] = false
	return made


## What a skill does at this level: {5} becomes 5 times the level, {5+2} that plus 2.
static func words(text: String, level: int) -> String:
	var pattern := RegEx.create_from_string("\\{(\\d+)(?:\\+(\\d+))?\\}")
	var made := text
	for found in pattern.search_all(text):
		made = made.replace(found.get_string(), str(int(found.get_string(1)) * maxi(level, 1) + int(found.get_string(2))))
	return made
