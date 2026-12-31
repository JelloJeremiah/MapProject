class_name RuinHouse
extends MapBuilding
## What is left of a building. Plan it like any other, story by story, as it once stood; `ruin` says how much is gone.
## Its walls are broken off along a ragged line, highest at the corners and chimneys. Floors, roof, doors and glass are gone,
## a few rafters and beams lie where they fell, and rubble lies at the foot of the walls. `burned` blackens what is left.
## `buildings.add("Hall", spot, turn, Vector2(13, 9), MapBuilding.Style.STONE, RuinHouse.new(0.5, true))`

var ruin: float
var burned: bool

var _luck := FastNoiseLite.new()


func _init(how_much: float = 0.5, by_fire: bool = false) -> void:
	ruin = how_much
	burned = by_fire


func set_up(map: GameMap, spot: Vector2, turn: float, plan: Vector2, kind: Style) -> void:
	super(map, spot, turn, plan, kind)
	_luck.seed = map.map_seed + roundi(spot.x * 3.0)
	_luck.frequency = 0.16
	_jetty = 0.0


func is_plain() -> bool:
	return false


## How high the walls still stand at a place on the plan.
func standing(at: Vector2) -> float:
	var whole := levels[-1] + (_span(levels.size() - 1) * 0.4 if roof == Roof.GABLE else 0.6)
	var corner := 1.0 - minf(((size * 0.5 - at.abs()).abs()).length() / 5.0, 1.0)
	var share := 0.62 + _luck.get_noise_2d(at.x * 1.1, at.y * 1.1) * 1.0 + corner * 0.35 - ruin * 0.85
	return maxf(whole * share, 0.35 + 0.4 * absf(_luck.get_noise_2d(at.x * 4.0, at.y * 4.0 + 50.0)))


func _sooty(color: Color, up: float) -> Color:
	return color.lerp(Color("2b2725"), 0.3 + 0.45 * absf(_luck.get_noise_1d(up * 6.0 + color.r * 9.0))) if burned else color


func finish() -> void:
	_body.set_meta(&"footing", "rock")
	add_child(_body)
	_lay_foundation()
	for level in _stories.size():
		for side: Wall in Wall.values():
			var openings: Array = _stories[level].filter(func(one: Opening) -> bool: return one.side == side)
			var line := _wall_line(side, level)
			_break_wall(line, _wall_length(side, level), levels[level + 1] - levels[level] + (_span(level) * 0.4 if level == _stories.size() - 1 else 0.0), openings, _outside(level), level)
	for wall in _inner_walls:
		if wall.level == 0:
			var way: Vector2 = (wall.to - wall.from).normalized()
			var along := Vector3(way.x, 0.0, way.y)
			var middle: Vector2 = (wall.from + wall.to) * 0.5
			_break_wall(Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(middle.x, 0.0, middle.y)), wall.from.distance_to(wall.to), 2.2, wall.openings, _inside(), 0)
	_strew()
	_build_chimneys()
	for look in _tools:
		PaintKit.add_mesh(self, _tools[look].commit(), look)
	_tools.clear()


## Nothing here keeps the rain out.
func dry_space() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 0.01), position + Vector3.DOWN * 20.0)


func _break_wall(line: Transform3D, length: float, tall: float, openings: Array, outer: Array, level: int) -> void:
	var columns := maxi(roundi(length / 0.42), 1)
	var up := levels[level]
	# Stands on what is below: a wall never floats.
	for column in columns:
		var x := ((column + 0.5) / columns - 0.5) * length
		var foot := line * Vector3(x, 0.0, 0.0)
		var top := minf(standing(Vector2(foot.x, foot.z)) - up + _random.randf_range(-0.12, 0.12), tall)
		if top < 0.12:
			continue
		var pieces: Array[Vector2] = [Vector2(0.0, top)]
		for one: Opening in openings:
			if absf(one.at - x) < one.wide * 0.5:
				pieces = [Vector2(0.0, minf(one.sill, top))]
				if top > one.tall + 0.25 and _holds(line, one, up): # The lintel still holds.
					pieces.append(Vector2(one.tall, top))
		for piece in pieces:
			if piece.y - piece.x < 0.05:
				continue
			var plan := Vector3(length / columns + 0.004, piece.y - piece.x, THICK)
			var middle := Vector3(x, (piece.x + piece.y) * 0.5, 0.0)
			_add(line * Transform3D(Basis(), middle), plan, _sooty(outer[0], up + piece.y), outer[1], 1, false, line)
			_solid(line * Transform3D(Basis(), middle), plan)
		if _random.randf() < 0.7: # Loose stones along the break.
			_put(line * Transform3D(Basis.from_euler(Vector3(_random.randf_range(-0.2, 0.2), _random.randf_range(-0.4, 0.4), _random.randf_range(-0.25, 0.25))), Vector3(x, pieces[-1].y + 0.05, _random.randf_range(-0.04, 0.04))),
					Vector3.ZERO, Vector3(_random.randf_range(0.22, 0.4), _random.randf_range(0.14, 0.24), THICK - 0.03), _sooty(stone_color, top), PaintKit.Surface.STONE, -1, false)


