class_name InkCreature
extends CreatureModel
## A monster shaped like a person. Its body is a scene of its own with an InkCharacter at the root, so it is drawn, dressed and
## heard exactly like the characters, with their skeleton, woven clothes, swinging coats and own ways to walk, stand and run.
## Entrance and Attack name clips in that scene's habits. creatures/sandveil is the example. Walk Pace, Run Pace and Look are not used:
## the person's scene has all of that.

## The body. Its own pictures and body.glb lie in the folder of that scene.
@export var person: PackedScene

var _person: InkCharacter
var _next: StringName = &"" # A move that waits until it has come to a stand.


func _ready() -> void:
	_person = person.instantiate() as InkCharacter
	_person.scale = Vector3.ONE * size
	add_child(_person)


func animate(speed: float, on_ground: bool, delta: float) -> void:
	_person.animate(speed / size, on_ground, delta)
	if speed > 0.1:
		_next = &""
	elif _next != &"" and _person.is_still():
		_person.habits_now().play(_next)
		_next = &""


## Plays one of the person's clips once. Walking off ends it early.
func show_move(move: StringName) -> void:
	var clips := _person.habits_now()
	if clips != null and clips.moves.has_animation(move):
		_next = move
