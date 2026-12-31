class_name HarborHouse
extends MapBuilding
## A painted wooden house for a village by the water. On top of what every MapBuilding has: overlapping boards or battens
## on its walls, pale frames around windows and corners, a covered porch, and, if it wants, posts and a deck over the water.
## Set the settings before calling `buildings.add(..., house)`, or right after for those that only change its looks.

enum Cladding { LAPPED, BATTENS }
enum Room { HOME, FAMILY, SHOP, WORKSHOP, CABIN }

const PORCH_TOP: float = 2.62

var cladding: Cladding = Cladding.LAPPED
var trim_color := Color("ded6c4")
## How deep the covered porch in front is, in metres. 0 for none.
var porch: float = 0.0
## Height of the floor above the lake, for a house that stands on posts over the water. NAN stands it on the ground.
var over_water: float = NAN
## Width of the open deck around a house on posts.
var deck: float = 1.5
var deck_rails: Array[Wall] = [Wall.LEFT, Wall.RIGHT]

var _painting: bool = false # While pieces take the pale trim color instead of plain wood.


func _init(paint := Color("8e3b2e"), roofing := Color("5a5148"), porch_depth: float = 0.0, height_over_water: float = NAN) -> void:
	wall_color = paint
	roof_color = roofing
	porch = porch_depth
	over_water = height_over_water


func set_up(map: GameMap, spot: Vector2, turn: float, plan: Vector2, _kind: Style) -> void:
	var paint := wall_color
	super(map, spot, turn, plan, Style.WOOD)
	wall_color = paint
	inner_color = Color("b9a384")
	if not is_nan(over_water):
		var lowest := position.y + _bottom
		position.y = map.terrain.lake.level + over_water
		_bottom = lowest - position.y - 0.4


## Something from the harbor's props, on one of the floors.
func put_prop(model: String, level: int, at: Vector2, turn: float = 0.0, up: float = 0.0, tints: Dictionary[String, Color] = {}) -> MeshInstance3D:
	return PropKit.stand(self, "harbor", model, Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(at.x, levels[level] + up, at.y)), tints, _body)


func add_rug(level: int, at: Vector2, plan: Vector2, dye: Color, turn: float = 0.0) -> void:
	var place := _on_floor(level, at, turn)
	_weave = PaintKit.Fabric.WOOL
	_put(place, Vector3.UP * 0.012, Vector3(plan.x, 0.024, plan.y), dye, PaintKit.Surface.CLOTH, -1)
	for end: float in [-0.36, 0.36]:
		_put(place, Vector3(plan.x * end, 0.014, 0.0), Vector3(plan.x * 0.08, 0.026, plan.y), trim_color.darkened(0.15), PaintKit.Surface.CLOTH, -1)
	_weave = PaintKit.Fabric.LINEN


