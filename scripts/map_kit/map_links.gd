class_name MapLinks
extends Node3D
## What ties houses to the ground and to each other: field walls, fences, retaining walls, outdoor steps, bridges,
## gardens and washing lines. Call these in a map's `_build_landmarks`. All of them follow the ground by themselves.

## SHEETS are old corrugated iron and RAILING is wrought iron, both modeled in props/parts.
enum Fence { RAILS, PALES, WATTLE, SHEETS, RAILING }
enum Crop { CABBAGE, BEANS, HERBS, BARE }

const WALL_STEP: float = 0.9
const WOOD := Color("8b7355")

var _random := RandomNumberGenerator.new()
var _map: GameMap
var _body := StaticBody3D.new()
var _crest: Callable # How high the ground behind a wall is at a spot, where that is known.


static func _begin(map: GameMap, title: String, at: Vector2) -> MapLinks:
	var made := MapLinks.new()
	made._map = map
	made.name = "%s%d" % [title, map.get_child_count()]
	made._random.seed = map.map_seed + roundi(at.x * 37.0 + at.y * 53.0)
	return made


## Bodies come last: one that is already in the world works itself out anew with every shape it gets.
func _finish() -> MapLinks:
	add_child(_body)
	_map.add_child(self)
	return self


# --- Walls ---

## A wall of field stones along some points, `high` metres above the ground on both sides. It stays open for 0.9 m around
## every place in `gates`. `broken` from 0 to 1 lets stretches of it fall down.
static func stone_wall(map: GameMap, points: PackedVector2Array, high: float = 1.05, gates: PackedVector2Array = [], broken: float = 0.0) -> MapLinks:
	var made := _begin(map, "FieldWall", points[0])
	map.hedges.append(points)
	made._lay_wall(points, high, 0.46, gates + map.back_doors, broken, false)
	return made._finish()


## A wall that holds back a slope: from the lower ground on one side up to the higher on the other.
static func retaining_wall(map: GameMap, points: PackedVector2Array) -> MapLinks:
	var made := _begin(map, "Terrace", points[0])
	map.hedges.append(points)
	made._lay_wall(points, 0.22, 0.5, map.back_doors, 0.0, true)
	return made._finish()


## The same where a Settlement cut into the hill (`Settlement.terraces`). Its top is one calm line.
static func hold_back(map: GameMap, wall: SiteWork.Wall) -> MapLinks:
	var made := _begin(map, "Terrace", wall.points[0])
	made._crest = wall.crest_at
	map.hedges.append(PackedVector2Array(wall.points))
	made._lay_wall(wall.points, 0.16, 0.6, map.back_doors, 0.0, true)
	return made._finish()


