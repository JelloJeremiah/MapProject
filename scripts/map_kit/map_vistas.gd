class_name MapVistas
extends Node3D
## Grand scenery far beyond the map: woods, towns, castles and a last ring of peaks.
## Everything is a flat painted cut-out that faces the map, like scenery on a stage. Nobody can walk
## near enough to notice, and a whole forest costs less than a few real trees.

const VISTA: Shader = preload("res://shaders/vista.gdshader")
const CITY: Shader = preload("res://shaders/city.gdshader")
## A real city stands this far off. Nearer, one sees that it is a model; it is distance and air that make it large.
const CITY_FROM: float = 1700.0
const CITY_TO: float = 2500.0
const CITY_SIZE: float = 1.5
const CITY_CLEAR: float = 520.0 ## No forest within this many metres of it.
## Woods grow this far from the middle of the map, in metres.
const WOODS_FROM: float = 420.0
const WOODS_TO: float = 2600.0
const WOODS_COUNT: int = 1500
## A cut-out of woods is this wide before it is scaled.
const WOODS_WIDTH: float = 70.0
const PEAKS_AT: float = 4600.0

var _map: GameMap
var _terrain: MapLand
var _look: ShaderMaterial
var _city_look: ShaderMaterial
var _smog: float = 0.5
var _random := RandomNumberGenerator.new()


func build(map: GameMap) -> void:
	_map = map
	_terrain = map.terrain
	if _terrain.far_radius <= 0.0:
		return # Underground, or a map with its own horizon.
	add_to_group(&"vistas")
	_random.seed = map.map_seed + 40
	_look = PaintKit.material(VISTA, {&"rim_amount": 0.0, &"translucency": 0.15})
	if _terrain.far_land != null:
		var view := FarLandView.new()
		view.name = "FarLand"
		add_child(view)
		view.build(map, _settle())
		view.shade(_look)
		return
	_grow_woods()
	_settle()
	if map.far_peaks > 0.0:
		_raise_peaks()


## Lights the windows, from 0 by day to 1 at night.
func set_night(night: float) -> void:
	_look.set_shader_parameter(&"night", night)
	if _city_look != null:
		_city_look.set_shader_parameter(&"night", clampf(night, 0.0, 1.0))


## The color and thickness of the air. Only a grown landscape needs to be told.
func set_air(color: Color, _thick: float) -> void:
	if _city_look != null:
		_city_look.set_shader_parameter(&"air_color", color)


# --- Woods ---

func _grow_woods() -> void:
	var shapes: Array[ArrayMesh] = [_woods_mesh(true), _woods_mesh(true), _woods_mesh(true), _woods_mesh(false), _woods_mesh(false)]
	var groves: Dictionary[Vector2i, Array] = {} # Shape and slice of the horizon, so what is behind you is skipped.
	for index in roundi(WOODS_COUNT * _map.far_woods):
		var angle := _random.randf() * TAU
		var away := lerpf(WOODS_FROM, WOODS_TO, pow(_random.randf(), 1.5))
		var spot := Vector2.from_angle(angle) * away
		# Woods come in masses with open land between.
		if _terrain.detail_noise(spot.x * 0.09 + 30.0, spot.y * 0.09) < -0.08:
			continue
		var size := _random.randf_range(0.8, 1.3) * lerpf(1.0, 1.7, away / WOODS_TO)
		var along := spot.orthogonal().normalized() * WOODS_WIDTH * size * 0.45
		var left := _terrain.height_at(spot.x - along.x, spot.y - along.y)
		var right := _terrain.height_at(spot.x + along.x, spot.y + along.y)
		var foot := minf(left, right)
		if absf(left - right) > 16.0 * size or foot > 190.0 or _in_water(foot):
			continue
		var place := Transform3D(_facing(spot).scaled(Vector3.ONE * size), Vector3(spot.x, foot - 3.0, spot.y))
		var shape := _random.randi_range(0, 2) if _random.randf() < 0.7 else _random.randi_range(3, 4)
		var color := Color.WHITE.darkened(_random.randf() * 0.25)
		groves.get_or_add(Vector2i(shape, int(angle / TAU * 8.0)), []).append([place, color])
	for grove in groves:
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = shapes[grove.x]
		multimesh.instance_count = groves[grove].size()
		for index in groves[grove].size():
			multimesh.set_instance_transform(index, groves[grove][index][0])
			multimesh.set_instance_color(index, groves[grove][index][1])
		var woods := MultiMeshInstance3D.new()
		woods.multimesh = multimesh
		_show(woods)


