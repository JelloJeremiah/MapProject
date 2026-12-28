class_name TireTracks
extends Node3D
## A line pressed into soft ground by one wheel: a flattened groove with tread marks, and sand pushed up
## along both sides. It is real geometry in the ground's own material, so light falls into it.
## The oldest pieces sink away.

const PIECE: int = 48 # Steps in each piece.
const STEP: float = 0.22 # Metres between steps.
const PIECES: int = 70 # About 740 metres of track.
## Across the track: how far out in half widths, extra metres out, and height as a share of the ridge.
const PROFILE: Array[Vector3] = [
	Vector3(-1.0, -0.2, -1.2), Vector3(-1.0, -0.08, 0.8), Vector3(-1.0, -0.02, 1.0), Vector3(-0.8, 0.0, 0.0),
	Vector3(0.8, 0.0, 0.0), Vector3(1.0, 0.02, 1.0), Vector3(1.0, 0.08, 0.8), Vector3(1.0, 0.2, -1.2)]
const LIFT: float = 0.012 # Keeps the groove from flickering through the ground.

var _land: MapLand
var _colors: MapColors
var _look: ShaderMaterial
var _pieces: Array[MeshInstance3D] = []
var _rows: Array[Dictionary] = []
var _last := Vector3.INF
var _along: float = 0.0


func start(map: GameMap) -> void:
	top_level = true
	_land = map.terrain
	_colors = map.colors
	_look = PaintKit.material(preload("res://shaders/tire_track.gdshader"), {
		&"rim_amount": 0.12, &"surface_kind": map.ground_surface, &"blends_ground": true, &"earth_color": map.colors.earth_color,
		&"bank_kind": map.bank_surface, &"surfaces": PaintKit.SURFACES, &"bumps": PaintKit.BUMPS})


## Call every physics frame while the wheel presses the ground. `half` is half the track's width and
## `ridge` how high the sand is pushed up at its sides, in metres.
func press(place: Vector3, half: float, ridge: float) -> void:
	if _last != Vector3.INF and _last.distance_to(place) > 3.0:
		lift()
	if _last == Vector3.INF:
		_last = place
		_rows.clear()
		return
	var way := place - _last
	way.y = 0.0
	var steps := mini(int(way.length() / STEP), 12)
	for step in steps:
		_last += way.normalized() * STEP
		_along += STEP
		_add_row(Vector2(_last.x, _last.z), Vector2(-way.z, way.x).normalized(), half, ridge)
	if steps > 0:
		_draw()


## The wheel has left the ground.
func lift() -> void:
	_last = Vector3.INF
	_rows.clear()


func _process(delta: float) -> void:
	# The oldest piece settles into the ground before it goes.
	if _pieces.size() > PIECES:
		_pieces[0].position.y -= delta * 0.05
		if _pieces[0].position.y < -0.12 or _pieces.size() > PIECES + 6:
			_pieces.pop_front().queue_free()


func _add_row(spot: Vector2, right: Vector2, half: float, ridge: float) -> void:
	var points := PackedVector3Array()
	var tones := PackedColorArray()
	var wide := half + 0.2
	var left_y := _land.surface_at(spot.x - right.x * wide, spot.y - right.y * wide)
	var middle_y := _land.surface_at(spot.x, spot.y)
	var right_y := _land.surface_at(spot.x + right.x * wide, spot.y + right.y * wide)
	var normal := _land.slope(spot)
	var color := _land.color_at(spot.x, spot.y, middle_y, normal.y, _colors).srgb_to_linear()
	var mix := _land.ground_mix(spot.x, spot.y, normal.y)
	var firm := 1.0 - _land.loose_at(spot.x, spot.y)
	var clay := _land.clay_at(spot.x, spot.y)
	# Loose sand never lies evenly.
	var uneven := 0.75 + 0.5 * absf(sin(_along * 2.3) * cos(_along * 0.71))
	for part in PROFILE:
		var out := part.x * half + part.y
		var share := out / wide
		var y := lerpf(middle_y, left_y if share < 0.0 else right_y, absf(share))
		var high := part.z * ridge * (uneven if part.z > 0.0 else 1.0)
		points.append(Vector3(spot.x + right.x * out, y + LIFT + high, spot.y + right.y * out))
		var tone := Color(color.r, color.g, color.b, firm)
		if part.z == 0.0: # Pressed sand is darker, and its wind ripples are gone.
			tone = Color(color.r * 0.52, color.g * 0.5, color.b * 0.52, 1.0)
		elif part.z > 0.0:
			tone = Color(color.r * 1.08, color.g * 1.07, color.b * 1.04, 1.0)
		tones.append(tone)
	_rows.append({"points": points, "tones": tones, "mix": mix, "along": _along, "half": half, "clay": clay})


func _draw() -> void:
	if _rows.size() < 2:
		return
	if _rows.size() == 2 or _pieces.is_empty():
		_new_piece()
	var points := PackedVector3Array()
	var tones := PackedColorArray()
	var soft := PackedVector2Array()
	var hard := PackedVector2Array()
	var places := PackedFloat32Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var across := PROFILE.size()
	for row in _rows.size():
		var here: PackedVector3Array = _rows[row].points
		var before: PackedVector3Array = _rows[maxi(row - 1, 0)].points
		var after: PackedVector3Array = _rows[mini(row + 1, _rows.size() - 1)].points
		var mix: Vector3 = _rows[row].mix
		for part in across:
			points.append(here[part])
			normals.append((here[mini(part + 1, across - 1)] - here[maxi(part - 1, 0)]).cross(before[part] - after[part]).normalized())
			tones.append(_rows[row].tones[part])
			soft.append(Vector2(mix.x, mix.y))
			hard.append(Vector2(mix.z, _rows[row].clay if PROFILE[part].z <= 0.0 else 0.0))
			places.append_array([_rows[row].along, PROFILE[part].x if absf(PROFILE[part].x) < 0.9 else PROFILE[part].x * 1.3, _rows[row].half, 0.0])
			if row > 0 and part > 0:
				var corner := row * across + part
				indices.append_array([corner - across - 1, corner - 1, corner - across, corner - across, corner - 1, corner])
	for index in normals.size():
		if normals[index].y < 0.0:
			normals[index] = -normals[index]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = tones
	arrays[Mesh.ARRAY_TEX_UV] = soft
	arrays[Mesh.ARRAY_TEX_UV2] = hard
	arrays[Mesh.ARRAY_CUSTOM0] = places
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	_pieces[-1].mesh = mesh
	if _rows.size() > PIECE:
		_rows = [_rows[-1]] # The next piece begins where this one ends.


func _new_piece() -> void:
	var piece := MeshInstance3D.new()
	piece.material_override = _look
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.layers = WaterMirror.UNREFLECTED
	piece.visibility_range_end = 140.0
	add_child(piece)
	_pieces.append(piece)
