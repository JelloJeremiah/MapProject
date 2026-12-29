class_name GranvaleMap
extends CinderWellsMap
## Granvale: a town that hides in an old quarry below Oreskos, nailed together over the years from what the
## city threw away. Every model comes from the Blender scripts in art/models/granvale. Each model file has a
## list beside it (.json) of what belongs to it: walls to bump into, doors, windows, lamps, smoke and small things.
## The ground, dust and reflections are borrowed from Cinder Wells.

const MODELS: String = "res://maps/granvale/models/"
const GRUNGE: Shader = preload("res://maps/granvale/grunge.gdshader")
const CITY_LOOK: Shader = preload("res://maps/granvale/city.gdshader")
const GRUNGE_COLORS: CompressedTexture2DArray = preload("res://maps/granvale/textures/grunge_color.jpg")
const GRUNGE_BUMPS: CompressedTexture2DArray = preload("res://maps/granvale/textures/grunge_bumps.jpg")
const GRUNGE_HEIGHTS: CompressedTexture2DArray = preload("res://maps/granvale/textures/grunge_heights.png")
const RAILS: float = 9.42 ## Height of the rails on the bridge.
const BRIDGE_Z: float = -46.0
const PROP_CELL: float = 32.0 ## Small things this close together are drawn as one.
const CAR_SIZE: float = 1.7 ## The city's cars are drawn larger than life, or nobody would see them.
const SMALL: Array[String] = ["bottle", "jar", "can", "mug", "toolbox", "bucket", "weeds", "stool", "chair"]

## Shops people can enter: model, place, the way it faces (0 south, 90 east), width and depth, height.
const SHOPS: Array[Array] = [
	["garage", Vector2(-24.0, 24.0), 90.0, Vector2(16.0, 12.0), 6.0],
	["workshop", Vector2(-12.0, 1.0), 90.0, Vector2(14.0, 10.0), 8.0],
	["bar", Vector2(17.0, 20.0), -90.0, Vector2(11.0, 9.0), 8.0],
	["store", Vector2(10.2, 35.0), -90.0, Vector2(8.0, 7.0), 3.0],
	["arms", Vector2(9.6, 4.0), -90.0, Vector2(9.0, 6.0), 2.8],
	["tram", Vector2(4.8, -25.0), 180.0, Vector2(2.6, 10.6), 5.4],
]
## Everything else that stands still: model, place, turn, tilt sideways, sunk into the ground.
const THINGS: Array[Array] = [
	# Homes along the street, then those behind it, then those that cling to the rim.
	["home_0", Vector2(-11.8, 47.0), 90.0], ["home_3", Vector2(11.6, 47.0), -90.0], ["home_1", Vector2(-11.6, -14.6), 90.0],
	["home_5", Vector2(-12.2, -25.0), 90.0], ["home_2", Vector2(-12.0, -35.4), 90.0], ["home_4", Vector2(11.6, -8.0), -90.0],
	["home_6", Vector2(12.6, -17.2), -90.0], ["home_0", Vector2(13.6, -26.4), -90.0], ["home_3", Vector2(13.4, -36.4), -90.0],
	["home_5", Vector2(36.4, 26.0), -90.0], ["home_2", Vector2(37.6, 14.4), -90.0], ["home_1", Vector2(38.6, 3.0), -84.0],
	["home_6", Vector2(36.6, -6.6), -90.0], ["home_4", Vector2(35.4, -16.0), -96.0], ["home_3", Vector2(30.0, -30.0), -40.0],
	["home_2", Vector2(-38.0, 5.0), 90.0], ["home_6", Vector2(-38.0, -5.6), 80.0], ["home_4", Vector2(-36.4, -16.0), 98.0],
	["home_5", Vector2(-32.0, -29.0), 60.0], ["home_6", Vector2(-20.0, 53.0), 140.0], ["home_4", Vector2(18.6, 57.0), -150.0],
	["home_3", Vector2(-55.0, 26.0), 84.0], ["home_4", Vector2(-57.0, 8.0), 95.0], ["home_6", Vector2(57.0, 20.0), -96.0],
	["home_1", Vector2(59.0, -4.0), -88.0], ["home_5", Vector2(56.0, 36.0), -110.0], ["home_0", Vector2(-54.0, -14.0), 80.0],
	["stall", Vector2(10.4, 12.6), -90.0], ["pump", Vector2(27.6, -11.0), 0.0], ["overlook", Vector2(1.5, -93.2), 0.0],
	# What the mechanic has promised to look at.
	["armored_truck", Vector2(-11.2, 27.4), 64.0], ["pickup", Vector2(-9.4, 18.4), 112.0], ["buggy", Vector2(-13.6, 38.6), 70.0],
	["van", Vector2(24.0, 14.0), 8.0], ["wreck_car", Vector2(-24.6, 35.0), 95.0], ["wreck_truck", Vector2(-32.4, 40.6), 160.0],
	# The wreck fields beyond the bridge.
	["big_pipe", Vector2(-17.0, -61.0), 12.0], ["big_pipe", Vector2(-24.6, -67.0), 58.0], ["big_pipe_broken", Vector2(-9.6, -72.0), -24.0],
	["big_pipe_broken", Vector2(-31.0, -58.0), 118.0], ["tank", Vector2(-46.0, -70.0), 30.0], ["tank", Vector2(-41.0, -84.0), 150.0],
	["flare", Vector2(-56.0, -79.0), 0.0], ["digger", Vector2(39.0, -84.0), -52.0], ["crane", Vector2(-20.0, -83.0), 24.0],
	["fallen_tower", Vector2(24.0, -58.0), 104.0], ["tank_car", Vector2(11.0, -61.0), 48.0, 84.0, -1.3], ["coach", Vector2(13.0, -87.0), 74.0, -22.0, 0.9],
	["tank_car", Vector2(49.0, -62.0), 20.0, 0.0, 0.35], ["wreck_car", Vector2(-3.4, -84.0), 40.0], ["wreck_truck", Vector2(6.8, -76.4), 200.0],
	["wreck_car", Vector2(33.0, -66.0), -60.0, 178.0, -1.3], ["heap_big", Vector2(20.4, -70.6), 0.0], ["heap_big", Vector2(-54.0, -58.0), 90.0],
	["heap_big", Vector2(53.0, -76.0), 200.0], ["heap_small", Vector2(-3.0, -61.0), 40.0], ["heap_small", Vector2(-30.0, -76.0), 130.0],
	["heap_small", Vector2(43.0, -56.0), 10.0], ["heap_small", Vector2(-31.0, 10.4), 60.0], ["heap_small", Vector2(24.0, -36.0), 220.0],
	["pylon", Vector2(-9.0, -91.0), 12.0], ["pylon", Vector2(18.0, -53.4), 12.0], ["pylon", Vector2(-28.0, 61.0), 40.0],
]
## Old drums with a fire inside.
const FIRES: Array[Vector2] = [Vector2(-4.0, 21.0), Vector2(22.8, -4.0), Vector2(-7.4, -66.0), Vector2(5.4, -90.6), Vector2(-26.0, -8.0)]