func _lay_wall(points: PackedVector2Array, high: float, thick: float, gates: PackedVector2Array, broken: float, holds_back: bool) -> void:
	var stone := _map.colors.stone_color.lerp(Color("8f887c"), 0.5)
	var laid := PaintKit.Surface.FIELDSTONE
	var style := _map.buildings.style_at(points[0]) if _map.buildings != null else null
	if style != null and style.town != "": # Walls of the same stone as the streets.
		stone = style.paving_color.darkened(0.1)
		laid = PaintKit.Surface.BRICK if style.paving == PaintKit.Surface.FIELDSTONE else PaintKit.Surface.BLOCKS
	for index in points.size() - 1:
		var from := points[index]
		var to := points[index + 1]
		var long := from.distance_to(to)
		if long < 0.05:
			continue
		var way := (to - from) / long
		var side := way.orthogonal()
		var turn := Basis(Vector3(way.x, 0.0, way.y), Vector3.UP, Vector3(way.x, 0.0, way.y).cross(Vector3.UP))
		var here := Transform3D(turn, Vector3(from.x, 0.0, from.y))
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var caps := SurfaceTool.new()
		caps.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := maxi(ceili(long / WALL_STEP), 1)
		var any := false
		var last_top := NAN
		for step in steps:
			var a := long * step / steps
			var b := long * (step + 1) / steps
			var middle := from + way * (a + b) * 0.5
			var is_gate := false
			for gate in gates:
				is_gate = is_gate or middle.distance_to(gate) < 0.95
			if is_gate:
				last_top = NAN
				continue
			any = true
			var tops: Array[float] = []
			var foot := INF
			for along: float in [a, b]:
				var spot := from + way * along
				var reach := thick * 0.5 + (0.7 if holds_back else 0.0)
				var sides: Array[Vector2] = [side]
				if along == 0.0 and index > 0: # At a corner both walls must agree how high it is.
					sides.append(points[index - 1].direction_to(from).orthogonal())
				elif along == long and index < points.size() - 2:
					sides.append(to.direction_to(points[index + 2]).orthogonal())
				if sides.size() > 1: # And look into the corner, where the high ground is.
					sides.append((sides[0] + sides[1]).normalized() * 1.6)
				var one := -INF
				var other := INF
				for way_out in sides:
					for out: float in [-reach, reach]:
						var up := _map.terrain.height_at(spot.x + way_out.x * out, spot.y + way_out.y * out)
						one = maxf(one, up)
						other = minf(other, up)
				if holds_back and (along == 0.0 or along == long): # An end often meets another terrace: as high as a step further in.
					var inner := from + way * (minf(1.2, long * 0.5) if along == 0.0 else maxf(long - 1.2, long * 0.5))
					for out: float in [-reach, reach]:
						one = maxf(one, _map.terrain.height_at(inner.x + side.x * out, inner.y + side.y * out))
				if _crest.is_valid():
					one = _crest.call(spot)
				tops.append((maxf(one, other) if holds_back else (one + other) * 0.5) + high)
				foot = minf(foot, minf(one, other))
			if not is_nan(last_top):
				tops[0] = last_top
			last_top = tops[1]
			if broken > 0.0:
				var whole := tops[1]
				for end in 2: # It crumbles in long, slow lines, so both ends of a joint agree.
					var spot := from + way * (a if end == 0 else b)
					var gone := smoothstep(0.75 - broken * 0.7, 1.0, absf(_map.terrain.detail_noise(spot.x * 3.2, spot.y * 3.2 + 300.0)) * 3.0)
					tops[end] = lerpf(tops[end], foot + 0.15, gone)
				last_top = whole
			var wide := thick # The same all along, or every joint gets an outline.
			_slab(tool, Vector3(a - (thick * 0.5 if step == 0 else 0.0), foot - 0.45, 0.0), Vector3(b + (thick * 0.5 if step == steps - 1 else 0.0), 0.0, 0.0), tops[0], tops[1], wide, stone)
			var solid := BoxShape3D.new()
			solid.size = Vector3(b - a, (tops[0] + tops[1]) * 0.5 - foot + 0.4, thick)
			PaintKit.add_shape(_body, solid, here * Transform3D(Basis(), Vector3((a + b) * 0.5, (tops[0] + tops[1]) * 0.25 + foot * 0.5 - 0.2, 0.0)))
			# Flat stones on top, no two alike.
			var x := a
			while x < b - 0.05:
				var cap := minf(_random.randf_range(0.28, 0.55), b - x)
				var up := lerpf(tops[0], tops[1], (x + cap * 0.5 - a) / (b - a))
				var tilt := Basis(Vector3.BACK, atan2(tops[1] - tops[0], b - a) + _random.randf_range(-0.05, 0.05)) * Basis(Vector3.UP, _random.randf_range(-0.08, 0.08))
				_block(caps, Transform3D(tilt, Vector3(x + cap * 0.5, up + 0.03, _random.randf_range(-0.03, 0.03))), Vector3(cap - 0.02, _random.randf_range(0.09, 0.16), wide + _random.randf_range(0.03, 0.14)),
						stone.lightened(_random.randf_range(0.0, 0.14)))
				x += cap
		if any:
			PaintKit.add_mesh(self, tool.commit(), PaintKit.paint(Color.WHITE, laid, PaintKit.Grain.Y), here)
			PaintKit.add_mesh(self, caps.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.STONE), here)


## A piece of wall from `from.x` to `to.x`, standing on `from.y`, with its own height at each end.
func _slab(tool: SurfaceTool, from: Vector3, to: Vector3, top_a: float, top_b: float, thick: float, color: Color) -> void:
	var z := thick * 0.5
	var low := from.y
	tool.set_color(color.srgb_to_linear())
	for side: float in [-1.0, 1.0]:
		_quad(tool, Vector3(from.x, low, z * side), Vector3(to.x, low, z * side), Vector3(to.x, top_b, z * side), Vector3(from.x, top_a, z * side), Vector3(0.0, 0.0, side))
	_quad(tool, Vector3(from.x, top_a, -z), Vector3(to.x, top_b, -z), Vector3(to.x, top_b, z), Vector3(from.x, top_a, z), Vector3.UP)
	_quad(tool, Vector3(from.x, low, -z), Vector3(from.x, low, z), Vector3(from.x, top_a, z), Vector3(from.x, top_a, -z), Vector3.LEFT)
	_quad(tool, Vector3(to.x, low, -z), Vector3(to.x, low, z), Vector3(to.x, top_b, z), Vector3(to.x, top_b, -z), Vector3.RIGHT)


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var corners: Array[Vector3] = [a, b, c, a, c, d]
	if (b - a).cross(c - a).dot(out) > 0.0:
		corners.reverse()
	tool.set_normal(out)
	for corner in corners:
		tool.add_vertex(corner)


