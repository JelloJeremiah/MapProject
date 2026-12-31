class_name MapWindows
extends Node3D
## Every window in a map. Houses nobody can enter get `add_window`: glass with a painted room behind it that
## shifts as you walk past. Buildings with a real inside get `add_clear_window`, set in a real hole in the wall.
## The map's Windows settings say how dusty, broken, boarded up, frosted or mossy they are, and weather adds
## snow, frost and raindrops by itself. All glass is drawn together, so hundreds cost little.

const ROOM_LOOK: Shader = preload("res://shaders/window.gdshader")
const CLEAR_LOOK: Shader = preload("res://shaders/window_clear.gdshader")
const FRAME := Color("4a3c32")
const CELL: float = 30.0 # Frames this close together share a mesh.

## What is behind the glass. ANY is mostly homes, with some stores and workshops.
enum Room { HOME, STORE, WORKSHOP, EMPTY, ANY }

var _map: GameMap
var _random := RandomNumberGenerator.new()
var _rooms: Array[Array] = [] # Each window's place, wear and extra, as the shader wants them.
var _clear: Array[Array] = []
var _frames: Dictionary[Vector2i, SurfaceTool] = {}
var _look: ShaderMaterial


func build(map: GameMap) -> void:
	_map = map
	_random.seed = map.map_seed + 900


## Glass with a painted room behind it. `place` is the middle of the glass, just in front of the wall, with
## its Z pointing out of the house. `wear` multiplies the map's dust and damage: 0.3 for a house that is
## looked after, 3 for a ruin. Use Color.TRANSPARENT as `frame` if you build your own frame, and then say
## how many `panes` it has. `lit` is the chance of a lamp inside; leave it out for the map's own.
func add_window(place: Transform3D, size: Vector2, room: Room = Room.ANY, wear: float = 1.0,
		frame: Color = FRAME, panes: Vector2i = Vector2i.ZERO, lit: float = -1.0) -> void:
	if room == Room.ANY:
		var pick := _random.randf()
		room = Room.HOME if pick < 0.7 else (Room.STORE if pick < 0.85 else Room.WORKSHOP)
	_add(_rooms, place, size, room, wear, frame, panes, lit)


## True glass, to look in or out of a building with a real inside. Leave a hole in the wall for it, with an
## unseen block across the hole so nobody climbs through.
func add_clear_window(place: Transform3D, size: Vector2, wear: float = 1.0, frame: Color = FRAME, panes: Vector2i = Vector2i.ZERO) -> void:
	_add(_clear, place, size, Room.EMPTY, wear, frame, panes, 0.0)


## Called by GameMap once the landmarks are built. False if the map has no windows.
func finish() -> bool:
	if _rooms.is_empty() and _clear.is_empty():
		return false
	_look = PaintKit.bare_material(ROOM_LOOK, {&"noise": PaintKit.NOISE, &"moss_color": _map.colors.moss_color})
	_draw_glass(_rooms, _look)
	var clear := PaintKit.bare_material(CLEAR_LOOK, {&"noise": PaintKit.NOISE, &"moss_color": _map.colors.moss_color})
	clear.render_priority = -50 # After the paint pass (-128) and the river (-100).
	var glass := _draw_glass(_clear, clear)
	if glass != null:
		glass.layers = WaterMirror.UNREFLECTED
	var wood := PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD)
	for cell in _frames:
		PaintKit.add_mesh(self, _frames[cell].commit(), wood).visibility_range_end = 90.0
	add_to_group(&"windows")
	return true


## Every window that light can fall out of after dark, as its place and size: those with a lamp painted behind them, and
## clear ones with one of `lamps` in the room.
func shining(lamps: Array[Vector3]) -> Array[Array]:
	var found: Array[Array] = []
	for window in _rooms:
		if (window[2] as Color).r <= 1.0:
			found.append(_opening(window[0]))
	for window in _clear:
		var place: Transform3D = window[0]
		for lamp in lamps:
			var inside := place.basis.z.normalized().dot(place.origin - lamp)
			if inside > 0.3 and inside < 7.0 and absf(lamp.y - place.origin.y) < 2.2 and lamp.distance_to(place.origin) < 8.0:
				found.append(_opening(place))
				break
	return found


func _opening(place: Transform3D) -> Array:
	return [place.orthonormalized(), Vector2(place.basis.x.length(), place.basis.y.length())]


## Called by Atmosphere: the light outside, and how dark it is, from 0 to 1.
func set_light(light: Color, darkness: float) -> void:
	_look.set_shader_parameter(&"daylight", light)
	_look.set_shader_parameter(&"lamps", clampf(0.15 + darkness * 2.0, 0.0, 1.0))


