extends SceneTree
## Makes the game's surface materials with Material Maker's engine: height, roughness, tint, hollows and bumps.
## Everything repeats seamlessly. See tools/material_kit/README.md for how to run it.
## Usage: <godot> --path <Material Maker source> --resolution 320x200 -s <this file> -- <project folder> [names] [small]
## Naming materials, or adding `small`, only makes a preview sheet. The game's files need all of them at full size.

const ORDER: Array[String] = ["rock", "stone", "earth", "turf", "pebbles", "bark"]

## How deep each material's bumps are, compared with its width.
const DEPTH: Dictionary[String, float] = {"rock": 0.075, "stone": 0.022, "earth": 0.035, "turf": 0.03, "pebbles": 0.05, "bark": 0.05}

var _size: int = 1024
var _nodes: Array = []
var _wires: Array = []


func _initialize() -> void:
	_run()


# --- A short way to write Material Maker graphs ---

func _node(kind: String, settings: Dictionary = {}, inputs: Array = []) -> Array:
	var title := "n%d" % _nodes.size()
	_nodes.append({"name": title, "type": kind, "parameters": settings, "node_position": {"x": _nodes.size() * 220 % 1760, "y": _nodes.size() / 8 * 260}})
	for port in inputs.size():
		if inputs[port] != null:
			_wires.append({"from": inputs[port][0], "from_port": inputs[port][1], "to": title, "to_port": port})
	return [title, 0]


func _port(from: Array, port: int) -> Array:
	return [from[0], port]


func _noise(across: float, up: float, steps: int, keep: float = 0.5, folds: int = 0, shift: float = 0.0) -> Array:
	return _node("fbm4", {"noise": 1, "scale_x": across, "scale_y": up, "iterations": steps, "persistence": keep, "folds": folds, "offset": shift})


func _cells(across: float, up: float, random: float = 1.0) -> Array:
	return _node("voronoi2", {"scale_x": across, "scale_y": up, "intensity": 1.0, "randomness": random})


## Bends a pattern so nothing runs straight.
func _bend(what: Array, by: Array, amount: float) -> Array:
	return _node("warp", {"amount": amount, "eps": 0.05, "epsilon": 0}, [what, by])


func _add(a: Array, b: Array) -> Array:
	return _node("math", {"op": 0}, [a, b])


func _less(a: Array, b: Array) -> Array:
	return _node("math", {"op": 1}, [a, b])


func _times(a: Array, amount: Variant) -> Array:
	return _node("math", {"op": 2, "default_in2": amount}, [a]) if amount is float else _node("math", {"op": 2}, [a, amount])


## Redraws brightness along a curve of [from, to] points.
func _curve(what: Array, points: Array) -> Array:
	var stops := []
	for point: Array in points:
		stops.append({"pos": point[0], "r": point[1], "g": point[1], "b": point[1], "a": 1})
	return _node("colorize", {"gradient": {"type": "Gradient", "interpolation": 1, "points": stops}}, [what])


# --- The materials. Each gives [height, roughness, tint] ---

## Broken cliff: big split faces, deep cracks, fine grain.
func _rock() -> Array:
	var shards := _node("shard_fbm", {"sx": 3, "sy": 3, "iter": 5, "sharp": 0.95, "folds": 1, "per": 0.38})
	var bend := _noise(4, 4, 5)
	var blocks := _bend(_port(_cells(4, 3), 1), bend, 0.35)
	var cracks := _curve(blocks, [[0.0, 0.0], [0.05, 0.55], [0.16, 0.92], [1.0, 1.0]])
	var grain := _noise(14, 14, 4, 0.5)
	var broad := _noise(2, 3, 3)
	var height := _add(_add(_times(shards, 0.42), _times(cracks, 0.32)), _add(_times(grain, 0.05), _times(broad, 0.21)))
	var rough := _curve(_add(_times(shards, 0.6), _times(grain, 0.4)), [[0.0, 0.95], [0.5, 0.78], [1.0, 0.5]])
	var tint := _add(_times(_bend(_noise(2, 7, 5, 0.6), bend, 0.3), 0.6), _times(grain, 0.4))
	return [height, rough, tint]