## Seconds between trains over the bridge.
@export_range(5.0, 300.0, 5.0) var train_wait: float = 38.0
@export_range(2.0, 25.0, 0.5) var train_speed: float = 9.0
@export_range(0, 8) var train_coaches: int = 4
## Cars on the highways around Oreskos. 0 is none.
@export_range(0.0, 2.0, 0.1) var city_traffic: float = 1.0
## How much the air between hides the city.
@export_range(0.0, 0.9, 0.02) var city_haze: float = 0.36

var _meshes: Dictionary[String, Mesh] = {}
var _notes: Dictionary[String, Dictionary] = {}
var _grunge: ShaderMaterial
var _city_look: ShaderMaterial
var _traffic_look: ShaderMaterial
var _props: Dictionary[String, Array] = {}
var _solids := StaticBody3D.new()
var _spinning: Array[MeshInstance3D] = []
var _engine_train: Node3D
var _train_wheels: Array[Node3D] = []
var _train_at: float = -40.0
var _train_way: float = 1.0
var _until_train: float = 6.0
var _city_trains: Array[Dictionary] = []
var _city_glows: Array[ShaderMaterial] = []


func _make_land() -> MapLand:
	return GranvaleLand.new(map_seed)


func _build_landmarks() -> void:
	_random.seed = map_seed
	_grunge = PaintKit.bare_material(GRUNGE, {&"colors": GRUNGE_COLORS, &"bumps": GRUNGE_BUMPS, &"heights": GRUNGE_HEIGHTS, &"noise": PaintKit.NOISE, &"fabrics": PaintKit.FABRICS})
	_solids.name = "Solids"
	add_child(_solids)
	for file: String in ["props", "vehicles", "shops", "homes", "bridge", "wreckage", "street", "city"]:
		_open(file)
	for shop in SHOPS:
		_open_shop(shop[0], shop[1], shop[2], shop[3], shop[4])
	for thing in THINGS:
		_stand(thing[0], thing[1], thing[2], thing[3] if thing.size() > 3 else 0.0, thing[4] if thing.size() > 4 else 0.0)
	_add_model("street", Transform3D())
	_add_model("bridge", Transform3D(Basis(), Vector3(0.0, 0.0, BRIDGE_Z)))
	terrain.keep_clear(Vector2(0.0, BRIDGE_Z), 12.0, 3.0)
	for index in 9: # A line of pipes from the tanks to the far side of the quarry.
		var spot := Vector2(-49.8 + index * 12.0, -54.6)
		_add_model("rack", Transform3D(Basis(), Vector3(spot.x, minf(terrain.ground(spot).y, 0.3) - 0.2, spot.y)))
	_scatter()
	for fire in FIRES:
		_light_drum(fire)
	_draw_props()
	_build_oreskos()
	_couple_train()
	_build_dust()
	_build_probe()
	_park_motorcycle()
	add_to_group(&"vistas") # So that `set_night` is called.