## Two rows of treetops, leaning back a little so they also look full from above.
func _woods_mesh(pointed: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := Vector3(0.0, 0.75, 0.65).normalized()
	for row in 2:
		var back := -14.0 * row
		var trees := 15
		var plain := _map.colors.pine_color if pointed else _map.colors.leaf_colors[0].lerp(_map.colors.pine_color, 0.35)
		_quad(tool, Vector3(-WOODS_WIDTH * 0.5, -8.0, back), Vector3(WOODS_WIDTH, 0.0, 0.0), Vector3(0.0, 12.0, -3.0), normal, plain.darkened(0.25), 0.0, 0.2)
		for tree in trees:
			var x := ((tree + _random.randf_range(0.1, 0.9)) / trees - 0.5) * WOODS_WIDTH
			var tall := _random.randf_range(9.0, 15.0) + row * 2.0
			var half := _random.randf_range(2.6, 3.8) if pointed else _random.randf_range(3.6, 5.2)
			var color := plain
			if not pointed and _random.randf() < 0.3:
				color = _map.colors.leaf_colors[_random.randi() % _map.colors.leaf_colors.size()].lerp(_map.colors.pine_color, 0.2)
			color = color.lightened(_random.randf() * 0.1)
			if pointed:
				_corner(tool, [Vector3(x - half, 1.0, back), Vector3(x + half, 1.0, back), Vector3(x, tall, back - tall * 0.35)], normal, color, [0.0, 0.0, 1.0])
			else:
				var middle := Vector3(x, tall * 0.62, back - tall * 0.2)
				for part in 7:
					var a := Vector3(cos(part * TAU / 7.0) * half, sin(part * TAU / 7.0) * tall * 0.38, 0.0)
					var b := Vector3(cos((part + 1) * TAU / 7.0) * half, sin((part + 1) * TAU / 7.0) * tall * 0.38, 0.0)
					_corner(tool, [middle, middle + a, middle + b], normal, color, [0.6, 0.5 + a.y / tall, 0.5 + b.y / tall])
	return tool.commit()


# --- Towns and castles ---

## Puts towns and castles where the most people can see them from the map.
## Returns where they stand.
func _settle() -> Array[Vector2]:
	var taken: Array[Vector2] = []
	if _map.far_towns + _map.far_castles <= 0:
		return taken
	var eyes := _lookouts()
	if _map.building_style != null and _map.building_style.town != "":
		return _found_city(eyes)
	var spots: Array[Array] = []
	for attempt in 110:
		var spot := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(420.0, 1500.0)
		var height := _terrain.height_at(spot.x, spot.y)
		var along := spot.orthogonal().normalized() * 60.0
		var tilt := absf(_terrain.height_at(spot.x + along.x, spot.y + along.y) - _terrain.height_at(spot.x - along.x, spot.y - along.y))
		if _in_water(height) or tilt > 30.0:
			continue
		var seen := 0
		for eye in eyes:
			seen += int(_sees(eye, Vector3(spot.x, height + 22.0, spot.y)))
		if seen > 0:
			spots.append([spot, height, tilt, float(seen) / eyes.size() - spot.length() / 4000.0])
	for index in _map.far_castles + _map.far_towns:
		var castle := index < _map.far_castles
		var best: Array = []
		var most := -INF
		for option in spots:
			var alone := true
			for other in taken:
				alone = alone and absf((option[0] as Vector2).angle_to(other)) > 0.3
			# Castles like heights, towns like level ground.
			var worth: float = option[3] + (option[1] * 0.006 if castle else -option[2] * 0.02)
			if alone and worth > most:
				most = worth
				best = option
		if best.is_empty():
			return taken
		taken.append(best[0])
		var place := Transform3D(_facing(best[0]).scaled(Vector3.ONE * 1.5), Vector3(best[0].x, best[1] - 2.0, best[0].y))
		var drawn := MeshInstance3D.new()
		drawn.mesh = _castle_mesh() if castle else _town_mesh()
		drawn.transform = place
		_show(drawn)
	return taken


## The city of a style with a `town`: one model of a whole skyline, on level land where most people on the map can see it.
## What lies between is as important as the city itself: works and masts that grow smaller and paler tell the eye how far it is.
func _found_city(eyes: Array[Vector3]) -> Array[Vector2]:
	var style := _map.building_style
	var best := Vector2.ZERO
	var most := -INF
	var start := eyes[0]
	for step in 72:
		for away: float in [CITY_FROM, (CITY_FROM + CITY_TO) * 0.5, CITY_TO]:
			var spot := Vector2.from_angle(step * TAU / 72.0) * away
			var level := _terrain.height_at(spot.x, spot.y)
			var rough := 0.0
			for way in 8:
				var near := spot + Vector2.from_angle(way * TAU / 8.0) * 320.0
				rough += absf(_terrain.height_at(near.x, near.y) - level) / 8.0
			if _in_water(level):
				rough += 60.0
			var seen := 0.0
			for index in eyes.size():
				for up: float in [40.0, 110.0]:
					seen += (3.0 if index == 0 else 1.0) * float(_sees(eyes[index], Vector3(spot.x, level + up, spot.y)))
			var worth := seen / (eyes.size() + 2.0) - rough / 60.0
			if worth > most:
				most = worth
				best = spot
	var ground := INF # It stands on the lowest land it covers, so nothing of it hangs in the air.
	for way in 9:
		var near := best + Vector2.from_angle(way * TAU / 8.0) * (260.0 if way < 8 else 0.0)
		ground = minf(ground, _terrain.height_at(near.x, near.y))
	var models := _map.buildings.town_models() if _map.buildings != null else null
	if models == null: # A map without houses of its own can still look at a city.
		models = TownModels.new()
		models.build(_map)
		add_child(models)
	_smog = 0.2 + style.grime * 0.4
	_city_look = PaintKit.bare_material(CITY, {&"smog": _smog, &"ground_level": ground})
	var here := Transform3D(_facing(best).scaled(Vector3.ONE * CITY_SIZE), Vector3(best.x, ground - 6.0, best.y))
	var city := MeshInstance3D.new()
	city.name = "City"
	city.mesh = models.mesh("cities", style.town)
	city.material_override = _city_look
	city.transform = here
	city.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _terrain.lake == null:
		city.layers = WaterMirror.UNREFLECTED
	add_child(city)
	for one: Dictionary in TownModels.notes("cities")[style.town].get("smoke", []):
		models.smoke((here * TownModels.place_of(one.at)).origin, float(one.size) * 1.7, 6000.0)
	_fill_between(best, style, models)
	# Fields lie around the city, and in two more places on the way there.
	return [best, best * 0.32 + best.orthogonal() * 0.06, best * 0.62 - best.orthogonal() * 0.08]


func _fill_between(city: Vector2, style: BuildStyle, models: TownModels) -> void:
	var way := city.normalized()
	var side := way.orthogonal()
	var places: Dictionary[String, Array] = {}
	var small := TownModels.notes(style.town).keys().filter(func(title: String) -> bool: return title.begins_with("small"))
	for line: float in [-1.0, 1.0]: # Two rows of masts, wide apart at the map and meeting at the city.
		var at := 330.0
		while at < city.length() - 420.0:
			var share := at / city.length()
			_set_far(places, style.town + "_mark", way * at + side * line * lerpf(210.0, 90.0, share), atan2(-way.x, -way.y), 1.35)
			at += 150.0
	for works in 13:
		var share := (works + 0.6) / 13.0
		var middle := way * lerpf(420.0, city.length() - 380.0, share) + side * _random.randf_range(70.0, 420.0) * (1.0 if works % 2 == 0 else -1.0)
		_set_far(places, style.town + "_mid", middle, _random.randf() * TAU, _random.randf_range(1.0, 1.5))
		for house in _random.randi_range(3, 6):
			_set_far(places, small[_random.randi() % small.size()], middle + Vector2(_random.randfn(0.0, 34.0), _random.randfn(0.0, 26.0)) + side * 24.0, _random.randf() * TAU, 1.25)
	for title in places:
		var many: Array[Transform3D] = []
		many.assign(places[title])
		models.scatter("street" if title.begins_with(style.town) else style.town, title, many, style)


func _set_far(places: Dictionary[String, Array], title: String, spot: Vector2, turn: float, size: float) -> void:
	var level := _terrain.height_at(spot.x, spot.y)
	if _in_water(level) or (absf(spot.x) < _terrain.size_x * 0.5 + 60.0 and absf(spot.y) < _terrain.size_z * 0.5 + 60.0):
		return
	places.get_or_add(title, []).append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(spot.x, level - 0.8, spot.y)))


