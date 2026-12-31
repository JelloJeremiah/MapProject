extends SceneTree
## Runs a camera across a meadow and times only the grass, frame by frame. Takes about 20 seconds.
## Usage: <godot> --path . -s res://tests/grass_speed.gd -- valley 2 (a map, then 0, 1 or 2 for the quality)
## With `--headless` it still counts the work of the processor, but not the waiting for the graphics card.

const PACE: float = 7.0 # Metres a second.
const SECONDS: float = 12.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var given := OS.get_cmdline_user_args()
	var title: String = given[0] if given.size() > 0 else "valley"
	var map: Node3D = (load("res://maps/%s/%s.tscn" % [title, title]) as PackedScene).instantiate()
	root.add_child(map)
	var grass: MapGrass
	for node in get_nodes_in_group(&"grass"):
		grass = node as MapGrass
	grass.set_quality(int(given[1]) if given.size() > 1 else 2)
	grass.set_process(false) # Called and timed below instead.
	var camera := Camera3D.new()
	map.add_child(camera)
	camera.current = true
	var start: Vector3 = (map.get_node(^"SpawnPoint") as Node3D).global_position + Vector3.UP * 2.0
	camera.global_position = start
	for frame in 10:
		grass._process(0.0)
		await process_frame
	_count(grass)
	var took: Array[float] = []
	var began := Time.get_ticks_usec()
	while Time.get_ticks_usec() - began < SECONDS * 1e6:
		var gone := (Time.get_ticks_usec() - began) / 1e6 * PACE
		# There and back, so squares both come and go.
		camera.global_position = start + Vector3.RIGHT * (pingpong(gone + 20.0, 40.0) - 20.0)
		var before := Time.get_ticks_usec()
		grass._process(0.0)
		took.append((Time.get_ticks_usec() - before) / 1000.0)
		await process_frame
	var total := 0.0
	for one in took:
		total += one
	took.sort()
	print("Grass on the main thread, ms a frame: mean %.2f, 1 in 100 above %.2f, worst %.2f (%d frames)" % [
			total / took.size(), took[int(took.size() * 0.99)], took[-1], took.size()])
	# One square after another, as when walking onto new land.
	_time_growing(grass, start)
	map.queue_free()
	await process_frame
	quit()


func _time_growing(grass: MapGrass, start: Vector3) -> void:
	var began := Time.get_ticks_usec()
	for index in 12:
		var job := MapGrass.Job.new()
		job.grass = grass
		job.square = Vector2i((Vector2(start.x, start.z) / MapGrass.SQUARE).floor()) + Vector2i(index % 4 - 2, index / 4 - 1)
		job.grow()
	print("Growing one square: %.1f ms" % ((Time.get_ticks_usec() - began) / 12000.0))


func _count(grass: MapGrass) -> void:
	var tufts := 0
	var corners := 0
	var triangles := 0
	var patches := 0
	for patch: MultiMeshInstance3D in grass.get_children():
		if not patch.visible:
			continue
		var arrays := patch.multimesh.mesh.surface_get_arrays(0)
		var shown := patch.multimesh.visible_instance_count
		if shown < 0:
			shown = patch.multimesh.instance_count
		var points: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var order: Variant = arrays[Mesh.ARRAY_INDEX]
		patches += 1
		tufts += shown
		corners += shown * points
		triangles += shown * ((order as PackedInt32Array).size() if order != null and not (order as PackedInt32Array).is_empty() else points) / 3
	print("All around: %d patches, %d tufts, %.2f million triangles, %.2f million corners to work out" % [
			patches, tufts, triangles / 1e6, corners / 1e6])
