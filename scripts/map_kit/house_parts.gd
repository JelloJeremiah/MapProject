class_name HouseParts
extends RefCounted
## Finishes a MapBuilding with modeled pieces, the way its BuildStyle says: what covers the roof and the walls, gutters
## and pipes, hoods, lamps, signs, and what stands on the roof. It looks before it places anything: nothing covers a
## window, a door or another piece, machines go to the walls away from the lane, signs and lamps to the door, and near water
## iron rusts more. Only houses on a map with a style have this.

const SEEN: float = 75.0 # Small pieces are left out beyond this.
const WALL := MapBuilding.THICK * 0.5
## Things on walls: the room they need, and the lowest and highest place for their middle above the floor.
const WALL_THINGS: Dictionary[String, Array] = {
	"louver": [Vector2(0.66, 0.6), 1.7, 2.6], "meter_box": [Vector2(0.44, 1.15), 1.2, 1.7], "gauge": [Vector2(0.24, 0.24), 1.3, 1.8],
	"fan_unit": [Vector2(1.05, 1.3), 1.9, 2.4], "lamp_strip": [Vector2(0.2, 0.7), 1.8, 2.2], "dish_wall": [Vector2(0.9, 1.0), 2.0, 2.4],
	"pipes": [Vector2(0.75, 2.3), 1.35, 1.45]}
## Things on roofs: how wide they are, and whether they stand upright, lie in the slope, or need a flat roof.
const STANDS: int = 0
const LIES: int = 1
const FLAT: int = 2
const ROOF_THINGS: Dictionary[String, Array] = {
	"vent_turbine": [0.5, STANDS], "vent_pipe": [0.3, STANDS], "antenna": [0.5, STANDS], "dish": [0.9, STANDS], "mast": [0.4, STANDS],
	"skylight": [1.1, LIES], "solar": [1.7, LIES], "tank": [1.4, FLAT], "chimney_pot": [0.4, STANDS]}

var house: MapBuilding
var style: BuildStyle
var big := PartBatch.new()
var small := PartBatch.new()
var roofing: int
var roof_colors: PackedColorArray
var cladding: int
var wall_colors: PackedColorArray

var _luck := RandomNumberGenerator.new()
var _taken: Array[Array] = [] # Side and place on it: metres along the wall and above the ground floor.
var _slopes: Array[Dictionary] = []
var _on_roof: Array[Vector3] = [] # x, z and radius of what is already there.


func _init(on: MapBuilding) -> void:
	house = on
	style = on.kit
	var map := on._map
	_luck.seed = hash(Vector2(on.position.x, on.position.z).round()) + map.map_seed
	var wealth := on.wealth
	roofing = BuildStyle.rung(style.roofs, wealth, _luck.randf())
	cladding = BuildStyle.rung(style.cladding, wealth, _luck.randf())
	var own: PackedColorArray = style.roof_colors.get(roofing, PackedColorArray())
	roof_colors = [BuildStyle.one_of(own, _luck.randf(), on.roof_color)]
	if on.roof_color != on._given_roof: # Somebody chose it by hand.
		roof_colors[0] = on.roof_color
	roof_colors.append_array(own)
	wall_colors = [on.wall_color]
	wall_colors.append_array(style.wall_colors.get(MapBuilding.Style.IRON, PackedColorArray()))
	if on.part_of != null and on.part_of._parts != null: # A wing is one with its house.
		var other := on.part_of._parts
		roofing = other.roofing
		roof_colors = other.roof_colors
		cladding = other.cladding
		wall_colors = other.wall_colors
	var damp := 0.0
	if map.terrain.has_water(on.position.z):
		damp = smoothstep(16.0, 3.0, map.terrain.from_water(on.position.x, on.position.z))
	for batch: PartBatch in [big, small]:
		batch.rust = clampf(style.rust * (1.35 - wealth * 0.8) * lerpf(0.7, 1.2, clampf(on.wear, 0.0, 1.5)) + damp * 0.3 * float(style.rust > 0.0), 0.0, 1.0)
		batch.glow = style.lamp_color
		batch.luck = _luck.randi() % 100000


func patches() -> float:
	return clampf(style.patches * (1.6 - house.wealth * 1.4) * clampf(house.wear, 0.3, 1.6), 0.0, 0.8)


# --- Coverings. MapBuilding calls these while it builds ---

