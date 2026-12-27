class_name ValleyTerrain
extends RefCounted
## The shape of the land. Everything asks this for heights, so what you see, what you
## stand on and (later) the combat grid all agree.

## Detailed ground, in metres. Beyond it the land continues in a coarse far mesh.
const SIZE_X: int = 160
const SIZE_Z: int = 176
const FAR_RADIUS: float = 4200.0
const LOWLAND: float = -70.0
const LAKE_LEVEL: float = -73.0
## Size of the deep part of the pool under the waterfall, in metres.
const POOL_RADIUS: float = 4.5

var wall_height: float = 26.0
var floor_bumps: float = 1.6
var fall_foot: float # Where the southern waterfall meets the ground, as z.
var pool: Vector2 # Middle of the pool below it.

var _noise := FastNoiseLite.new()
var _broad := FastNoiseLite.new()
var _peaks := FastNoiseLite.new()


func _init(map_seed: int) -> void:
	_noise.seed = map_seed
	_noise.frequency = 0.03
	_noise.fractal_octaves = 3
	_broad.seed = map_seed + 1
	_broad.frequency = 0.0011
	_broad.fractal_octaves = 5
	_peaks.seed = map_seed + 2
	_peaks.frequency = 0.0008
	_peaks.fractal_octaves = 4
	_peaks.fractal_gain = 0.4
	fall_foot = 30.0
	while edge_distance(stream_center(fall_foot), fall_foot) < 0.965:
		fall_foot += 0.25
	pool = Vector2(stream_center(fall_foot - 4.5), fall_foot - 4.5)


func detail_noise(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z)


## 0 at the middle of the meadow, about 1 where the valley walls begin.
func edge_distance(x: float, z: float) -> float:
	var width := 44.0 + maxf(-z, 0.0) * 0.16
	var shape := Vector2(x / width, maxf(z, 0.0) / 62.0).length()
	return shape + _noise.get_noise_2d(x + 500.0, z) * 0.12


## The northern cliff: land falls away where z is smaller than this.
func cliff_line(x: float) -> float:
	var far := smoothstep(80.0, 700.0, absf(x))
	return -58.0 + _noise.get_noise_2d(x * 1.5, 777.0) * 9.0 + _broad.get_noise_2d(x, 333.0) * 500.0 * far


func stream_center(z: float) -> float:
	return -21.0 + sin(z * 0.055) * 6.0 + sin(z * 0.021 + 1.0) * 4.0


func stream_level(z: float) -> float:
	return -0.7 + z * 0.008


## The whole river below the waterfall lies in one gently sloping plane, which reflections need.
func river_plane() -> Plane:
	var slope := stream_level(1.0) - stream_level(0.0)
	return Plane(Vector3(0.0, 1.0, -slope).normalized(), Vector3(0.0, stream_level(0.0), 0.0))


## Metres from the middle of the stream. The pool counts as a very wide piece of stream.
func from_stream(x: float, z: float) -> float:
	return minf(absf(x - stream_center(z)), maxf(Vector2(x, z).distance_to(pool) - POOL_RADIUS, 0.0))


## 0 on the meadow and 1 on top of the valley walls. Some stretches are steeper than others.
func wall_at(x: float, z: float) -> float:
	var top := 1.09 + _noise.get_noise_2d(x * 0.6 + 200.0, z * 0.6 + 1500.0) * 0.14
	var wall := smoothstep(0.885, top, edge_distance(x, z))
	if z > 0.0 and wall > 0.0:
		# The waterfall has worn a steep notch into the wall.
		wall = lerpf(wall, smoothstep(fall_foot, fall_foot + 2.6, z), 1.0 - smoothstep(2.5, 11.0, from_stream(x, z)))
	return wall


func height_at(x: float, z: float) -> float:
	var ground := _noise.get_noise_2d(x, z) * floor_bumps * 2.0
	var bed := 0.0
	if absf(x) < 90.0 and absf(z) < 110.0:
		var away := from_stream(x, z)
		bed = 1.0 - smoothstep(2.5, 11.0, away)
		var channel := stream_level(z) + 0.35 - 0.8 * (1.0 - smoothstep(1.3, 2.9, away))
		ground = lerpf(ground, channel, bed)

	var from_middle := Vector2(x, z).length()
	var broad := _broad.get_noise_2d(x, z)
	var wall := wall_at(x, z)
	ground += wall * wall_height * (1.0 + 0.55 * _noise.get_noise_2d(x, z + 900.0)) * (1.0 - 0.3 * bed)
	ground += smoothstep(90.0, 600.0, from_middle) * (35.0 + broad * 90.0)

	var line := cliff_line(x)
	var drop := 1.0 - smoothstep(line - 9.0, line + 0.5, z)
	if drop > 0.0:
		var lowland := LOWLAND + broad * 26.0 + _noise.get_noise_2d(x * 0.25, z * 0.25) * 6.0
		ground = lerpf(ground, lowland, drop)

	var mountains := smoothstep(800.0, 2300.0, from_middle)
	if mountains > 0.0:
		var ridge := 1.0 - absf(_peaks.get_noise_2d(x, z)) * 1.7
		ground += mountains * maxf(ridge, 0.0) ** 1.7 * (480.0 + _peaks.get_noise_2d(x * 0.6 + 5000.0, z * 0.6) * 520.0)
	return ground


