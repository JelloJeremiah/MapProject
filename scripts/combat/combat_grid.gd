class_name CombatGrid
extends Node3D
## The squares of a fight: where somebody can stand, which squares lead to which, and the lines on the ground.
## The squares around the fight are found at once. The rest of the map follows in the background, a little every frame.
## It feels its way outward from where everybody stands, so it works on any map, on bridges and inside buildings.
## Each square of the plan has one height, the floor that was reached first.

const SHADER: Shader = preload("res://shaders/combat_grid.gdshader")
const SQUARE: float = Creature.SQUARE
## The highest step from one square to the next, in metres. Steeper is a wall or a drop.
const STEP: float = 1.0
## Deeper water than this is not for standing in.
const WADING: float = 0.9
## Where the map ends, as MapLand.edge_distance says. Everything short of it that can be stood on is a square.
const EDGE: float = 0.94
const WAYS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const NOWHERE := Vector2i(1 << 30, 0)

## Squares are drawn in patches this many squares wide, and only this near to what the camera looks at, in metres.
const PATCH: int = 12
const DRAWN: float = 120.0
## Thousandths of a millisecond each frame may spend on finding squares, and on drawing them.
const SEARCH_TIME: int = 3500
const DRAW_TIME: int = 2500

## Where the fight began, and how far around it the squares were found at once.
var middle := Vector2.ZERO
var reach: float = 0.0
## The ground in the middle of each square somebody can stand on.
var cells: Dictionary[Vector2i, Vector3] = {}

var _open: Dictionary[Vector2i, int] = {} # Which of WAYS lead on, as bits.
var _space: PhysicsDirectSpaceState3D
var _land: MapLand
var _unasked: Array[RID] = [] # People: they stand on squares, but do not block them for good.
var _look := ShaderMaterial.new()
var _edge: Array[Vector2i] = [] # Squares whose neighbors are still to be looked at.
var _next: int = 0
var _far: float = INF # Nothing farther from the middle is looked at for now.
var _beyond: Array[Vector2i] = [] # Squares that lead farther than that.
var _row: int = 0 # What is still to be searched for places that cannot be walked to, such as islands.
var _column: int = 0
var _searching: bool = false
var _patches: Dictionary[Vector2i, MeshInstance3D] = {}
var _undrawn: Dictionary[Vector2i, bool] = {} # Patches with new squares.
var _fade: Tween
var _spread: Tween
var _reach_shown: Dictionary[Vector2i, Vector3i] = {}


func _ready() -> void:
	_look.shader = SHADER
	_look.render_priority = -40 # After the paint pass, the river and glass.
	_look.set_shader_parameter(&"square", SQUARE)
	hide()


# --- Finding the squares ---

## With `drawn` off that is all, and nothing is shown. Otherwise the rest of the map follows by itself.
## Finds every square within `far` metres of `around` that can be reached from one of the `starts`.
func survey(land: MapLand, around: Vector2, far: float, starts: Array[Vector3], people: Array[RID], drawn: bool = true) -> void:
	_land = land
	_space = get_world_3d().direct_space_state
	_unasked = people
	middle = around
	reach = far
	_forget()
	_far = far
	for start in starts:
		var cell := cell_at(start)
		for ring: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			if _take(cell + ring, start.y):
				_edge.append(cell + ring)
	while _next < _edge.size():
		_look_around(_edge[_next])
		_next += 1
	_far = INF
	_edge = _beyond.duplicate()
	_beyond.clear()
	_next = 0
	if drawn:
		_searching = true
		for patch in _undrawn.keys() as Array[Vector2i]:
			_draw_patch(patch)


## Whether the whole map has been searched.
func is_complete() -> bool:
	return not _searching


## Finds all that is left at once, however long it takes.
func complete() -> void:
	while _searching:
		_search_on()


func _process(_delta: float) -> void:
	if not visible or _land == null:
		return
	var began := Time.get_ticks_usec()
	while _searching and Time.get_ticks_usec() - began < SEARCH_TIME:
		_search_on()
	_draw_nearby()


