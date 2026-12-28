class_name Helper
extends AnimatableBody3D
## Somebody who lives on a map and goes about their work: busy at one place for a while, then on to the next.
## Say hello with E and they stop, turn to you, wave and chat until you walk away.
## The work itself is the character's habits made for it ("when" in habits.py), named like the stations.

const TURN: float = 5.0

@export var character: PackedScene
@export var title: String = ""
## Seconds spent at one place before moving to the next, roughly.
@export_range(10.0, 300.0, 5.0) var stay: float = 55.0
@export_range(0.5, 3.0, 0.05) var walking_speed: float = 1.3
## How far away somebody must go before the work goes on.
@export_range(1.0, 10.0, 0.5) var chat_reach: float = 3.5
## The spots passed on the way from the first station to the last.
var way: PackedVector3Array = []

var _names: Array[StringName] = []
var _places: Array[Transform3D] = []
var _things: Array[Array] = []
var _model: CharacterModel
var _at: int = 0
var _left: float = 0.0
var _path: PackedVector3Array = []
var _speed: float = 0.0
var _guest: Node3D
var _greeted: bool = false


## Somewhere to work. The place's -Z points at the work, and [param things] from the character's gear are held there.
func add_station(work: StringName, place: Transform3D, things: Array) -> void:
	_names.append(work)
	_places.append(place)
	_things.append(things)


func _ready() -> void:
	sync_to_physics = false
	add_to_group(&"interactable")
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	(shape.shape as CapsuleShape3D).radius = 0.28
	(shape.shape as CapsuleShape3D).height = 1.6
	shape.position.y = 0.8
	add_child(shape)
	_model = character.instantiate() as CharacterModel
	add_child(_model)
	global_transform = _places[0]
	_settle()


func prompt_for(_who: Node3D) -> String:
	return "" if _guest != null else "E   say hello to %s" % title


func interact(who: Node3D) -> void:
	if _guest == null:
		_guest = who
		_greeted = false
		_hold(["spanner"])
		_model.busy_with = &"greet"


func _physics_process(delta: float) -> void:
	var wanted := 0.0
	var facing := -_places[_at].basis.z
	if _guest != null:
		if not is_instance_valid(_guest) or _guest.global_position.distance_to(global_position) > chat_reach:
			_guest = null
			if _path.is_empty():
				_settle()
			else:
				_model.busy_with = &""
		else:
			facing = _guest.global_position - global_position
			var habits := _model.habits_now()
			if not _greeted and _speed < 0.1 and habits != null and not habits.busy():
				_greeted = true
				if habits.moves.has_animation(&"hello"):
					habits.play(&"hello")
				_model.say("laugh" if randf() < 0.2 else "hello")
	elif not _path.is_empty():
		var ahead := _path[0] - global_position
		ahead.y = 0.0
		if ahead.length() < (0.06 if _path.size() == 1 else 0.35):
			_path.remove_at(0)
			if _path.is_empty():
				_settle()
		else:
			facing = ahead
			# Slows down for the last step, and waits for anybody standing in the way.
			wanted = 0.0 if _blocked(ahead.normalized()) else walking_speed * (clampf(ahead.length() * 1.6, 0.25, 1.0) if _path.size() == 1 else 1.0)
	else:
		_left -= delta
		var habits := _model.habits_now()
		if _left <= 0.0 and _places.size() > 1 and (habits == null or not habits.busy()):
			_leave()
	_speed = move_toward(_speed, wanted, delta * 3.0)
	if _speed > 0.0 and not _path.is_empty():
		var step := _path[0] - global_position
		global_position += step.limit_length(_speed * delta)
	facing.y = 0.0
	if facing.length() > 0.02:
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), 1.0 - exp(-TURN * delta))
	_model.animate(_speed, true, delta)


func _settle() -> void:
	_left = stay * randf_range(0.7, 1.4)
	_model.busy_with = _names[_at]
	_hold(_things[_at])


func _leave() -> void:
	_model.busy_with = &""
	var there := _at == 0
	_at = _places.size() - 1 if there else 0
	_path = way.duplicate()
	if not there:
		_path.reverse()
	_path.append(_places[_at].origin)
	_hold(["spanner"])


func _hold(things: Array) -> void:
	if _model is InkCharacter:
		(_model as InkCharacter).hold(things)


func _blocked(ahead: Vector3) -> bool:
	for somebody: Node3D in get_tree().get_nodes_in_group(&"wades"):
		var to := somebody.global_position - global_position
		if to.length() < 1.1 and to.normalized().dot(ahead) > 0.5:
			return true
	return false