func _process(delta: float) -> void:
	super(delta)
	for wheel in _spinning:
		wheel.rotate_object_local(Vector3.RIGHT, delta * float(wheel.get_meta(&"speed")))
	_run_train(delta)
	for train in _city_trains:
		_run_city_train(train, delta)
	if get_world_3d().environment != null and _city_look != null: # The city fades into whatever sky there is.
		var sky := get_world_3d().environment.fog_light_color
		_city_look.set_shader_parameter(&"haze", sky)
		_traffic_look.set_shader_parameter(&"haze", sky)


## Called by Atmosphere: 1 when the stars are out.
func set_night(night: float) -> void:
	_grunge.set_shader_parameter(&"glow", lerpf(1.5, 2.6, night))
	for look in [_city_look, _traffic_look]:
		(look as ShaderMaterial).set_shader_parameter(&"night", night)
	for glow in _city_glows:
		glow.set_shader_parameter(&"strength", lerpf(0.03, 0.3, night))


## Cliffs all around, and an unseen fence along the drop.
func _lay_cliffs(cliffs: MapCliffs) -> void:
	cliffs.add_all()
	add_fence(terrain.trace(terrain.from_drop, 1.6, 3.0)[0])


# --- Models and what belongs to them ---

func _open(file: String) -> void:
	var scene := (load(MODELS + file + ".glb") as PackedScene).instantiate()
	for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(found.name)] = found.mesh
	scene.free()
	var lists: Dictionary = (load(MODELS + file + ".json") as JSON).data
	for title: String in lists:
		_notes[title] = lists[title]


## Places are written as twelve numbers: the three axes, then the spot.
func _place(numbers: Array) -> Transform3D:
	var n := PackedFloat32Array(numbers)
	return Transform3D(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), Vector3(n[6], n[7], n[8]), Vector3(n[9], n[10], n[11]))


func _stand(title: String, spot: Vector2, turn: float, tilt: float = 0.0, sunk: float = 0.0) -> void:
	var foot := terrain.ground(spot)
	var basis_here := Basis(Vector3.UP, deg_to_rad(turn)) * Basis(Vector3.BACK, deg_to_rad(tilt))
	_add_model(title, Transform3D(basis_here, foot - Vector3.UP * sunk))
	_clear_under(title, spot, turn)


func _clear_under(title: String, spot: Vector2, turn: float) -> void:
	var box := _meshes[title].get_aabb()
	var x := box.position.x
	while x <= box.end.x + 1.0:
		var z := box.position.z
		while z <= box.end.z + 1.0:
			terrain.keep_clear(spot + Vector2(x, z).rotated(-deg_to_rad(turn)), 4.0, 1.6)
			z += 2.5
		x += 2.5


func _open_shop(title: String, spot: Vector2, turn: float, size: Vector2, tall: float) -> void:
	var shop := GranvaleShop.new()
	shop.tall = tall
	buildings.add(title.capitalize(), spot, turn, size, MapBuilding.Style.STONE, shop)
	_add_model(title, shop.transform, shop)
	_clear_under(title, spot, turn)