## A small step of the search: outward from the squares already found, and then wherever nobody can walk to.
func _search_on() -> void:
	if _next < _edge.size():
		_look_around(_edge[_next])
		_next += 1
		return
	_edge.clear()
	_next = 0
	var columns := ceili(_land.size_x / SQUARE)
	var rows := ceili(_land.size_z / SQUARE)
	var corner := Vector2i(floori(-_land.size_x * 0.5 / SQUARE), floori(-_land.size_z * 0.5 / SQUARE))
	for index in 8:
		if _row > rows:
			_searching = false
			return
		var cell := corner + Vector2i(_column, _row)
		_column += 1
		if _column > columns:
			_column = 0
			_row += 1
		if not cells.has(cell):
			var spot := _middle_of(cell, 0.0)
			if _take(cell, _land.height_at(spot.x, spot.z)):
				_edge.append(cell)


## Finds the squares beside one, and which of them can be stepped onto.
func _look_around(cell: Vector2i) -> void:
	for way in WAYS.size():
		if _open.get(cell, 0) & (1 << way):
			continue
		var beside := cell + WAYS[way]
		if not cells.has(beside):
			if Vector2((beside.x + 0.5) * SQUARE, (beside.y + 0.5) * SQUARE).distance_to(middle) > _far:
				if _beyond.is_empty() or _beyond[-1] != cell:
					_beyond.append(cell)
				continue
			if _is_free_between(cells[cell], _middle_of(beside, cells[cell].y)) and _take(beside, cells[cell].y):
				_edge.append(beside)
		if cells.has(beside) and absf(cells[beside].y - cells[cell].y) <= STEP and _is_free_between(cells[cell], cells[beside]):
			_open[cell] = _open.get(cell, 0) | (1 << way)
			_open[beside] = _open.get(beside, 0) | (1 << (way + 2) % 4) # What leads there leads back.


func _forget() -> void:
	cells.clear()
	_open.clear()
	_edge.clear()
	_beyond.clear()
	_undrawn.clear()
	_next = 0
	_row = 0
	_column = 0
	_searching = false
	for patch in _patches:
		_patches[patch].queue_free()
	_patches.clear()


static func cell_at(place: Vector3) -> Vector2i:
	return Vector2i(floori(place.x / SQUARE), floori(place.z / SQUARE))


## Adds a square if somebody coming from the height `from` can stand there.
func _take(cell: Vector2i, from: float) -> bool:
	if cells.has(cell):
		return false
	var spot := _middle_of(cell, from)
	if absf(spot.x) > _land.size_x * 0.5 or absf(spot.z) > _land.size_z * 0.5 or _land.edge_distance(spot.x, spot.z) > EDGE or _land.from_drop(spot.x, spot.z) < 0.7:
		return false
	var hit := _ray(spot + Vector3.UP * (STEP + 0.1), spot + Vector3.DOWN * (STEP + 0.1))
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.6:
		return false
	spot = hit["position"]
	if _land.has_water(spot.z) and _land.from_water(spot.x, spot.z) < 12.0 and _land.water_level(spot.x, spot.z) - spot.y > WADING:
		return false
	var body := CylinderShape3D.new()
	body.radius = 0.4
	body.height = 1.1
	var question := PhysicsShapeQueryParameters3D.new()
	question.shape = body
	question.transform.origin = spot + Vector3.UP * 1.05 # Its foot is off the ground, so slopes and low stones do not count.
	question.collision_mask = 1
	question.exclude = _unasked
	if not _space.intersect_shape(question, 1).is_empty():
		return false
	cells[cell] = spot
	_undrawn[_patch_of(cell)] = true
	return true


func _is_free_between(a: Vector3, b: Vector3) -> bool:
	var up := Vector3.UP * 1.15
	return _ray(a + up, b + up).is_empty() and _ray(b + up, a + up).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, _unasked))


static func _middle_of(cell: Vector2i, height: float) -> Vector3:
	return Vector3((cell.x + 0.5) * SQUARE, height, (cell.y + 0.5) * SQUARE)


# --- Standing on them. Somebody `wide` squares across stands on that many each way, counted from the corner `base` ---

