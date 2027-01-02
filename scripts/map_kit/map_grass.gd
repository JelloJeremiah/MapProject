class_name MapGrass
extends Node3D
## Grass and small flowers. Thick around the camera, thinner farther off, and only the painted
## ground beyond that. It grows in squares as the camera nears them, so a huge map costs no more than a small one.
## Each square grows from the map's seed alone: every computer grows the same grass without being told.

## What a map asks for, and the kinds of tuft it is made of.
enum Meadow { MEADOW, LAWN, WILD, DRY }
enum Grass { SHORT, FULL, TALL, WIRY, CARPET, MAT }
## Blades and seed stems in a tuft, blade height and half its width in metres, how much it droops and sways.
const GRASS_SHAPES: Dictionary = {
	Grass.SHORT: {blades = 11, stems = 0, low = 0.17, high = 0.32, half = 0.02, droop = 0.6, sway = 0.45},
	Grass.FULL: {blades = 9, stems = 0, low = 0.34, high = 0.62, half = 0.024, droop = 0.7, sway = 1.0},
	Grass.TALL: {blades = 7, stems = 2, low = 0.5, high = 0.82, half = 0.024, droop = 0.8, sway = 1.4},
	Grass.WIRY: {blades = 10, stems = 1, low = 0.32, high = 0.6, half = 0.015, droop = 0.45, sway = 0.9},
	Grass.CARPET: {blades = 12, stems = 0, low = 0.24, high = 0.5, half = 0.018, droop = 0.6, sway = 1.0},
	Grass.MAT: {blades = 64, stems = 0, low = 0.13, high = 0.32, half = 0.014, droop = 0.6, sway = 0.9},
}
const FLOWERS: int = -1
## Tufts tried per square metre close to the camera, where a map's `lushness` is 1.
const DENSITY: float = 14.0
## A calm meadow has a second layer: short grass in mats this wide, which hides the ground between the tufts.
const MAT_WIDTH: float = 0.45
## A calm meadow keeps more of its grass at Low and Medium, or its ground would lie bare.
const CALM_SHARE: Array[float] = [0.35, 0.7, 1.0]
## Squares are this wide.
const SQUARE: float = 10.0
## From here on, blades are drawn with one triangle instead of five.
const PLAIN_FROM: float = 10.0
## And from here on, where a blade is thinner than a point on the screen, with half the blades, each twice as wide.
const SPARSE_FROM: float = 32.0
## How far grass reaches, and what share of it grows, at Low, Medium and High.
const REACH: Array[float] = [42.0, 58.0, 70.0]
const SHARE: Array[float] = [0.15, 0.5, 1.0]
## The ragged edge can carry grass this much farther.
const RAGGED: float = 5.0
const JOBS_AT_ONCE: int = 3
## Grass this near the start is ready before the map shows. The few tufts farther out grow during the first seconds.
const READY: float = 46.0


## Grows one square away from the main thread, so walking never stutters.
class Job extends RefCounted:
	var task: int = -1
	var square: Vector2i
	var grass: MapGrass
	var plants: Dictionary[int, PackedFloat32Array] = {}
	var box: AABB

	func grow() -> void:
		grass._grow(self)


var _terrain: MapLand
var _map: GameMap
var _look: ShaderMaterial
var _flower_look: ShaderMaterial
var _near: Dictionary[int, Mesh] = {}
var _far: Dictionary[int, Mesh] = {}
var _sparse: Dictionary[int, Mesh] = {}
var _squares: Dictionary[Vector2i, Array] = {} # The patches in each grown square.
var _jobs: Dictionary[Vector2i, Job] = {}
var _level: int = 2
var _seen_from := Vector3.INF


