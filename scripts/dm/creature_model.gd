class_name CreatureModel
extends Node3D
## The visible part of a monster. Every folder in creatures/ that holds a scene of the same name, with this at its root,
## shows up on the DM screen. Beside the scene lie body.glb (with moves named Stand, Walk and, if it can, Run, facing +Z) and paint.png,
## whose alpha says how shiny each spot is. creatures/thornmaw is the example.

## How many squares wide it stands. 1 is a person, 2 a large monster, 3 a huge one.
@export_range(1, 6) var squares: int = 1
## Makes the whole model bigger or smaller. Its steps keep up by themselves.
@export_range(0.1, 5.0, 0.01) var size: float = 1.0
## Height in metres, for its name to float above.
@export_range(0.3, 15.0, 0.1) var tall: float = 1.8
## How fast it walks when the DM sends it somewhere, in metres per second.
@export_range(0.3, 8.0, 0.1) var walking_speed: float = 1.6
## How fast it runs when it has more than a step or two to go. Without a Run it hurries its Walk.
@export_range(0.3, 12.0, 0.1) var running_speed: float = 3.0
## The speed its Walk was made for, at size 1. Its steps keep up with any other.
@export_range(0.1, 8.0, 0.05) var walk_pace: float = 1.6
## The same for its Run.
@export_range(0.1, 12.0, 0.05) var run_pace: float = 3.0
## A move shown when it is first put down, such as Roar. Empty shows none.
@export var entrance: StringName = &""
## The move shown when the DM presses F, such as Bite. Empty shows none.
@export var attack: StringName = &""
## The numbers it starts with, for the rules of the game. Without one it gets plain ones.
@export var sheet: CharacterSheet
@export_group("Look")
## Makes the painted colors brighter.
@export_range(0.3, 4.0, 0.05) var brightness: float = 1.0
## How strongly shiny spots shine.
@export_range(0.0, 2.0, 0.05) var shine: float = 0.8
## 1 has one crisp shadow, 0 is soft watercolor.
@export_range(0.0, 1.0, 0.05) var cel: float = 0.5
@export_range(0.0, 3.0, 0.1) var line_width: float = 1.0
## The light of parts whose material is called Glow in Blender. It tints their painted color.
@export var glow_color: Color = Color.WHITE
@export_range(0.0, 4.0, 0.05) var glow_energy: float = 0.7

const BLEND: float = 0.35
const GAITS: Array[StringName] = [&"Stand", &"Walk", &"Run"]

var _moves: AnimationPlayer


func _ready() -> void:
	var body := _make_body()
	body.rotation.y = PI # The models face +Z, everything in the game faces -Z.
	body.scale = Vector3.ONE * size
	add_child(body)
	var players := body.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_moves = players[0]
		for move in GAITS:
			if _moves.has_animation(move):
				_moves.get_animation(move).loop_mode = Animation.LOOP_LINEAR
		_moves.play(&"Stand")
		_moves.seek(randf() * _moves.current_animation_length) # So two of a kind never sway together.


## Other kinds of body, such as stand-ins, are made here instead.
func _make_body() -> Node3D:
	var folder := scene_file_path.get_base_dir()
	var body := (load(folder + "/body.glb") as PackedScene).instantiate() as Node3D
	var picture := load(folder + "/paint.png") as Texture2D
	var look := PaintKit.material(PaintKit.INK_METAL, {
		&"picture": picture, &"picture_brightness": brightness, &"metal_shine": shine, &"cel": cel, &"shadow_step": 0.04})
	if line_width > 0.0:
		look.next_pass = PaintKit.bare_material(PaintKit.INK_OUTLINE, {&"picture": picture, &"line_width": line_width})
	var glow := look.duplicate() as ShaderMaterial # Painted like the rest, with a light of its own.
	glow.next_pass = null
	glow.set_shader_parameter(&"glow_light", Vector3(glow_color.r, glow_color.g, glow_color.b) * glow_energy)
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for surface in part.mesh.get_surface_count():
			var made := part.mesh.surface_get_material(surface)
			part.set_surface_override_material(surface, glow if made != null and made.resource_name.begins_with("Glow") else look)
	return body


## Call every physics frame with the real movement. Characters answer to the same call.
func animate(speed: float, _on_ground: bool, _delta: float) -> void:
	if _moves == null or (_moves.is_playing() and not _moves.current_animation in GAITS and speed < 0.1):
		return # A roar or a bite plays to its end, unless it is sent off.
	if speed > 0.1:
		var middle := (walking_speed + running_speed) * 0.5
		if _moves.has_animation(&"Run") and speed > middle * (0.85 if _moves.current_animation == &"Run" else 1.0):
			_moves.play(&"Run", BLEND, speed / (run_pace * size))
		else:
			_moves.play(&"Walk", BLEND, speed / (walk_pace * size))
	else:
		_moves.play(&"Stand", BLEND)


## Plays a move once, such as Roar or Bite. Nothing happens if it has none by that name.
func show_move(move: StringName) -> void:
	if _moves != null and _moves.has_animation(move):
		_moves.play(move, 0.2)


func strike() -> void:
	show_move(attack)


func enter() -> void:
	show_move(entrance)
