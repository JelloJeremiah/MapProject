extends SceneTree
## Checks that maps work: the start is safe, nobody can get out, everything found a place,
## lights stand on solid ground and caves have no holes. Each failure says how to fix it.
## Usage: <godot> --headless --path . --fixed-fps 60 -s res://tests/map_check.gd -- granvale
## `tarnholm:steam_slum` checks it built in another style from styles/.
## `who=yuna_battle` lets another character try to get out, with everything they can do.
## Name several maps, or none to check them all. Exit code 0 means everything passed.

const ErrorWatch := preload("res://tests/error_watch.gd")
const Places := preload("res://tests/places.gd")
const RUN_FRAMES: int = 540

var _failures: int = 0
var _who: String = "Ranger"
var _errors := ErrorWatch.new()


func _initialize() -> void:
	OS.add_logger(_errors)
	_run()


func _run() -> void:
	await process_frame
	var main := await _start_game()
	var known: Dictionary = main.call("find_maps")
	var wanted := Array(OS.get_cmdline_user_args())
	for one: String in wanted.duplicate():
		if one.begins_with("who="):
			wanted.erase(one)
			_who = one.trim_prefix("who=").capitalize()
			main.call("change_character", _who)
			_check("the character exists", main.get("_character") == _who, "use the name of a folder in characters/")
	if not wanted.is_empty():
		known.merge(Places.rooms()) # `underground`, the starting map under a roof, is only checked when asked for.
	if wanted.is_empty():
		wanted = known.keys().map(func(title: String) -> String: return title.to_snake_case())
	var last := ""
	for one: String in wanted:
		print("--- ", one)
		var map := one.get_slice(":", 0)
		if map == last: # The game does not open again what is already open.
			main.queue_free()
			await process_frame
			main = await _start_game()
		last = map
		Places.build_like(self, one.get_slice(":", 1) if one.contains(":") else "")
		if not known.has(map.capitalize()):
			_check("the map exists", false, "make maps/%s/%s.tscn" % [map, map])
			continue
		await _check_map(main, map)
		if not _check_errors("no errors while building and playing it"):
			# A broken map can leave the game stuck, so the next one gets a fresh start.
			main.queue_free()
			await process_frame
			main = await _start_game()
	print("RESULT: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	main.queue_free()
	await process_frame
	OS.remove_logger(_errors)
	quit(mini(_failures, 1))


func _start_game() -> Node:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	Places.open(main)
	root.add_child(main)
	await _frames(5)
	main.call("change_character", _who)
	_check_errors("the game starts")
	return main


## Whether nothing has gone wrong in the project's files since the last time.
func _check_errors(what: String) -> bool:
	var found := _errors.take()
	_check(what, found.is_empty(), "fix " + "; ".join(found.slice(0, 5)))
	return found.is_empty()


func _check_map(main: Node, title: String) -> void:
	var began := Time.get_ticks_msec()
	await main.call("change_map", title.capitalize())
	var took := (Time.get_ticks_msec() - began) / 1000.0
	var map := main.get_node_or_null("Map") as Node3D
	if map == null or not map.scene_file_path.ends_with("/%s.tscn" % title) or map.get("terrain") == null:
		_check("the map opens", false, "read the errors above")
		return
	_check("opens quickly enough (%.1f s)" % took, took < 8.0, "use a smaller size_x and size_z, or fewer plants")
	var land: MapLand = map.get("terrain")
	var player: CharacterBody3D = main.get_node("Player")
	await _frames(60)
	var start: Vector3 = player.get("spawn_position")
	_check("the start is a safe place to stand", land.can_stand(start.x, start.z) and player.is_on_floor() and player.global_position.distance_to(start) < 0.6,
			"move SpawnPoint to flat, open ground inside the edge")
	_check("the start is out of the water", land.from_water(start.x, start.z) > 3.0, "move SpawnPoint away from the river")
	_check_growth(map)
	_check_lights(map, land)
	_check_ceiling(land)
	_check_river(land)
	_check_streams(land)
	_check_ledges(map, land)
	await _check_buildings(main, map, player)
	await _check_ways(main, map, player)
	for line in LayoutCheck.problems(LayoutCheck.from_map(map), land.settlement, map.find_children("*", "MapScenes", true, false).size()):
		print("LOOK  ", line) # Advice, not a failure.
	await _check_edges(main, player, land, start)


func _check_growth(map: Node3D) -> void:
	if not map.has_node("Foliage"): # The crud valley plants its own, without the kit.
		return
	for pair: Array in [["trees", "tree_count"], ["rocks", "rock_count"]]:
		var grown: int = map.get_node("Foliage").get(pair[0]).size()
		var asked: int = map.get(pair[1])
		_check("%s found places (%d of %d)" % [pair[0], grown, asked], grown >= asked * 0.9,
				"lower %s, or give them more room with set_play_area" % pair[1])
	var logs: int = map.get_node("Undergrowth").get("logs").size()
	_check("logs found places (%d of %d)" % [logs, map.get("log_count")], logs >= int(map.get("log_count")) * 0.5, "lower log_count")


func _check_lights(map: Node3D, land: MapLand) -> void:
	if not map.has_node("Lights"):
		return
	var stray: Array[String] = []
	var lights := map.get_node("Lights").get_children()
	for light: Node3D in lights:
		var x := light.position.x
		var z := light.position.z
		if light.name.begins_with("Hanging"):
			continue # Lamps hang indoors, and a house may stand over the water.
		if not land.can_stand(x, z) or (land.from_water(x, z) < 2.6 and not light.name.begins_with("Shaft")):
			stray.append("%s at (%.0f, %.0f)" % [light.name, x, z])
	_check("lights stand on dry, open ground (%d)" % lights.size(), stray.is_empty(), "move " + ", ".join(stray))
	_check("not too many lights", lights.size() <= 40, "keep it to 40 or fewer, for speed")


func _check_ceiling(land: MapLand) -> void:
	if land.ceiling_at(0.0, 0.0) == INF:
		return
	var lowest := INF
	var gaps := 0
	for x in range(-land.size_x / 2, land.size_x / 2 + 1, 2):
		for z in range(-land.size_z / 2, land.size_z / 2 + 1, 2):
			var room := land.ceiling_at(x, z) - land.height_at(x, z)
			if land.can_stand(x, z):
				lowest = minf(lowest, room)
			var at_side: bool = absi(x) >= land.size_x / 2 - 1 or absi(z) >= land.size_z / 2 - 1
			if at_side and room > 0.0:
				gaps += 1
	_check("headroom everywhere (lowest %.1f m)" % lowest, lowest > 3.0, "raise ceiling_at where people walk")
	_check("no holes between walls and ceiling", gaps == 0, "raise wall_height, dip ceiling_at toward the edge, or make size_x and size_z bigger")


func _check_river(land: MapLand) -> void:
	if land.river == null:
		return
	var river := land.river
	_check("the river runs north", river.starts > river.ends, "river.starts must be a higher z than river.ends")
	var deep := 0
	var tried := 0
	var z := river.starts - 4.0
	while z > river.ends + 4.0:
		var x := river.center(z)
		if land.can_stand(x, z):
			tried += 1
			if land.height_at(x, z) < river.level(z) - 0.2:
				deep += 1
		z -= 1.0
	_check("the river lies in its bed", tried > 0 and deep >= tried * 0.95, "height_at must pass the ground through river.carve before adding walls")


## Streams never climb, lie in their beds and stay between their banks, as the ground is really drawn.
func _check_streams(land: MapLand) -> void:
	if land.streams.is_empty():
		return
	var climbs := 0
	var tried := 0
	var deep := 0
	var spills: Array[String] = []
	for run in land.streams:
		for index in range(1, run.points.size()):
			if run.levels[index] > run.levels[index - 1] + 0.001:
				climbs += 1
		for index in range(3, run.points.size() - RiverRun.MOUTH - 4, 2):
			var spot := run.points[index]
			if not land.can_stand(spot.x, spot.y):
				continue
			tried += 1
			if land.surface_at(spot.x, spot.y) < run.levels[index] - 0.12:
				deep += 1
			for side: float in [-1.0, 1.0]:
				var bank := spot + run.way_at(index).orthogonal() * side * (run.halves[index] + 1.2)
				var there := land.stream_at(bank.x, bank.y)
				var meets := land.streams.any(func(other: RiverRun) -> bool: return other != run and other.nearest(bank.x, bank.y).x < 6.0)
				if there.x > 0.8 and not meets and land.surface_at(bank.x, bank.y) < there.y:
					spills.append("(%.0f, %.0f)" % [bank.x, bank.y])
	_check("streams only run downhill", climbs == 0, "this is a mistake in RiverRun, not in the map")
	_check("streams lie in their beds (%d of %d)" % [deep, tried], tried > 0 and deep >= tried * 0.95, "end the height with cut_streams, after lake.carve and before settle")
	_check("streams stay between their banks (%d)" % spills.size(), spills.size() <= tried * 0.04, "something digs into the banks at " + ", ".join(spills.slice(0, 6)))


## Walks through every door and up every staircase.
## Turf at the edge of a cliff needs ground under it and rock below it, and steep ground needs rock.
func _check_ledges(map: Node3D, land: MapLand) -> void:
	if land.ledges == null or not map.get("broken_rock"):
		return
	var space := map.get_world_3d().direct_space_state
	var floating: Array[String] = []
	var edges := 0
	for square: Vector2i in land.ledges.turf_edges:
		var places: PackedVector3Array = land.ledges.turf_edges[square]
		for index in range(0, places.size(), 2):
			var place := places[index]
			var out := places[index + 1]
			edges += 1
			var under := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 0.6 - out * 0.3, place - Vector3.UP * 0.5 - out * 0.3)
			var rock := PhysicsRayQueryParameters3D.create(place + out * 2.5 - Vector3.UP * 0.6, place - out * 1.2 - Vector3.UP * 0.6)
			rock.hit_from_inside = true
			if space.intersect_ray(under).is_empty() or space.intersect_ray(rock).is_empty():
				floating.append("(%.0f, %.0f)" % [place.x, place.z])
	if edges > 0:
		_check("no turf hangs in the air (%d of %d)" % [floating.size(), edges], floating.size() <= edges * 0.01, "look at LedgeDress.cover near " + ", ".join(floating.slice(0, 5)))
	var bare: Array[String] = []
	var seen := 0
	for x in range(int(-land.size_x * 0.5), int(land.size_x * 0.5), 3):
		for z in range(int(-land.size_z * 0.5), int(land.size_z * 0.5), 3):
			if land.edge_distance(x, z) > 0.85 or land.from_water(x, z) < 6.0 or land.from_drop(x, z) < 6.0 or land.bareness(Vector2(x, z)) > 0.05:
				continue
			seen += 1
			if land.slope(Vector2(x, z)).y < 0.6 and absf(land.ledges.from_rim(Vector2(x, z))) > 3.0:
				bare.append("(%d, %d)" % [x, z])
	_check("no steep ground without rock (%d of %d)" % [bare.size(), seen], bare.size() <= maxi(seen / 200, 2), "lower the hills, or set ledge_height, near " + ", ".join(bare.slice(0, 5)))


