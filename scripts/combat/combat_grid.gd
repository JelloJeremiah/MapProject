class_name CombatGrid
extends MeshInstance3D
## The squares of a fight: where somebody can stand, which squares lead to which, and the lines on the ground.
## It feels its way outward from where everybody stands, so it works on any map, on bridges and inside buildings.
## Each square of the plan has one height, the floor that was reached first.

const SHADER: Shader = preload("res://shaders/combat_grid.gdshader")
const SQUARE: float = Creature.SQUARE
## The highest step from one square to the next, in metres. Steeper is a wall or a drop.
const STEP: float = 1.0
## Deeper water than this is not for standing in.
const WADING: float = 0.9
const WAYS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const NOWHERE := Vector2i(1 << 30, 0)

var middle := Vector2.ZERO
var reach: float = 0.0
## The ground in the middle of each square somebody can stand on.
var cells: Dictionary[Vector2i, Vector3] = {}

var _open: Dictionary[Vector2i, int] = {} # Which of WAYS lead on, as bits.
var _space: PhysicsDirectSpaceState3D
var _land: MapLand
var _unasked: Array[RID] = [] # People: they stand on squares, but do not block them for good.
var _look := ShaderMaterial.new()
var _fade: Tween
var _spread: Tween
var _reach_shown: Dictionary[Vector2i, Vector3i] = {}


func _ready() -> void:
	_look.shader = SHADER
	_look.render_priority = -40 # After the paint pass, the river and glass.
	_look.set_shader_parameter(&"square", SQUARE)
	material_override = _look
	layers = WaterMirror.UNREFLECTED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()


# --- Finding the squares ---

## With `drawn` off it only finds the way, and shows nothing.
## Finds every square within `far` metres of `around` that can be reached from one of the `starts`.
func survey(land: MapLand, around: Vector2, far: float, starts: Array[Vector3], people: Array[RID], drawn: bool = true) -> void:
	_land = land
	_space = get_world_3d().direct_space_state
	_unasked = people
	middle = around
	reach = far
	cells.clear()
	_open.clear()
	var edge: Array[Vector2i] = []
	for start in starts:
		var cell := cell_at(start)
		for ring: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			if _take(cell + ring, start.y):
				edge.append(cell + ring)
	var next := 0
	while next < edge.size():
		var cell := edge[next]
		next += 1
		for way in WAYS.size():
			var beside := cell + WAYS[way]
			if not cells.has(beside) and _is_free_between(cells[cell], _middle_of(beside, cells[cell].y)) and _take(beside, cells[cell].y):
				edge.append(beside)
			if cells.has(beside) and absf(cells[beside].y - cells[cell].y) <= STEP and _is_free_between(cells[cell], cells[beside]):
				_open[cell] = _open.get(cell, 0) | (1 << way)
	if drawn:
		_draw_lines()


static func cell_at(place: Vector3) -> Vector2i:
	return Vector2i(floori(place.x / SQUARE), floori(place.z / SQUARE))


## Adds a square if somebody coming from the height `from` can stand there.
func _take(cell: Vector2i, from: float) -> bool:
	if cells.has(cell):
		return false
	var spot := _middle_of(cell, from)
	if Vector2(spot.x, spot.z).distance_to(middle) > reach or not _land.can_stand(spot.x, spot.z):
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


## The nearest free place, or NOWHERE.
func nearest(place: Vector3, wide: int, taken: Dictionary[Vector2i, bool]) -> Vector2i:
	var best := NOWHERE
	var least := INF
	var half := wide * 0.5
	for cell in cells:
		var away := Vector3((cell.x + half) * SQUARE - place.x, (cells[cell].y - place.y) * 1.5, (cell.y + half) * SQUARE - place.z).length_squared()
		if away < least and fits(cell, wide, taken):
			least = away
			best = cell
	return best


## The places to pass on the way, without the first. Empty if there is no way.
func way_between(from: Vector2i, to: Vector2i, wide: int, taken: Dictionary[Vector2i, bool]) -> Array[Vector3]:
	var way: Array[Vector3] = []
	var web := AStar2D.new()
	var numbers: Dictionary[Vector2i, int] = {}
	for cell in cells:
		if cell == from or fits(cell, wide, taken):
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
	cells.clear()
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
		_fade.tween_callback(hide)


## Two by two small faces for each square, laid over the ground.
func _draw_lines() -> void:
	mesh = null
	if cells.is_empty():
		return
	var points := PackedVector3Array()
	var places := PackedVector2Array()
	var far := PackedVector2Array()
	var order := PackedInt32Array()
	for cell in cells:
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
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = places
	arrays[Mesh.ARRAY_TEX_UV2] = far
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = made
	_look.set_shader_parameter(&"reach", reach)
