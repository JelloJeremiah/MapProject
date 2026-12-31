class_name Battle
extends RefCounted
## Whose turn it is. Sides take turns one after the other, and the side that won the initiative begins every round.
## Knows people only by their keys, so undo can save it and put it back. Turns says who is there.

enum Side { HEROES, FOES, NOBODY }

const FIELDS: Array[StringName] = [&"started", &"round", &"heroes_first", &"last_side", &"current", &"moved", &"acted", &"taken", &"guards", &"follows", &"used"]


## Somebody in the fight, as they are right now.
class Fighter:
	var key: String = ""
	var who: Node3D
	var side: int = Side.NOBODY
	## Turns in each round.
	var turns: int = 1
	var initiative: int = 0
	## Whether they still stand.
	var able: bool = true


## The initiative has been rolled.
var started: bool = false
var round: int = 0
var heroes_first: bool = true
## The side that acted last, or acts now.
var last_side: int = Side.FOES
## The key of whoever has the turn. Nothing before the first turn, and once a side has fallen.
var current: String = ""
var moved: bool = false
var acted: bool = false
## Turns taken in this round.
var taken: Dictionary = {}
## Who guards until their next turn, and whom they cover.
var guards: Dictionary = {}
## Free attacks still to be made: {id, title, who, at, rule or only}. See Turns._follow_up.
var follows: Array = []
## Skills whose free attack was taken this turn.
var used: Dictionary = {}


func state() -> Dictionary:
	var all := {}
	for field in FIELDS:
		var value: Variant = get(field)
		all[String(field)] = value.duplicate(true) if value is Dictionary or value is Array else value
	return all


func apply(saved: Dictionary) -> void:
	for field in FIELDS:
		if saved.has(String(field)):
			var value: Variant = saved[String(field)]
			set(field, value.duplicate(true) if value is Dictionary or value is Array else value)


func reset() -> void:
	apply(Battle.new().state())


func start(first: bool, fighters: Array[Fighter]) -> void:
	reset()
	started = true
	heroes_first = first
	_begin_round()
	_pick(fighters)


## The turn is over: the other side goes next, for as long as it has anybody left.
func end_turn(fighters: Array[Fighter]) -> void:
	if current == "":
		return
	taken[current] = int(taken.get(current, 0)) + 1
	follows.clear()
	_pick(fighters)


## Call whenever somebody may have fallen, come or gone.
func tend(fighters: Array[Fighter]) -> void:
	if not started:
		return
	var now := find(current, fighters)
	if now == null or not now.able or winner(fighters) != Side.NOBODY:
		_pick(fighters)


## Somebody else of the same side takes this turn. Only before anything was done with it.
func hand_to(key: String, fighters: Array[Fighter]) -> bool:
	var other := find(key, fighters)
	if other == null or key == current or moved or acted or not other in waiting(last_side, fighters):
		return false
	_begin(other)
	return true


## Those of a side who still have a turn in this round: whoever had the fewest, then the fastest.
func waiting(side: int, fighters: Array[Fighter]) -> Array[Fighter]:
	var found: Array[Fighter] = []
	for one in fighters:
		if one.side == side and left(one) > 0:
			found.append(one)
	var order := found.duplicate() # Sorting alone would shuffle equals.
	found.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var by_turns := int(taken.get(a.key, 0)) - int(taken.get(b.key, 0))
		if by_turns != 0:
			return by_turns < 0
		return a.initiative > b.initiative if a.initiative != b.initiative else order.find(a) < order.find(b))
	return found


func left(one: Fighter) -> int:
	return maxi(one.turns - int(taken.get(one.key, 0)), 0) if one.able else 0


## The side that is left once the other has fallen, or NOBODY.
func winner(fighters: Array[Fighter]) -> int:
	var standing: Dictionary[int, bool] = {}
	for one in fighters:
		if one.able:
			standing[one.side] = true
	if standing.has(Side.HEROES) == standing.has(Side.FOES):
		return Side.NOBODY
	return Side.HEROES if standing.has(Side.HEROES) else Side.FOES


static func find(key: String, fighters: Array[Fighter]) -> Fighter:
	for one in fighters:
		if one.key == key:
			return one
	return null


func _begin_round() -> void:
	round += 1
	taken.clear()
	last_side = Side.FOES if heroes_first else Side.HEROES # So the other one begins.


func _pick(fighters: Array[Fighter]) -> void:
	current = ""
	moved = false
	acted = false
	var standing := fighters.filter(func(one: Fighter) -> bool: return one.able and one.side != Side.NOBODY)
	if standing.is_empty() or winner(fighters) != Side.NOBODY:
		return
	for again in 2:
		for side: int in [Side.HEROES if last_side == Side.FOES else Side.FOES, last_side]:
			var ready := waiting(side, fighters)
			if not ready.is_empty():
				_begin(ready[0])
				return
		_begin_round()


func _begin(one: Fighter) -> void:
	current = one.key
	last_side = one.side
	moved = false
	acted = false
	used.clear()
	guards.erase(one.key)