## In place of rows of shingles. See MapBuilding._shingle.
func cover_roof(sheet: Transform3D, length: float, slope: float, valley: float, into: float, is_main: bool) -> void:
	var cuts: Array[Plane] = []
	if into != 0.0: # Everything past the valley between two roofs goes.
		var flat := Vector2(sheet.basis.z.x, sheet.basis.z.z).length()
		var reach := slope - 0.45 / flat
		var lean := Vector3(1.0 / into, 0.0, 1.0 / reach)
		cuts.append(Plane(lean.normalized(), (1.03 + valley / into) / lean.length()))
	big.cover(sheet.translated_local(Vector3.UP * 0.055), Rect2(length * -0.5, 0.0, length, slope), roofing, roof_colors, patches(), cuts)
	if is_main:
		var from := -length * 0.5
		var to := length * 0.5
		if into > 0.0:
			to = valley
		elif into < 0.0:
			from = valley
		_slopes.append({"sheet": sheet, "from": from, "to": to, "slope": slope})


## Along the ridge, between two places on `frame`'s x axis.
func ridge(frame: Transform3D, from: float, to: float, height: float) -> void:
	big.run(PartBatch.RIDGES[roofing], frame * Vector3(from, height, 0.0), frame * Vector3(to, height, 0.0), Vector3.UP, roof_colors[0].darkened(0.1),
			Vector2(clampf(house.pitch / 0.9, 0.5, 1.6), 1.0))


## Sheets over a piece of an iron wall. `line` is the wall's middle at floor height.
func clad(line: Transform3D, from: float, to: float, low: float, high: float, thick: float) -> void:
	var sheet := Transform3D(Basis(line.basis.x, line.basis.z, -line.basis.y), line * Vector3(0.0, 0.0, thick * 0.5))
	big.cover(sheet, Rect2(from, -high, to - from, high - low), cladding, wall_colors, patches())


## The same for a gable: a triangle standing on its base, whose outside looks along `out`.
func clad_gable(middle: Vector3, out: Vector3, span: float, rise: float) -> void:
	var sheet := Transform3D(Basis(out.cross(Vector3.DOWN), out, Vector3.DOWN), middle)
	var steep := rise / (span * 0.5)
	var cuts: Array[Plane] = []
	for side: float in [-1.0, 1.0]:
		var lean := Vector3(steep * side, 0.0, -1.0)
		cuts.append(Plane(lean.normalized(), rise / lean.length()))
	big.cover(sheet, Rect2(span * -0.5, -rise, span, rise), cladding, wall_colors, patches(), cuts)


## In place of a wooden beam, given as a box in `line`. `grain` is the axis it runs along.
func beam(line: Transform3D, at: Vector3, plan: Vector3, grain: int) -> void:
	var others := [0, 1, 2].filter(func(axis: int) -> bool: return axis != grain)
	var thin: int = others[0] if plan[others[0]] < plan[others[1]] else others[1]
	var high: int = others[1] if thin == others[0] else others[0]
	var along := Vector3.ZERO
	along[grain] = 1.0
	var out := Vector3.ZERO
	out[thin] = 1.0
	var up := out.cross(along)
	var count := maxi(roundi(plan[grain]), 1)
	var turn := line.basis * Basis(along, up, out)
	for index in count:
		var middle := at + along * ((index + 0.5) / count - 0.5) * plan[grain] - out * plan[thin] * 0.5
		big.put("girder" if style.frame == BuildStyle.Frame.IRON else "trim_smooth",
				Transform3D(turn * Basis.from_scale(Vector3(plan[grain] / count, plan[high] / 0.16, plan[thin] / 0.085)), line * middle), style.frame_color)


func rail(from: Vector3, to: Vector3) -> void:
	small.run("rail_iron", from, to, Vector3.UP, style.frame_color)


## Around a window: something against the rain above it, and a sill below.
func dress_window(line: Transform3D, one: MapBuilding.Opening, level: int) -> void:
	if style.hood != "":
		small.put(style.hood, _stretched(line, Vector3(one.at, one.tall + 0.08, WALL), one.wide + 0.3), style.trim_color)
	if style.sill != "":
		small.put(style.sill, _stretched(line, Vector3(one.at, one.sill - 0.02, WALL), one.wide + 0.24), style.trim_color)
	if level == 0 and style.frame == BuildStyle.Frame.IRON and house.purpose in [BuildStyle.Purpose.STORE, BuildStyle.Purpose.WORKS]:
		small.put("bars", line * Transform3D(Basis.from_scale(Vector3(one.wide + 0.1, one.tall - one.sill, 1.0)), Vector3(one.at, (one.sill + one.tall) * 0.5, WALL)))