static func _block(tool: SurfaceTool, place: Transform3D, size: Vector3, color: Color) -> void:
	tool.set_color(color.srgb_to_linear())
	var half := size * 0.5
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side
			var a := Vector3.ZERO
			a[(axis + 1) % 3] = 1.0
			var b := Vector3.ZERO
			b[(axis + 2) % 3] = 1.0
			_quad(tool, place * ((out - a - b) * half), place * ((out + a - b) * half), place * ((out + a + b) * half), place * ((out - a + b) * half), place.basis * out)


# --- Fences ---

## A fence along some points, open for 0.9 m around every place in `gates`.
static func fence(map: GameMap, points: PackedVector2Array, kind: Fence = Fence.RAILS, gates: PackedVector2Array = [], color: Color = WOOD) -> MapLinks:
	var made := _begin(map, "Fence", points[0])
	map.hedges.append(points)
	if kind >= Fence.SHEETS:
		made._lay_iron(points, kind, gates, color)
		return made._finish()
	made._lay_fence(points, kind, gates, Timber.kind(color, Timber.number_at(Vector3(points[0].x, 0.0, points[0].y).round() * 0.13)))
	return made._finish()


func _lay_iron(points: PackedVector2Array, kind: Fence, gates: PackedVector2Array, color: Color) -> void:
	var batch := PartBatch.new()
	batch.rust = 0.6 if kind == Fence.SHEETS else 0.25
	var bay := 0.86 if kind == Fence.SHEETS else 1.0
	for index in points.size() - 1:
		var from := points[index]
		var to := points[index + 1]
		var count := maxi(roundi(from.distance_to(to) / bay), 1)
		for step in count:
			var a := from.lerp(to, step / float(count))
			var b := from.lerp(to, (step + 1) / float(count))
			if _near_gate(a.lerp(b, 0.5), gates) or _under_boards(a, b):
				continue
			var low := _map.terrain.ground(a)
			var next := _map.terrain.ground(b)
			var flat := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
			var turn := Basis(flat, Vector3.UP, flat.cross(Vector3.UP))
			var tall := 1.05
			if kind == Fence.RAILING:
				batch.run("rail_iron", low, next, Vector3.UP, color)
			else:
				tall = _random.randf_range(1.5, 1.85)
				var top := low.lerp(next, 0.5) + Vector3.UP * tall
				var lean := Basis(turn.z, _random.randf_range(-0.025, 0.025))
				var tint := color.lightened(_random.randf() * 0.2) if _random.randf() < 0.7 else Color.from_hsv(_random.randf_range(0.02, 0.6), 0.35, 0.5)
				batch.put("corrugated_free", Transform3D(lean * Basis(turn.x, turn.z, Vector3.DOWN), top + turn.z * (step % 2) * 0.012), tint)
				if step % 2 == 0:
					batch.put("fence_post", Transform3D(Basis.from_scale(Vector3(1.0, 0.85, 1.0)), low - turn.z * 0.06), color.darkened(0.3))
			var solid := BoxShape3D.new()
			solid.size = Vector3(low.distance_to(next) + 0.02, tall, 0.12)
			var way := next - low
			PaintKit.add_shape(_body, solid, Transform3D(turn * Basis(Vector3.BACK, atan2(way.y, Vector2(way.x, way.z).length())), (low + next) * 0.5 + Vector3.UP * tall * 0.5))
	batch.finish(self, 140.0)


