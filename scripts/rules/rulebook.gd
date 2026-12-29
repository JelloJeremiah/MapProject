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


## A weapon, armor or shield as somebody carries it.
static func item(from: Dictionary) -> Dictionary:
	var made := from.duplicate(true)
	made["moves"] = int(kind(str(from.get("kind", ""))).get("moves", 0))
	made["worn"] = false
	return made


## What a skill does at this level: {5} becomes 5 times the level, {5+2} that plus 2.
static func words(text: String, level: int) -> String:
	var pattern := RegEx.create_from_string("\\{(\\d+)(?:\\+(\\d+))?\\}")
	var made := text
	for found in pattern.search_all(text):
		made = made.replace(found.get_string(), str(int(found.get_string(1)) * maxi(level, 1) + int(found.get_string(2))))
	return made