func _check_buildings(main: Node, map: Node3D, player: CharacterBody3D) -> void:
	var buildings: MapBuildings = map.get("buildings")
	if buildings == null:
		return
	main.set_physics_process(false)
	for one in buildings.all:
		var stuck: Array[String] = []
		for door in one.doors:
			if not door.is_open:
				door.use()
		await _frames(70)
		for door in one.doors:
			var middle := door.global_transform * Vector3(0.55, 0.1, 0.0)
			var out := door.global_basis.z
			if not await _walk(player, middle + out * 0.75, middle - out * 0.9, 150):
				stuck.append("door at (%.1f, %.1f, %.1f)" % [middle.x, middle.y, middle.z])
		_check("%s: every door can be walked through (%d)" % [one.name, one.doors.size()], stuck.is_empty(), "clear the way at " + ", ".join(stuck))
		stuck.clear()
		for climb in one.climbs:
			if not await _walk(player, climb[0] + Vector3.UP * 0.1, climb[1], 420):
				stuck.append("(%.1f, %.1f, %.1f), stopped at %.1v" % [climb[0].x, climb[0].y, climb[0].z, player.global_position])
		_check("%s: every staircase can be climbed (%d)" % [one.name, one.climbs.size()], stuck.is_empty(), "clear the stairs from " + ", ".join(stuck))
	player.set("move_direction", Vector3.ZERO)
	main.set_physics_process(true)