## Furniture for a room that fills the whole story. Keep the door near the middle of the front.
func furnish(level: int, room: Room, dye: Color = Color("6f3d3a")) -> void:
	var half := size * 0.5 - Vector2.ONE * THICK
	add_lamp(level, Vector2(0.0, 0.2))
	match room:
		Room.HOME, Room.FAMILY, Room.CABIN:
			add_bed(level, Vector2(-half.x + 0.66, -half.y + 1.2), 0.0, dye)
			if room == Room.FAMILY:
				add_bed(level, Vector2(-half.x + 1.95, -half.y + 1.2), 0.0, dye.lightened(0.15))
			put_prop("stove", level, Vector2(half.x - 0.5, -half.y + 0.55), 0.0)
			add_shelves(level, Vector2(half.x - 1.95, -half.y + 0.22), 0.0, 1.2)
			if room != Room.CABIN:
				add_rug(level, Vector2(half.x * 0.5, 0.1), Vector2(2.3, 1.7), dye.darkened(0.1))
				add_table(level, Vector2(half.x * 0.5, 0.1), 0.0, 1.5)
			put_prop("basket", level, Vector2(half.x - 0.45, half.y - 0.5))
			put_prop("rope_coil", level, Vector2(-half.x + 0.45, half.y - 0.5))
		Room.SHOP:
			add_table(level, Vector2(-half.x * 0.35, -half.y * 0.25), 0.0, 2.2)
			add_shelves(level, Vector2(-half.x * 0.5, -half.y + 0.22), 0.0, 1.8)
			add_shelves(level, Vector2(half.x * 0.45, -half.y + 0.22), 0.0, 1.8)
			put_prop("barrel", level, Vector2(half.x - 0.4, -half.y + 0.9))
			put_prop("barrel", level, Vector2(half.x - 0.42, -half.y + 1.55), 40.0)
			put_prop("crate", level, Vector2(half.x - 0.5, half.y - 0.5), 90.0)
			put_prop("fish_crate", level, Vector2(half.x - 0.5, half.y - 0.5), 90.0, 0.58)
			put_prop("net_pile", level, Vector2(-half.x + 0.95, half.y - 0.8), 90.0)
		Room.WORKSHOP:
			put_prop("rope_coil", level, Vector2(half.x - 0.5, half.y - 0.6))
			put_prop("barrel", level, Vector2(half.x - 0.45, half.y - 1.5))
			add_table(level, Vector2(-half.x + 0.75, 0.0), 90.0, 2.4)
			add_shelves(level, Vector2(-half.x + 0.22, half.y - 1.0), 90.0, 1.4)
			put_prop("anchor", level, Vector2(half.x - 0.22, 0.3), -90.0)


# --- The outside ---

func _kin() -> MapBuilding:
	var made := HarborHouse.new(wall_color, roof_color)
	made.cladding = cladding
	made.trim_color = trim_color
	return made


func _beams() -> Color:
	return trim_color if _painting else super()


func _outside(_level: int) -> Array:
	return [wall_color, PaintKit.Surface.PLANKS]


## Furniture and beams keep their own wood; only the gable's edges are painted.
func _build_gable() -> void:
	_painting = true
	super()
	_painting = false
	# A small window under the ridge. Nobody can get up there.
	var level := levels.size() - 1
	var rise := _span(level) * 0.5 * pitch
	if rise < 2.4:
		return
	for side: Wall in ([Wall.LEFT, Wall.RIGHT] if _ridge_along_x(level) else [Wall.FRONT, Wall.BACK]):
		if side == _shared or side in joined:
			continue
		var line := _wall_line(side, level) * Transform3D(Basis(), Vector3(0.0, rise * 0.4, THICK * 0.5 + 0.02))
		_map.windows.add_window(transform * line, Vector2(0.62, 0.72))
		_frame(line, Vector2(0.62, 0.72), 0.0)