## A few places on the map where someone may stand and look around.
func _lookouts() -> Array[Vector3]:
	var eyes: Array[Vector3] = [(_map.get_node(^"SpawnPoint") as Node3D).position + Vector3.UP * 2.5]
	var area := _terrain.tree_area.grow(6.0)
	for column in 4:
		for row in 4:
			var spot := area.position + area.size * Vector2(column, row) / 3.0
			if _terrain.can_stand(spot.x, spot.y):
				eyes.append(_terrain.ground(spot) + Vector3.UP * 2.5)
	return eyes


func _sees(eye: Vector3, target: Vector3) -> bool:
	for step in range(1, 22):
		var at := eye.lerp(target, pow(step / 22.0, 2.0)) # Closer together near the eye, where walls are.
		if _terrain.height_at(at.x, at.z) > at.y:
			return false
	return true


## Rows of gabled houses climbing a slope around a tall spire, behind a low wall.
func _town_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _map.building_style != null and _map.building_style.far_town != BuildStyle.FarTown.OLD:
		_modern_town(tool, _map.building_style)
		return tool.commit()
	var wall := _map.colors.stone_color.lerp(Color("d8c4a0"), 0.55)
	var roof := Color("94503c").lerp(_map.colors.far_stone_color, 0.2)
	for row in range(4, -1, -1):
		var half := 62.0 - row * 9.0
		var x := -half
		while x < half:
			var wide := _random.randf_range(6.0, 11.0)
			var tall := _random.randf_range(5.0, 9.0)
			_house(tool, Vector3(x, row * 5.0 + _random.randf_range(-1.0, 1.0), -row * 12.0), wide, tall,
					wall.darkened(_random.randf() * 0.25), roof.lerp(Color("6a5a58"), _random.randf() * 0.6))
			x += wide * _random.randf_range(0.8, 1.3)
	_tower(tool, Vector3(_random.randf_range(-14.0, 14.0), 10.0, -30.0), 7.0, 32.0, 20.0, wall, roof.darkened(0.2))
	_tower(tool, Vector3(_random.randf_range(20.0, 36.0), 6.0, -20.0), 6.0, 18.0, 9.0, wall.darkened(0.1), roof)
	_quad(tool, Vector3(-68.0, -14.0, 7.0), Vector3(136.0, 0.0, 0.0), Vector3(0.0, 18.0, 0.0), Vector3(0.0, 0.3, 1.0).normalized(), wall.darkened(0.25), 0.2, 0.7)
	for x: float in [-68.0, -22.0, 24.0, 68.0]:
		_tower(tool, Vector3(x - 4.0, 0.0, 8.0), 8.0, 9.0, 6.0, wall.darkened(0.18), roof.darkened(0.1))
	return tool.commit()