func _lay_fence(points: PackedVector2Array, kind: Fence, gates: PackedVector2Array, color: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(tool)
	var land := _map.terrain
	var bay := 2.1 if kind == Fence.RAILS else 1.5
	for index in points.size() - 1:
		var from := points[index]
		var to := points[index + 1]
		var count := maxi(roundi(from.distance_to(to) / bay), 1)
		for step in count:
			var a := from.lerp(to, step / float(count))
			var b := from.lerp(to, (step + 1) / float(count))
			var low := land.ground(a)
			var next := land.ground(b)
			if step == 0 or not _near_gate(a, gates):
				Timber.add_pole(tool, low + Vector3.DOWN * 0.35, low + Vector3(_random.randf_range(-0.04, 0.04), 1.12 + _random.randf_range(-0.05, 0.06), _random.randf_range(-0.04, 0.04)), 0.065, color, 7, 0.055)
			if step == count - 1 and index == points.size() - 2:
				Timber.add_pole(tool, next + Vector3.DOWN * 0.35, next + Vector3.UP * 1.12, 0.065, color, 7, 0.055)
			if _near_gate(a.lerp(b, 0.5), gates) or _under_boards(a, b):
				continue
			var way := next - low
			var flat := Vector3(way.x, 0.0, way.z).normalized()
			var turn := Basis(flat, Vector3.UP, flat.cross(Vector3.UP))
			var tilt := turn * Basis(Vector3.BACK, atan2(way.y, Vector2(way.x, way.z).length()))
			match kind:
				Fence.RAILS:
					for up: float in [0.42, 0.88]:
						Timber.add(tool, Transform3D(tilt * Basis(Vector3.BACK, _random.randf_range(-0.02, 0.02)), (low + next) * 0.5 + Vector3.UP * up), Vector3(way.length() + 0.16, 0.11, 0.05), color, 0)
				Fence.PALES:
					for up: float in [0.3, 0.8]:
						Timber.add(tool, Transform3D(tilt, (low + next) * 0.5 + Vector3.UP * up), Vector3(way.length() + 0.08, 0.07, 0.04), color, 0)
					var pales := roundi(way.length() / 0.17)
					for pale in pales:
						var at := low.lerp(next, (pale + 0.5) / pales) + Vector3.UP * 0.54
						Timber.add(tool, Transform3D(turn * Basis(Vector3.BACK, _random.randf_range(-0.03, 0.03)), at + turn.z * 0.04), Vector3(0.1, _random.randf_range(0.9, 1.04), 0.024), color, 1)
				Fence.WATTLE:
					for row in 11: # Thin branches woven around the stakes.
						var up := 0.08 + row * 0.085
						var bend := turn.z * (0.07 if row % 2 == 0 else -0.07)
						Timber.add_pole(tool, low + Vector3.UP * up, (low + next) * 0.5 + Vector3.UP * (up + _random.randf_range(-0.02, 0.02)) + bend, 0.028, color, 5)
						Timber.add_pole(tool, (low + next) * 0.5 + Vector3.UP * up + bend, next + Vector3.UP * up, 0.028, color, 5)
			var solid := BoxShape3D.new()
			solid.size = Vector3(way.length(), 1.05, 0.12)
			PaintKit.add_shape(_body, solid, Transform3D(tilt, (low + next) * 0.5 + Vector3.UP * 0.5))
	PaintKit.add_mesh(self, tool.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD))


## Whether a stretch of fence or wall would stand in the way of somebody's back door.
func _under_boards(from: Vector2, to: Vector2) -> bool:
	for spot in _map.back_doors:
		if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, from, to)) < 1.1:
			return true
	return false


func _near_gate(spot: Vector2, gates: PackedVector2Array) -> bool:
	for gate in gates:
		if gate.distance_to(spot) < 0.95:
			return true
	return false


# --- Ways ---