func _add(list: Array[Array], place: Transform3D, size: Vector2, room: Room, wear: float, frame: Color, panes: Vector2i, lit: float) -> void:
	place.basis = place.basis.orthonormalized()
	if frame == FRAME: # Each house has its own wood. Neighboring windows match.
		frame = Timber.kind(frame, Timber.number_at((place.origin / 12.0).round() * 0.13))
	if panes == Vector2i.ZERO:
		panes = Vector2i.ONE if frame.a == 0.0 else Vector2i((size / 0.55).round())
	panes = panes.clamp(Vector2i.ONE, Vector2i(7, 7))
	# Every number is drawn each time, so changing one setting does not rearrange the rest.
	var seed_of := _random.randf()
	var lamp := _random.randf()
	var is_lit: bool = _random.randf() < (_map.lit_windows if lit < 0.0 else lit)
	var dust := clampf(_map.window_dust * wear * _random.randf_range(0.55, 1.35), 0.0, 1.0)
	var is_broken: bool = _random.randf() < _map.broken_windows * wear
	var broken := _random.randf_range(0.3, 0.95) if is_broken else 0.0
	var growth := clampf(_map.window_moss * wear * _random.randf_range(0.5, 1.4), 0.0, 1.0)
	var frost := clampf(_map.window_frost * _random.randf_range(0.75, 1.2), 0.0, 1.0)
	var is_boarded: bool = _random.randf() < _map.boarded_windows * wear
	var boards := _random.randi_range(2, 3)
	var tilts: Array[float] = [_random.randf_range(-0.22, 0.22), _random.randf_range(-0.22, 0.22), _random.randf_range(-0.22, 0.22)]
	list.append([place.scaled_local(Vector3(size.x, size.y, 1.0)), Color(seed_of, dust, broken, growth),
			Color(lamp if is_lit and room != Room.EMPTY else 2.0, frost, panes.x + panes.y * 8, room)])
	if frame.a > 0.0:
		_add_frame(place, size, panes, frame)
	if is_boarded:
		var wood := (FRAME if frame.a == 0.0 else frame).lightened(0.15)
		for board in boards:
			var up := ((board + 0.5) / boards - 0.5) * size.y
			_box(place * Transform3D(Basis(Vector3.BACK, tilts[board]), Vector3(0.0, up, 0.09 + board * 0.012)),
					Vector3(size.x + 0.28, 0.15, 0.025), wood.darkened(absf(tilts[board])))


func _add_frame(place: Transform3D, size: Vector2, panes: Vector2i, color: Color) -> void:
	for side: float in [-0.5, 0.5]:
		_box(place.translated_local(Vector3(side * (size.x + 0.08), 0.0, 0.02)), Vector3(0.1, size.y + 0.16, 0.1), color)
	_box(place.translated_local(Vector3(0.0, (size.y + 0.08) * 0.5, 0.02)), Vector3(size.x + 0.24, 0.1, 0.12), color)
	_box(place.translated_local(Vector3(0.0, -(size.y + 0.08) * 0.5, 0.05)), Vector3(size.x + 0.34, 0.08, 0.2), color.lightened(0.08))
	for bar in range(1, panes.x):
		_box(place.translated_local(Vector3((bar / float(panes.x) - 0.5) * size.x, 0.0, 0.01)), Vector3(0.035, size.y, 0.045), color)
	for bar in range(1, panes.y):
		_box(place.translated_local(Vector3(0.0, (bar / float(panes.y) - 0.5) * size.y, 0.01)), Vector3(size.x, 0.035, 0.045), color)


func _draw_glass(list: Array[Array], look: ShaderMaterial) -> MultiMeshInstance3D:
	if list.is_empty():
		return null
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = QuadMesh.new()
	many.instance_count = list.size()
	for index in list.size():
		many.set_instance_transform(index, list[index][0])
		many.set_instance_custom_data(index, list[index][1])
		many.set_instance_color(index, list[index][2])
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = many
	drawn.material_override = look
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drawn)
	return drawn


func _box(place: Transform3D, size: Vector3, color: Color) -> void:
	var cell := Vector2i(floori(place.origin.x / CELL), floori(place.origin.z / CELL))
	if not _frames.has(cell):
		_frames[cell] = SurfaceTool.new()
		_frames[cell].begin(Mesh.PRIMITIVE_TRIANGLES)
		Timber.prepare(_frames[cell])
	var tool := _frames[cell]
	Timber.add(tool, place, size, color)