func build(map: GameMap) -> void:
	_map = map
	_terrain = map.terrain
	if map.lushness <= 0.0:
		set_process(false)
		return
	add_to_group(&"grass")
	_look = PaintKit.material(PaintKit.GRASS, {&"translucency": 0.3, &"rim_amount": 0.0, &"rolling_wind": map.rolling_wind})
	_flower_look = _look
	if map.calm_meadow:
		_look = PaintKit.material(PaintKit.CALM_GRASS, map.colors.patches())
		_look.set_shader_parameter(&"rim_amount", 0.0)
		_look.set_shader_parameter(&"wave_strength", map.wave_strength)
		_look.set_shader_parameter(&"grass_shine", map.grass_shine)
		_look.set_shader_parameter(&"grass_sway", map.grass_sway)
	_near[FLOWERS] = _flower_mesh()
	_far[FLOWERS] = _near[FLOWERS]
	_sparse[FLOWERS] = _near[FLOWERS]
	for kind: int in GRASS_SHAPES:
		if kind == Grass.MAT:
			_near[kind] = _mat_mesh(true)
			_far[kind] = _mat_mesh(false)
			_sparse[kind] = _mat_mesh(false, 2)
			continue
		_near[kind] = _tuft_mesh(GRASS_SHAPES[kind], true)
		_far[kind] = _tuft_mesh(GRASS_SHAPES[kind], false)
		_sparse[kind] = _tuft_mesh(GRASS_SHAPES[kind], false, 2)
	set_quality(_level)
	# Everything around the start is ready before the map shows.
	var start := (map.get_node(^"SpawnPoint") as Node3D).position
	_plan(start, 10000)
	for square: Vector2i in _jobs.keys():
		if _away(square, Vector2(start.x, start.z)) > READY:
			_jobs.erase(square)
	var first := _jobs.values()
	var grow_one := func(index: int) -> void: (first[index] as Job).grow()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(grow_one, first.size(), LandGrid.THREADS, true))
	for job: Job in first:
		_finish(job)
	_thin(start)


## 0, 1 or 2 for Low, Medium or High.
func set_quality(level: int) -> void:
	_level = level
	for look: ShaderMaterial in [_look, _flower_look]:
		look.set_shader_parameter(&"reach", REACH[level])
		look.set_shader_parameter(&"share", _share())
	_seen_from = Vector3.INF


func _process(_delta: float) -> void:
	for job: Job in _jobs.values():
		if WorkerThreadPool.is_task_completed(job.task):
			_finish(job)
			_seen_from = Vector3.INF
			break # One a frame is plenty.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	if _jobs.size() < JOBS_AT_ONCE and (eye.distance_to(_seen_from) > 1.0 or not _jobs.is_empty()):
		_plan(eye, JOBS_AT_ONCE)
	if eye.distance_to(_seen_from) > 1.0:
		_thin(eye)
		_seen_from = eye


func _exit_tree() -> void:
	for job: Job in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()


## Starts growing the nearest missing squares, and clears those left far behind.
func _plan(eye: Vector3, at_once: int) -> void:
	var here := Vector2(eye.x, eye.z)
	var limit := REACH[_level] + RAGGED
	var wanted: Array[Vector2i] = []
	var middle := Vector2i((here / SQUARE).floor())
	var around := ceili(limit / SQUARE)
	for x in range(middle.x - around, middle.x + around + 1):
		for y in range(middle.y - around, middle.y + around + 1):
			var square := Vector2i(x, y)
			if _squares.has(square) or _jobs.has(square) or _away(square, here) > limit:
				continue
			if _terrain.grass_area.intersects(Rect2(Vector2(square) * SQUARE, Vector2.ONE * SQUARE)):
				wanted.append(square)
	wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _away(a, here) < _away(b, here))
	for square in wanted:
		if _jobs.size() >= at_once:
			break
		var job := Job.new()
		job.square = square
		job.grass = self
		_jobs[square] = job
		if at_once <= JOBS_AT_ONCE: # When a map opens, `build` shares them out itself.
			job.task = WorkerThreadPool.add_task(job.grow)
	for square: Vector2i in _squares.keys():
		if _away(square, here) > limit + SQUARE * 1.5:
			for patch: MultiMeshInstance3D in _squares[square]:
				patch.queue_free()
			_squares.erase(square)


## Metres from a place to the nearest side of a square.
func _away(square: Vector2i, here: Vector2) -> float:
	var corner := Vector2(square) * SQUARE
	return here.distance_to(here.clamp(corner, corner + Vector2.ONE * SQUARE))


## The share of tufts still standing this far away. The same sum as `standing` in grass.gdshaderinc.
func _standing(away: float) -> float:
	var share := lerpf(1.0, 0.36, smoothstep(14.0, 26.0, away))
	share = lerpf(share, 0.13, smoothstep(28.0, 52.0, away))
	return share * (1.0 - smoothstep(REACH[_level] * 0.7, REACH[_level], away))


func _share() -> float:
	return CALM_SHARE[_level] if _map.calm_meadow else SHARE[_level]