## A town of works under tall chimneys, or of smooth towers full of windows.
func _modern_town(tool: SurfaceTool, style: BuildStyle) -> void:
	var stacks := style.far_town == BuildStyle.FarTown.STACKS
	var walls: PackedColorArray = style.wall_colors.get(MapBuilding.Style.IRON, PackedColorArray([style.stone_color]))
	for row in range(4, -1, -1):
		var x := -62.0 + row * 9.0
		while x < 62.0 - row * 9.0:
			var wide := _random.randf_range(6.0, 13.0)
			var middle := 1.0 - absf(x) / 70.0
			var tall := _random.randf_range(6.0, 13.0) if stacks else _random.randf_range(9.0, 20.0) + middle * middle * _random.randf_range(0.0, 48.0)
			var wall := walls[_random.randi() % walls.size()].lerp(style.stone_color, 0.4).darkened(_random.randf() * 0.2)
			var at := Vector3(x, row * 5.0, -row * 12.0)
			_quad(tool, at + Vector3.DOWN * 14.0, Vector3(wide, 0.0, 0.0), Vector3(0.0, tall + 14.0, 0.0), Vector3(0.0, 0.3, 1.0).normalized(), wall, 0.2, 1.0)
			_quad(tool, at + Vector3(wide * 0.6, tall, -0.5), Vector3(wide * 0.3, 0.0, 0.0), Vector3(0.0, 2.0, 0.0), Vector3(0.0, 0.3, 1.0).normalized(), wall.darkened(0.2), 0.8, 1.0)
			for story in int(tall / 5.0):
				for window in 2:
					if _random.randf() < 0.6:
						_window(tool, at + Vector3(wide * (0.18 + window * 0.42), story * 5.0 + 1.5, 0.4), 1.6, 1.8)
			if stacks and _random.randf() < 0.4:
				var high := tall + _random.randf_range(10.0, 30.0)
				_quad(tool, at + Vector3(wide * 0.3, tall - 1.0, 0.6), Vector3(2.2, 0.0, 0.0), Vector3(0.0, high - tall, 0.0), Vector3(-0.4, 0.3, 0.9).normalized(), style.stack_color, 0.4, 1.0)
				_quad(tool, at + Vector3(wide * 0.3 - 0.4, high - 2.4, 0.7), Vector3(3.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.3, 1.0).normalized(), style.stack_color.darkened(0.3), 0.9, 1.0)
			x += wide * _random.randf_range(0.85, 1.25)