## Broad, worn stone steps along a steep piece of path. `Settlement.climbs` says where lanes need them.
static func steps(map: GameMap, points: PackedVector2Array, wide: float = 2.0) -> MapLinks:
	var made := _begin(map, "Steps", points[0])
	made._body.set_meta(&"footing", "rock")
	var land := map.terrain
	var stone := map.colors.stone_color.lerp(Color("968e80"), 0.5)
	if map.buildings != null and map.buildings.has_town(points[0]):
		stone = map.buildings.style_at(points[0]).paving_color
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in points.size() - 1:
		var low := land.ground(points[index])
		var high := land.ground(points[index + 1])
		if low.y > high.y:
			var other := low
			low = high
			high = other
		var flat := Vector3(high.x - low.x, 0.0, high.z - low.z)
		var turn := Basis(flat.normalized(), Vector3.UP, flat.normalized().cross(Vector3.UP))
		var count := maxi(ceili((high.y - low.y) / 0.17), 1)
		for step in count:
			var at := low.lerp(high, (step + 0.5) / count)
			at.y = lerpf(low.y, high.y, (step + 1.0) / count) - 0.02
			var size := Vector3(flat.length() / count + 0.08, 0.42, wide + made._random.randf_range(-0.16, 0.16))
			var skew := turn * Basis(Vector3.UP, made._random.randf_range(-0.03, 0.03))
			_block(tool, Transform3D(skew, at + Vector3.DOWN * 0.21), size, stone.lightened(made._random.randf_range(0.0, 0.1)))
		var ramp := BoxShape3D.new()
		var way := high - low
		ramp.size = Vector3(way.length() + 0.1, 0.3, wide)
		var tilt := turn * Basis(Vector3.BACK, atan2(way.y, flat.length()))
		PaintKit.add_shape(made._body, ramp, Transform3D(tilt, (low + high) * 0.5 + Vector3.UP * 0.05 - tilt.y * 0.15))
	PaintKit.add_mesh(made, tool.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.STONE))
	var way_up := PackedVector3Array()
	for spot in points:
		way_up.append(land.ground(spot))
	map.ways.append(way_up)
	return made._finish()


## A bridge from one bank to the other, rising in the middle. `of_stone` builds an arch with low walls; otherwise it has a
## deck of boards on beams, posts and railings. Give it dry ends: `Settlement.crossings` finds them.
static func bridge(map: GameMap, from: Vector2, to: Vector2, wide: float = 2.8, of_stone: bool = false) -> MapLinks:
	var made := _begin(map, "Bridge", from)
	made._body.set_meta(&"footing", "rock" if of_stone else "wood")
	made._span(from, to, wide, of_stone)
	map.ways.append(PackedVector3Array([map.terrain.ground(from.move_toward(to, -1.6)), map.terrain.ground(to.move_toward(from, -1.6))]))
	return made._finish()


func _span(from: Vector2, to: Vector2, wide: float, of_stone: bool) -> void:
	var land := _map.terrain
	var way := (to - from).normalized()
	from -= way * 0.9
	to += way * 0.9
	for step in ceili(from.distance_to(to)) + 1:
		land.keep_clear(from.move_toward(to, step), wide * 0.5 + 2.4, wide * 0.5 + 0.5)
	var low := land.ground(from) + Vector3.UP * 0.03
	var high := land.ground(to) + Vector3.UP * 0.03
	var long := from.distance_to(to)
	var rise := long * (0.11 if of_stone else 0.07)
	var turn := Basis(Vector3(way.x, 0.0, way.y), Vector3.UP, Vector3(way.x, 0.0, way.y).cross(Vector3.UP))
	var place := Transform3D(turn, low)
	var count := maxi(roundi(long / 0.75), 8)
	var line := PackedVector3Array()
	for step in count + 1:
		var share := step / float(count)
		line.append(Vector3(long * share, (high.y - low.y) * share + rise * sin(share * PI) ** 1.3, 0.0))
	for step in count:
		var solid := BoxShape3D.new()
		var piece := line[step + 1] - line[step]
		solid.size = Vector3(piece.length() + 0.06, 0.3, wide)
		var tilt := Basis(Vector3.BACK, atan2(piece.y, piece.x))
		PaintKit.add_shape(_body, solid, place * Transform3D(tilt, (line[step] + line[step + 1]) * 0.5 - tilt.y * 0.15))
		for side: float in [-1.0, 1.0]:
			var rail := BoxShape3D.new()
			rail.size = Vector3(piece.length() + 0.06, 1.1, 0.14)
			PaintKit.add_shape(_body, rail, place * Transform3D(tilt, (line[step] + line[step + 1]) * 0.5 + Vector3(0.0, 0.5, side * (wide * 0.5 - 0.05))))
	var style := _map.buildings.style_at(from)
	if style != null and style.town != "" and _map.buildings.town_models().has_piece(style.town + "_span"):
		_bent_span(place, style, line, long, wide)
		return
	if of_stone or (style != null and style.town != ""):
		_stone_span(place, line, long, wide, land)
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(tool)
	var wood := MapPier.WOOD.lerp(WOOD, 0.4)
	for step in count:
		var piece := line[step + 1] - line[step]
		var tilt := Basis(Vector3.BACK, atan2(piece.y, piece.x))
		for board in 3:
			var at := line[step].lerp(line[step + 1], (board + 0.5) / 3.0)
			Timber.add(tool, place * Transform3D(tilt * Basis(Vector3.UP, _random.randf_range(-0.02, 0.02)), at + Vector3(0.0, -0.03, _random.randf_range(-0.04, 0.04))), Vector3(piece.length() / 3.0 - 0.015, 0.06, wide + _random.randf_range(0.0, 0.14)), wood, 2)
		for side: float in [-0.4, 0.0, 0.4]:
			Timber.add(tool, place * Transform3D(tilt, (line[step] + line[step + 1]) * 0.5 + Vector3(0.0, -0.17, side * wide)), Vector3(piece.length() + 0.05, 0.22, 0.17), wood.darkened(0.25), 0)
		for side: float in [-1.0, 1.0]:
			for up: float in [0.52, 0.98]:
				Timber.add(tool, place * Transform3D(tilt, (line[step] + line[step + 1]) * 0.5 + Vector3(0.0, up, side * wide * 0.5)), Vector3(piece.length() + 0.05, 0.08, 0.06), wood, 0)
	for step in range(0, count + 1, 2):
		for side: float in [-1.0, 1.0]:
			var top := line[step] + Vector3(0.0, 1.06, side * wide * 0.5)
			var there := place * top
			var foot := maxf(land.height_at(there.x, there.z) - low.y - 0.4, line[step].y - 5.0) if step % 4 == 0 else line[step].y - 0.3
			Timber.add_pole(tool, place * Vector3(top.x, foot, top.z), place * top, 0.085, wood.darkened(0.15), 8, 0.07)
	PaintKit.add_mesh(self, tool.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD))


