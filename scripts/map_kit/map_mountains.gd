class_name MapMountains
extends Node3D
## Mountains in the graphic style: ranges of peaks with a few broad faces each, sunlit on one side and shaded on the
## other, and every range paler than the one in front. A few hero peaks stand out above the rest.
## Their shapes are grown by erosion in tools/mountain_kit/make_mountains.py, so ridges branch and valleys meet as in nature.
## Turned on by `graphic_mountains` in GameMap. They are only for looks and stand far beyond the map.

const SHAPES: String = "res://art/mountains/mountains.json"
const ORDINARY: Array[String] = ["range_1", "range_2", "range_3", "range_4", "range_5"]
const LOOK: Shader = preload("res://shaders/mountain.gdshader")
## Each range: metres away, height and width of its peaks, how many, and how deep it lies in the haze.
const RANGES: Array[Array] = [
	[1750.0, 270.0, 560.0, 15, 0.0],
	[2700.0, 600.0, 950.0, 17, 0.42],
	[4000.0, 1050.0, 1500.0, 17, 0.8],
]
## Hero peaks: degrees from the way people look at the start, metres away, height, half its width, depth in the haze and which shape.
const HEROES: Array[Array] = [
	[-27.0, 2350.0, 930.0, 1500.0, 0.2, "horn"],
	[34.0, 3300.0, 1330.0, 2200.0, 0.55, "twins"],
	[118.0, 2500.0, 950.0, 1650.0, 0.25, "broken_crest"],
	[-128.0, 2900.0, 1150.0, 1900.0, 0.4, "throne"],
]
const FOOT: float = -130.0

var _random := RandomNumberGenerator.new()
var _look: ShaderMaterial
var _aspect: float = 1.0


func build(map: GameMap) -> void:
	add_to_group(&"vistas")
	_random.seed = map.map_seed + 44
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHAPES))
	_aspect = file.aspect
	var shapes: Dictionary = file.shapes
	_look = PaintKit.material(LOOK, {&"rock_color": map.colors.far_mountain_color.lerp(map.colors.cliff_color, 0.45),
		&"snow_color": map.colors.snow_color, &"slope_color": map.colors.pine_color.lerp(map.colors.grass_color, 0.35)})
	for range: Array in RANGES:
		var tool := _start()
		var count: int = range[3]
		var before := ""
		for index in count:
			var name_now := ORDINARY[_random.randi() % ORDINARY.size()]
			if name_now == before: # Never the same mountain twice in a row.
				name_now = ORDINARY[(ORDINARY.find(before) + 1) % ORDINARY.size()]
			before = name_now
			var angle := (index + _random.randf_range(-0.3, 0.3)) * TAU / count + float(range[4]) * 2.0
			var size := _random.randf_range(0.62, 1.15) * map.far_peaks
			_peak(tool, shapes[name_now], _spot(angle, float(range[0]) * _random.randf_range(0.93, 1.07)), float(range[1]) * size, float(range[2]) * _random.randf_range(1.0, 1.4), range[4], _random.randf_range(-0.6, 0.6) + (PI if _random.randf() < 0.5 else 0.0))
		_finish(tool)
	var ahead := -PI * 0.5 - (map.get_node(^"SpawnPoint") as Node3D).rotation.y
	var heroes := _start()
	for hero: Array in HEROES:
		var spot := _spot(ahead + deg_to_rad(hero[0]), hero[1])
		var tall := float(hero[2]) * map.far_peaks
		_peak(heroes, shapes[hero[5]], spot, tall, hero[3], hero[4], 0.0)
		# Shoulders, so it does not stand there like a cone.
		var side := Vector3(spot.z, 0.0, -spot.x).normalized()
		_peak(heroes, shapes["range_1"], spot + side * float(hero[3]) * 0.95, tall * _random.randf_range(0.4, 0.5), float(hero[3]) * 0.75, hero[4], 0.4)
		_peak(heroes, shapes["range_4"], spot - side * float(hero[3]) * 1.0, tall * _random.randf_range(0.32, 0.42), float(hero[3]) * 0.8, hero[4], -0.4)
	_finish(heroes)


## The air between here and there: its color, and how thick it is, from 0 to 1.
func set_air(color: Color, thick: float) -> void:
	_look.set_shader_parameter(&"air_color", color)
	_look.set_shader_parameter(&"air", thick)


func set_night(_night: float) -> void:
	pass


func _spot(angle: float, away: float) -> Vector3:
	return Vector3(cos(angle) * away, FOOT, sin(angle) * away)


func _start() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


func _finish(tool: SurfaceTool) -> void:
	var drawn := PaintKit.add_mesh(self, tool.commit(), _look)
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.layers = WaterMirror.UNREFLECTED


## One mountain. `wide` is half its width. `turn` is how far it turns away from facing the map.
func _peak(tool: SurfaceTool, shape: Dictionary, foot: Vector3, tall: float, wide: float, depth: float, turn: float) -> void:
	var places: Array = shape.places
	var normals: Array = shape.normals
	var corners: Array = shape.corners
	var size := Vector3(wide, tall, wide)
	# Its front, +Z, looks toward the middle of the map.
	var basis := Basis(Vector3.UP, atan2(-foot.x, -foot.z) + turn)
	var steep := Vector3(1.0 / wide, _aspect / tall, 1.0 / wide)
	for corner in corners.size():
		if corner % 3 == 0:
			_luck = _random.randf()
		var at := int(corners[corner]) * 3
		var place := Vector3(places[at], places[at + 1], places[at + 2])
		tool.set_normal((basis * (Vector3(normals[corner * 3], normals[corner * 3 + 1], normals[corner * 3 + 2]) * steep)).normalized())
		tool.set_color(Color(clampf(place.y, 0.0, 1.0), tall / 1500.0, 0.5 + (_luck - 0.5) * 0.12, depth))
		tool.add_vertex(foot + basis * (place * size))


var _luck: float = 0.0