## A keep with towers of different heights on a rocky foot.
func _castle_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall := _map.colors.stone_color.lerp(_map.colors.far_stone_color, 0.35)
	var roof := _map.colors.far_stone_color.lerp(Color("3f4a66"), 0.5)
	_tower(tool, Vector3(-9.0, 0.0, -10.0), 18.0, 40.0, 0.0, wall, roof)
	_tower(tool, Vector3(3.0, 20.0, -11.0), 8.0, 36.0, 17.0, wall.darkened(0.08), roof)
	for side: float in [-1.0, 1.0]:
		_tower(tool, Vector3(side * 17.0 - 4.0, 0.0, -6.0), 8.0, 32.0 + side * 6.0, 13.0, wall.darkened(0.05), roof)
		_tower(tool, Vector3(side * 34.0 - 4.5, 0.0, 0.0), 9.0, 19.0 - side * 3.0, 9.0, wall.darkened(0.12), roof)
	for notch in 14:
		_quad(tool, Vector3(-34.0 + notch * 5.0, 12.0, 0.5), Vector3(2.8, 0.0, 0.0), Vector3(0.0, 2.2, 0.0), Vector3(0.0, 0.3, 1.0).normalized(), wall.darkened(0.1), 0.8, 1.0)
	_quad(tool, Vector3(-34.0, -16.0, 0.5), Vector3(68.0, 0.0, 0.0), Vector3(0.0, 28.0, 0.0), Vector3(0.0, 0.3, 1.0).normalized(), wall.darkened(0.15), 0.1, 0.8)
	return tool.commit()


func _house(tool: SurfaceTool, at: Vector3, wide: float, tall: float, wall: Color, roof: Color) -> void:
	var out := Vector3(0.0, 0.3, 1.0).normalized()
	_quad(tool, at + Vector3.DOWN * 14.0, Vector3(wide, 0.0, 0.0), Vector3(0.0, tall + 14.0, 0.0), out, wall, 0.2, 0.9)
	var top := at + Vector3.UP * tall
	var ridge := wide * _random.randf_range(0.45, 0.7)
	if _random.randf() < 0.5: # The gable faces us.
		_corner(tool, [top + Vector3(-0.8, -0.4, 0.3), top + Vector3(wide + 0.8, -0.4, 0.3), top + Vector3(wide * 0.5, ridge, 0.3)], Vector3(0.0, 0.7, 0.7), roof, [0.4, 0.4, 1.0])
	else:
		var slant := Vector3(0.0, 0.8, 0.6)
		_corner(tool, [top + Vector3(-0.8, -0.4, 0.3), top + Vector3(wide + 0.8, -0.4, 0.3), top + Vector3(wide - 0.6, ridge, -3.0)], slant, roof, [0.4, 0.4, 1.0])
		_corner(tool, [top + Vector3(-0.8, -0.4, 0.3), top + Vector3(wide - 0.6, ridge, -3.0), top + Vector3(0.6, ridge, -3.0)], slant, roof, [0.4, 1.0, 1.0])
	for window in 2:
		if _random.randf() < 0.6:
			_window(tool, at + Vector3(wide * (0.22 + window * 0.4), tall * 0.4, 0.4), 1.5, 2.0)