func _draw(mesh: Mesh, look: Material, place: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	return PaintKit.add_mesh(parent, mesh, look, place)


func _add_model(title: String, place: Transform3D, shop: GranvaleShop = null) -> void:
	var drawn := _draw(_meshes[title], _grunge, place)
	drawn.name = title.capitalize().replace(" ", "")
	var notes: Dictionary = _notes.get(title, {})
	for one: Dictionary in notes.get("solids", []):
		_block(place * _place(one.at), one.size)
	for one: Dictionary in notes.get("puts", []):
		_add_model(one.kind, place * _place(one.at))
	for one: Dictionary in notes.get("props", []):
		_drop(one.kind, place * _place(one.at), Color(one.color as String))
	for one: Dictionary in notes.get("turns", []):
		var wheel := _draw(_meshes[one.kind], _grunge, place * _place(one.at) * Transform3D(Basis.from_scale(Vector3(1.0, 2.0, 2.0) * float(one.size) if one.kind != "fan" else Vector3.ONE), Vector3.ZERO))
		wheel.set_meta(&"speed", float(one.speed))
		wheel.visibility_range_end = 45.0
		_spinning.append(wheel)
	for one: Dictionary in notes.get("lamps", []):
		lights._add_omni(self, (place * _place(one.at)).origin, Color(one.color as String), one.power, one.reach, one.flicker)
	for one: Dictionary in notes.get("glows", []):
		var color := Color(one.color as String)
		_halo((place * _place(one.at)).origin, color, one.size, 0.14)
	for one: Dictionary in notes.get("smoke", []):
		_smoke(self, (place * _place(one.at)).origin, one.size)
	for one: Dictionary in notes.get("windows", []):
		_glaze(place * _place(one.at), one)
	if shop == null:
		return
	for one: Dictionary in notes.get("doors", []):
		shop.hang_door(_place(one.at), Vector2(one.size[0], one.size[1]), one.open)
	for one: Dictionary in notes.get("climbs", []):
		shop.climbs.append(PackedVector3Array([place * _spot(one.start), place * _spot(one.end)]))


func _spot(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


func _glaze(place: Transform3D, one: Dictionary) -> void:
	var size := Vector2(one.size[0], one.size[1])
	var frame := Color.TRANSPARENT if one.has("bare") else MapWindows.FRAME
	var panes := Vector2i(1, 1) if one.has("bare") else Vector2i.ZERO
	if one.clear:
		windows.add_clear_window(place, size, 0.8, frame, panes)
	else:
		windows.add_window(place, size, MapWindows.Room.ANY, 1.0, frame, panes, one.lit)


## Something to bump into.
func _block(place: Transform3D, size: Array) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(size[0], 0.02), maxf(size[1], 0.02), maxf(size[2], 0.02))
	PaintKit.add_shape(_solids, shape, place.orthonormalized())


func _smoke(parent: Node3D, place: Vector3, size: float, reach: float = 170.0) -> void:
	var look := PaintKit.bare_material(MapRiver.SPRAY, {&"noise": PaintKit.NOISE, &"drops": false, &"size": size, &"strength": 0.34})
	var cloud := WeatherEffects.make_swarm(parent, QuadMesh.new(), 12, look)
	cloud.position = place
	cloud.custom_aabb = AABB(Vector3(-6.0, -1.0, -6.0) * size, Vector3(12.0, 12.0, 12.0) * size)
	cloud.visibility_range_end = reach


# --- Small things, drawn many at a time ---

func _drop(kind: String, place: Transform3D, color: Color = Color("bcbcbc")) -> void:
	var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / PROP_CELL).floor())
	var key := "%s %d %d" % [kind, cell.x, cell.y]
	if not _props.has(key):
		_props[key] = []
	_props[key].append([place, color])
	for one: Dictionary in _notes.get(kind, {}).get("solids", []):
		var size: Array = one.size
		var scale_here := place.basis.get_scale().x
		_block(place * _place(one.at), [size[0] * scale_here, size[1] * scale_here, size[2] * scale_here])


func _draw_props() -> void:
	for key in _props:
		var kind := key.get_slice(" ", 0)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = _meshes[kind]
		many.instance_count = _props[key].size()
		for index in _props[key].size():
			many.set_instance_transform(index, _props[key][index][0])
			var tint: Color = _props[key][index][1]
			many.set_instance_color(index, tint.srgb_to_linear() * 2.0)
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = many
		drawn.material_override = _grunge
		drawn.visibility_range_end = 48.0 if kind in SMALL else 130.0
		if kind in SMALL:
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drawn)
	_props.clear()