## Skips tufts the shader has already shrunk to nothing, and picks simple blades from afar.
func _thin(eye: Vector3) -> void:
	for square: Vector2i in _squares:
		var away := _away(square, Vector2(eye.x, eye.z))
		var standing := minf(_standing(maxf(away - RAGGED, 0.0)) * _share() * 1.08, 1.0)
		for patch: MultiMeshInstance3D in _squares[square]:
			var kind: int = patch.get_meta(&"kind")
			_pick_blades(patch, kind, away)
			var multimesh := patch.multimesh
			var shown := ceili(multimesh.instance_count * minf(standing / (0.3 if kind == FLOWERS else 1.0), 1.0))
			multimesh.visible_instance_count = shown
			patch.visible = shown > 0


## Fine blades up close, plain ones from afar, and fewer, wider ones beyond that. Each has a MultiMesh of its own: giving another mesh to one that is
## already on the graphics card makes Godot read all its plants back and wait for the card, which stutters.
func _pick_blades(patch: MultiMeshInstance3D, kind: int, away: float) -> void:
	if _near[kind] == _far[kind]:
		return
	var wanted := &"fine" if away <= PLAIN_FROM else (&"plain" if away <= SPARSE_FROM else &"sparse")
	if not patch.has_meta(wanted):
		var mesh: Mesh = {&"fine": _near, &"plain": _far, &"sparse": _sparse}[wanted][kind]
		patch.set_meta(wanted, _multimesh(mesh, patch.get_meta(&"plants")))
	if patch.multimesh != patch.get_meta(wanted):
		patch.multimesh = patch.get_meta(wanted)
	# Kept for a while, in case somebody walks back and forth.
	if away > PLAIN_FROM + SQUARE and patch.has_meta(&"fine"):
		patch.remove_meta(&"fine")
	if (away < SPARSE_FROM - SQUARE or away > SPARSE_FROM + SQUARE) and patch.has_meta(&"sparse" if away < SPARSE_FROM else &"plain"):
		patch.remove_meta(&"sparse" if away < SPARSE_FROM else &"plain")


func _multimesh(mesh: Mesh, plants: PackedFloat32Array) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = plants.size() / 20
	multimesh.buffer = plants
	return multimesh


func _finish(job: Job) -> void:
	if job.task >= 0:
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.erase(job.square)
	var patches: Array = []
	for kind in job.plants:
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = _multimesh(_sparse[kind], job.plants[kind]) # New squares begin at the edge, far away.
		patch.set_meta(&"sparse", patch.multimesh)
		patch.set_meta(&"plants", job.plants[kind])
		patch.material_override = _flower_look if kind == FLOWERS else _look
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.custom_aabb = job.box.grow(1.5)
		patch.layers = WaterMirror.UNREFLECTED
		patch.set_meta(&"kind", kind)
		add_child(patch)
		patches.append(patch)
	_squares[job.square] = patches