## The top of a low wall around a flat roof.
func cope(line: Transform3D, length: float, height: float) -> void:
	if style.coping != "":
		big.run(style.coping, line * Vector3(length * -0.5, height, -WALL - 0.02), line * Vector3(length * 0.5, height, -WALL - 0.02), Vector3.UP, style.trim_color, Vector2(1.0, 2.1))


## The part of a chimney above the roof, made of metal.
func stack(at: Vector2, foot: float, top: float) -> void:
	var wide := lerpf(0.85, 1.25, _luck.randf())
	var turn := Basis.from_scale(Vector3(wide, 1.0, wide))
	var base := Vector3(at.x, foot, at.y)
	big.put("stack_base", Transform3D(turn, base), style.stack_color)
	var from := foot + 0.22
	var count := maxi(roundi(top - from), 1)
	for index in count:
		big.put("stack", Transform3D(turn * Basis.from_scale(Vector3(1.0, (top - from) / count, 1.0)), Vector3(at.x, from + index * (top - from) / count, at.y)), style.stack_color)
	big.put("stack_cowl", Transform3D(turn, Vector3(at.x, top, at.y)), style.stack_color)


func pots(at: Vector2, plan: Vector2, top: float) -> void:
	var count := maxi(int(maxf(plan.x, plan.y) / 0.42), 1)
	var way := Vector2.RIGHT if plan.x > plan.y else Vector2.DOWN
	for index in count:
		var spot := at + way * ((index + 0.5) / count - 0.5) * maxf(plan.x, plan.y)
		small.put("chimney_pot", Transform3D(Basis(Vector3.UP, index * 2.0), Vector3(spot.x, top, spot.y)))


# --- What comes last ---

func finish() -> void:
	_note_what_is_there()
	_hang_gutters()
	_dress_doors()
	_dress_walls()
	_dress_roof()
	big.finish(house, 0.0, false)
	small.finish(house, SEEN)


func _stretched(line: Transform3D, at: Vector3, wide: float) -> Transform3D:
	return line * Transform3D(Basis.from_scale(Vector3(wide, 1.0, 1.0)), at)


func _take(side: int, area: Rect2) -> void:
	_taken.append([side, area])


func _is_free(side: int, area: Rect2) -> bool:
	for one in _taken:
		if one[0] == side and (one[1] as Rect2).intersects(area):
			return false
	return true


func _note_what_is_there() -> void:
	for level in house._stories.size():
		for one: MapBuilding.Opening in house._stories[level]:
			_take(one.side, Rect2(one.at - one.wide * 0.5, house.levels[level] + one.sill, one.wide, one.tall - one.sill).grow(0.16))
	for shed in house._lean_tos:
		_take(shed.side, Rect2(shed.at - shed.wide * 0.5, -5.0, shed.wide, 5.0 + shed.tall).grow(0.25))
	for balcony in house._balconies:
		_take(balcony.side, Rect2(balcony.at - balcony.wide * 0.5, house.levels[balcony.level] - 1.2, balcony.wide, 2.4).grow(0.1))
	for landing in house._landings:
		_take(landing.side, Rect2(landing.at - landing.wide * 0.5, house.levels[landing.level] - 1.0, landing.wide, 2.2).grow(0.1))
	for wing in house._wings:
		var out := house.transform.affine_inverse() * wing.position
		var side := wing._side_of_house()
		var at := (house._wall_line(side, 0).affine_inverse() * out).x
		_take(side, Rect2(at - wing.size.x * 0.5, -5.0, wing.size.x, 40.0).grow(0.5))
	for side in house.joined:
		_take(side, Rect2(-100.0, -100.0, 200.0, 200.0))
	if house._shared >= 0:
		_take(house._shared, Rect2(-100.0, -100.0, 200.0, 200.0))
	for one in house._stairs:
		if one.has("chimney"):
			var middle: Vector2 = (one.chimney as Rect2).get_center()
			_on_roof.append(Vector3(middle.x, middle.y, (one.chimney as Rect2).size.length() * 0.5))