func can_stand(x: float, z: float) -> bool:
	return edge_distance(x, z) < 0.9 and z > cliff_line(x) + 2.5


func color_at(x: float, z: float, height: float, upness: float, map: ValleyMap) -> Color:
	var from_middle := Vector2(x, z).length()
	var dry := smoothstep(-0.12, 0.35, _noise.get_noise_2d(x * 1.2, z * 1.2 + 300.0))
	if from_middle > 150.0:
		dry = smoothstep(-0.25, 0.3, _broad.get_noise_2d(x * 4.0, z * 4.0))
	var color := map.grass_color.lerp(map.dry_grass_color, dry)
	var cliff := map.cliff_color
	if from_middle < 110.0:
		# Pebbles and damp earth along the water.
		var shore := 1.0 - smoothstep(2.4, 3.9, from_stream(x, z) + _noise.get_noise_2d(x * 9.0, z * 9.0) * 1.6)
		color = color.lerp(map.shore_color, shore * 0.85)
	if from_middle > 700.0:
		var far := smoothstep(700.0, 1600.0, from_middle)
		color = color.lerp(map.far_mountain_color, far * 0.8)
		cliff = cliff.lerp(map.far_mountain_color, far)
		cliff = cliff.lerp(map.snow_color, smoothstep(170.0, 300.0, height + dry * 60.0))
		color = color.lerp(map.snow_color, smoothstep(170.0, 260.0, height + dry * 60.0))
	color = color.lerp(cliff, 1.0 - smoothstep(0.62, 0.82, upness))
	return color


## Heights of the detailed ground, row by row, one metre apart.
func sample_heights() -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	for row in SIZE_Z + 1:
		for column in SIZE_X + 1:
			heights.append(height_at(column - SIZE_X * 0.5, row - SIZE_Z * 0.5))
	return heights


func build_near_mesh(heights: PackedFloat32Array, map: ValleyMap) -> ArrayMesh:
	var columns := SIZE_X + 1
	var rows := SIZE_Z + 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for row in rows:
		for column in columns:
			var index := row * columns + column
			var left := heights[index - 1 if column > 0 else index]
			var right := heights[index + 1 if column < SIZE_X else index]
			var back := heights[index - columns if row > 0 else index]
			var front := heights[index + columns if row < SIZE_Z else index]
			var normal := Vector3(left - right, 2.0, back - front).normalized()
			var x := column - SIZE_X * 0.5
			var z := row - SIZE_Z * 0.5
			points.append(Vector3(x, heights[index], z))
			normals.append(normal)
			colors.append(color_at(x, z, heights[index], normal.y, map).srgb_to_linear())
			if row < SIZE_Z and column < SIZE_X:
				indices.append_array([index, index + 1, index + columns])
				indices.append_array([index + 1, index + columns + 1, index + columns])
	return _mesh(points, normals, colors, indices)


## Rings that spread out toward the mountains, so far land costs little to draw.
func build_far_mesh(map: ValleyMap) -> ArrayMesh:
	var spokes := 384
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var radius := 62.0
	var ring := 0
	while radius < FAR_RADIUS:
		var reach := maxf(radius * 0.012, 1.0)
		for spoke in spokes:
			var angle := spoke * TAU / spokes
			var x := cos(angle) * radius
			var z := sin(angle) * radius
			var height := height_at(x, z)
			var normal := Vector3(
				height - height_at(x + reach, z), reach, height - height_at(x, z + reach)).normalized()
			colors.append(color_at(x, z, height, normal.y, map).srgb_to_linear())
			if absf(x) < SIZE_X * 0.5 - 0.5 and absf(z) < SIZE_Z * 0.5 - 0.5:
				height -= 6.0 # Tuck under the detailed ground.
			points.append(Vector3(x, height, z))
			normals.append(normal)
			if ring > 0:
				var next := (spoke + 1) % spokes
				var a := (ring - 1) * spokes + spoke
				var b := (ring - 1) * spokes + next
				var c := ring * spokes + spoke
				var d := ring * spokes + next
				indices.append_array([a, c, b, b, c, d])
		ring += 1
		radius *= 1.045
	return _mesh(points, normals, colors, indices)


func _mesh(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