## Runs on another thread, so it only reads the land and writes to its own job.
func _grow(job: Job) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector3i(job.square.x, job.square.y, _map.map_seed))
	var plants: Dictionary[int, Array] = {}
	var corner := Vector2(job.square) * SQUARE
	var clumps := GrassClumps.new(_map, corner, SQUARE) if _map.calm_meadow else null
	var tries := 0
	while tries < DENSITY * _map.lushness * SQUARE * SQUARE:
		# Grass grows in clumps that share their kind, height and shade, with loose tufts between.
		var middle := corner + Vector2(random.randf(), random.randf()) * SQUARE
		var kind := _grass_kind(middle, random)
		var height := random.randf_range(0.8, 1.2)
		var bright := random.randf_range(0.88, 1.12)
		var tufts := 1 if random.randf() < 0.45 else (random.randi_range(2, 3) if _map.calm_meadow else random.randi_range(4, 9))
		for tuft in tufts:
			tries += 1
			var away := Vector2.from_angle(random.randf() * TAU) * random.randf() * (0.12 * tufts)
			var spot := middle + away
			if not _terrain.grass_area.has_point(spot) or not _terrain.fits(spot, 0.99, 0.8, 2.6) or _terrain.is_bare(spot):
				continue
			var slope := _terrain.slope(spot)
			var bare := _terrain.bareness(spot)
			if slope.y < _terrain.turf_to - 0.07 or random.randf() < bare:
				continue
			var bloom := random.randf() < 0.05 and _terrain.detail_noise(spot.x * 2.0 + 50.0, spot.y * 2.0) > 0.22
			# The middle of a clump stands tallest and the rest lean away from it.
			var size := height * random.randf_range(0.85, 1.1) * (1.0 - 0.25 * away.length()) * (1.0 - 0.5 * bare)
			var facing := (-away.angle() if tufts > 1 else random.randf() * TAU) + random.randf_range(-0.7, 0.7)
			var turn := Basis(Vector3.UP, facing).scaled(Vector3.ONE * size)
			var place := _terrain.ground(spot) + Vector3.DOWN * 0.03
			var color := _terrain.color_at(spot.x, spot.y, 0.0, slope.y, _map.colors)
			if bloom:
				color = _map.colors.flower_colors[random.randi() % _map.colors.flower_colors.size()]
			color = color.srgb_to_linear()
			if clumps != null and not bloom:
				clumps.find(spot)
				turn = Basis(Vector3.UP, -clumps.lean.angle() + random.randf_range(-0.6, 0.6)).scaled(
						Vector3.ONE * minf(clumps.tall * random.randf_range(0.85, 1.1) * (1.0 - 0.5 * bare), 1.6))
				slope += Vector3(clumps.tilt.x, 0.0, clumps.tilt.y)
				bright = clumps.shade
				color *= Color(clumps.root, clumps.root, clumps.root)
			job.box = AABB(place, Vector3.ZERO) if plants.is_empty() else job.box.expand(place)
			# A MultiMesh wants 20 numbers: three rows of the transform, the color and the custom data.
			plants.get_or_add(FLOWERS if bloom else int(kind), []).append(PackedFloat32Array([
				turn.x.x, turn.y.x, turn.z.x, place.x, turn.x.y, turn.y.y, turn.z.y, place.y, turn.x.z, turn.y.z, turn.z.z, place.z,
				color.r, color.g, color.b, 0.0,
				slope.x, slope.z, bright * random.randf_range(0.95, 1.05), 1.0 if bloom else float(GRASS_SHAPES[kind].sway)]))
	if _map.calm_meadow:
		_lay_mats(job, corner, random, plants, clumps)
	if _terrain.ledges != null:
		_hang_turf(job, random, plants)
	for kind in plants:
		# In random order, with each tuft knowing its place in line. The last in line shrink away first.
		var line: Array = plants[kind]
		var numbers := PackedFloat32Array()
		for index in line.size():
			var other := random.randi_range(index, line.size() - 1)
			var tuft: PackedFloat32Array = line[other]
			line[other] = line[index]
			tuft[15] = float(index) / line.size() * (0.3 if kind == FLOWERS else 1.0)
			numbers.append_array(tuft)
		job.plants[kind] = numbers


## Short grass side by side, lying along the slope, so hardly any ground shows.
func _lay_mats(job: Job, corner: Vector2, random: RandomNumberGenerator, plants: Dictionary[int, Array], clumps: GrassClumps) -> void:
	var rows := ceili(SQUARE / MAT_WIDTH)
	for index in rows * rows:
		var spot := corner + (Vector2(index % rows, index / rows) + Vector2(random.randf(), random.randf())) * SQUARE / rows
		if not _terrain.grass_area.has_point(spot) or not _terrain.fits(spot, 0.99, 0.8, 2.6) or _terrain.is_bare(spot):
			continue
		var slope := _terrain.slope(spot)
		var bare := _terrain.bareness(spot)
		if slope.y < _terrain.turf_to - 0.07 or random.randf() < bare:
			continue
		clumps.find(spot)
		var turn := Basis(Vector3.UP, -clumps.lean.angle() + random.randf_range(-0.5, 0.5)).scaled(
				Vector3(1.0, minf(clumps.tall * random.randf_range(0.88, 1.15), 1.7) * (1.0 - 0.5 * bare), 1.0))
		turn.x.y = -(slope.x * turn.x.x + slope.z * turn.x.z) / slope.y
		turn.z.y = -(slope.x * turn.z.x + slope.z * turn.z.z) / slope.y
		var place := _terrain.ground(spot) + Vector3.DOWN * 0.02
		var color := _terrain.color_at(spot.x, spot.y, 0.0, slope.y, _map.colors).srgb_to_linear() * Color(clumps.root, clumps.root, clumps.root)
		job.box = AABB(place, Vector3.ZERO) if plants.is_empty() else job.box.expand(place)
		plants.get_or_add(int(Grass.MAT), []).append(PackedFloat32Array([
			turn.x.x, turn.y.x, turn.z.x, place.x, turn.x.y, turn.y.y, turn.z.y, place.y, turn.x.z, turn.y.z, turn.z.z, place.z,
			color.r, color.g, color.b, 0.0,
			slope.x + clumps.tilt.x, slope.z + clumps.tilt.y, clumps.shade * random.randf_range(0.95, 1.05), float(GRASS_SHAPES[Grass.MAT].sway)]))