## Worked stone, worn smooth, with pits, chips and a few hairline cracks.
func _stone() -> Array:
	var grain := _noise(18, 18, 4, 0.5)
	var worn := _noise(3, 3, 5, 0.55)
	var pits := _curve(_bend(_port(_cells(20, 20), 0), _noise(18, 18, 2), 0.1), [[0.0, 0.0], [0.1, 0.3], [0.3, 1.0], [1.0, 1.0]])
	var where := _curve(_noise(4, 4, 4, 0.5, 0, 0.3), [[0.0, 1.0], [0.44, 1.0], [0.6, 0.0], [1.0, 0.0]])
	var pitted := _node("math", {"op": 0, "clamp": true}, [pits, where])
	var hairline := _curve(_bend(_port(_cells(2, 2), 1), _noise(5, 5, 3, 0.45), 0.16), [[0.0, 0.0], [0.012, 0.7], [0.03, 1.0], [1.0, 1.0]])
	var height := _add(_add(_times(grain, 0.1), _times(worn, 0.45)), _add(_times(pitted, 0.25), _times(hairline, 0.2)))
	var rough := _curve(_add(_times(worn, 0.65), _times(grain, 0.35)), [[0.0, 0.92], [0.45, 0.72], [1.0, 0.42]])
	var tint := _add(_times(_noise(3, 3, 6, 0.65, 0, 0.6), 0.65), _times(grain, 0.35))
	return [height, rough, tint]


## Trodden soil: lumps, crumbs and a scatter of small stones.
func _earth() -> Array:
	var bend := _noise(6, 6, 5, 0.6)
	var lumps := _curve(_bend(_port(_cells(9, 9), 0), bend, 0.35), [[0.0, 1.0], [0.5, 0.55], [1.0, 0.0]])
	var crumbs := _curve(_bend(_port(_cells(28, 28), 0), bend, 0.12), [[0.0, 1.0], [0.6, 0.35], [1.0, 0.0]])
	var grit := _noise(24, 24, 3, 0.5)
	var broad := _noise(3, 3, 4)
	var stones := _curve(_port(_cells(11, 11), 0), [[0.0, 1.0], [0.1, 0.9], [0.17, 0.0], [1.0, 0.0]])
	var where := _curve(_noise(5, 5, 3, 0.5, 0, 0.8), [[0.0, 0.0], [0.52, 0.0], [0.58, 1.0], [1.0, 1.0]])
	var scattered := _times(stones, where)
	var soil := _add(_add(_times(lumps, 0.32), _times(crumbs, 0.17)), _add(_times(grit, 0.07), _times(broad, 0.3)))
	var height := _add(soil, _times(scattered, 0.18))
	var rough := _less(_curve(broad, [[0.0, 0.8], [1.0, 1.0]]), _times(scattered, 0.4))
	var tint := _add(_add(_times(broad, 0.4), _times(grit, 0.3)), _add(_times(crumbs, 0.12), _times(scattered, 0.3)))
	return [height, rough, tint]


## Short matted grass seen from above: crossing blades over soft clumps.
func _turf() -> Array:
	var blades: Array = []
	for layer in 4:
		blades.append(_node("scratches2", {"length": 0.16, "width": 0.75, "layers": 10, "waviness": 0.35, "angle": [90.0, 65.0, 115.0, 20.0][layer], "randomness": 0.45}))
	var low := _node("math", {"op": 0, "clamp": true}, [blades[0], blades[3]])
	var high := _node("math", {"op": 0, "clamp": true}, [blades[1], blades[2]])
	var clumps := _curve(_bend(_port(_cells(7, 7), 0), _noise(6, 6, 4), 0.4), [[0.0, 1.0], [1.0, 0.0]])
	var fuzz := _noise(26, 26, 3, 0.5)
	var height := _add(_add(_times(low, 0.22), _times(high, 0.34)), _add(_times(clumps, 0.34), _times(fuzz, 0.08)))
	var rough := _curve(high, [[0.0, 1.0], [1.0, 0.72]])
	var tint := _add(_add(_times(high, 0.3), _times(low, 0.15)), _add(_times(_noise(4, 4, 5, 0.6, 0, 0.4), 0.4), _times(fuzz, 0.15)))
	return [height, rough, tint]