func _dress_wall(line: Transform3D, length: float, tall: float, openings: Array, level: int, side: Wall) -> void:
	var is_end := side == Wall.LEFT or side == Wall.RIGHT
	var reach := length * 0.5 + (THICK if is_end else 0.0)
	var face := THICK * 0.5
	if cladding == Cladding.LAPPED:
		var rows := roundi((tall - 0.1) / 0.22)
		var high := (tall - 0.1) / rows
		for row in rows:
			var up := 0.1 + row * high
			var from := -reach + 0.04
			for one: Opening in openings + [null]:
				var to := reach - 0.04
				if one != null:
					if up + high * 0.6 < one.sill or up + high * 0.4 > one.tall:
						continue
					to = one.at - one.wide * 0.5
				if to - from > 0.05:
					var tilt := Transform3D(Basis(Vector3.RIGHT, -0.09), Vector3((from + to) * 0.5, up + high * 0.5, face + 0.022))
					_put(line * tilt, Vector3.ZERO, Vector3(to - from, high + 0.025, 0.026), wall_color, PaintKit.Surface.WOOD, 0, false)
				if one != null:
					from = one.at + one.wide * 0.5
	else:
		var strips := roundi(reach * 2.0 / 0.36)
		for index in range(1, strips):
			var x := -reach + index * reach * 2.0 / strips
			if _is_free(openings, x, 0.1):
				_put(line, Vector3(x, tall * 0.5, face + 0.015), Vector3(0.06, tall, 0.035), wall_color, PaintKit.Surface.WOOD, 1, false)
	_painting = true
	for end: float in [-1.0, 1.0]:
		_put(line, Vector3(end * (reach - 0.05), tall * 0.5, face + 0.03), Vector3(0.17, tall, 0.06), trim_color, PaintKit.Surface.WOOD, 1, false)
	_put(line, Vector3(0.0, tall - 0.12, face + 0.035), Vector3(reach * 2.0, 0.2, 0.06), trim_color, PaintKit.Surface.WOOD, 0, false)
	for one: Opening in openings:
		var middle := line * Transform3D(Basis(), Vector3(one.at, (one.sill + one.tall) * 0.5, face + 0.03))
		_frame(middle, Vector2(one.wide, one.tall - one.sill), 0.0 if one.hole == Hole.WINDOW else 1.0)
	_painting = false
	for one: Opening in openings:
		if one.hole != Hole.WINDOW:
			continue
		var luck := _random.randf()
		if luck < 0.6:
			for end: float in [-1.0, 1.0]:
				var hinge := one.at + end * (one.wide * 0.75 + 0.17)
				if _is_free(openings, hinge, one.wide * 0.25, one) and absf(hinge) + one.wide * 0.25 < reach - 0.18:
					_boards(line, Vector3(hinge, (one.sill + one.tall) * 0.5, face + 0.075), Vector3(one.wide * 0.48, one.tall - one.sill, 0.04), door_color, 1, 0, false)
		if level < 2 and side != Wall.BACK and luck > 0.3 and is_nan(over_water):
			PropKit.stand(self, "harbor", "flower_box", line * Transform3D(Basis.from_scale(Vector3(one.wide, 1.0, 1.0)), Vector3(one.at, one.sill - 0.27, face + 0.16)))


## Pale boards around a window or door, with a small ledge on top that keeps the rain off.
func _frame(middle: Transform3D, hole: Vector2, is_door: float) -> void:
	for end: float in [-1.0, 1.0]:
		_put(middle, Vector3(end * (hole.x * 0.5 + 0.055), 0.0, 0.02), Vector3(0.12, hole.y + 0.04, 0.05), trim_color, PaintKit.Surface.WOOD, 1, false)
	_put(middle, Vector3(0.0, hole.y * 0.5 + 0.08, 0.025), Vector3(hole.x + 0.3, 0.15, 0.06), trim_color, PaintKit.Surface.WOOD, 0, false)
	_put(middle, Vector3(0.0, hole.y * 0.5 + 0.17, 0.06), Vector3(hole.x + 0.4, 0.035, 0.15), trim_color, PaintKit.Surface.WOOD, 0, false)
	if is_door < 0.5:
		_put(middle, Vector3(0.0, -hole.y * 0.5 - 0.05, 0.05), Vector3(hole.x + 0.34, 0.06, 0.13), trim_color, PaintKit.Surface.WOOD, 0, false)


# --- What it stands on ---

