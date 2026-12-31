class_name MapPier
extends Node3D
## A wooden pier or boardwalk on posts, for any map with water. Add it in `_build_landmarks`:
## `MapPier.lay(self, Vector2(0, 30), Vector2(0, -20), 3.0)`. It asks the land how deep its posts must go.

const HIGH: float = 0.95 # Metres above the water, unless you say otherwise.
const WOOD := Color("93836e") # Weathered.


## From one place to another, `wide` metres across, its deck at `top`. `rails` is -1 (left), 1 (right), 2 (both) or 0,
## as seen walking along it. The way onto it slopes up by itself where the ground is lower.
static func lay(map: GameMap, from: Vector2, to: Vector2, wide: float, top: float = NAN, rails: int = 0) -> MapPier:
	var land := map.terrain
	if is_nan(top):
		top = land.lake.level + HIGH
	var pier := MapPier.new()
	pier.name = "Pier%d" % map.get_child_count()
	var way := (to - from).normalized()
	var long := from.distance_to(to)
	pier.transform = Transform3D(Basis(Vector3(-way.y, 0.0, way.x), Vector3.UP, Vector3(-way.x, 0.0, -way.y)), Vector3(from.x, top, from.y)) # It runs along -Z.
	var steps := ceili(long / 1.5)
	for step in steps + 1:
		land.keep_clear(from.lerp(to, step / float(steps)), wide * 0.5 + 2.5, wide * 0.5 + 0.7)
	var random := RandomNumberGenerator.new()
	random.seed = map.map_seed + roundi(from.x * 13.0 + from.y * 29.0 + to.x * 7.0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(tool)
	var sunk := SurfaceTool.new() # What is under water: reflections must not see it.
	sunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	Timber.prepare(sunk)
	var body := StaticBody3D.new()
	body.set_meta(&"footing", "wood")
	pier.add_child(body)
	# The deck: boards across, no two quite in line.
	var z := 0.0
	while z < long - 0.02:
		var board := minf(random.randf_range(0.17, 0.25), long - z)
		var tilt := Basis(Vector3.UP, random.randf_range(-0.012, 0.012)) * Basis(Vector3.BACK, random.randf_range(-0.005, 0.005))
		Timber.add(tool, Transform3D(tilt, Vector3(random.randf_range(-0.05, 0.05), -0.025 + random.randf_range(-0.006, 0.006), -z - board * 0.5)),
			Vector3(wide + random.randf_range(-0.06, 0.08), 0.05, board - 0.012), WOOD, 0)
		z += board
	for side: float in [-0.42, 0.0, 0.42]:
		Timber.add(tool, Transform3D(Basis(), Vector3(side * wide, -0.15, -long * 0.5)), Vector3(0.14, 0.2, long), WOOD.darkened(0.25), 2)
	# Posts in pairs, down to the bed. Some rise above the deck, to tie boats to.
	var bays := maxi(roundi(long / 2.7), 1)
	var before := PackedVector3Array()
	for bay in bays + 1:
		var back := 0.15 + (long - 0.3) * bay / bays
		var pair := PackedVector3Array()
		for side: float in [-1.0, 1.0]:
			var x := side * (wide * 0.5 + 0.06)
			var there := pier.transform * Vector3(x, 0.0, -back)
			var bed := minf(land.height_at(there.x, there.z) - top - 0.5, -0.4)
			var railed := rails == 2 or (rails != 0 and signf(rails) == side)
			var high := 1.02 if railed else (random.randf_range(0.42, 0.62) if (bay + int(side > 0.0)) % 2 == 0 or bay == bays else 0.0)
			var lean := Vector3(random.randf_range(-0.04, 0.04), 0.0, random.randf_range(-0.04, 0.04))
			add_post(tool, sunk, Vector3(x, bed, -back) - lean, Vector3(x, high, -back), 0.125, 0.105, land.lake.level - top, WOOD.darkened(0.12))
			var post := BoxShape3D.new()
			post.size = Vector3(0.2, high - bed, 0.2)
			PaintKit.add_shape(body, post, Transform3D(Basis(), Vector3(x, (high + bed) * 0.5, -back)))
			pair.append(Vector3(x, high, -back))
		Timber.add(tool, Transform3D(Basis(), Vector3(0.0, -0.32, -back)), Vector3(wide + 0.35, 0.18, 0.14), WOOD.darkened(0.25), 0)
		var middle := pier.transform * Vector3(0.0, 0.0, -back)
		var deep := top - land.height_at(middle.x, middle.z)
		if bay % 2 == 0 and deep > 1.6: # Braces under water and above.
			add_post(tool, sunk, Vector3(wide * 0.5, maxf(-deep, -2.6), -back), Vector3(-wide * 0.5, -0.4, -back), 0.06, 0.06, land.lake.level - top, WOOD.darkened(0.2))
		for side in 2:
			if bay > 0 and (rails == 2 or (rails != 0 and (rails > 0) == (side == 1))):
				Timber.add(tool, Transform3D(Basis(), Vector3(pair[side].x, 0.98, -(back + before[side].z * -1.0) * 0.5)), Vector3(0.08, 0.07, back + before[side].z + 0.1), WOOD, 2)
				Timber.add(tool, Transform3D(Basis(), Vector3(pair[side].x, 0.52, -(back + before[side].z * -1.0) * 0.5)), Vector3(0.05, 0.06, back + before[side].z + 0.1), WOOD, 2)
				var guard := BoxShape3D.new()
				guard.size = Vector3(0.1, 1.05, back + before[side].z + 0.1)
				PaintKit.add_shape(body, guard, Transform3D(Basis(), Vector3(pair[side].x, 0.52, -(back - before[side].z) * 0.5)))
		before = pair
	var deck := BoxShape3D.new()
	# It reaches down into the water, so that swimmers and boats meet its edge instead of slipping under it.
	var thick := maxf(top - land.lake.level + 0.3, 0.28) if land.lake != null else 0.28
	deck.size = Vector3(wide, thick, long)
	PaintKit.add_shape(body, deck, Transform3D(Basis(), Vector3(0.0, -thick * 0.5, -long * 0.5)))
	for end in 2: # A slope down to lower ground at either end.
		var edge := from if end == 0 else to
		var drop := top - land.height_at(edge.x, edge.y)
		if land.lake != null and land.lake.from_shore(edge.x, edge.y) < 1.0 or drop < 0.04 or drop > 1.6:
			continue
		var run := drop * 3.0 + 0.3
		var out := way * (-1.0 if end == 0 else 1.0)
		drop = top - land.height_at(edge.x + out.x * run, edge.y + out.y * run) + 0.05
		var lean := atan2(drop, run)
		var slope := Transform3D(Basis(Vector3.RIGHT, lean if end == 0 else -lean), Vector3(0.0, -drop * 0.5, run * 0.5 if end == 0 else -long - run * 0.5))
		var length := Vector2(run, drop).length()
		Timber.add_boards(tool, slope.translated_local(Vector3.DOWN * 0.03), Vector3(wide * 0.9, 0.06, length), WOOD, 0, 2)
		var ramp := BoxShape3D.new()
		ramp.size = Vector3(wide * 0.9, 0.2, length)
		PaintKit.add_shape(body, ramp, slope.translated_local(Vector3.DOWN * 0.1))
	var look := PaintKit.paint(Color.WHITE, PaintKit.Surface.WOOD)
	PaintKit.add_mesh(pier, tool.commit(), look)
	var below := sunk.commit()
	if below.get_surface_count() > 0:
		PaintKit.add_mesh(pier, below, look).layers = WaterMirror.UNREFLECTED
	map.add_child(pier)
	return pier


## A post from `low` up to `high`, cut in two at the water's height, `level`.
static func add_post(dry: SurfaceTool, sunk: SurfaceTool, low: Vector3, high: Vector3, radius: float, top: float, level: float, color: Color) -> void:
	if low.y >= level - 0.05:
		Timber.add_pole(dry, low, high, radius, color, 9, top)
		return
	var share := (level - 0.04 - low.y) / (high.y - low.y)
	var middle := low.lerp(high, share)
	Timber.add_pole(sunk, low, middle, radius, color, 9, lerpf(radius, top, share))
	Timber.add_pole(dry, middle, high, lerpf(radius, top, share), color, 9, top)


## Puts something on the deck: `along` metres from its start and `side` metres right of its middle.
func on_deck(along: float, side: float, turn: float = 0.0, up: float = 0.0) -> Transform3D:
	return transform * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(side, up, -along))
