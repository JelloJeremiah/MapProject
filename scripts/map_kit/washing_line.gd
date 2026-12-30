class_name WashingLine
extends Node3D
## Washing or dyed cloth on a rope, swinging a little in the wind. Made by `MapLinks.washing_line`.

const LINENS: Array[Color] = [Color("e4dcc8"), Color("d8cfba"), Color("b9c3c4"), Color("c9a58a"), Color("8f9c8a")]
const SIGHT: float = 55.0

var _cloths: Array[MeshInstance3D] = []
var _clock: float = 0.0


func hang(map: GameMap, from: Vector3, to: Vector3, posts: bool, dyes: Array[Color]) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = map.map_seed + roundi(from.x * 17.0 + to.z * 31.0)
	_clock = random.randf() * 20.0
	var body := StaticBody3D.new()
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(wood)
	var rope := SurfaceTool.new()
	rope.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(rope)
	if posts:
		for end: Vector3 in [from, to]:
			var foot := map.terrain.ground(Vector2(end.x, end.z))
			Timber.add_pole(wood, foot + Vector3.DOWN * 0.4, end + Vector3.UP * 0.12, 0.07, MapLinks.WOOD, 8, 0.055)
			var shape := CylinderShape3D.new()
			shape.radius = 0.09
			shape.height = end.y - foot.y
			PaintKit.add_shape(body, shape, Transform3D(Basis(), (foot + end) * 0.5))
			map.terrain.keep_clear(Vector2(end.x, end.z), 3.0, 0.4)
		PaintKit.add_mesh(self, wood.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD))
	var long := from.distance_to(to)
	var sag := func(share: float) -> Vector3: return from.lerp(to, share) + Vector3.DOWN * sin(share * PI) * long * 0.035
	for step in 12:
		Timber.add_pole(rope, sag.call(step / 12.0), sag.call((step + 1) / 12.0), 0.011, Color("b8a67e"), 4)
	PaintKit.add_mesh(self, rope.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD))
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	var turn := Basis(flat, Vector3.UP, flat.cross(Vector3.UP))
	var at := 0.5
	while at < long - 0.8:
		var wide := minf(random.randf_range(0.45, 1.3), long - 0.35 - at)
		var tall := random.randf_range(0.6, 1.25)
		if random.randf() < 0.86:
			var dye := (dyes if not dyes.is_empty() else LINENS)[random.randi() % (dyes.size() if not dyes.is_empty() else LINENS.size())]
			var cloth := PaintKit.add_mesh(self, _cloth(wide, tall, random), PaintKit.fabric(dye, PaintKit.Fabric.LINEN), Transform3D(turn, sag.call((at + wide * 0.5) / long)))
			cloth.set_meta(&"turn", turn)
			_cloths.append(cloth)
		at += wide + random.randf_range(0.08, 0.35)
	add_child(body)


## Both sides are drawn, a finger apart, so that neither is lit from behind.
func _cloth(wide: float, tall: float, random: RandomNumberGenerator) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var folds := random.randf_range(5.0, 9.0)
	var luck := random.randf() * TAU
	for side: float in [-1.0, 1.0]:
		var first := 0 if side < 0.0 else 9 * 7
		for row in 7:
			for column in 9:
				var x := column / 8.0 - 0.5
				var down := row / 6.0
				var fold := sin(x * folds + luck) * 0.055 * (0.3 + down) + sin(x * folds * 2.3 + luck) * 0.02
				tool.add_vertex(Vector3(x * wide * (1.0 - 0.05 * sin(down * PI)), -down * tall - 0.02 * cos(x * 9.0) * down, fold + side * 0.006))
		for row in 6:
			for column in 8:
				var a := first + row * 9 + column
				for index: int in ([a, a + 1, a + 9, a + 1, a + 10, a + 9] if side > 0.0 else [a, a + 9, a + 1, a + 1, a + 9, a + 10]):
					tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


func _process(delta: float) -> void:
	_clock += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null or _cloths.is_empty() or camera.global_position.distance_to(_cloths[0].global_position) > SIGHT:
		return
	for index in _cloths.size():
		var gust := 0.5 + 0.5 * sin(_clock * 0.42 + index * 0.35)
		var lift := 0.05 + gust * (0.13 + 0.06 * sin(_clock * 1.9 + index * 1.7))
		_cloths[index].basis = (_cloths[index].get_meta(&"turn") as Basis) * Basis(Vector3.RIGHT, lift)