## A tower standing on `at`, which is its left foot. With no spire it gets battlements.
func _tower(tool: SurfaceTool, at: Vector3, wide: float, tall: float, spire: float, wall: Color, roof: Color) -> void:
	# Two faces, one brighter, so it looks round or square instead of flat.
	var foot := at + Vector3.DOWN * 14.0
	var up := Vector3.UP * (tall + 14.0)
	_quad(tool, foot, Vector3(wide * 0.5, 0.0, 0.8), up, Vector3(-0.7, 0.3, 0.7).normalized(), wall, 0.2, 1.0)
	_quad(tool, foot + Vector3(wide * 0.5, 0.0, 0.8), Vector3(wide * 0.5, 0.0, -0.8), up, Vector3(0.7, 0.3, 0.7).normalized(), wall, 0.2, 1.0)
	var top := at + Vector3.UP * tall
	if spire > 0.0:
		var peak := top + Vector3(wide * 0.5, spire, 0.0)
		_corner(tool, [top + Vector3(-0.9, 0.0, 0.0), top + Vector3(wide * 0.5, 0.0, 1.2), peak], Vector3(-0.7, 0.4, 0.6).normalized(), roof, [0.4, 0.4, 1.0])
		_corner(tool, [top + Vector3(wide * 0.5, 0.0, 1.2), top + Vector3(wide + 0.9, 0.0, 0.0), peak], Vector3(0.7, 0.4, 0.6).normalized(), roof, [0.4, 0.4, 1.0])
	else:
		for notch in 4:
			_quad(tool, top + Vector3(notch * wide / 3.6, 0.0, 0.5), Vector3(wide / 7.0, 0.0, 0.0), Vector3(0.0, 2.4, 0.0), Vector3(0.0, 0.3, 1.0).normalized(), wall, 0.9, 1.0)
	for story in range(1, int(tall / 9.0) + 1):
		if _random.randf() < 0.75:
			_window(tool, at + Vector3(wide * 0.42, story * 8.0 - 3.0, 1.2), 1.3, 2.6)


func _window(tool: SurfaceTool, at: Vector3, wide: float, tall: float) -> void:
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tool.set_normal(Vector3.BACK)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(1.0, 0.5))
		tool.add_vertex(at + Vector3(corner.x * wide, corner.y * tall, 0.0))


# --- Peaks ---

## The last ring of mountains, behind the real ones: a coarse band of land with sharp ridges.
func _raise_peaks() -> void:
	var ridge := FastNoiseLite.new()
	ridge.seed = _map.map_seed + 41
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 3
	ridge.frequency = 0.0006
	var spokes := 420
	var rings := 11
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in rings:
		var share := ring / float(rings - 1)
		var away := PEAKS_AT * lerpf(0.86, 1.14, share)
		for spoke in spokes:
			var way := Vector2.from_angle((spoke + 0.5 * (ring % 2)) * TAU / spokes) * away
			var sharp := clampf(ridge.get_noise_2d(way.x, way.y) * 0.5 + 0.5, 0.0, 1.0)
			var height := (sharp ** 1.7) * 1300.0 * _map.far_peaks * smoothstep(0.0, 0.55, share)
			var snow := smoothstep(430.0, 720.0, height + _terrain.detail_noise(way.x * 0.05, way.y * 0.05) * 260.0)
			tool.set_color(_map.colors.far_mountain_color.lerp(_map.colors.snow_color, snow).srgb_to_linear())
			tool.set_uv(Vector2(0.0, 0.75))
			tool.add_vertex(Vector3(way.x, height - 60.0, way.y))
	for ring in rings - 1:
		for spoke in spokes:
			var next := (spoke + 1) % spokes
			var a := ring * spokes + spoke
			var b := ring * spokes + next
			var c := a + spokes
			var d := b + spokes
			for corner: int in [a, b, c, b, d, c]:
				tool.add_index(corner)
	tool.generate_normals()
	var drawn := MeshInstance3D.new()
	drawn.mesh = tool.commit()
	_show(drawn)


# --- Shared ---

func _show(drawn: GeometryInstance3D) -> void:
	drawn.material_override = _look
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.layers = WaterMirror.UNREFLECTED
	add_child(drawn)


## Turned so its +Z looks back at the map.
func _facing(spot: Vector2) -> Basis:
	return Basis(Vector3.UP, atan2(-spot.x, -spot.y))


func _in_water(height: float) -> bool:
	return not is_nan(_terrain.lake_level) and height < _terrain.lake_level + 2.0


func _quad(tool: SurfaceTool, from: Vector3, across: Vector3, up: Vector3, normal: Vector3, color: Color, low: float, high: float) -> void:
	_corner(tool, [from, from + across, from + across + up], normal, color, [low, low, high])
	_corner(tool, [from, from + across + up, from + up], normal, color, [low, high, high])


func _corner(tool: SurfaceTool, points: Array[Vector3], normal: Vector3, color: Color, heights: Array[float]) -> void:
	for index in 3:
		tool.set_normal(normal)
		tool.set_color(color.srgb_to_linear())
		tool.set_uv(Vector2(0.0, heights[index]))
		tool.add_vertex(points[index])
