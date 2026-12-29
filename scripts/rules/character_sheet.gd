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
]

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
@export_multiline var notes: String = ""

## Monsters and everybody else the DM runs are worked out a little differently from players.
var is_npc: bool = false
## Kept as what is missing, so a higher level or more Might raises both the most and what is left.
var hp_lost: int = 0
var mp_lost: int = 0


## A fresh sheet that starts like `like`, or with plain numbers.
static func starting(like: CharacterSheet, npc: bool) -> CharacterSheet:
	var made := CharacterSheet.new()
	if like != null:
		made.apply(like.state())
	made.is_npc = npc
	return made


## Squares in one move.
func movement() -> int:
	return maxi(dexterity - 2 + move_bonus, 1)


func most_hp() -> int:
	return maxi(level * (2 if is_npc else 1) + might * 5 + hp_bonus, 1)


func most_mp() -> int:
	return maxi(level + willpower * 5 + mp_bonus, 0)


func hp() -> int:
	return clampi(most_hp() - hp_lost, 0, most_hp())


func mp() -> int:
	return clampi(most_mp() - mp_lost, 0, most_mp())


func in_crisis() -> bool:
	return hp() <= floori(most_hp() / 2.0)


func defense() -> int:
	return dexterity + defense_bonus


func magic_defense() -> int:
	return insight + magic_defense_bonus


func initiative() -> int:
	return (floori((dexterity + insight) / 2.0) if is_npc else 0) + initiative_bonus


## What is added to the two dice of an attack.
func attack_bonus() -> int:
	return accuracy_bonus + (floori(level / 10.0) if is_npc else 0)


## What is added to the higher of those dice when it hits.
func attack_damage() -> int:
	return damage_bonus + (mini(floori(level / 20.0), 3) * 5 if is_npc else 0)


func state() -> Dictionary:
	var all := {}
	for field in FIELDS:
		all[String(field)] = get(field)
	return all


## Takes over what was saved. Anything missing or damaged stays as it is.
func apply(saved: Dictionary) -> void:
	for field in FIELDS:
		var value: Variant = saved.get(String(field))
		if value == null:
			continue
		var is_words := get(field) is String
		if is_words != (value is String) or not (value is String or value is int or value is float):
			continue
		if String(field) in ATTRIBUTES and not int(value) in DICE:
			continue
		if field in [&"accuracy_first", &"accuracy_second"] and not value in ATTRIBUTES:
			continue
		set(field, value if is_words else int(value))