## Grass that leans out over the edge of a ledge, exactly where its turf ends.
func _hang_turf(job: Job, random: RandomNumberGenerator, plants: Dictionary[int, Array]) -> void:
	var edges: PackedVector3Array = _terrain.ledges.turf_edges.get(job.square, PackedVector3Array())
	var kind := Grass.CARPET if _map.calm_meadow else Grass.FULL
	for tuft in edges.size() * 2: # Four at each place.
		var index := tuft / 4 * 2
		var place := edges[index] - edges[index + 1] * random.randf_range(0.0, 0.16) + edges[index + 1].cross(Vector3.UP) * random.randf_range(-0.15, 0.15)
		var spot := Vector2(place.x, place.z)
		if random.randf() > _map.lushness * 1.3 or _terrain.is_bare(spot):
			continue
		var out := edges[index + 1].rotated(Vector3.UP, random.randf_range(-0.5, 0.5))
		var down := random.randf_range(0.1, 1.15)
		var size := random.randf_range(0.6, 1.1)
		var turn := Basis((out * cos(down) + Vector3.DOWN * sin(down)) * size, (Vector3.UP * cos(down) + out * sin(down)) * size, out.cross(Vector3.UP) * size)
		var color := _terrain.color_at(spot.x, spot.y, 0.0, 1.0, _map.colors).srgb_to_linear()
		job.box = AABB(place, Vector3.ZERO) if plants.is_empty() else job.box.expand(place)
		plants.get_or_add(int(kind), []).append(PackedFloat32Array([
			turn.x.x, turn.y.x, turn.z.x, place.x, turn.x.y, turn.y.y, turn.z.y, place.y, turn.x.z, turn.y.z, turn.z.z, place.z,
			color.r, color.g, color.b, 0.0,
			out.x * 0.3, out.z * 0.3, random.randf_range(0.9, 1.1), float(GRASS_SHAPES[kind].sway)]))


## Which grass grows here. Kinds change over tens of metres, with ragged borders.
func _grass_kind(spot: Vector2, random: RandomNumberGenerator) -> Grass:
	if _map.calm_meadow:
		return Grass.CARPET
	if _map.grass_type == Meadow.LAWN:
		return Grass.SHORT
	var ragged := random.randf_range(-0.12, 0.12)
	var tall := _terrain.detail_noise(spot.x * 0.9 + 20.0, spot.y * 0.9 + 140.0) + ragged
	var dry := _terrain.detail_noise(spot.x * 1.2, spot.y * 1.2 + 300.0) + ragged # The same noise that yellows the ground.
	if dry > (-0.2 if _map.grass_type == Meadow.DRY else 0.2):
		return Grass.WIRY
	if tall > (0.02 if _map.grass_type == Meadow.WILD else 0.2):
		return Grass.TALL
	if tall < (-0.3 if _map.grass_type == Meadow.WILD else -0.08):
		return Grass.SHORT
	return Grass.FULL


