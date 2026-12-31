class_name MapDoor
extends Node3D
## A door that swings open and shut when someone uses it. Its hinge is at its own middle, with the
## door lying along X and Z pointing outdoors. It opens inward.

const SWING: float = 1.75 # Radians. A little past square, so it rests out of the way.

var is_open: bool = false
## A door from props/parts, such as "door_iron", instead of boards. Set it before `build`.
var skin: String = ""
var rust: float = 0.3

var _wide: float = 1.0
var _hinge := Node3D.new()
var _shape: CollisionShape3D
var _is_moving: bool = false


func build(size: Vector2, color: Color, starts_open: bool, random: RandomNumberGenerator) -> void:
	_wide = size.x
	is_open = starts_open
	add_child(_hinge)
	_hinge.rotation.y = SWING if is_open else 0.0
	color = color.lightened(random.randf() * 0.06)
	if skin != "":
		var batch := PartBatch.new()
		batch.rust = rust
		batch.put(skin, Transform3D(Basis.from_scale(Vector3(size.x, size.y / 2.1, 1.0)), Vector3(size.x * 0.5, size.y * 0.5, 0.0)), color)
		batch.finish(_hinge)
	else:
		_board_up(size, color)
	var body := StaticBody3D.new()
	_hinge.add_child(body)
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, 0.08)
	_shape.shape = box
	_shape.position = Vector3(size.x * 0.5, size.y * 0.5, 0.0)
	body.add_child(_shape)
	# People reach for the middle of the doorway, not for the hinge.
	var reach := DoorReach.new()
	reach.door = self
	reach.position = Vector3(size.x * 0.5, 0.0, 0.0)
	reach.add_to_group(&"interactable")
	add_child(reach)


## The usual door: upright boards with iron bands.
func _board_up(size: Vector2, color: Color) -> void:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(wood)
	Timber.add_boards(wood, Transform3D(Basis(), Vector3(size.x * 0.5, size.y * 0.5, 0.0)), Vector3(size.x, size.y, 0.06), color, 1, 0)
	var iron := PaintKit.metal(Color("3a3a40"), 0.35, PaintKit.Grain.X)
	for up: float in [0.18, 0.82]:
		Timber.add(wood, Transform3D(Basis(), Vector3(size.x * 0.5, size.y * up, -0.045)), Vector3(size.x - 0.1, 0.16, 0.035), color.darkened(0.12), 0)
		_part(Vector3(size.x * 0.36, size.y * up, 0.04), Vector3(size.x * 0.7, 0.06, 0.02), iron)
	for face: float in [-1.0, 1.0]:
		_part(Vector3(size.x - 0.12, size.y * 0.47, face * 0.07), Vector3(0.045, 0.16, 0.045), iron)
	PaintKit.add_mesh(_hinge, wood.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD))


## Where people stand to use a door.
class DoorReach extends Node3D:
	var door: MapDoor

	func prompt_for(_who: Player) -> String:
		return "E   close the door" if door.is_open else "E   open the door"

	func interact(_who: Player) -> void:
		door.use()


func use() -> void:
	if _is_moving:
		return
	is_open = not is_open
	# Each door has a pitch of its own, so a house learns to be recognized by ear.
	var own := 0.9 + 0.2 * fposmod(global_position.x * 0.31 + global_position.z * 0.57, 1.0)
	SoundKit.play("doors/open" if is_open else "doors/close", global_transform * Vector3(_wide * 0.5, 1.0, 0.0), -6.0, own, 0.5, 3.5)
	_is_moving = true
	_shape.disabled = true # A moving door never pushes or traps anyone.
	var swing := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	swing.tween_property(_hinge, ^"rotation:y", SWING if is_open else 0.0, 0.9)
	swing.tween_callback(_settle)


## Turns solid again, once nobody stands where the door now is.
func _settle() -> void:
	while _is_blocked():
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	_shape.disabled = false
	_is_moving = false


func _is_blocked() -> bool:
	if not is_inside_tree():
		return false
	for who: Node3D in get_tree().get_nodes_in_group(&"wades"):
		var at := _shape.global_transform.affine_inverse() * who.global_position
		if absf(at.x) < _wide * 0.5 + 0.4 and absf(at.z) < 0.45 and absf(at.y) < 2.5:
			return true
	return false


func _part(at: Vector3, size: Vector3, look: Material) -> void:
	PaintKit.add_mesh(_hinge, _box_mesh(size), look, Transform3D(Basis(), at))


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