## A modeled bridge, eight metres long as it lies in props/towns, stretched and bent along the way over the water.
func _bent_span(place: Transform3D, style: BuildStyle, line: PackedVector3Array, long: float, wide: float) -> void:
	var models := _map.buildings.town_models()
	var arrays := models.mesh("street", style.town + "_span").surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for index in points.size():
		var share := clampf(points[index].x / 8.0 + 0.5, 0.0, 1.0) * (line.size() - 1)
		var step := mini(int(share), line.size() - 2)
		var on := line[step].lerp(line[step + 1], share - step)
		points[index] = Vector3(share / (line.size() - 1) * long, on.y + points[index].y, points[index].z * wide / 2.8)
	arrays[Mesh.ARRAY_VERTEX] = points
	var bent := ArrayMesh.new()
	var flags := 0
	for custom in 4:
		if arrays[Mesh.ARRAY_CUSTOM0 + custom] != null:
			flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + custom * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	PaintKit.add_mesh(self, bent, models.look_of(style), place)


func _stone_span(place: Transform3D, line: PackedVector3Array, long: float, wide: float, land: MapLand) -> void:
	var stone := _map.colors.stone_color.lerp(Color("968e80"), 0.5)
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	body.set_color(stone.srgb_to_linear())
	# The opening is a flat arch over the middle; its crown hangs 0.45 m under the road.
	var middle := long * 0.5
	var half := maxf(middle - 1.9, 1.0)
	var there := place * Vector3(middle, 0.0, 0.0)
	var foot := land.height_at(there.x, there.z) - place.origin.y - 0.5
	var crown := line[line.size() / 2].y - 0.45
	var under := func(x: float) -> float:
		var out := (x - middle) / half
		return foot if absf(out) >= 1.0 else lerpf(foot, crown, sqrt(1.0 - out * out))
	var fine := line.size() * 3 - 3
	for step in fine:
		var a := long * step / fine
		var b := long * (step + 1) / fine
		var top_a := line[step / 3].lerp(line[mini(step / 3 + 1, line.size() - 1)], (step % 3) / 3.0).y
		var top_b := line[(step + 1) / 3].lerp(line[mini((step + 1) / 3 + 1, line.size() - 1)], ((step + 1) % 3) / 3.0).y
		var low_a: float = under.call(a)
		var low_b: float = under.call(b)
		var z := wide * 0.5 + 0.12
		for side: float in [-1.0, 1.0]:
			_quad(body, Vector3(a, low_a, z * side), Vector3(b, low_b, z * side), Vector3(b, top_b + 0.62, z * side), Vector3(a, top_a + 0.62, z * side), Vector3(0.0, 0.0, side))
			_quad(body, Vector3(a, top_a - 0.1, (z - 0.3) * side), Vector3(b, top_b - 0.1, (z - 0.3) * side), Vector3(b, top_b + 0.62, (z - 0.3) * side), Vector3(a, top_a + 0.62, (z - 0.3) * side), Vector3(0.0, 0.0, -side))
		_quad(body, Vector3(a, low_a, -z), Vector3(b, low_b, -z), Vector3(b, low_b, z), Vector3(a, low_a, z), Vector3.DOWN)
	for step in line.size() - 1:
		var piece := line[step + 1] - line[step]
		var tilt := Basis(Vector3.BACK, atan2(piece.y, piece.x))
		var at := (line[step] + line[step + 1]) * 0.5
		var across := 0.0
		while across < wide - 0.4: # The road: worn slabs side by side.
			var slab := minf(_random.randf_range(0.5, 0.9), wide - 0.3 - across)
			_block(trim, Transform3D(tilt, at + Vector3(0.0, -0.08 + _random.randf_range(0.0, 0.015), across + slab * 0.5 - wide * 0.5 + 0.15)), Vector3(piece.length() + 0.01, 0.16, slab - 0.02), stone.lightened(_random.randf_range(0.0, 0.12)))
			across += slab
		for side: float in [-1.0, 1.0]:
			_block(trim, Transform3D(tilt, at + Vector3(0.0, 0.67, side * (wide * 0.5 - 0.03))), Vector3(piece.length() - 0.015, 0.14, 0.42), stone.lightened(_random.randf_range(0.04, 0.16)))
	var voussoirs := 15
	for index in voussoirs: # The ring of cut stones around the arch.
		var angle := PI * (index + 0.5) / voussoirs
		var spot := Vector3(middle - cos(angle) * (half + 0.16), foot + sin(angle) * (crown - foot + 0.16), 0.0)
		var lean := Basis(Vector3.BACK, atan2(half * sin(angle), (crown - foot) * cos(angle)) - PI * 0.5) if index != voussoirs / 2 else Basis()
		for side: float in [-1.0, 1.0]:
			_block(trim, Transform3D(lean.inverse() if index != voussoirs / 2 else lean, spot + Vector3(0.0, 0.0, side * (wide * 0.5 + 0.13))), Vector3(PI * half / voussoirs * 0.86, 0.38, 0.14), stone.lightened(_random.randf_range(0.08, 0.2)))
	PaintKit.add_mesh(self, body.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.FIELDSTONE, PaintKit.Grain.Y), place)
	PaintKit.add_mesh(self, trim.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.STONE), place)