## The corner square for somebody whose middle is at `place`.
static func base_at(place: Vector3, wide: int) -> Vector2i:
	return Vector2i(roundi(place.x / SQUARE - wide * 0.5), roundi(place.z / SQUARE - wide * 0.5))


static func squares_of(base: Vector2i, wide: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for x in wide:
		for z in wide:
			found.append(base + Vector2i(x, z))
	return found


## Where the middle of somebody stands.
func place_of(base: Vector2i, wide: int) -> Vector3:
	var height := 0.0
	for cell in squares_of(base, wide):
		height += cells[cell].y
	return Vector3((base.x + wide * 0.5) * SQUARE, height / (wide * wide), (base.y + wide * 0.5) * SQUARE)


func fits(base: Vector2i, wide: int, taken: Dictionary[Vector2i, bool]) -> bool:
	for cell in squares_of(base, wide):
		if not cells.has(cell) or taken.has(cell):
			return false
		var ways: int = _open.get(cell, 0)
		if (cell.x < base.x + wide - 1 and not ways & 1) or (cell.y < base.y + wide - 1 and not ways & 2):
			return false # A wall or a drop runs through it.
	return true


## The nearest free place, or NOWHERE. Heights count for more, so nobody ends up on another floor.
func nearest(place: Vector3, wide: int, taken: Dictionary[Vector2i, bool]) -> Vector2i:
	var best := NOWHERE
	var least := INF
	var half := wide * 0.5
	var start := base_at(place, wide)
	for ring in 80: # Outward, until nothing farther can be nearer.
		if maxf(ring - 1.0, 0.0) * SQUARE > sqrt(least):
			break
		for x in range(-ring, ring + 1):
			for z in range(-ring, ring + 1) if absi(x) == ring else ([-ring, ring] if ring > 0 else [0]):
				var cell := start + Vector2i(x, z)
				if not cells.has(cell):
					continue
				var away := Vector3((cell.x + half) * SQUARE - place.x, (cells[cell].y - place.y) * 1.5, (cell.y + half) * SQUARE - place.z).length_squared()
				if away < least and fits(cell, wide, taken):
					least = away
					best = cell
	return best


## The places to pass on the way, without the first. Empty if there is no way.
func way_between(from: Vector2i, to: Vector2i, wide: int, taken: Dictionary[Vector2i, bool]) -> Array[Vector3]:
	var way := _way_inside(Rect2i(from, Vector2i.ZERO).expand(to).grow(12), from, to, wide, taken)
	if way.is_empty() and from != to:
		way = _way_inside(Rect2i(from, Vector2i.ZERO).expand(to).grow(45), from, to, wide, taken) # A long way around.
	return way


func _way_inside(box: Rect2i, from: Vector2i, to: Vector2i, wide: int, taken: Dictionary[Vector2i, bool]) -> Array[Vector3]:
	var way: Array[Vector3] = []
	var web := AStar2D.new()
	var numbers: Dictionary[Vector2i, int] = {}
	for x in range(box.position.x, box.end.x + 1):
		for z in range(box.position.y, box.end.y + 1):
			var cell := Vector2i(x, z)
			if cells.has(cell) and (cell == from or fits(cell, wide, taken)):
				numbers[cell] = numbers.size()
				web.add_point(numbers[cell], Vector2(cell))
	if not numbers.has(from) or not numbers.has(to):
		return way
	for cell in numbers:
		var east := _leads(cell, 0, wide, numbers)
		var south := _leads(cell, 1, wide, numbers)
		if east:
			web.connect_points(numbers[cell], numbers[cell + Vector2i.RIGHT])
		if south:
			web.connect_points(numbers[cell], numbers[cell + Vector2i.DOWN])
		# Corners are never cut: both ways around must be open.
		if east and south and _leads(cell + Vector2i.RIGHT, 1, wide, numbers) and _leads(cell + Vector2i.DOWN, 0, wide, numbers):
			web.connect_points(numbers[cell], numbers[cell + Vector2i.ONE])
			web.connect_points(numbers[cell + Vector2i.RIGHT], numbers[cell + Vector2i.DOWN])
	for spot in web.get_point_path(numbers[from], numbers[to]).slice(1):
		way.append(place_of(Vector2i(spot), wide))
	return way


## The squares joined to this one that also pass `test`, at most `most` of them.
func joined(from: Vector2i, test: Callable, most: int = 1500) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	if not cells.has(from) or not test.call(cells[from]):
		return found
	var seen: Dictionary[Vector2i, bool] = {from: true}
	found.append(from)
	var next := 0
	while next < found.size() and found.size() < most:
		for way in WAYS.size():
			var beside := found[next] + WAYS[way]
			if _open.get(found[next], 0) & (1 << way) and not seen.has(beside):
				seen[beside] = true
				if test.call(cells[beside]):
					found.append(beside)
		next += 1
	return found


## Every place somebody can get to in this many steps from side to side, as in old tactics games: corners cost two.
## For each, the place before it (x, y) and how many steps it takes (z).
func within(from: Vector2i, wide: int, taken: Dictionary[Vector2i, bool], steps: int) -> Dictionary[Vector2i, Vector3i]:
	var found: Dictionary[Vector2i, Vector3i] = {from: Vector3i(from.x, from.y, 0)}
	var edge: Array[Vector2i] = [from]
	var next := 0
	while next < edge.size():
		var base := edge[next]
		next += 1
		var taken_steps := found[base].z + 1
		if taken_steps > steps:
			break
		for way in WAYS.size():
			var beside := base + WAYS[way]
			if found.has(beside) or not fits(beside, wide, taken):
				continue
			var free := true
			for cell in squares_of(base, wide):
				free = free and bool(_open.get(cell, 0) & (1 << way))
			if free:
				found[beside] = Vector3i(base.x, base.y, taken_steps)
				edge.append(beside)
	return found


## The places to pass to one of those that `within` found, with as few turns as it allows.
func steps_to(to: Vector2i, found: Dictionary[Vector2i, Vector3i], wide: int) -> Array[Vector3]:
	var way: Array[Vector3] = []
	var here := to
	var last := Vector2i.ZERO
	while found[here].z > 0:
		way.append(place_of(here, wide))
		var before := Vector2i(found[here].x, found[here].y)
		if last != Vector2i.ZERO and found.get(here + last, Vector3i.MAX).z == found[here].z - 1 and _is_step(here + last, here, wide):
			before = here + last # Straight on, if that is just as short.
		last = before - here
		here = before
	way.reverse()
	return way


func _is_step(from: Vector2i, to: Vector2i, wide: int) -> bool:
	var way := WAYS.find(to - from)
	for cell in squares_of(from, wide):
		if not _open.get(cell, 0) & (1 << way):
			return false
	return true


func _leads(base: Vector2i, way: int, wide: int, numbers: Dictionary[Vector2i, int]) -> bool:
	if not numbers.has(base) or not numbers.has(base + WAYS[way]):
		return false
	for cell in squares_of(base, wide):
		if not cells.has(cell) or not _open.get(cell, 0) & (1 << way):
			return false
	return true


# --- What it looks like ---

func appear() -> void:
	_run_fade(1.0, 1.6)


func fade_out() -> void:
	point_at(NOWHERE, 1)
	show_reach({}, 1)
	_run_fade(0.0, 0.9)


func vanish() -> void:
	if _fade != null:
		_fade.kill()
	_forget()
	show_reach({}, 1)
	hide()


## Paints the squares somebody can move to blue, spreading outward from them. Nothing takes the color away again.
func show_reach(found: Dictionary[Vector2i, Vector3i], wide: int) -> void:
	if found == _reach_shown:
		return
	var is_new: bool = _reach_shown.is_empty() or found.is_empty() or found.keys()[0] != _reach_shown.keys()[0]
	_reach_shown = found
	if found.size() < 2:
		_look.set_shader_parameter(&"reach_size", Vector2i.ZERO)
		return
	var box := Rect2i(found.keys()[0], Vector2i.ZERO)
	for base in found:
		box = box.expand(base).expand(base + Vector2i(wide, wide))
	var picture := Image.create_empty(box.size.x, box.size.y, false, Image.FORMAT_R8)
	for base in found: # The nearest come first, so each square keeps its fewest steps.
		for cell in squares_of(base, wide):
			var spot := cell - box.position
			if picture.get_pixelv(spot).r == 0.0:
				picture.set_pixelv(spot, Color8(found[base].z + 1, 0, 0))
	_look.set_shader_parameter(&"reach_map", ImageTexture.create_from_image(picture))
	_look.set_shader_parameter(&"reach_corner", box.position)
	_look.set_shader_parameter(&"reach_size", box.size)
	if is_new:
		if _spread != null:
			_spread.kill()
		_spread = create_tween()
		_spread.tween_method(func(steps: float) -> void: _look.set_shader_parameter(&"reach_shown", steps), 0.0, 12.0, 0.7)


## Lights up the squares under the mouse.
func point_at(base: Vector2i, wide: int) -> void:
	var half := wide * 0.5
	_look.set_shader_parameter(&"pointed", Vector4.ZERO if base == NOWHERE else Vector4((base.x + half) * SQUARE, (base.y + half) * SQUARE, half * SQUARE, 1.0))


func _run_fade(goal: float, time: float) -> void:
	if _fade != null:
		_fade.kill()
	show()
	_fade = create_tween()
	_fade.tween_method(func(shown: float) -> void: _look.set_shader_parameter(&"shown", shown), 1.0 - goal, goal, time).set_trans(Tween.TRANS_SINE)
	if goal == 0.0:
		_searching = false
		_fade.tween_callback(vanish)


static func _patch_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / PATCH), floori(float(cell.y) / PATCH))