func _lay_foundation() -> void:
	if is_nan(over_water):
		super()
		return
	var plan := _plan(0)
	var whole := plan + Vector2.ONE * deck * 2.0
	_add(Transform3D(Basis(), Vector3(0.0, -0.06, 0.0)), Vector3(plan.x - 0.1, 0.12, plan.y - 0.1), floor_color, PaintKit.Surface.PLANKS, 0, true)
	_solid(Transform3D(Basis(), Vector3(0.0, -0.15 - over_water * 0.5, 0.0)), Vector3(whole.x, over_water + 0.3, whole.y)) # Down into the water, like a pier.
	var old := MapPier.WOOD
	for side: Wall in Wall.values(): # Boards that run away from each wall.
		var line := _wall_line(side, 0)
		var long := (whole.x if side == Wall.FRONT or side == Wall.BACK else plan.y)
		_boards(line, Vector3(0.0, -0.045, THICK * 0.5 + deck * 0.5), Vector3(long, 0.06, deck + 0.04), old, 2, 0, false)
		if side in deck_rails:
			var out := THICK * 0.5 + deck - 0.08
			_rail(line * Vector3(-whole.x * 0.5 + 0.08 if side <= Wall.BACK else -plan.y * 0.5, 0.0, out), line * Vector3(whole.x * 0.5 - 0.08 if side <= Wall.BACK else plan.y * 0.5, 0.0, out), true, false)
	var count := Vector2i((whole / 2.3).ceil())
	var tool := _tool(_look(PaintKit.Surface.WOOD, -1, false))
	var sunk := SurfaceTool.new()
	sunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(sunk)
	for x in count.x + 1:
		for z in count.y + 1:
			var spot := Vector2(x / float(count.x) - 0.5, z / float(count.y) - 0.5) * (whole - Vector2.ONE * 0.3)
			var there := transform * Vector3(spot.x, 0.0, spot.y)
			var bed := _map.terrain.height_at(there.x, there.z) - position.y - 0.5
			MapPier.add_post(tool, sunk, Vector3(spot.x, minf(bed, -0.5), spot.y), Vector3(spot.x, -0.4, spot.y), 0.13, 0.115, -over_water, old.darkened(0.15))
			_solid(Transform3D(Basis(), Vector3(spot.x, bed * 0.5, spot.y)), Vector3(0.22, -bed, 0.22))
		var across := (x / float(count.x) - 0.5) * (whole.x - 0.3)
		_put(Transform3D.IDENTITY, Vector3(across, -0.32, 0.0), Vector3(0.18, 0.2, whole.y), old.darkened(0.25), PaintKit.Surface.WOOD, 2, false)
	for z in count.y + 1:
		_put(Transform3D.IDENTITY, Vector3(0.0, -0.14, (z / float(count.y) - 0.5) * (whole.y - 0.3)), Vector3(whole.x, 0.16, 0.14), old.darkened(0.25), PaintKit.Surface.WOOD, 0, false)
	var below := sunk.commit()
	if below.get_surface_count() > 0:
		PaintKit.add_mesh(self, below, _look(PaintKit.Surface.WOOD, -1, false)).layers = WaterMirror.UNREFLECTED
	for opening: Opening in _stories[0]:
		if opening.hole != Hole.WINDOW:
			_build_doorstep(opening)


func _build_doorstep(opening: Opening) -> void:
	var line := _wall_line(opening.side, 0) * Transform3D(Basis(), Vector3(opening.at, 0.0, THICK * 0.5))
	if opening.side == Wall.FRONT and porch > 0.0:
		_build_porch(opening)
		_wooden_steps(line, 1.7, porch)
	elif not is_nan(over_water):
		_wooden_steps(line, opening.wide + 0.6, deck)
	else:
		super(opening)


## Steps of thick boards from `land` metres in front of a wall down to the ground, if there is ground in reach.
func _wooden_steps(line: Transform3D, wide: float, land: float) -> void:
	var drop := 0.0
	for guess in 3:
		var toe := transform * line * Vector3(0.0, 0.0, land + ceilf(drop / STEP) * 0.3)
		if _map.terrain.lake != null and _map.terrain.lake.from_shore(toe.x, toe.z) < 0.5:
			return
		drop = maxf(position.y - _map.terrain.height_at(toe.x, toe.z), 0.0)
	var count := ceili(drop / STEP)
	for step in range(1, count + 1):
		_put(line, Vector3(0.0, -step * drop / count - 0.03, land + (step - 0.5) * 0.3), Vector3(wide, 0.06, 0.32), MapPier.WOOD, PaintKit.Surface.WOOD, 0, false)
	if count == 0:
		return
	var run := count * 0.3
	for end: float in [-1.0, 1.0]:
		var board := line * Transform3D(Basis(Vector3.RIGHT, atan2(drop, run)), Vector3(end * (wide * 0.5 - 0.08), -drop * 0.5 - 0.17, land + run * 0.5))
		_put(board, Vector3.ZERO, Vector3(0.07, 0.24, Vector2(drop, run).length() + 0.1), MapPier.WOOD.darkened(0.2), PaintKit.Surface.WOOD, 2, false)
	_solid_ramp(line * Vector3(0.0, -drop, land + run), line * Vector3(0.0, 0.0, land), wide)