## Drums, crates, tires and rubbish along the walls, more of it out in the fields.
func _scatter() -> void:
	var paints: Array[Color] = [Color("6a7a72"), Color("8a5a3a"), Color("9a8a4a"), Color("4a6a72"), Color("a33f2a"), Color("a89a88")]
	var walls: Array[Vector2] = [Vector2(-6.6, 43.0), Vector2(6.4, 41.4), Vector2(-17.4, 15.0), Vector2(-6.4, -9.6), Vector2(-7.0, -20.6), Vector2(-7.2, -30.6),
		Vector2(8.0, -13.0), Vector2(8.4, -32.0), Vector2(22.6, 26.6), Vector2(31.4, 20.0), Vector2(32.6, 8.6), Vector2(33.0, -2.0), Vector2(31.0, -21.0), Vector2(20.6, -13.0),
		Vector2(-33.0, 0.0), Vector2(-32.0, -11.0), Vector2(-26.0, -20.0), Vector2(-9.0, 9.6), Vector2(-15.4, 16.0), Vector2(6.6, 29.6), Vector2(14.0, -1.6), Vector2(16.8, 30.4),
		Vector2(-8.0, -41.0), Vector2(8.2, -41.4), Vector2(-15.0, 41.0), Vector2(-21.0, 8.0)]
	for wall in walls:
		for count in _random.randi_range(3, 6):
			var spot := wall + Vector2(_random.randf_range(-1.6, 1.6), _random.randf_range(-1.3, 1.3))
			_drop_any(spot, paints, ["drum", "crate", "crate", "tire", "barrel", "pallet", "plank_heap", "scrap_small", "sack", "bucket", "weeds", "gas_bottle"])
	for count in 150:
		var spot := Vector2(_random.randf_range(-62.0, 62.0), _random.randf_range(-95.0, -52.0))
		if terrain.edge_distance(spot.x, spot.y) > 0.9 or absf(spot.x) < 2.5 or terrain.from_drop(spot.x, spot.y) < 3.0:
			continue
		_drop_any(spot, paints, ["scrap_small", "scrap_small", "tire", "drum", "weeds", "weeds", "plank_heap", "wheel_truck", "gear", "crate"])
	for count in 70:
		var spot := Vector2(_random.randf_range(-42.0, 42.0), _random.randf_range(-44.0, 64.0))
		if absf(spot.x) > 6.0 and terrain.edge_distance(spot.x, spot.y) < 0.92:
			_drop_any(spot, paints, ["weeds"])


func _drop_any(spot: Vector2, paints: Array[Color], kinds: Array) -> void:
	var kind: String = kinds[_random.randi() % kinds.size()]
	if not _is_free(spot, kind == "weeds"):
		return
	var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU), terrain.ground(spot) - Vector3.UP * 0.03)
	if kind == "gear":
		place = place * Transform3D(Basis(Vector3.BACK, 1.35), Vector3.UP * 0.1) * Transform3D(Basis.from_scale(Vector3.ONE * _random.randf_range(1.0, 3.0)), Vector3.ZERO)
	elif kind == "drum" and _random.randf() < 0.3:
		place = place * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.UP * 0.3)
	_drop(kind, place, paints[_random.randi() % paints.size()] if kind in ["drum", "gas_bottle"] else Color("bcbcbc"))
	if kind == "crate" and _random.randf() < 0.4:
		_drop("crate", place * Transform3D(Basis(Vector3.UP, 0.4) * 0.75, Vector3.UP * 0.81))


## Whether a small thing here would stay out of shops, doorways and the middle of the street.
func _is_free(spot: Vector2, in_street: bool = false) -> bool:
	if not in_street and absf(spot.x) < 3.6 and spot.y > -50.0:
		return false
	for shop in SHOPS:
		var size: Vector2 = shop[3]
		var here := (spot - (shop[1] as Vector2)).rotated(deg_to_rad(shop[2]))
		if absf(here.x) < size.x * 0.5 + 0.6 and absf(here.y) < size.y * 0.5 + 0.6:
			return false
		for door: Dictionary in _notes[shop[0]].get("doors", []):
			if here.distance_to(Vector2(_place(door.at).origin.x + 0.5, _place(door.at).origin.z)) < 2.2:
				return false
	return true