## Draws the patches near what the camera looks at, the nearest first, and lets go of those far away.
func _draw_nearby() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _undrawn.is_empty() and _patches.is_empty():
		return
	var began := Time.get_ticks_usec()
	var aim := middle
	if camera is DmCamera:
		var focus := (camera as DmCamera).focus()
		aim = Vector2(focus.x, focus.z)
	var width := PATCH * SQUARE
	while not _undrawn.is_empty() and Time.get_ticks_usec() - began < DRAW_TIME:
		var best := NOWHERE
		var least := DRAWN
		for patch in _undrawn:
			var away := ((Vector2(patch) + Vector2(0.5, 0.5)) * width).distance_to(aim)
			if away < least:
				least = away
				best = patch
		if best == NOWHERE:
			break
		_draw_patch(best)
	for patch in _patches.keys() as Array[Vector2i]:
		if ((Vector2(patch) + Vector2(0.5, 0.5)) * width).distance_to(aim) > DRAWN * 1.3:
			_patches[patch].queue_free()
			_patches.erase(patch)
			_undrawn[patch] = true


## Two by two small faces for each square, laid over the ground.
func _draw_patch(patch: Vector2i) -> void:
	_undrawn.erase(patch)
	var points := PackedVector3Array()
	var places := PackedVector2Array()
	var far := PackedVector2Array()
	var order := PackedInt32Array()
	for column in PATCH:
		for row in PATCH:
			var cell := patch * PATCH + Vector2i(column, row)
			if not cells.has(cell):
				continue
			var first := points.size()
			var floor_here := cells[cell]
			for z in 3:
				for x in 3:
					var spot := floor_here + Vector3((x - 1) * 0.5 * SQUARE, 0.0, (z - 1) * 0.5 * SQUARE)
					if x != 1 or z != 1:
						var hit := _ray(spot + Vector3.UP * STEP * 0.5, spot + Vector3.DOWN * STEP * 0.8) # Not onto tables.
						if not hit.is_empty():
							spot.y = (hit["position"] as Vector3).y
					points.append(spot + Vector3.UP * 0.03)
					places.append(Vector2(x, z) * 0.5)
					far.append(Vector2(Vector2(spot.x, spot.z).distance_to(middle), 0.0))
			for z in 2:
				for x in 2:
					var at := first + z * 3 + x
					order.append_array([at, at + 1, at + 3, at + 1, at + 4, at + 3])
	if points.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_TEX_UV2] = far
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if not _patches.has(patch):
		var shown := MeshInstance3D.new()
		shown.material_override = _look
		shown.layers = WaterMirror.UNREFLECTED
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shown)
		_patches[patch] = shown
	_patches[patch].mesh = made
	_look.set_shader_parameter(&"reach", reach)