## Whether the wall on both sides of an opening still reaches above it, so what is over it has something to rest on.
func _holds(line: Transform3D, one: Opening, up: float) -> bool:
	for side: float in [-1.0, 1.0]:
		var foot := line * Vector3(one.at + side * (one.wide * 0.5 + 0.3), 0.0, 0.0)
		if standing(Vector2(foot.x, foot.z)) - up < one.tall + 0.3:
			return false
	return true


## Rubble at the walls, and beams that came down with the roof.
func _strew() -> void:
	var stones := roundi((size.x + size.y) * (0.9 + ruin))
	for index in stones:
		var side := _random.randi() % 4
		var at := Vector2(_random.randf_range(-0.5, 0.5), 0.5) * size
		if side > 1:
			at = Vector2(0.5 * size.x, _random.randf_range(-0.5, 0.5) * size.y)
		at *= -1.0 if side % 2 == 0 else 1.0
		var outward := at.sign() * (_random.randf_range(-1.6, 1.4))
		at += Vector2(outward.x if side > 1 else 0.0, outward.y if side <= 1 else 0.0)
		if _stories[0].any(func(one: Opening) -> bool: return one.hole != Hole.WINDOW and (_wall_line(one.side, 0) * Vector3(one.at, 0.0, 0.0)).distance_to(Vector3(at.x, 0.0, at.y)) < 2.2):
			continue # People still go in and out.
		var is_inside := absf(at.x) < size.x * 0.5 and absf(at.y) < size.y * 0.5
		var there := transform * Vector3(at.x, 0.0, at.y)
		var foot := 0.0 if is_inside else _map.terrain.height_at(there.x, there.z) - position.y
		var big := _random.randf_range(0.18, 0.55)
		var plan := Vector3(big * 1.3, big * 0.75, big)
		var place := Transform3D(Basis.from_euler(Vector3(_random.randf_range(-0.4, 0.4), _random.randf() * TAU, _random.randf_range(-0.4, 0.4))), Vector3(at.x, foot + big * 0.22, at.y))
		_put(place, Vector3.ZERO, plan, _sooty(stone_color.lightened(_random.randf() * 0.1), big), PaintKit.Surface.STONE, -1, false)
		if big > 0.35:
			_solid(place, plan)
	for index in 4 + roundi(size.x * 0.4):
		var at := Vector2(_random.randf_range(-0.34, 0.34), _random.randf_range(-0.3, 0.3)) * size
		var long := _random.randf_range(1.8, minf(size.y, 4.6))
		var lean := _random.randf_range(0.05, 0.5) if index % 3 == 0 else _random.randf_range(0.0, 0.06)
		var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.BACK, lean), Vector3(at.x, 0.12 + sin(lean) * long * 0.5, at.y))
		_put(place, Vector3.ZERO, Vector3(long, 0.18, 0.16), Color("1f1c1b") if burned else _beams(), PaintKit.Surface.WOOD, 0, false)
	if burned:
		for index in 5: # Ash and char on the floor.
			var at := Vector2(_random.randf_range(-0.32, 0.32), _random.randf_range(-0.32, 0.32)) * size
			_put(Transform3D(Basis(Vector3.UP, _random.randf() * TAU), Vector3(at.x, 0.012 + index * 0.002, at.y)), Vector3.ZERO, Vector3(_random.randf_range(1.2, 2.6), 0.02, _random.randf_range(1.0, 2.0)), Color("35302d"), PaintKit.Surface.EARTH, -1, false)
