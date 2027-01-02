extends SceneTree
## Counts what the game really draws and what each kind of thing costs: triangles, draw calls and graphics card time.
## `<godot> --gpu-profile --path . -s res://tests/census.gd -- valley quality=0 turn=180` (run alone; without `--gpu-profile` the parts of a frame stay 0). Options: `place=x,z`,
## `tilt=-7`, `counts` to skip the timing, `kinds` to list the heaviest single meshes instead of groups, `size=1920x1080`.
## `scale=0.5` draws that share of the usual height and width (little gain means corners cost more than pixels), `msaa=0`, 1 or 2,
## `only=MapGrass,FarLandView` for some groups.
## To try the weak graphics chip built into a laptop's processor, add `--gpu-index 1` (or 0) before `-s`.
## Every group is switched off and on again in turn; the difference is what it costs.

var _main: Node
var _view: RID
var _only := PackedStringArray()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var title := "valley"
	var quality := 2
	var turn := 0.0
	var tilt := -7.0
	var place := ""
	var timed := true
	var kinds := false
	var scale := 1.0
	var msaa := -1
	for word in OS.get_cmdline_user_args():
		var pair := word.split("=")
		match pair[0]:
			"quality": quality = int(pair[1])
			"turn": turn = float(pair[1])
			"tilt": tilt = float(pair[1])
			"place": place = pair[1]
			"counts": timed = false
			"scale": scale = float(pair[1])
			"msaa": msaa = int(pair[1])
			"only": _only = pair[1].split(",")
			"kinds": kinds = true
			"size":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_size(Vector2i(int(pair[1].get_slice("x", 0)), int(pair[1].get_slice("x", 1))))
			_: title = word
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _main.call("change_map", title.capitalize())
	var look: Atmosphere = _main.get_node("Atmosphere")
	look.set_weather(0, true)
	look.set_quality(quality as Atmosphere.Quality)
	root.scaling_3d_scale *= scale
	if msaa >= 0:
		root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][msaa]
	if place != "":
		var land: MapLand = (_main.get_node("Map") as GameMap).terrain
		var spot := Vector2(float(place.get_slice(",", 0)), float(place.get_slice(",", 1)))
		_main.get_node("Player").call("place_at", land.ground(spot) + Vector3.UP * 0.1)
	(_main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(tilt, turn, 0.0)
	_view = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_view, true)
	await create_timer(3.0).timeout
	print("%s on %s, quality %d, window %s at %.2f, turned %d" % [title, RenderingServer.get_video_adapter_name(), quality, root.size, root.scaling_3d_scale, turn])
	if kinds:
		_list_meshes()
	else:
		await _list_groups(timed)
	_main.queue_free()
	await process_frame
	quit()


## Everything that can be drawn, sorted by the part of the kit that made it.
func _groups() -> Dictionary[String, Array]:
	var groups: Dictionary[String, Array] = {}
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree():
			groups.get_or_add(_maker(node), []).append(node)
	return groups


func _maker(node: Node) -> String:
	var at := node
	while at != null and at != root:
		var script: Script = at.get_script()
		if script != null:
			var title := String(script.get_global_name())
			if title == "MapFoliage":
				return "Far forest" if node is MultiMeshInstance3D else "Rocks"
			if at is GameMap:
				return "Map: " + String(at.get_path_to(node)).get_slice("/", 0).rstrip("0123456789")
			return title if title != "" else script.resource_path.get_file().get_basename()
		at = at.get_parent()
	return "Other"


func _triangles(mesh: Mesh) -> int:
	var count := 0
	if mesh is ArrayMesh:
		for surface in mesh.get_surface_count():
			var corners: int = (mesh as ArrayMesh).surface_get_array_index_len(surface)
			count += (corners if corners > 0 else (mesh as ArrayMesh).surface_get_array_len(surface)) / 3
	elif mesh != null:
		count = mesh.get_faces().size() / 3
	return count


## Corners the card works out: shared ones count once.
func _corners(mesh: Mesh) -> int:
	var count := 0
	if mesh is ArrayMesh:
		for surface in mesh.get_surface_count():
			count += (mesh as ArrayMesh).surface_get_array_len(surface)
	return count


func _in_scene(node: GeometryInstance3D) -> int:
	if node is MeshInstance3D:
		return _triangles((node as MeshInstance3D).mesh)
	if node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		var many := (node as MultiMeshInstance3D).multimesh
		return _triangles(many.mesh) * (many.instance_count if many.visible_instance_count < 0 else many.visible_instance_count)
	return 0