## Over every bridge, up all outdoor steps, through arches and into wings, there and back.
func _check_ways(main: Node, map: Node3D, player: CharacterBody3D) -> void:
	var ways: Array[PackedVector3Array] = map.get("ways")
	if ways.is_empty():
		return
	main.set_physics_process(false)
	var stuck: Array[String] = []
	for way in ways:
		var back := way.duplicate()
		back.reverse()
		if not await _follow(player, way) or not await _follow(player, back):
			stuck.append("(%.1f, %.1f, %.1f) to (%.1f, %.1f, %.1f), stopped at %.1v" % [way[0].x, way[0].y, way[0].z, way[-1].x, way[-1].y, way[-1].z, player.global_position])
	_check("every bridge, step, arch and wing can be walked (%d)" % ways.size(), stuck.is_empty(), "clear the way " + ", ".join(stuck))
	player.set("move_direction", Vector3.ZERO)
	main.set_physics_process(true)


## Along every point of a way, bends included, without being picked up again.
func _follow(player: CharacterBody3D, way: PackedVector3Array) -> bool:
	player.call("place_at", way[0] + Vector3.UP * 0.15)
	for index in range(1, way.size()):
		if not await _walk(player, player.global_position, way[index], 60 + int(way[index - 1].distance_to(way[index]) * 45.0)):
			return false
	return true