## Round river stones packed in grit. Each stone has its own shade.
func _pebbles() -> Array:
	var cells := _cells(10, 10, 0.85)
	var domes := _curve(_bend(_port(cells, 1), _noise(12, 12, 2), 0.07), [[0.0, 0.0], [0.05, 0.1], [0.13, 0.5], [0.24, 0.78], [0.4, 0.93], [0.7, 1.0], [1.0, 1.0]])
	var small := _curve(_port(_cells(28, 28), 1), [[0.0, 0.0], [0.2, 0.7], [0.5, 1.0], [1.0, 1.0]])
	var grit := _noise(26, 26, 3, 0.5)
	var shade := _node("fill_to_random_grey2", {}, [_port(cells, 2)])
	var height := _add(_add(_times(domes, 0.7), _times(_less(small, domes), 0.1)), _add(_times(grit, 0.05), _times(_times(shade, domes), 0.18)))
	var rough := _curve(_add(_times(domes, 0.7), _times(grit, 0.3)), [[0.0, 1.0], [0.4, 0.8], [1.0, 0.38]])
	var tint := _add(_times(_times(shade, domes), 0.65), _times(grit, 0.35))
	return [height, rough, tint]


## Bark: long broken ridges with deep furrows.
func _bark() -> Array:
	var bend := _noise(5, 3, 5, 0.6)
	var ridges := _bend(_port(_cells(9, 2), 1), bend, 0.3)
	var plates := _curve(ridges, [[0.0, 0.0], [0.08, 0.3], [0.25, 0.85], [1.0, 1.0]])
	var fibers := _bend(_noise(20, 2, 4, 0.5), bend, 0.15)
	var height := _add(_add(_times(plates, 0.5), _times(fibers, 0.35)), _times(bend, 0.15))
	var rough := _curve(plates, [[0.0, 1.0], [1.0, 0.78]])
	var tint := _add(_add(_times(fibers, 0.45), _times(plates, 0.3)), _times(bend, 0.25))
	return [height, rough, tint]


# --- Making the pictures ---

func _run() -> void:
	await process_frame
	await process_frame
	var began := Time.get_ticks_msec()
	var words := OS.get_cmdline_user_args()
	var project := words[0]
	var chosen: Array[String] = []
	for word in words.slice(1):
		if word == "small":
			_size = 512
		else:
			chosen.append(word)
	var whole := chosen.is_empty() and _size == 1024
	if chosen.is_empty():
		chosen = ORDER.duplicate()
	var loader := root.get_node("mm_loader")
	var fields: Dictionary = {}
	for title in chosen:
		_nodes = []
		_wires = []
		var ends: Array = call("_" + title)
		var graph: Node = await loader.create_gen({"name": title, "type": "graph", "nodes": _nodes, "connections": _wires})
		root.add_child(graph)
		var layers := []
		for end: Array in ends:
			var picture: Image = await graph.get_node(NodePath(end[0])).render_output(end[1], Vector2i(_size, _size))
			if picture == null:
				printerr("Material Maker could not draw %s, piece %s" % [title, end])
				quit(1)
				return
			picture.convert(Image.FORMAT_RF)
			layers.append(picture.get_data().to_float32_array())
		fields[title] = layers
		graph.queue_free()
	var results: Array = []
	results.resize(chosen.size())
	var job := WorkerThreadPool.add_group_task(func(index: int) -> void:
		results[index] = _finish(fields[chosen[index]], DEPTH[chosen[index]]), chosen.size())
	WorkerThreadPool.wait_for_group_task_completion(job)
	_save_sheet(chosen, results, project)
	if whole:
		for part in 2:
			var strip := Image.create(_size, _size * ORDER.size(), false, Image.FORMAT_RGBA8)
			for index in results.size():
				strip.blit_rect(results[index][part], Rect2i(0, 0, _size, _size), Vector2i(0, index * _size))
			strip.save_png(project.path_join("art/materials/" + ["surface", "bumps"][part] + ".png"))
	print("Made %s in %.1f s%s" % [", ".join(chosen), (Time.get_ticks_msec() - began) / 1000.0, "" if whole else " (preview only)"])
	quit()