func _hang_gutters() -> void:
	if house.wealth < style.gutters_from or roofing in [BuildStyle.Covering.THATCH, BuildStyle.Covering.SHAKES]:
		return
	for one in _slopes:
		var sheet: Transform3D = one.sheet
		var ends: Array[Vector3] = [sheet * Vector3(one.from, 0.02, one.slope - 0.02), sheet * Vector3(one.to, 0.02, one.slope - 0.02)]
		var turn := Basis(sheet.basis.x, Vector3.UP, sheet.basis.x.cross(Vector3.UP))
		var out := turn.z
		var length := ends[0].distance_to(ends[1])
		var count := maxi(roundi(length), 1)
		for index in count:
			small.put("gutter", Transform3D(turn * Basis.from_scale(Vector3(length / count, 1.0, 1.0)), ends[0].lerp(ends[1], (index + 0.5) / count)), style.gutter_color)
		for end in 2:
			small.put("gutter_end", Transform3D(turn, ends[end]), style.gutter_color)
		_drop_pipe(ends, out)


## A pipe from the gutter to the ground, near a corner and clear of every window.
func _drop_pipe(ends: Array[Vector3], out: Vector3) -> void:
	var side := MapBuilding.Wall.FRONT
	for one: MapBuilding.Wall in MapBuilding.Wall.values():
		if house._wall_line(one, 0).basis.z.dot(out) > 0.9:
			side = one
	var top := house._stories.size() - 1
	var line := house._wall_line(side, top)
	var half := house._wall_length(side, top) * 0.5
	for shift: float in [0.45, 0.75, 1.1, 1.6]:
		for end: float in ([-1.0, 1.0] if _luck.randf() < 0.5 else [1.0, -1.0]):
			var x := end * (half - shift)
			var strip := Rect2(x - 0.12, -6.0, 0.24, house.levels[-1] + 6.0)
			if not _is_free(side, strip):
				continue
			var eave := line.affine_inverse() * ends[0]
			var points := PackedVector3Array([line * Vector3(x, eave.y - 0.07, eave.z + 0.075), line * Vector3(x, eave.y - 0.16, eave.z + 0.05)])
			for level in range(top, -1, -1):
				var wall := house._wall_line(side, level)
				var high := house.levels[level + 1] - house.levels[level]
				points.append(wall * Vector3(x, high - (0.42 if level == top else 0.3), WALL + 0.12))
				var spot := house.transform * (wall * Vector3(x, 0.0, WALL + 0.12))
				var foot := 0.02 if level > 0 else maxf(house._map.terrain.height_at(spot.x, spot.z) - house.position.y, house._bottom) + 0.14
				points.append(wall * Vector3(x, foot, WALL + 0.12))
				small.put("pipe_band", wall * Transform3D(Basis(), Vector3(x, high * 0.5, WALL + 0.12)))
			var last := points[-1]
			points.append(last + out * 0.16 + Vector3.DOWN * 0.07)
			small.pipe(points, style.gutter_color)
			_take(side, strip)
			return