func _walk(player: CharacterBody3D, from: Vector3, to: Vector3, most: int) -> bool:
	player.call("place_at", from)
	for frame in most:
		var left := to - player.global_position
		if Vector2(left.x, left.z).length() < 0.35 and absf(left.y) < 0.3:
			return true
		player.set("move_direction", Vector3(left.x, 0.0, left.z).normalized())
		await physics_frame
	return false


## Run and jump outward, from the start and from places all over the map.
func _check_edges(main: Node, player: CharacterBody3D, land: MapLand, start: Vector3) -> void:
	main.set_physics_process(false)
	player.set("wants_run", true)
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var escapes: Array[String] = []
	for run in 20:
		var from := start
		var way := Vector3.FORWARD.rotated(Vector3.UP, run * TAU / 8.0)
		if run >= 8:
			var spot := Vector2.INF
			for attempt in 200:
				spot = Vector2(random.randf_range(-0.5, 0.5) * land.size_x, random.randf_range(-0.5, 0.5) * land.size_z)
				if land.can_stand(spot.x, spot.y):
					break
			if not land.can_stand(spot.x, spot.y):
				break
			from = land.ground(spot) + Vector3.UP * 1.5
			way = way.rotated(Vector3.UP, random.randf() * TAU)
		player.call("place_at", from)
		player.set("move_direction", way)
		for frame in RUN_FRAMES:
			if frame % 40 == 0 or frame % 40 == 16 and float(player.get_node("Model").get("air_jump_height")) > 0.0:
				player.call("request_jump")
			await physics_frame
		var at := player.global_position
		var out := land.edge_distance(at.x, at.z) > 1.1 or land.from_drop(at.x, at.z) < 0.8 or at.y < land.height_at(at.x, at.z) - 1.0
		if out:
			escapes.append("(%.0f, %.0f)" % [at.x, at.z])
	player.set("wants_run", false)
	player.set("move_direction", Vector3.ZERO)
	main.set_physics_process(true)
	_check("nobody can get out (20 tries)", escapes.is_empty(), "make the wall steeper, or fence the drop, near " + ", ".join(escapes))


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(what: String, passed: bool, fix: String) -> void:
	print("PASS  " if passed else "FAIL  ", what, "" if passed else "  -> " + fix)
	if not passed:
		_failures += 1