## Boards, posts, a railing with a gap for the steps, and a lean-to roof over it all.
func _build_porch(opening: Opening) -> void:
	var line := _wall_line(Wall.FRONT, 0) * Transform3D(Basis(), Vector3(0.0, 0.0, THICK * 0.5))
	var wide := _plan(0).x
	_add(line * Transform3D(Basis(), Vector3(0.0, _bottom * 0.5 - 0.06, porch * 0.5)), Vector3(wide - 0.2, -_bottom - 0.12, porch - 0.16), stone_color.darkened(0.12), masonry, -1, false, line)
	_boards(line, Vector3(0.0, -0.045, porch * 0.5), Vector3(wide, 0.07, porch), floor_color.lerp(MapPier.WOOD, 0.6), 2, 0, false)
	_solid(line * Transform3D(Basis(), Vector3(0.0, _bottom * 0.5, porch * 0.5)), Vector3(wide, -_bottom, porch))
	_painting = true
	var out := porch - 0.1
	var low := PORCH_TOP - porch * 0.24
	var stops: Array[float] = [-wide * 0.5 + 0.1, opening.at - 0.95, opening.at + 0.95, wide * 0.5 - 0.1]
	for x in stops:
		_put(line, Vector3(x, low * 0.5, out), Vector3(0.13, low, 0.13), trim_color, PaintKit.Surface.WOOD, 1, false)
		_put(line, Vector3(x, 0.12, out), Vector3(0.19, 0.24, 0.19), trim_color, PaintKit.Surface.WOOD, 1, false)
		_solid(line * Transform3D(Basis(), Vector3(x, low * 0.5, out)), Vector3(0.14, low, 0.14))
		for end: float in [-1.0, 1.0]: # Curved brackets, more or less.
			if absf(x + end * 0.3) < wide * 0.5:
				var brace := line * Transform3D(Basis(Vector3.BACK, end * PI * -0.25), Vector3(x + end * 0.17, low - 0.19, out))
				_put(brace, Vector3.ZERO, Vector3(0.06, 0.46, 0.07), trim_color, PaintKit.Surface.WOOD, 1, false)
	_put(line, Vector3(0.0, low + 0.04, out), Vector3(wide, 0.16, 0.12), trim_color, PaintKit.Surface.WOOD, 0, false)
	for run: Array in [[stops[0], stops[1]], [stops[2], stops[3]]]:
		if run[1] - run[0] > 0.4:
			_rail(line * Vector3(run[0], 0.0, out), line * Vector3(run[1], 0.0, out), true, false)
	for end: float in [-1.0, 1.0]:
		_rail(line * Vector3(end * (wide * 0.5 - 0.1), 0.0, 0.1), line * Vector3(end * (wide * 0.5 - 0.1), 0.0, out), true, false)
	_painting = false
	var lean := atan(0.24)
	var slope := (porch + 0.35) / cos(lean)
	var sheet := line * Transform3D(Basis(Vector3.RIGHT, lean), Vector3(0.0, PORCH_TOP + 0.13, 0.0))
	_put(sheet, Vector3(0.0, 0.02, slope * 0.5), Vector3(wide + 0.35, 0.05, slope), MapPier.WOOD, PaintKit.Surface.PLANKS, 0, false)
	for index in int(wide / 1.1) + 1:
		_put(sheet, Vector3((index / float(int(wide / 1.1)) - 0.5) * (wide - 0.2), -0.05, slope * 0.5), Vector3(0.08, 0.1, slope - 0.1), MapPier.WOOD, PaintKit.Surface.WOOD, 2, false)
	_shingle(sheet, wide + 0.45, slope)