func _light_drum(spot: Vector2) -> void:
	var foot := terrain.ground(spot)
	terrain.keep_clear(spot, 3.0, 1.0)
	var drum := _draw(_meshes["drum"], _grunge, Transform3D(Basis(), foot - Vector3.UP * 0.04))
	drum.name = "FireDrum"
	add_sound("fire", foot + Vector3.UP * 0.9, 0.85, 15.0)
	_block(Transform3D(Basis(), foot + Vector3.UP * 0.45), [0.5, 0.9, 0.5])
	lights._add_flame(self, foot + Vector3.UP * 0.86, Vector2(0.75, 1.0))
	lights._add_embers(self, foot + Vector3.UP * 1.0, 18, MapLights.FIRELIGHT, 2.8, 0.2)
	_halo(foot + Vector3.UP * 1.3, MapLights.FIRELIGHT, 2.0, 0.14)
	lights._add_omni(self, foot + Vector3.UP * 1.7, MapLights.FIRELIGHT, 3.2, 12.0, 0.14)


func _park_motorcycle() -> void:
	var bike := (load(MOTORCYCLE) as PackedScene).instantiate() as Node3D
	add_child(bike)
	bike.transform = Transform3D(Basis(Vector3.UP, 0.5), terrain.ground(Vector2(-2.6, 53.0)) + Vector3.UP * 0.05)


# --- The train over the street ---

func _couple_train() -> void:
	_engine_train = Node3D.new()
	_engine_train.name = "Train"
	add_child(_engine_train)
	var at := 0.0
	var line: Array[String] = ["loco"]
	for index in train_coaches:
		line.append("coach" if index != 1 else "tank_car")
	for title in line:
		var ahead := 5.7 if title == "loco" else 5.7
		at -= ahead if title != "loco" else 0.0
		_draw(_meshes[title], _grunge, Transform3D(Basis(), Vector3(0.0, 0.0, at)), _engine_train)
		at -= 9.1 if title == "loco" else 6.0
	var funnel: Dictionary = _notes["loco"].smoke[0]
	_smoke(_engine_train, _place(funnel.at).origin, 3.2, 300.0)
	_smoke(_engine_train, _place(funnel.at).origin + Vector3(0.0, 1.5, -5.0), 3.8, 300.0)
	var glow := _place(_notes["loco"].glows[0].at).origin
	lights._add_glow(_engine_train, glow, Color(1.0, 0.75, 0.42), 5.0, 0.3)
	add_sound("train", Vector3(0.0, 1.0, -8.0), 1.0, 95.0, _engine_train)
	_engine_train.hide()


## It comes out of the rock on one side of the quarry and goes into the rock on the other.
func _run_train(delta: float) -> void:
	if _engine_train == null:
		return
	if not _engine_train.visible:
		_until_train -= delta
		if _until_train <= 0.0:
			_train_way = -_train_way
			_train_at = -64.0
			_engine_train.show()
		return
	_train_at += delta * train_speed
	_engine_train.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * _train_way), Vector3(_train_at * _train_way, RAILS + sin(_train_at * 1.7) * 0.012, BRIDGE_Z))
	if _train_at > 64.0 + 12.0 + train_coaches * 11.8:
		_engine_train.hide()
		_until_train = train_wait * randf_range(0.7, 1.4)


# --- Oreskos ---