func _dress_doors() -> void:
	var is_open_to_all := house.purpose in [BuildStyle.Purpose.SHOP, BuildStyle.Purpose.INN]
	var signed := not is_open_to_all or style.sign == ""
	var lit := false
	for one: MapBuilding.Opening in (house._stories[0] as Array):
		if one.hole == MapBuilding.Hole.WINDOW or one.is_indoors or one.side == house._shared:
			continue
		var line := house._wall_line(one.side, 0)
		if style.door_hood != "":
			small.put(style.door_hood, _stretched(line, Vector3(one.at, one.tall + 0.16, WALL), one.wide + 0.5) * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.7)), Vector3.ZERO), style.trim_color)
		for end: float in [1.0, -1.0]:
			var x := one.at + end * (one.wide * 0.5 + 0.42)
			var area := Rect2(x - 0.15, 1.75, 0.3, 0.6)
			if not lit and style.lamp != "" and _is_on_wall(one.side, 0, area) and _is_free(one.side, area) and (house.wealth > 0.15 or is_open_to_all):
				lit = true
				_take(one.side, area)
				small.put(style.lamp, line * Transform3D(Basis(), Vector3(x, 2.05, WALL + 0.03)))
				house._map.lights.add_lamp(house, line * Vector3(x, 1.95, WALL + 0.45), style.lamp_color)
		if signed:
			continue
		if style.sign == "sign_blade":
			for end: float in [-1.0, 1.0]:
				var x := one.at + end * (one.wide * 0.5 + 0.5)
				var area := Rect2(x - 0.1, 2.45, 0.2, 0.5)
				if not signed and _is_on_wall(one.side, 0, area) and _is_free(one.side, area):
					signed = true
					_take(one.side, area)
					small.put("sign_blade", line * Transform3D(Basis(), Vector3(x, 2.5, WALL)), house.door_color.lightened(0.15))
		else:
			var area := Rect2(one.at - 0.9, one.tall + 0.35, 1.8, 0.5)
			if _is_free(one.side, area.grow_individual(0.0, -0.2, 0.0, 0.0)):
				signed = true
				_take(one.side, area)
				small.put(style.sign, _stretched(line, Vector3(one.at, area.get_center().y, WALL + 0.03), 1.7))
	if house.purpose != BuildStyle.Purpose.SHOP:
		return
	for one: MapBuilding.Opening in (house._stories[0] as Array): # Wares lie under an awning.
		if one.hole == MapBuilding.Hole.WINDOW and one.side == MapBuilding.Wall.FRONT:
			var line := house._wall_line(one.side, 0)
			small.put("awning", _stretched(line, Vector3(one.at, one.tall + 0.3, WALL + 0.02), one.wide + 0.5), house.door_color.lerp(Color("c8b890"), 0.35))


func _is_on_wall(side: int, level: int, area: Rect2) -> bool:
	var half := house._wall_length(side, level) * 0.5 - 0.12
	return area.position.x > -half and area.end.x < half


func _dress_walls() -> void:
	var things := style.things(style.on_wall, house.purpose).duplicate()
	if _luck.randf() < style.pipes * (1.0 if house.purpose == BuildStyle.Purpose.WORKS else 0.35):
		things.insert(0, "pipes")
		if house.purpose == BuildStyle.Purpose.WORKS:
			things.insert(0, "pipes")
	if things.is_empty():
		return
	var around := (house.size.x + house.size.y) * 2.0 * house._stories.size() ** 0.5
	for index in roundi(around / 5.0 * style.amount * lerpf(1.2, 0.7, house.wealth)):
		var thing := things[index % things.size()]
		if not WALL_THINGS.has(thing):
			push_error("%s: nobody knows how to hang %s on a wall; add it to HouseParts.WALL_THINGS" % [style.title, thing])
			return
		var room: Vector2 = WALL_THINGS[thing][0]
		for attempt in 8:
			# The lane sees the front, so machines go elsewhere if they can.
			var side: MapBuilding.Wall = [MapBuilding.Wall.BACK, MapBuilding.Wall.LEFT, MapBuilding.Wall.RIGHT, MapBuilding.Wall.FRONT][mini(int(_luck.randf() * 3.3), 3)]
			var level := 0 if thing in ["pipes", "meter_box", "gauge"] else _luck.randi() % house._stories.size()
			var half := house._wall_length(side, level) * 0.5 - room.x * 0.5 - 0.15
			var at := Vector2(_luck.randf_range(-half, half), _luck.randf_range(WALL_THINGS[thing][1], WALL_THINGS[thing][2]))
			var area := Rect2(at - room * 0.5 + Vector2(0.0, house.levels[level]), room)
			if half <= 0.0 or area.end.y > house.levels[level + 1] - 0.15 or not _is_free(side, area):
				continue
			_take(side, area.grow(0.12))
			var line := house._wall_line(side, level)
			if thing == "pipes":
				_climb(line, at.x)
			else:
				small.put(thing, line * Transform3D(Basis(), Vector3(at.x, at.y, WALL + 0.03)), style.gutter_color.lerp(house.wall_color, 0.3) if thing in ["louver", "meter_box"] else Color.WHITE)
			break