## Tapering blades that fan out toward +X and droop. From afar each blade is a single triangle. With `skip` 2, only every second blade is there, twice as wide.
func _tuft_mesh(shape: Dictionary, detailed: bool, skip: int = 1) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 7 # The near and far versions must have the same blades.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := PackedFloat32Array([0.0, 0.4, 0.75, 1.0] if detailed else [0.0, 1.0])
	for blade: int in shape.blades + shape.stems:
		var is_stem: bool = blade >= shape.blades
		var way := Vector3.RIGHT.rotated(Vector3.UP, random.randf_range(-2.2, 2.2))
		var side := way.rotated(Vector3.UP, PI * 0.5 + random.randf_range(-0.7, 0.7))
		var root := way * random.randf_range(0.0, 0.13) + side * random.randf_range(-0.08, 0.08)
		var tall := random.randf_range(shape.low, shape.high) * (1.25 if is_stem else 1.0)
		var reach := tall * random.randf_range(0.4, 1.0) * (float(shape.droop) * (0.5 if is_stem else 1.0))
		var half: float = shape.half * (0.4 if is_stem else 1.0) * (1.0 if detailed else 1.3) * skip
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		if blade % skip > 0 and not is_stem:
			continue
		for step in steps:
			var along := root + way * reach * step * step + Vector3.UP * tall * (step - 0.35 * float(shape.droop) * step * step)
			var width := half * (1.0 - pow(step, 1.8))
			left.append(along - side * width)
			right.append(along + side * width)
		for part in steps.size() - 1:
			var corners: Array = [[left[part], steps[part]], [right[part], steps[part]], [right[part + 1], steps[part + 1]]]
			if part < steps.size() - 2:
				corners += [[left[part], steps[part]], [right[part + 1], steps[part + 1]], [left[part + 1], steps[part + 1]]]
			for corner: Array in corners:
				tool.set_uv(Vector2(fmod(blade * 0.618, 1.0) * 0.8, corner[1])) # Only a calm meadow gives each blade its own tone.
				tool.add_vertex(corner[0])
		if is_stem:
			# A slim seed head, crossed so it shows from every side.
			var tip := left[left.size() - 1]
			for across: Vector3 in [side, way]:
				for corner: Vector3 in [tip + Vector3.DOWN * 0.13, tip + across * 0.018, tip + Vector3.UP * 0.06, tip + Vector3.DOWN * 0.13, tip + Vector3.UP * 0.06, tip - across * 0.018]:
					tool.set_uv(Vector2(1.0, 1.0))
					tool.add_vertex(corner)
	tool.generate_normals()
	tool.index() # Shared corners are worked out once instead of up to four times.
	return tool.commit()


## Many short blades spread evenly over a mat, combed toward +X.
func _mat_mesh(detailed: bool, skip: int = 1) -> ArrayMesh:
	var shape: Dictionary = GRASS_SHAPES[Grass.MAT]
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade: int in shape.blades:
		var root := Vector3.RIGHT.rotated(Vector3.UP, blade * 2.39996) * sqrt((blade + 0.5) / shape.blades) * MAT_WIDTH * 0.78
		var way := Vector3.RIGHT.rotated(Vector3.UP, random.randf_range(-1.1, 1.1))
		var side := way.rotated(Vector3.UP, PI * 0.5 + random.randf_range(-0.8, 0.8)) * float(shape.half) * random.randf_range(0.8, 1.3) * skip
		var tall := random.randf_range(shape.low, shape.high)
		var tip := root + way * tall * random.randf_range(0.3, 1.0) * float(shape.droop) * 1.4 + Vector3.UP * tall
		if blade % skip > 0:
			continue
		var middle := root.lerp(tip, 0.5) + Vector3.UP * tall * 0.13
		var points: Array = [[root - side, 0.0], [root + side, 0.0], [tip, 1.0]]
		if detailed:
			points = [[root - side, 0.0], [root + side, 0.0], [middle + side * 0.8, 0.55], [root - side, 0.0], [middle + side * 0.8, 0.55],
					[middle - side * 0.8, 0.55], [middle - side * 0.8, 0.55], [middle + side * 0.8, 0.55], [tip, 1.0]]
		for point: Array in points:
			tool.set_uv(Vector2(fmod(blade * 0.618, 1.0) * 0.8, point[1]))
			tool.add_vertex(point[0])
	tool.generate_normals()
	tool.index() # Shared corners are worked out once instead of up to four times.
	return tool.commit()


## Three small blossoms that stand among the grass.
func _flower_mesh() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blossom in 3:
		var outward := Vector3.RIGHT.rotated(Vector3.UP, blossom * TAU / 3.0 + random.randf())
		var tip := outward * random.randf_range(0.08, 0.4) + Vector3.UP * random.randf_range(0.28, 0.5)
		for petal in 5:
			var spin := petal * TAU / 5.0
			var reach := Vector3(cos(spin), 0.35, sin(spin)) * 0.075
			var width := Vector3(-sin(spin), 0.0, cos(spin)) * 0.035
			for point: Vector3 in [tip, tip + reach + width, tip + reach - width]:
				tool.set_uv(Vector2(0.5, 1.0))
				tool.add_vertex(point)
	tool.generate_normals()
	tool.index() # Shared corners are worked out once instead of up to four times.
	return tool.commit()