## Stretches heights to use the full range, then works out bumps and hollows from them.
func _finish(layers: Array, depth: float) -> Array:
	var height: PackedFloat32Array = layers[0]
	var sorted := height.duplicate()
	sorted.sort()
	var low := sorted[int(sorted.size() * 0.002)]
	var high := sorted[int(sorted.size() * 0.998)]
	for index in height.size():
		height[index] = clampf((height[index] - low) / (high - low), 0.0, 1.0)
	var tint: PackedFloat32Array = layers[2]
	var total := 0.0
	for value in tint:
		total += value
	var middle := total / tint.size()
	var wrap_at := _size - 1 # Works because sizes are powers of two.
	var surface := PackedByteArray()
	var bumps := PackedByteArray()
	surface.resize(_size * _size * 4)
	bumps.resize(_size * _size * 4)
	var steep := depth * _size * 0.5
	var near := _size / 128
	var far := _size / 40
	for y in _size:
		var row := y * _size
		var above := ((y - 1) & wrap_at) * _size
		var below := ((y + 1) & wrap_at) * _size
		for x in _size:
			var at := row + x
			var here := height[at]
			var bump := Vector3(
				(height[row + ((x - 1) & wrap_at)] - height[row + ((x + 1) & wrap_at)]) * steep,
				(height[above + x] - height[below + x]) * steep, 1.0).normalized()
			var around := 0.0
			for reach: int in [near, far]:
				around += height[row + ((x - reach) & wrap_at)] + height[row + ((x + reach) & wrap_at)]
				around += height[((y - reach) & wrap_at) * _size + x] + height[((y + reach) & wrap_at) * _size + x]
			var open := clampf(1.0 - (around * 0.125 - here) * 2.6, 0.0, 1.0)
			at *= 4
			surface[at] = int(here * 255.0)
			surface[at + 1] = int(clampf(layers[1][at / 4], 0.0, 1.0) * 255.0)
			surface[at + 2] = int(clampf(0.5 + (tint[at / 4] - middle) * 1.5, 0.0, 1.0) * 255.0)
			surface[at + 3] = int(open * 255.0)
			bumps[at] = int((bump.x * 0.5 + 0.5) * 255.0)
			bumps[at + 1] = int((bump.y * 0.5 + 0.5) * 255.0)
			bumps[at + 2] = 255
			bumps[at + 3] = 255
	return [
		Image.create_from_data(_size, _size, false, Image.FORMAT_RGBA8, surface),
		Image.create_from_data(_size, _size, false, Image.FORMAT_RGBA8, bumps)]


## One row per material: height, roughness, tint, hollows, and the surface lit from the top left.
func _save_sheet(chosen: Array[String], results: Array, project: String) -> void:
	var tile := 256
	var sheet := Image.create(tile * 6, tile * chosen.size(), false, Image.FORMAT_RGB8)
	for row in chosen.size():
		var surface := (results[row][0] as Image).duplicate() as Image
		var bumps := (results[row][1] as Image).duplicate() as Image
		surface.resize(tile * 2, tile * 2, Image.INTERPOLATE_LANCZOS)
		bumps.resize(tile * 2, tile * 2, Image.INTERPOLATE_LANCZOS)
		for y in tile * 2:
			for x in tile * 2:
				var look := surface.get_pixel(x, y)
				if x % 2 == 0 and y % 2 == 0:
					for part in 4:
						var value: float = look[part]
						sheet.set_pixel(part * tile + x / 2, row * tile + y / 2, Color(value, value, value))
				var bump := bumps.get_pixel(x, y)
				var tilt := Vector3(bump.r * 2.0 - 1.0, bump.g * 2.0 - 1.0, 0.0)
				tilt.z = sqrt(maxf(1.0 - tilt.x * tilt.x - tilt.y * tilt.y, 0.0))
				var light := maxf(tilt.dot(Vector3(-0.55, -0.55, 0.63)), 0.0) * (0.5 + look.b) * lerpf(0.5, 1.0, look.a)
				if x < tile * 2 and y < tile:
					sheet.set_pixel(4 * tile + x, row * tile + y, Color(light, light, light))
	var folder := project.path_join("test_output/small")
	DirAccess.make_dir_recursive_absolute(folder)
	sheet.save_jpg(folder.path_join("materials.jpg"), 0.9)
