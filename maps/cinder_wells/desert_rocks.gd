class_name DesertRocks
extends RefCounted
## Layered desert rock: mesas, arches and thin spires, each one solid mesh.

const BANDS: Array[Color] = [Color("a4573f"), Color("c98a62"), Color("84473c"), Color("c99d78"), Color("93564c"), Color("b8785a"), Color("6f4a4a"), Color("bd8a68")]

var _bumps := FastNoiseLite.new()
var _look: ShaderMaterial


func _init(rock_seed: int) -> void:
	_bumps.seed = rock_seed
	_bumps.frequency = 0.06
	_bumps.fractal_octaves = 4
	_look = PaintKit.material(PaintKit.PAINT, {
		&"rim_amount": 0.12, &"crag": 0.75, &"surface_kind": PaintKit.Surface.ROCK, &"moss_amount": 0.0, &"moss_color": Color("a0714c")})


## A table mountain: a skirt of rubble, sheer walls broken by ledges, and a flat top.
func mesa(parent: Node3D, foot: Vector3, radius: float, height: float, columns: int = 88, solid: bool = true) -> void:
	var rows: Array[PackedVector3Array] = []
	var levels := 26
	for level in levels + 5:
		var up := minf(level / float(levels), 1.0)
		var row := PackedVector3Array()
		for column in columns:
			var way := Vector2.from_angle(column * TAU / columns)
			var place := Vector2(foot.x, foot.z) + way * radius
			var gully := absf(_bumps.get_noise_3d(place.x * 40.0 / maxf(radius, 10.0), up * height * 0.35, place.y * 40.0 / maxf(radius, 10.0)))
			var out := radius * (1.0 + _bumps.get_noise_2d(place.x * 0.35, place.y * 0.35) * 0.55 - gully * 0.3)
			# Skirt, then walls that step back at each hard layer.
			out *= 1.0 + 0.34 * pow(1.0 - minf(up / 0.3, 1.0), 1.6)
			var step := up * 5.0 + _bumps.get_noise_2d(way.x * 26.0, way.y * 26.0) * 2.6
			out *= 1.0 - 0.055 * (floorf(step) + smoothstep(0.72, 1.0, step - floorf(step)))
			out += _bumps.get_noise_3d(place.x * 1.3, up * height * 0.8, place.y * 1.3) * 2.2
			if level > levels:
				out *= 1.0 - (level - levels) / 4.0 * 0.97
			var high := up * height * (1.0 + _bumps.get_noise_2d(way.x * 14.0 + 40.0, way.y * 14.0) * 0.16)
			if level > levels:
				high += _bumps.get_noise_2d(way.x * out * 1.5, way.y * out * 1.5) * 1.4 + (level - levels) * 0.25
			row.append(Vector3(way.x * out, high - 3.0, way.y * out))
		rows.append(row)
	_raise(parent, rows, Transform3D(Basis(), foot), solid, foot.y, true)


## A bridge of rock wide enough to ride through.
func arch(parent: Node3D, place: Transform3D, half: float, height: float, thick: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step in 33:
		var turn := PI * step / 32.0
		var middle := Vector3(-cos(turn) * half, sin(turn) * height - 1.5, 0.0)
		var out := Vector3(-cos(turn) * height, sin(turn) * half, 0.0).normalized()
		var wide := thick * (0.75 + 0.75 * pow(absf(cos(turn)), 2.0))
		var row := PackedVector3Array()
		for part in 22:
			var round := part * TAU / 22.0
			var way := out * cos(round) + Vector3.BACK * sin(round) * 1.2
			row.append(middle + way * wide * (1.0 + _bumps.get_noise_3dv((middle + way * wide) * 3.0) * 0.55))
		rows.append(row)
	_raise(parent, rows, place, true, place.origin.y, false)


## A spire with a hard stone balanced on top.
func spire(parent: Node3D, foot: Vector3, radius: float, height: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for level in 17:
		var up := level / 16.0
		var wide := radius * (1.25 - 0.75 * up + 0.16 * sin(up * 15.0 + foot.x))
		if up > 0.8:
			wide = radius * (0.95 if up < 0.97 else 0.12)
		var row := PackedVector3Array()
		for part in 15:
			var way := Vector2.from_angle(part * TAU / 15.0)
			var bump := 1.0 + _bumps.get_noise_3d(foot.x * 5.0 + way.x * 14.0, up * height * 5.0, foot.z * 5.0 + way.y * 14.0) * 0.45
			row.append(Vector3(way.x * wide * bump, up * height - 0.8, way.y * wide * bump))
		rows.append(row)
	_raise(parent, rows, Transform3D(Basis(), foot), true, foot.y, true)


## Joins rings of points into one smooth, striped rock.
func _raise(parent: Node3D, rows: Array[PackedVector3Array], place: Transform3D, solid: bool, base: float, upright: bool) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := rows[0].size()
	var climbed := 0.0
	for level in rows.size():
		if level > 0:
			climbed += rows[level][0].distance_to(rows[level - 1][0])
		for column in count + 1:
			var point := rows[level][column % count]
			var world := place * point
			var layer := (world.y - base) * 0.42 + _bumps.get_noise_2d(world.x * 0.5, world.z * 0.5) * 1.6 + 40.0
			var color := BANDS[int(layer) % BANDS.size()].lerp(BANDS[(int(layer) + 1) % BANDS.size()], smoothstep(0.7, 1.0, layer - floorf(layer)))
			tool.set_color(color.srgb_to_linear())
			tool.set_uv(Vector2(column * TAU / count * rows[0][0].length() if upright else climbed, climbed if upright else column * 0.9))
			tool.add_vertex(point)
	for level in rows.size() - 1:
		for column in count:
			var a := level * (count + 1) + column
			var c := a + count + 1
			for index: int in [a, a + 1, c, a + 1, c + 1, c]:
				tool.add_index(index)
	tool.generate_normals()
	var mesh := tool.commit()
	if solid:
		var body := StaticBody3D.new()
		body.transform = place
		PaintKit.add_mesh(body, mesh, _look)
		var shape := mesh.create_trimesh_shape()
		shape.backface_collision = true
		PaintKit.add_shape(body, shape)
		parent.add_child(body)
	else:
		PaintKit.add_mesh(parent, mesh, _look, place).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