# --- Life between the houses ---

## Beds of dark soil with something growing in rows. `size` is across and along the rows, `turn` in degrees.
static func garden(map: GameMap, spot: Vector2, size: Vector2, turn: float = 0.0, crop: Crop = Crop.CABBAGE) -> MapLinks:
	var made := _begin(map, "Garden", spot)
	if map.buildings.has_town(spot): # Beds of cabbage belong to villages.
		MapStreets.something(map, spot, turn)
		return made._finish()
	made._plant(spot, size, deg_to_rad(turn), crop)
	return made._finish()


func _plant(spot: Vector2, size: Vector2, turn: float, crop: Crop) -> void:
	var land := _map.terrain
	var beds := maxi(floori(size.x / 1.15), 1)
	var soil := SurfaceTool.new()
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sticks := SurfaceTool.new()
	sticks.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(sticks)
	var plants: Array[Transform3D] = []
	for bed in beds:
		var x := ((bed + 0.5) / beds - 0.5) * size.x
		var rows := maxi(ceili(size.y / 0.55), 2)
		for row in rows:
			var from := (float(row) / rows - 0.5) * size.y
			var to := (float(row + 1) / rows - 0.5) * size.y
			var rings: Array[PackedVector3Array] = []
			for z: float in [from, to]:
				var ring := PackedVector3Array()
				for across: Vector2 in [Vector2(-0.44, -0.08), Vector2(-0.26, 0.17), Vector2(0.0, 0.21), Vector2(0.26, 0.17), Vector2(0.44, -0.08)]:
					var at := spot + Vector2(x + across.x, z).rotated(-turn)
					ring.append(Vector3(at.x, land.height_at(at.x, at.y) + across.y + land.detail_noise(at.x * 20.0, at.y * 20.0) * 0.05, at.y))
				rings.append(ring)
			for index in 4:
				_quad(soil, rings[0][index], rings[0][index + 1], rings[1][index + 1], rings[1][index], Vector3.UP)
			for end in ([0] if row == 0 else []) + ([1] if row == rows - 1 else []):
				var out := Vector3(0.0, 0.0, -1.0 if end == 0 else 1.0).rotated(Vector3.UP, turn)
				_quad(soil, rings[end][0], rings[end][1], rings[end][2], rings[end][3], out)
				_quad(soil, rings[end][0], rings[end][3], rings[end][4], rings[end][4], out)
			var at := spot + Vector2(x, (from + to) * 0.5).rotated(-turn)
			land.keep_clear(at, 3.0, 0.85)
			land.keep_bare(at, 0.62)
			if crop == Crop.BARE or _random.randf() < 0.07: # Something always fails to come up.
				continue
			var foot := land.ground(at) + Vector3.UP * 0.17
			var grown := _random.randf_range(0.8, 1.15)
			match crop:
				Crop.CABBAGE:
					plants.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(0.36, 0.42, 0.36) * grown), foot))
				Crop.HERBS:
					for side: float in [-0.2, 0.2]:
						var there := Vector3(side, 0.0, _random.randf_range(-0.1, 0.1)).rotated(Vector3.UP, turn)
						plants.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(0.24, 0.5, 0.24) * grown), foot + there))
				Crop.BEANS:
					plants.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(0.34, 1.25, 0.34) * grown), foot))
					if row % 2 == 0:
						var top := foot + Vector3.UP * 1.75
						for way: float in [-1.0, 1.0]:
							Timber.add_pole(sticks, foot + Vector3(way * 0.3, -0.2, 0.0).rotated(Vector3.UP, turn), top + Vector3(way * -0.06, 0.1, 0.0).rotated(Vector3.UP, turn), 0.018, WOOD, 5)
	soil.generate_normals()
	PaintKit.add_mesh(self, soil.commit(), PaintKit.paint(Color("4e3a2b"), PaintKit.Surface.EARTH))
	if crop == Crop.BEANS:
		PaintKit.add_mesh(self, sticks.commit(), PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD))
	if plants.is_empty():
		return
	var kind := GraphicPlants.Plant.BUSH if crop == Crop.BEANS else GraphicPlants.Plant.BROAD
	var patch := MultiMesh.new()
	patch.transform_format = MultiMesh.TRANSFORM_3D
	patch.mesh = GraphicPlants.shape(kind, _map.map_seed + crop)
	patch.instance_count = plants.size()
	for index in plants.size():
		patch.set_instance_transform(index, plants[index])
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = patch
	drawn.material_override = GraphicPlants.look(kind, Color("6d9a4c"), Color("e8e0c8"))
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drawn)