## Two or three pipes that leave the wall, climb and go in again, with a valve or a gauge.
func _climb(line: Transform3D, x: float) -> void:
	var out := WALL + 0.13
	for index in 2 + _luck.randi() % 2:
		var wide := _luck.randf_range(0.6, 1.4)
		var at := x + (index - 1) * 0.24
		var low := _luck.randf_range(0.25, 0.5)
		var high := _luck.randf_range(2.0, 2.45)
		var tint := style.pipe_color.lightened(_luck.randf() * 0.15) if index % 2 == 0 else style.gutter_color
		small.pipe([line * Vector3(at, low, WALL - 0.02), line * Vector3(at, low, out), line * Vector3(at, high, out), line * Vector3(at, high, WALL - 0.02)], tint, wide)
		for up: float in [low + 0.35, high - 0.35]:
			small.put("pipe_flange", line * Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), Vector3(at, up, out)))
		if index == 0:
			small.put("valve", line * Transform3D(Basis.from_scale(Vector3.ONE * maxf(wide, 0.9)), Vector3(at, 1.25, out)))
		elif index == 1:
			small.put("gauge", line * Transform3D(Basis(), Vector3(at, 1.55, out + 0.04 * wide)))


func _dress_roof() -> void:
	var things := style.things(style.on_roof, house.purpose)
	if things.is_empty():
		return
	if house.roof == MapBuilding.Roof.FLAT:
		_dress_terrace(things)
		return
	if _slopes.is_empty():
		return
	for index in roundi(house.size.x * house.size.y / 14.0 * style.amount):
		var thing := things[_luck.randi() % things.size()]
		if not ROOF_THINGS.has(thing):
			push_error("%s: nobody knows how to stand %s on a roof; add it to HouseParts.ROOF_THINGS" % [style.title, thing])
			return
		var wide: float = ROOF_THINGS[thing][0]
		if ROOF_THINGS[thing][1] == FLAT:
			continue
		for attempt in 6:
			var one := _slopes[_luck.randi() % _slopes.size()]
			var sheet: Transform3D = one.sheet
			var down: float = lerpf(wide * 0.5 + 0.3, one.slope - wide - 0.4, _luck.randf())
			if one.to - one.from < wide + 1.0 or one.slope < wide + 1.0:
				continue
			var spot := sheet * Vector3(_luck.randf_range(one.from + wide * 0.5 + 0.4, one.to - wide * 0.5 - 0.4), 0.09, down)
			if not _has_room(Vector2(spot.x, spot.z), wide):
				continue
			_on_roof.append(Vector3(spot.x, spot.z, wide * 0.5))
			if ROOF_THINGS[thing][1] == LIES:
				small.put(thing, Transform3D(sheet.basis, spot).translated_local(Vector3.FORWARD * wide * 0.5), style.gutter_color)
			else:
				small.put(thing, Transform3D(Basis(Vector3.UP, _luck.randf() * TAU), spot), style.gutter_color)
			break


## People can walk up there, so things stand near the edge, away from the stairs, and can be bumped into.
func _dress_terrace(things: PackedStringArray) -> void:
	var top := house.levels.size() - 1
	var half := house._plan(top) * 0.5 - Vector2.ONE * (MapBuilding.THICK + 0.1)
	for index in roundi(house.size.x * house.size.y / 14.0 * style.amount):
		var thing := things[_luck.randi() % things.size()]
		var wide: float = ROOF_THINGS[thing][0]
		if ROOF_THINGS[thing][1] == LIES:
			continue
		for attempt in 8:
			var room := half - Vector2.ONE * wide * 0.5
			var spot := Vector2(_luck.randf_range(-room.x, room.x), _luck.randf_range(-room.y, room.y))
			if _luck.randf() < 0.5:
				spot.x = signf(spot.x) * room.x
			else:
				spot.y = signf(spot.y) * room.y
			var is_in_the_way := house._holes_in(top).any(func(hole: Rect2) -> bool: return hole.grow(1.3 + wide * 0.5).has_point(spot))
			if room.x < 0.0 or room.y < 0.0 or is_in_the_way or not _has_room(spot, wide):
				continue
			_on_roof.append(Vector3(spot.x, spot.y, wide * 0.5))
			var place := Transform3D(Basis(Vector3.UP, (_luck.randi() % 4) * PI * 0.5), Vector3(spot.x, house.levels[top] + (0.4 if thing == "tank" else 0.0), spot.y))
			small.put(thing, place, style.gutter_color)
			house._solid(Transform3D(Basis(), Vector3(spot.x, house.levels[top] + 0.8, spot.y)), Vector3(wide * 0.8, 1.6, wide * 0.8))
			break


func _has_room(spot: Vector2, wide: float) -> bool:
	for one in _on_roof:
		if Vector2(one.x, one.y).distance_to(spot) < one.z + wide * 0.5 + 0.25:
			return false
	return true
