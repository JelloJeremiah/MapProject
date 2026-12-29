class_name Figurine
extends CreatureModel
## A carved stone playing piece, standing in for any monster that has no model yet.

const STONE_COLOR := Color("8d8577")
const FOOT_COLOR := Color("4c3a2c")
## The outline from the bottom up: distance from the middle and height, for a piece one metre tall.
const OUTLINE: Array[Vector2] = [
	Vector2(0.0, 0.06), Vector2(0.225, 0.06), Vector2(0.235, 0.09), Vector2(0.215, 0.125), Vector2(0.165, 0.15), Vector2(0.15, 0.18),
	Vector2(0.115, 0.30), Vector2(0.09, 0.46), Vector2(0.08, 0.60), Vector2(0.105, 0.625), Vector2(0.15, 0.65), Vector2(0.15, 0.675),
	Vector2(0.10, 0.70), Vector2(0.125, 0.745), Vector2(0.15, 0.80), Vector2(0.155, 0.85), Vector2(0.14, 0.91), Vector2(0.10, 0.96), Vector2(0.05, 0.99), Vector2(0.0, 1.0)]
const SIDES: int = 28

var _hop: float = 0.0


static func of_size(width: int, height: float) -> Figurine:
	var made := Figurine.new()
	made.squares = width
	made.tall = height
	made.walking_speed = 2.0
	made.running_speed = 3.4
	return made


func _make_body() -> Node3D:
	var body := Node3D.new()
	var turned := SurfaceTool.new()
	turned.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in OUTLINE.size():
		for side in SIDES + 1:
			var angle := side * TAU / SIDES
			turned.add_vertex(Vector3(cos(angle) * OUTLINE[ring].x, OUTLINE[ring].y, sin(angle) * OUTLINE[ring].x) * tall)
	for ring in OUTLINE.size() - 1:
		for side in SIDES:
			var here := ring * (SIDES + 1) + side
			for corner: int in [here, here + 1, here + SIDES + 1, here + 1, here + SIDES + 2, here + SIDES + 1]:
				turned.add_index(corner)
	turned.generate_normals()
	var stone := PaintKit.paint(STONE_COLOR, PaintKit.Surface.STONE, PaintKit.Grain.Y)
	stone.set_shader_parameter(&"opens", false) # Pieces are never cut away, only walls.
	PaintKit.add_mesh(body, turned.commit(), stone)
	var foot := CylinderMesh.new()
	foot.top_radius = squares * 0.5
	foot.bottom_radius = squares * 0.53
	foot.height = 0.07 + 0.02 * squares
	PaintKit.add_mesh(body, foot, PaintKit.paint(FOOT_COLOR, PaintKit.Surface.WOOD, PaintKit.Grain.X), Transform3D(Basis(), Vector3.UP * foot.height * 0.5))
	return body


## It has no legs, so it is hopped across the table by an unseen hand.
func animate(speed: float, _on_ground: bool, delta: float) -> void:
	_hop = fmod(_hop + delta * (1.1 + speed * 0.45), 1.0) if speed > 0.1 else move_toward(_hop, roundf(_hop), delta * 3.0)
	position.y = sin(_hop * PI) * 0.16