## A rope between two places with washing that moves in the wind. Both ends need something to hang from: a post is put
## under an end if `posts` says so.
static func washing_line(map: GameMap, from: Vector3, to: Vector3, posts: bool = true, dyes: Array[Color] = []) -> WashingLine:
	var line := WashingLine.new()
	line.name = "WashingLine%d" % map.get_child_count()
	line.hang(map, from, to, posts, dyes)
	map.add_child(line)
	return line


# --- A whole village at once ---

## Everything a settlement needs between its houses: bridges, steps on steep lanes and walls under terraces.
## Call it after the houses are built, so terraces leave room for back doors.
static func join_up(map: GameMap, town: Settlement, stone_bridges: bool = false) -> void:
	MapStreets.lay(map, town)
	for pair in town.crossings():
		var wide := 2.4
		for lane in town.lanes:
			if pair[0] in lane.points:
				wide = lane.wide
		bridge(map, pair[0], pair[1], wide, stone_bridges)
	for run in town.climbs():
		steps(map, run, 1.9)
	for edge in town.terraces():
		hold_back(map, edge)


## Closes a household's yard, with a gate at its side. `kind` is a Fence, or -1 for a wall of field stones. On a map with a style,
## a fence follows the style and the wealth of the household instead.
static func enclose(map: GameMap, plot: Settlement.Plot, kind: int = Fence.WATTLE) -> void:
	if not plot.yard.has_area():
		return
	var line := plot.yard_line()
	var gate := PackedVector2Array([line[0].lerp(line[1], 0.35)])
	if kind < 0 and not map.buildings.has_town(plot.spot):
		stone_wall(map, line, 0.95, gate, 0.15)
	else:
		var style := map.buildings.style_at(plot.spot)
		if style != null:
			fence(map, line, BuildStyle.rung(style.fences, plot.wealth, 0.5) as Fence, gate, style.fence_color)
		else:
			fence(map, line, kind as Fence, gate)
	for index in 3:
		for step in 5:
			map.terrain.keep_clear(line[index].lerp(line[index + 1], step / 4.0), 2.6, 0.5)