## The city across the plain: everything Granvale is not. Its trains and cars never stop.
func _build_oreskos() -> void:
	_city_look = PaintKit.bare_material(CITY_LOOK, {&"haze_amount": city_haze})
	_traffic_look = PaintKit.bare_material(CITY_LOOK, {&"haze_amount": city_haze * 0.7, &"travels": true})
	var city := _draw(_meshes["oreskos"], _city_look, Transform3D(Basis.from_scale(Vector3.ONE * GranvaleLand.CITY_SIZE), GranvaleLand.CITY))
	city.name = "Oreskos"
	city.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var notes: Dictionary = _notes["oreskos"]
	for one: Dictionary in notes.smoke:
		_smoke(self, _in_city(_place(one.at).origin), one.size, 3000.0)
	var starts: Array[Transform3D] = []
	var rides: Array[Color] = []
	var rails: Array[PackedVector3Array] = []
	for road: Dictionary in notes.solids:
		var from := _in_city(_spot(road.a))
		var to := _in_city(_spot(road.b))
		if road.kind == "train":
			if rails.is_empty() or not rails[-1][-1].is_equal_approx(from):
				rails.append(PackedVector3Array([from]))
			rails[-1].append(to)
			continue
		for way: float in [-1.0, 1.0]:
			var ahead := (to - from).normalized() * way
			var across := ahead.cross(Vector3.UP).normalized()
			var size: float = road.far * CAR_SIZE
			var turn := Basis(ahead, across.cross(ahead), across) * size
			for index in int(from.distance_to(to) / float(road.gap) * city_traffic):
				var lane := across * float(road.wide) * GranvaleLand.CITY_SIZE * _random.randf_range(0.12, 0.38)
				starts.append(Transform3D(turn, (from if way > 0.0 else to) + lane))
				rides.append(Color(_random.randf(), from.distance_to(to) / size, float(road.speed) * _random.randf_range(0.85, 1.15) / size))
	if not starts.is_empty():
		var cars := MultiMesh.new()
		cars.transform_format = MultiMesh.TRANSFORM_3D
		cars.use_custom_data = true
		cars.mesh = _meshes["city_car"]
		cars.instance_count = starts.size()
		for index in starts.size():
			cars.set_instance_transform(index, starts[index])
			cars.set_instance_custom_data(index, rides[index])
		var traffic := MultiMeshInstance3D.new()
		traffic.name = "Traffic"
		traffic.multimesh = cars
		traffic.material_override = _traffic_look
		traffic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		traffic.custom_aabb = AABB(GranvaleLand.CITY + Vector3(-1200.0, -20.0, -200.0), Vector3(2400.0, 200.0, 800.0))
		add_child(traffic)
	# Colored light hangs over the city at night: the dome, the gate, the glass towers and streets full of signs.
	for light: Array in [[Vector3(0.0, 130.0, -10.0), Color("ffb45a"), 150.0], [Vector3(0.0, 24.0, 175.0), Color("ff9a3a"), 80.0], [Vector3(-118.0, 150.0, 0.0), Color("3fe0d8"), 90.0],
			[Vector3(142.0, 130.0, 0.0), Color("ff8a3a"), 90.0], [Vector3(-168.0, 90.0, 0.0), Color("8a6aff"), 80.0], [Vector3(-250.0, 40.0, 110.0), Color("ff4a7a"), 90.0],
			[Vector3(-80.0, 40.0, 130.0), Color("ff4a7a"), 70.0], [Vector3(90.0, 45.0, 130.0), Color("3fe0d8"), 80.0], [Vector3(235.0, 45.0, 100.0), Color("9a6aff"), 90.0], [Vector3(330.0, 40.0, 90.0), Color("ff7a3a"), 80.0]]:
		_halo(_in_city(light[0]), light[1], light[2], 0.1)
		_city_glows.append((get_child(-1) as MeshInstance3D).material_override as ShaderMaterial)
	for index in rails.size() * 2:
		var line := rails[index / 2].duplicate()
		if index % 2 == 1:
			line.reverse()
		var cars: Array[MeshInstance3D] = []
		for car in 6:
			cars.append(_draw(_meshes["city_carriage"], _city_look, Transform3D(), self))
			cars[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_city_trains.append({"line": line, "cars": cars, "at": 250.0 * index, "speed": 30.0 + index * 3.0})


func _in_city(spot: Vector3) -> Vector3:
	return GranvaleLand.CITY + spot * GranvaleLand.CITY_SIZE


func _run_city_train(train: Dictionary, delta: float) -> void:
	var line: PackedVector3Array = train.line
	var whole := 0.0
	for index in line.size() - 1:
		whole += line[index].distance_to(line[index + 1])
	train.at = fposmod(train.at + train.speed * delta, whole + 420.0) # Now and then the line is empty.
	for car in 6:
		var at: float = train.at - car * 20.6 * 1.6
		var drawn: MeshInstance3D = train.cars[car]
		drawn.visible = at > 0.0 and at < whole
		if not drawn.visible:
			continue
		for index in line.size() - 1:
			var long := line[index].distance_to(line[index + 1])
			if at > long:
				at -= long
				continue
			var ahead := (line[index + 1] - line[index]).normalized()
			var across := ahead.cross(Vector3.UP).normalized()
			drawn.global_transform = Transform3D(Basis(ahead, across.cross(ahead), across) * 1.6, line[index] + ahead * at + across * 2.8)
			break