func _list_meshes() -> void:
	var heaviest: Dictionary[String, Array] = {}
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var count := 1
		if node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
			mesh = (node as MultiMeshInstance3D).multimesh.mesh
			count = (node as MultiMeshInstance3D).multimesh.instance_count
		if mesh == null:
			continue
		var row: Array = heaviest.get_or_add(_maker(node) + str(mesh.get_rid().get_id()), [_maker(node), _triangles(mesh), 0, 0, _corners(mesh)])
		row[2] += count
		row[3] += 1
	var rows := heaviest.values()
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] * a[2] > b[1] * b[2])
	for row: Array in rows.slice(0, 45):
		print("%-22s %7d triangles, %6d corners (%.2f each) x %6d copies in %4d pieces = %6.2f M" % [row[0], row[1], row[4], row[4] / maxf(row[1], 1.0), row[2], row[3], row[1] * row[2] / 1e6])


func _list_groups(timed: bool) -> void:
	var all := await _measure(timed)
	_say("EVERYTHING", 0, 0, all, all)
	var groups := _groups()
	var rows: Array = []
	for title in groups:
		if not _only.is_empty() and not _only.has(title):
			continue
		var held := 0
		for node: GeometryInstance3D in groups[title]:
			held += _in_scene(node)
		var before := await _measure(timed)
		for node: GeometryInstance3D in groups[title]:
			node.set_meta(&"layers_were", node.layers)
			node.layers = 0
		var without := await _measure(timed)
		for node: GeometryInstance3D in groups[title]:
			node.layers = node.get_meta(&"layers_were")
		var cost: Array[float] = []
		for index in before.size():
			cost.append(before[index] - without[index])
		rows.append([title, groups[title].size(), held, cost])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return (a[3][5] > b[3][5]) if timed else (a[3][1] + a[3][3] > b[3][1] + b[3][3]))
	for row: Array in rows:
		_say(row[0], row[1], row[2], row[3], all)


func _say(title: String, pieces: int, held: int, cost: Array[float], all: Array[float]) -> void:
	if title != "EVERYTHING" and cost[0] + cost[2] < 1.0 and cost[5] < 0.05:
		return
	print("%-26s %5d pieces %6.2f M | seen %4d draws %6.2f M | shadows %4d draws %6.2f M | all %5.2f M | card %6.2f ms: before %5.2f shadows %5.2f solid %5.2f clear %5.2f end %5.2f | processor %5.2f" % [
		title, pieces, held / 1e6, cost[0], cost[1] / 1e6, cost[2], cost[3] / 1e6, cost[4] / 1e6, cost[5], cost[7], cost[8], cost[9], cost[10], cost[11], cost[6]])


## Draws and triangles seen, the same in shadows, triangles in all views together, and time for the card and the processor.
func _measure(timed: bool) -> Array[float]:
	for frame in 12:
		await process_frame
	var sums: Array[float] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var frames := 40 if timed else 4
	for frame in frames:
		await process_frame
		sums[0] += RenderingServer.viewport_get_render_info(_view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		sums[1] += RenderingServer.viewport_get_render_info(_view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		sums[2] += RenderingServer.viewport_get_render_info(_view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		sums[3] += RenderingServer.viewport_get_render_info(_view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		sums[4] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		sums[5] += RenderingServer.viewport_get_measured_render_time_gpu(_view)
		sums[6] += RenderingServer.viewport_get_measured_render_time_cpu(_view)
		_add_passes(sums)
	for index in sums.size():
		sums[index] /= frames
	return sums


## Time in each pass: everything drawn once before for depth and outlines, shadows, solid things, see-through things, and the end.
func _add_passes(sums: Array[float]) -> void:
	var device := RenderingServer.get_rendering_device()
	for index in device.get_captured_timestamps_count() - 1:
		var spent := (device.get_captured_timestamp_gpu_time(index + 1) - device.get_captured_timestamp_gpu_time(index)) / 1e6
		match device.get_captured_timestamp_name(index):
			"Render Depth Pre-Pass": sums[7] += spent
			"Render Directional/SpotLight Shadows", "Render OmniLight Shadows": sums[8] += spent
			"Render Opaque Pass": sums[9] += spent
			"Render 3D Transparent Pass": sums[10] += spent
			"Tonemap", "Glow": sums[11] += spent
