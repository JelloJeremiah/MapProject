class_name MapMountains
extends Node3D
## Mountains in the graphic style: ranges of peaks with a few broad faces each, sunlit on one side and shaded on the
## other, and every range paler than the one in front. A few hero peaks stand out above the rest.
## Turned on by `graphic_mountains` in GameMap. They are only for looks and stand far beyond the map.

const LOOK: Shader = preload("res://shaders/mountain.gdshader")
## Each range: metres away, height and width of its peaks, how many, and how deep it lies in the haze.
const RANGES: Array[Array] = [
	[1750.0, 270.0, 560.0, 15, 0.0],
	[2700.0, 600.0, 950.0, 17, 0.42],
	[4000.0, 1050.0, 1500.0, 17, 0.8],
]
## Hero peaks: degrees from the way people look at the start, metres away, height, width and depth in the haze.
const HEROES: Array[Array] = [
	[-27.0, 2350.0, 930.0, 1250.0, 0.2],
	[34.0, 3300.0, 1330.0, 1750.0, 0.55],
	[118.0, 2500.0, 950.0, 1300.0, 0.25],
	[-128.0, 2900.0, 1150.0, 1500.0, 0.4],
]
const FOOT: float = -130.0

var _random := RandomNumberGenerator.new()
var _look: ShaderMaterial


func build(map: GameMap) -> void:
	add_to_group(&"vistas")
	_random.seed = map.map_seed + 44
	_look = PaintKit.material(LOOK, {&"rock_color": map.colors.far_mountain_color.lerp(map.colors.cliff_color, 0.45),
		&"snow_color": map.colors.snow_color, &"slope_color": map.colors.pine_color.lerp(map.colors.grass_color, 0.35)})
	for range: Array in RANGES:
		var tool := _start()
		var count: int = range[3]
		for index in count:
			var angle := (index + _random.randf_range(-0.3, 0.3)) * TAU / count + float(range[4]) * 2.0
			var size := _random.randf_range(0.62, 1.15) * map.far_peaks
			_peak(tool, _spot(angle, float(range[0]) * _random.randf_range(0.93, 1.07)), float(range[1]) * size, float(range[2]) * _random.randf_range(0.85, 1.2), range[4])
		_finish(tool)
	var ahead := -PI * 0.5 - (map.get_node(^"SpawnPoint") as Node3D).rotation.y
	var heroes := _start()
	for hero: Array in HEROES:
		var spot := _spot(ahead + deg_to_rad(hero[0]), hero[1])
		var tall := float(hero[2]) * map.far_peaks
		_peak(heroes, spot, tall, hero[3], hero[4])
		# Shoulders, so it does not stand there like a cone.
		var side := Vector3(spot.z, 0.0, -spot.x).normalized()
		_peak(heroes, spot + side * float(hero[3]) * 0.52, tall * _random.randf_range(0.5, 0.62), float(hero[3]) * 0.75, hero[4])
		_peak(heroes, spot - side * float(hero[3]) * 0.6, tall * _random.randf_range(0.36, 0.5), float(hero[3]) * 0.8, hero[4])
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
	tool.generate_normals()
	var drawn := PaintKit.add_mesh(self, tool.commit(), _look)
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.layers = WaterMirror.UNREFLECTED


## One mountain, built like real ones: a jagged crest with the summit somewhere along it, and spurs that run down from it on
## both sides with gullies between them. Every side of a spur is one broad face, so it is clearly in the light or in the shade.
func _peak(tool: SurfaceTool, foot: Vector3, tall: float, wide: float, depth: float) -> void:
	var knots := 13
	var steps := 5
	var seen := Vector3(-foot.x, 0.0, -foot.z).normalized() # Toward the map.
	var along := seen.rotated(Vector3.UP, PI * 0.5 + _random.randf_range(-0.55, 0.55))
	var summit := _random.randi_range(2, 4) * 2 # A knot with a spur, not always in the middle.
	var wander := _random.randf_range(0.6, 1.4) * wide * 0.1
	var phase := _random.randf() * TAU
	var crest := PackedVector3Array()
	for knot in knots:
		var at := knot / float(knots - 1) * 2.0 - 1.0
		var away := absf(knot - summit) / float(summit if knot < summit else knots - 1 - summit)
		var height := pow(1.0 - away, 1.35)
		if away > 0.0 and away < 1.0:
			# Knobs and saddles, larger lower down.
			var rough := lerpf(0.1, 0.3, away)
			height *= (1.0 + rough if knot % 2 == 0 else 1.0 - rough) * _random.randf_range(0.85, 1.15)
		crest.append(foot + along * at * wide + seen * sin(at * 4.0 + phase) * wander + Vector3.UP * minf(height, 1.0 - away * 0.9) * tall)
	for side: float in [1.0, -1.0]:
		var lines: Array[PackedVector3Array] = []
		for knot in knots:
			var spur := knot % 2 == 0
			var top := crest[knot]
			var height := top.y - foot.y
			var reach := (height * _random.randf_range(0.95, 1.3) + wide * 0.12) * (1.0 if spur else 0.86)
			# Spurs fan out from the middle, so a mountain always grows wider toward its foot.
			var way := (seen * side + along * (knot / float(knots - 1) * 2.0 - 1.0) * 0.9).normalized().rotated(Vector3.UP, _random.randf_range(-0.16, 0.16))
			var line := PackedVector3Array()
			for step in steps + 1:
				var share := step / float(steps)
				var fall := pow(1.0 - share, 1.25 if spur else 1.9)
				if step > 0 and step < steps:
					fall *= _random.randf_range(0.9, 1.1)
				var drift := along * sin(share * 3.0 + knot * 1.7) * wide * 0.035
				line.append(Vector3(top.x, foot.y + height * fall, top.z) + way * reach * share + drift)
			lines.append(line)
		for knot in knots - 1:
			tool.set_smooth_group(_faces)
			_faces += 1
			var luck := _random.randf()
			var one := lines[knot]
			var other := lines[knot + 1]
			for step in steps:
				for corner: Vector3 in [one[step], one[step + 1], other[step + 1], one[step], other[step + 1], other[step]]:
					tool.set_color(Color(clampf((corner.y - foot.y) / tall, 0.0, 1.0), tall / 1500.0, luck, depth))
					tool.add_vertex(corner)


var _faces: int = 1
