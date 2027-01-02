class_name GranvaleMap
extends GameMap
## Granvale: a town in the quarry Oreskos was cut from, nailed together over the years from what the
## city threw away. Its story, and what stands in the cuts around it, is in granvale_quarters.gd. Every model comes from the Blender scripts in art/models/granvale. Each model file has a
## list beside it (.json) of what belongs to it: walls to bump into, doors, windows, lamps, smoke and small things.

const MODELS: String = "res://maps/granvale/models/"
const GRUNGE: Shader = preload("res://shaders/grunge.gdshader")
const CITY_LOOK: Shader = preload("res://shaders/city.gdshader")
const GRUNGE_COLORS: CompressedTexture2DArray = preload("res://art/grunge/grunge_color.jpg")
const GRUNGE_BUMPS: CompressedTexture2DArray = preload("res://art/grunge/grunge_bumps.jpg")
const GRUNGE_HEIGHTS: CompressedTexture2DArray = preload("res://art/grunge/grunge_heights.png")
const MECHANIC: String = "res://characters/beatrice/beatrice.tscn"
const WORN: Array[String] = ["vehicles", "shops", "homes", "bridge", "wreckage", "street"] ## Files with worn edges beside them (art/models/granvale/worn.py).
const LONG := 30.0 # Models longer than this are drawn in lengths.
const LENGTH := 16.0
const SKY_GLOW: Shader = preload("res://maps/granvale/sky_glow.gdshader")
const MOTORCYCLE: String = "res://vehicles/motorcycle/motorcycle.tscn"
const BEAM: Shader = preload("res://maps/granvale/beam.gdshader")
## Airships: where on its round each one starts, how wide and how far forward the round is, its height, its way and pace, its size.
const AIRSHIPS: Array[Array] = [[0.5, 300.0, 60.0, 150.0, 1.0, 1.5], [3.4, 400.0, -120.0, 235.0, -0.8, 1.35], [5.0, 260.0, 90.0, 112.0, 1.2, 1.1]]
## Where searchlights stand, in the city's own places.
const SEARCHLIGHTS: Array[Vector3] = [Vector3(-34.0, 84.0, 150.0), Vector3(66.0, 60.0, -10.0), Vector3(-158.0, 96.0, 26.0),
	Vector3(170.0, 90.0, 34.0), Vector3(-330.0, 80.0, 24.0), Vector3(248.0, 70.0, 56.0)]
const RAILS: float = 9.42 ## Height of the rails on the bridge.
const STONE_LINE: float = 11.5 ## Where the old line to the city leaves the quarry.
const SCRAP_SPEED: float = 36.0
const BRIDGE_Z: float = -46.0
const PROP_CELL: float = 32.0 ## Small things this close together are drawn as one.
const CARRIAGE_SIZE: float = 2.1
const CAR_SIZE: float = 1.5 ## The city's cars are drawn larger than life, or nobody would see them.
const SMALL: Array[String] = ["bottle", "jar", "can", "mug", "toolbox", "bucket", "weeds", "stool", "chair"]

## Shops people can enter: model, place, the way it faces (0 south, 90 east), width and depth, height.
const SHOPS: Array[Array] = [
	["garage", Vector2(-27.0, 14.0), 90.0, Vector2(16.0, 12.0), 7.4],
	["workshop", Vector2(-17.0, -12.0), 45.0, Vector2(14.0, 10.0), 7.0],
	["bar", Vector2(21.0, 6.0), -90.0, Vector2(12.0, 9.0), 6.7],
	["store", Vector2(14.0, 26.0), -135.0, Vector2(8.0, 7.0), 3.4],
	["arms", Vector2(15.0, -12.0), -45.0, Vector2(9.0, 6.0), 3.1],
	["tram", Vector2(4.8, -26.0), 180.0, Vector2(2.6, 10.6), 5.4],
]
const SHOP_WHY: Dictionary[String, String] = {
	"garage": "Whatever can still drive is made to, nearest the way out",
	"workshop": "Keeps the great boiler alive, so it stands beside it",
	"bar": "The shift used to be paid here",
	"store": "First door for whoever comes in from the road",
	"arms": "Faces the bridge. Nobody asks what he keeps under the floor",
	"tram": "It carried the quarrymen. It stopped on its rails the day the stone did"}
## Everything else that stands still: model, place, turn, tilt sideways, sunk into the ground.
const THINGS: Array[Array] = [
	["heart", Vector2(0.0, 6.0), 0.0], ["gate", Vector2(0.0, 51.0), 0.0], ["stall", Vector2(11.6, 17.0), -130.0], ["overlook", Vector2(1.5, -93.2), 0.0],
	# Homes along the south lane and the north lane.
	["home_1", Vector2(-13.0, 32.0), 90.0], ["home_0", Vector2(-13.2, 43.0), 92.0], ["home_5", Vector2(-13.4, 54.0), 88.0],
	["home_2", Vector2(12.8, 37.0), -90.0], ["home_6", Vector2(13.4, 48.0), -88.0], ["home_1", Vector2(13.6, 58.0), -94.0],
	["home_6", Vector2(-12.8, -27.0), 90.0], ["home_2", Vector2(-12.6, -37.0), 88.0], ["home_0", Vector2(13.0, -24.6), -90.0], ["home_5", Vector2(13.0, -35.6), -92.0],
	# Those behind them, in a ring, then those that cling to the rim.
	["home_4", Vector2(-41.5, 24.0), 90.0], ["home_3", Vector2(-42.5, 11.0), 95.0], ["home_0", Vector2(-41.0, -4.0), 86.0], ["home_5", Vector2(-34.0, -20.0), 62.0], ["home_3", Vector2(-30.0, -34.0), 30.0],
	["home_1", Vector2(38.0, 27.0), -100.0], ["home_3", Vector2(40.0, 14.0), -90.0], ["home_6", Vector2(41.0, 2.0), -88.0], ["home_4", Vector2(38.0, -11.5), -80.0], ["home_2", Vector2(31.0, -28.0), -46.0],
	["home_4", Vector2(-26.0, 44.0), 150.0], ["home_0", Vector2(27.0, 43.0), -150.0],
	["home_3", Vector2(-58.0, 28.0), 84.0], ["home_1", Vector2(-59.0, 8.0), 95.0], ["home_2", Vector2(-57.0, -14.0), 80.0],
	["home_6", Vector2(60.0, 20.0), -96.0], ["home_5", Vector2(60.0, -4.0), -88.0], ["home_0", Vector2(58.0, 38.0), -110.0],
	# What the mechanic has promised to look at.
	["armored_truck", Vector2(-16.0, 18.6), 64.0], ["pickup", Vector2(-15.4, 9.0), 112.0], ["buggy", Vector2(-19.4, 25.6), 70.0],
	["van", Vector2(27.0, 19.6), 20.0], ["wreck_car", Vector2(-24.6, 27.0), 95.0], ["wreck_truck", Vector2(-32.6, 32.4), 160.0], ["heap_small", Vector2(-34.6, -8.6), 60.0], ["heap_small", Vector2(24.0, -36.0), 220.0],
	# The wreck fields beyond the bridge.
	["big_pipe", Vector2(-17.0, -61.0), 12.0], ["big_pipe", Vector2(-24.6, -67.0), 58.0], ["big_pipe_broken", Vector2(-9.6, -72.0), -24.0],
	["big_pipe_broken", Vector2(-31.0, -58.0), 118.0], ["tank", Vector2(-46.0, -70.0), 30.0], ["tank", Vector2(-41.0, -84.0), 150.0],
	["flare", Vector2(-56.0, -79.0), 0.0], ["digger", Vector2(39.0, -84.0), -52.0], ["crane", Vector2(-20.0, -83.0), 24.0],
	["fallen_tower", Vector2(20.0, -57.0), 104.0], ["tank_car", Vector2(9.0, -67.2), -24.0, 4.0, 0.0], ["coach", Vector2(24.5, -90.0), 74.0, -22.0, 0.9],
	["tank_car", Vector2(47.0, -60.0), 20.0, 0.0, 0.35], ["wreck_car", Vector2(-3.4, -84.0), 40.0], ["wreck_truck", Vector2(20.0, -80.0), 200.0],
	["wreck_car", Vector2(38.4, -66.6), -60.0, 178.0, -1.3], ["heap_big", Vector2(33.0, -64.4), 0.0], ["heap_big", Vector2(-54.0, -58.0), 90.0],
	["heap_big", Vector2(50.0, -88.0), 200.0], ["heap_small", Vector2(-3.0, -61.0), 40.0], ["heap_small", Vector2(-30.0, -76.0), 130.0],
	["heap_small", Vector2(43.0, -56.0), 10.0],
	["pylon", Vector2(-9.0, -91.0), 12.0], ["pylon", Vector2(18.0, -53.4), 12.0], ["pylon", Vector2(-34.0, 57.4), 40.0],
]
## Old drums with a fire inside.
const FIRES: Array[Vector2] = [Vector2(5.4, 23.0), Vector2(29.8, -1.0), Vector2(-7.4, -66.0), Vector2(5.4, -90.6), Vector2(-29.0, -7.0), Vector2(-6.6, -23.0)]

## What drips or smokes, and how far around it the ground is black.
const LEAKS: Dictionary[String, float] = {"pickup": 2.6, "van": 2.6, "armored_truck": 3.4, "buggy": 2.0, "wreck_car": 2.4, "wreck_truck": 3.2, "digger": 6.0, "crane": 4.0,
	"tank": 6.0, "tank_car": 3.6, "heart": 3.6, "pump": 3.4, "winch": 3.0, "flare": 3.0}

## Seconds between trains over the bridge.
@export_range(5.0, 300.0, 5.0) var train_wait: float = 38.0
@export_range(2.0, 25.0, 0.5) var train_speed: float = 9.0
@export_range(0, 8) var train_coaches: int = 4
## Cars on the highways around Oreskos. 0 is none.
@export_range(0.0, 2.0, 0.1) var city_traffic: float = 1.0
## Metres a second for the airships over Oreskos.
@export_range(0.0, 30.0, 0.5) var airship_speed: float = 7.0
## Smoke that hangs over Oreskos, on top of the air between. The city's feet stand deepest in it.
@export_range(0.0, 1.0, 0.02) var city_smog: float = 0.55
## How bright its lights are.
@export_range(0.0, 2.0, 0.05) var city_lights: float = 1.0
## How strongly its searchlights show. They are only lit at night.
@export_range(0.0, 2.0, 0.05) var searchlights: float = 1.0

var _meshes: Dictionary[String, Mesh] = {}
var _notes: Dictionary[String, Dictionary] = {}
var _grunge: ShaderMaterial
var _grunge_edges: ShaderMaterial
var _edges: Dictionary[String, Array] = {} # Strips of each model, long ones in lengths.
var _city_look: ShaderMaterial
var _ship_look: ShaderMaterial
var _traffic_look: ShaderMaterial
var _props: Dictionary[String, Array] = {}
var _solids := StaticBody3D.new()
var _spinning: Array[MeshInstance3D] = []
var _engine_train: Node3D
var _train_wheels: Array[Node3D] = []
var _train_at: float = -40.0
var _train_way: float = 1.0
var _waited: float = 1.0
var _far_train: Node3D
var _scrap_line := Curve3D.new()
var _tunnel: float = 0.0 # How far along the scrap line the rock ends.
var _until_train: float = 6.0
var _city_trains: Array[Dictionary] = []
var _airships: Array[MeshInstance3D] = []
var _beams: ShaderMaterial
var _airship_at: float = 0.0
var _searchlights: MultiMeshInstance3D
var _sky_glow: ShaderMaterial
var _random := RandomNumberGenerator.new()


func _make_land() -> MapLand:
	return GranvaleLand.new(map_seed)


## The ledge above the water is what the quarry left standing.
func _leave_benches(ledges: LandLedges) -> void:
	ledges.add_bench(GranvaleLand.PUMP_BENCH, 11.0, 4.2, GranvaleLand.PUMP_BENCH + Vector2(16.5, 5.0), 4.6)


func _build_landmarks() -> void:
	_random.seed = map_seed
	_grunge = PaintKit.bare_material(GRUNGE, {&"rim_amount": 0.3, &"colors": GRUNGE_COLORS, &"bumps": GRUNGE_BUMPS, &"heights": GRUNGE_HEIGHTS,
			&"shared_surfaces": PaintKit.SURFACES, &"shared_bumps": PaintKit.BUMPS, &"fabrics": PaintKit.FABRICS, &"noise": PaintKit.NOISE})
	_grunge_edges = TownModels.edges_like(_grunge, edge_wear)
	_solids.name = "Solids"
	for file: String in ["props", "works", "town_cities", "town_street", "vehicles", "shops", "homes", "bridge", "wreckage", "street", "city"]:
		_open(file)
		if edge_wear > 0.0 and file in WORN:
			_open_edges(file)
	for shop in SHOPS:
		_open_shop(shop[0], shop[1], shop[2], shop[3], shop[4])
	for thing in THINGS:
		stand(thing[0], thing[1], thing[2], thing[3] if thing.size() > 3 else 0.0, thing[4] if thing.size() > 4 else 0.0)
	add_model("street", Transform3D())
	add_model("bridge", Transform3D(Basis(), Vector3(0.0, 0.0, BRIDGE_Z)))
	terrain.keep_clear(Vector2(0.0, BRIDGE_Z), 12.0, 3.0)
	for index in 9: # A line of pipes from the tanks to the far side of the quarry.
		var spot := Vector2(-49.8 + index * 12.0, -54.6)
		add_model("rack", Transform3D(Basis(), Vector3(spot.x, minf(terrain.ground(spot).y, 0.3) - 0.2, spot.y)))
	GranvaleQuarters.new().build(self)
	_scatter()
	for fire in FIRES:
		light_drum(fire)
	_draw_props()
	_build_oreskos()
	_fill_plain()
	_couple_train()
	add_child(_solids) # Only now: a body already in the world works itself out anew with every box it gets.
	add_mirror(Vector2(0.0, 2.0), Vector3(130.0, 40.0, 130.0))
	_park_motorcycle()
	_add_mechanic()
	add_to_group(&"vistas") # So that `set_night` is called.


func _process(delta: float) -> void:
	for wheel in _spinning:
		wheel.rotate_object_local(Vector3.RIGHT, delta * float(wheel.get_meta(&"speed")))
	_run_train(delta)
	if _far_train != null and _engine_train != null:
		_run_far_train()
	for train in _city_trains:
		_run_city_train(train, delta)
	_fly_airships(delta)


## Called by Atmosphere: above 0 when the stars are out.
func set_night(stars: float) -> void:
	var night := clampf(stars, 0.0, 1.0)
	_grunge.set_shader_parameter(&"glow", lerpf(0.8, 1.25, night))
	for look: ShaderMaterial in [_city_look, _ship_look, _traffic_look]:
		look.set_shader_parameter(&"night", night)
	_sky_glow.set_shader_parameter(&"strength", 0.16 * night * city_lights)
	_searchlights.visible = night > 0.5 and searchlights > 0.0
	_beams.set_shader_parameter(&"strength", 0.06 * searchlights * smoothstep(0.5, 1.0, night))


## Called by Atmosphere: the color of the air between here and the city.
func set_air(color: Color, _thick: float) -> void:
	for look: ShaderMaterial in [_city_look, _ship_look, _traffic_look]:
		look.set_shader_parameter(&"air_color", color)


## Cliffs all around, and an unseen fence along the drop.
func _lay_cliffs(cliffs: MapCliffs) -> void:
	cliffs.add_all()
	add_fence(terrain.trace(terrain.from_drop, 1.6, 3.0)[0])


# --- Models and what belongs to them ---

func _open(file: String) -> void:
	var folder := "res://props/towns/" if file in ["props", "works", "town_street", "town_cities"] else MODELS # Every town uses those.
	file = file.trim_prefix("town_")
	var scene := (load(folder + file + ".glb") as PackedScene).instantiate()
	for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(found.name)] = found.mesh
	scene.free()
	var lists: Dictionary = (load(folder + file + ".json") as JSON).data
	for title: String in lists:
		_notes[title] = lists[title]


func _open_edges(file: String) -> void:
	var scene := (load(MODELS + file + "_edges.glb") as PackedScene).instantiate()
	for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_edges[String(found.name).trim_suffix("_edges")] = _in_lengths(found.mesh)
	scene.free()


## Places are written as twelve numbers: the three axes, then the spot.
func _place(numbers: Array) -> Transform3D:
	var n := PackedFloat32Array(numbers)
	return Transform3D(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), Vector3(n[6], n[7], n[8]), Vector3(n[9], n[10], n[11]))


## Something on the ground. Beyond `reach` metres it is not drawn: use it where rock hides it by then. 0 is always.
func stand(title: String, spot: Vector2, turn: float, tilt: float = 0.0, sunk: float = 0.0, reach: float = 0.0) -> void:
	var foot := terrain.ground(spot)
	var basis_here := Basis(Vector3.UP, deg_to_rad(turn)) * Basis(Vector3.BACK, deg_to_rad(tilt))
	add_model(title, Transform3D(basis_here, foot - Vector3.UP * sunk), null, reach)
	_clear_under(title, spot, turn)
	if LEAKS.has(title):
		add_stain(spot, LEAKS[title], 0.75)


## A home on its plot in the Shelves, level, its middle in the middle of the plot.
func stand_home(plot: Settlement.Plot, reach: float) -> void:
	var box := _meshes[plot.model].get_aabb()
	var off := Vector2(box.get_center().x, box.get_center().z)
	var spot := plot.out(-off)
	add_model(plot.model, Transform3D(Basis(Vector3.UP, deg_to_rad(plot.turn)), Vector3(spot.x, plot.level, spot.y)), null, reach)
	_clear_under(plot.model, spot, plot.turn)


## The same model many times over, drawn at once.
func draw_many(title: String, places: Array, reach: float) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _meshes[title]
	many.instance_count = places.size()
	for index in places.size():
		many.set_instance_transform(index, places[index])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = "Many" + title.to_pascal_case()
	drawn.multimesh = many
	drawn.material_override = _grunge
	drawn.visibility_range_end = reach
	add_child(drawn)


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
	shop.why = SHOP_WHY[title]
	add_model(title, shop.transform, shop)
	_clear_under(title, spot, turn)


func _draw(mesh: Mesh, look: Material, place: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	return PaintKit.add_mesh(parent, mesh, look, place)


## Long models such as the street in lengths, so that a lamp's shadows draw only the part beside it.
func _in_lengths(mesh: ArrayMesh) -> Array[ArrayMesh]:
	var size := mesh.get_aabb().size
	if maxf(size.x, size.z) < LONG or mesh.surface_get_array_len(0) < 20000:
		return [mesh]
	return PaintKit.in_tiles(mesh, LENGTH)


func add_model(title: String, place: Transform3D, shop: GranvaleShop = null, reach: float = 0.0) -> void:
	var pieces := _in_lengths(_meshes[title])
	var drawn := _draw(pieces[0], _grunge, place)
	drawn.visibility_range_end = reach
	drawn.name = title.capitalize().replace(" ", "")
	for piece: Mesh in pieces.slice(1):
		_draw(piece, _grunge, Transform3D.IDENTITY, drawn).visibility_range_end = reach
	if title == "coach":
		drawn.set_instance_shader_parameter(&"carriage", -1.0) # Nobody has lit a lamp in the wrecked one for years.
	for strips: Mesh in _edges.get(title, []):
		TownModels.lay_edges(self, strips, _grunge_edges, place, place.origin)
	var notes: Dictionary = _notes.get(title, {})
	for one: Dictionary in notes.get("solids", []):
		add_block(place * _place(one.at), one.size)
	for one: Dictionary in notes.get("puts", []):
		add_model(one.kind, place * _place(one.at))
	for one: Dictionary in notes.get("props", []):
		drop(one.kind, place * _place(one.at), Color(one.color as String))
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
func add_block(place: Transform3D, size: Array) -> void:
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

func drop(kind: String, place: Transform3D, color: Color = Color("bcbcbc")) -> void:
	var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / PROP_CELL).floor())
	var key := "%s %d %d" % [kind, cell.x, cell.y]
	if not _props.has(key):
		_props[key] = []
	_props[key].append([place, color])
	for one: Dictionary in _notes.get(kind, {}).get("solids", []):
		var size: Array = one.size
		var scale_here := place.basis.get_scale().x
		add_block(place * _place(one.at), [size[0] * scale_here, size[1] * scale_here, size[2] * scale_here])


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
	var walls: Array[Vector2] = [Vector2(-8.0, 37.6), Vector2(-8.2, 48.6), Vector2(8.0, 42.8), Vector2(8.2, 53.4), Vector2(-19.4, 8.0), Vector2(-20.0, 20.4), Vector2(-8.0, -20.8),
		Vector2(-8.0, -31.6), Vector2(8.0, -29.8), Vector2(8.6, -40.6), Vector2(22.4, 17.0), Vector2(27.6, 3.0), Vector2(27.6, -8.0), Vector2(34.0, 20.6), Vector2(34.8, 8.4), Vector2(34.6, -4.4), Vector2(31.0, -20.0),
		Vector2(-35.0, 4.0), Vector2(-35.4, 17.0), Vector2(-27.6, -14.0), Vector2(-26.0, -26.0), Vector2(20.0, 31.0), Vector2(9.0, 28.6), Vector2(-20.0, 34.4), Vector2(20.6, -17.0), Vector2(8.4, -5.6)]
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
	drop(kind, place, paints[_random.randi() % paints.size()] if kind in ["drum", "gas_bottle"] else Color("bcbcbc"))
	if kind == "crate" and _random.randf() < 0.4:
		drop("crate", place * Transform3D(Basis(Vector3.UP, 0.4) * 0.75, Vector3.UP * 0.81))


## Whether a small thing here would stay out of shops, doorways and the middle of the street.
func _is_free(spot: Vector2, in_street: bool = false) -> bool:
	if not in_street and (absf(spot.x) < 3.6 and spot.y > -50.0 or spot.distance_to(GranvaleLand.YARD) < 8.0):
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


func light_drum(spot: Vector2) -> void:
	var foot := terrain.ground(spot)
	terrain.keep_clear(spot, 3.0, 1.0)
	var drum := _draw(_meshes["drum"], _grunge, Transform3D(Basis(), foot - Vector3.UP * 0.04))
	drum.name = "FireDrum"
	add_stain(spot, 1.6, 0.9)
	add_sound("fire", foot + Vector3.UP * 0.9, 0.85, 15.0)
	add_block(Transform3D(Basis(), foot + Vector3.UP * 0.45), [0.5, 0.9, 0.5])
	lights._add_flame(self, foot + Vector3.UP * 0.86, Vector2(0.75, 1.0))
	lights._add_embers(self, foot + Vector3.UP * 1.0, 18, MapLights.FIRELIGHT, 2.8, 0.2)
	_halo(foot + Vector3.UP * 1.3, MapLights.FIRELIGHT, 2.0, 0.14)
	lights._add_omni(self, foot + Vector3.UP * 1.7, MapLights.FIRELIGHT, 2.3, 11.0, 0.14)


func _park_motorcycle() -> void:
	var bike := (load(MOTORCYCLE) as PackedScene).instantiate() as Node3D
	add_child(bike)
	bike.transform = Transform3D(Basis(Vector3.UP, 0.5), terrain.ground(Vector2(-3.0, 46.0)) + Vector3.UP * 0.05)


## Beatrice has the engineering hall to herself: an engine on a stand, and a bench under the window. The places
## are measured inside the workshop, whose model has the engine and bench to match (shops.py).
func _add_mechanic() -> void:
	var hall := (buildings.get_node("Workshop") as Node3D).transform
	var mechanic := Helper.new()
	mechanic.name = "Beatrice"
	mechanic.character = load(MECHANIC)
	mechanic.title = "Beatrice"
	mechanic.add_station(&"engine", hall * Transform3D(Basis(), Vector3(2.3, 0.1, 0.72)), ["spanner"])
	mechanic.add_station(&"bench", hall * Transform3D(Basis(Vector3.UP, PI), Vector3(4.2, 0.1, 3.48)), ["spanner", "part"])
	mechanic.way.append(hall * Vector3(3.2, 0.1, 2.3))
	add_child(mechanic)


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
		var car := _draw(_meshes[title], _grunge, Transform3D(Basis(), Vector3(0.0, 0.0, at)), _engine_train)
		if title == "coach":
			car.set_instance_shader_parameter(&"carriage", 1.0)
		at -= 9.1 if title == "loco" else 6.0
	var funnel: Dictionary = _notes["loco"].smoke[0]
	_smoke(_engine_train, _place(funnel.at).origin, 3.2, 300.0)
	_smoke(_engine_train, _place(funnel.at).origin + Vector3(0.0, 1.5, -5.0), 3.8, 300.0)
	var glow := _place(_notes["loco"].glows[0].at).origin
	_engine_train.set_meta(&"travels", true)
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
	for car: Node3D in _engine_train.get_children(): # Inside the rock nobody sees it, but beyond the rock somebody could.
		if car is MeshInstance3D:
			car.visible = absf(_train_at + car.position.z) < 74.0
	_engine_train.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * _train_way), Vector3(_train_at * _train_way, RAILS + sin(_train_at * 1.7) * 0.012, BRIDGE_Z))
	if _train_at > 64.0 + 12.0 + train_coaches * 11.8:
		_engine_train.hide()
		_until_train = train_wait * randf_range(0.7, 1.4)
		if _train_way > 0.0 and _far_train != null: # To the city and back.
			_until_train = maxf(_until_train, _scrap_line.get_baked_length() * 2.0 / SCRAP_SPEED)
		_waited = _until_train


# --- Oreskos ---

func _halo(place: Vector3, color: Color, size: float, strength: float) -> void:
	lights._add_glow(self, place, color, size, strength)


func _in_smog(more: Dictionary[StringName, Variant]) -> Dictionary[StringName, Variant]:
	more.merge({&"smog": city_smog, &"lights": city_lights, &"ground_level": GranvaleLand.CITY.y})
	return more


## What stands on the plain, in the order it was needed. The stone line runs dead straight from the foot of the Incline to the
## city, and everything grew beside it: first the yards that waited for stone, then works that burned and baked, then the
## rows where their workers lived, closer together the nearer the city. They also tell the eye how far away it is.
func _fill_plain() -> void:
	var places: Dictionary[String, Array] = {}
	var put := func(kind: String, spot: Vector2, turned: float, size: float) -> void:
		places.get_or_add(kind, []).append([spot, turned, size])
	for index in 34: # The causeway of the stone line. Three stretches were carried off for their brick.
		if index not in [4, 11, 12]:
			put.call("line_deck", Vector2(STONE_LINE, -185.0 - index * 40.0), 0.0, 1.0)
	for index in 12: # Power for the pumps that were to keep the Deep Cut dry. The wires have been dead since.
		put.call("pylon", Vector2(-58.0 - index * 14.0, -215.0 - index * 98.0), 0.14, 2.4)
	for index in 9: # The waiting yard: blocks nobody fetched, and the cranes to load them.
		put.call("stones", Vector2(STONE_LINE + 26.0 + (index % 3) * 13.0, -205.0 - (index / 3) * 12.0), 0.1 * (index % 4), 1.5)
	for index in 2:
		put.call("crane", Vector2(STONE_LINE + 18.0, -232.0 - index * 54.0), PI * 0.5, 1.6)
	for index in 6: # Brickworks, west: they baked the clay the quarry had no use for.
		put.call("heap_big", Vector2(-70.0 - (index % 2) * 34.0, -400.0 - (index / 2) * 30.0), index * 1.1, 1.7)
		if index < 4:
			put.call("flare", Vector2(-44.0, -396.0 - index * 24.0), 0.0, 1.9)
	for index in 15: # Gasworks, east: tanks in rows, as tanks stand.
		put.call("tank", Vector2(STONE_LINE + 60.0 + (index % 5) * 30.0, -610.0 - (index / 5) * 32.0), 0.0, 2.2)
	for index in 10: # Its main runs beside the line, all the way in.
		put.call("big_pipe", Vector2(STONE_LINE + 22.0, -640.0 - index * 40.0), PI * 0.5, 2.0)
	for row in 9: # Workers' rows, on both sides of the line, longer toward the city.
		for side: float in [-1.0, 1.0]:
			for index in 4 + row:
				put.call("home_%d" % (3 + (row + index) % 4), Vector2(STONE_LINE + side * (52.0 + index * 23.0), -880.0 - row * 52.0), PI * 0.5 * (1.0 - side), 1.7)
			if row % 3 == 1:
				put.call("flare", Vector2(STONE_LINE + side * (70.0 + row * 24.0), -905.0 - row * 52.0), 0.0, 2.6)
	_draw_places(places)
	_build_scrap_line()
	for suburb: Array in [["steam", Vector3(-560.0, 0.0, -1620.0), 0.5, 0.95], ["brass", Vector3(520.0, 0.0, -1660.0), -0.4, 0.9]]:
		# Below the towers: the smoky quarter that sends the scrap, and the one that pretends not to smell it.
		var at: Vector3 = suburb[1]
		var part := _draw(_meshes[suburb[0]], _city_look, Transform3D(Basis(Vector3.UP, suburb[2]) * float(suburb[3]), Vector3(at.x, GranvaleLand.CITY.y, at.z)))
		part.name = "Quarter" + String(suburb[0]).to_pascal_case()
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The line that still runs: from the smoky quarter over the plain into the cliff, and through the rock to the bridge.
func _build_scrap_line() -> void:
	_scrap_line.bake_interval = 4.0
	for one: Array in [[Vector3(214.0, RAILS, -88.0), Vector3(0.0, 0.0, -70.0)], [Vector3(250.0, RAILS, -420.0), Vector3(20.0, 0.0, -160.0)],
			[Vector3(160.0, RAILS, -980.0), Vector3(-70.0, 0.0, -200.0)], [Vector3(-330.0, RAILS, -1560.0), Vector3(-160.0, 0.0, -90.0)]]:
		_scrap_line.add_point(one[0], -one[1], one[1])
	var decks: Array[Transform3D] = []
	var piers: Array[Transform3D] = []
	var count := int(_scrap_line.get_baked_length() / 40.0)
	for index in count:
		var here := _on_scrap_line(index * 40.0 + 20.0)
		decks.append(here.translated(Vector3.DOWN * 0.35))
		var foot := _on_scrap_line(index * 40.0 + 40.0)
		var deep := foot.origin.y - 2.0 - terrain.height_at(foot.origin.x, foot.origin.z) + 3.0
		if deep > 4.0:
			piers.append(Transform3D(foot.basis * Basis.from_scale(Vector3(1.0, deep, 1.0)), foot.origin + Vector3.DOWN * 2.0))
	draw_many("line_deck", decks, 0.0)
	draw_many("line_pier", piers, 0.0)
	for step in 40: # The tunnel begins where the cliff does.
		var mouth := _on_scrap_line(step * 2.0)
		if terrain.height_at(mouth.origin.x, mouth.origin.z) < RAILS + 8.0:
			add_model("portal", mouth.translated_local(Vector3(0.0, 0.0, -2.0)).rotated_local(Vector3.UP, PI))
			_tunnel = step * 2.0 - 6.0
			break
	_far_train = Node3D.new()
	_far_train.name = "FarTrain"
	add_child(_far_train)
	for index in 9:
		var car := _draw(_meshes["loco" if index == 0 else ("tank_car" if index % 3 == 0 else "coach")], _grunge, Transform3D(), _far_train)
		car.set_meta(&"behind", index * 12.4)


func _on_scrap_line(far: float) -> Transform3D:
	var spot := _scrap_line.sample_baked(far)
	return Transform3D(Basis.looking_at(_scrap_line.sample_baked(far + 2.0) - _scrap_line.sample_baked(far - 2.0)), spot)


## The same train that crosses the pit can be seen on the plain before it comes and after it has gone.
func _run_far_train() -> void:
	var is_out := not _engine_train.visible and _train_way > 0.0
	_far_train.visible = is_out
	if not is_out:
		return
	var coming := _until_train < _waited * 0.5
	var far := _tunnel + (_until_train if coming else _waited - _until_train) * SCRAP_SPEED
	for car: MeshInstance3D in _far_train.get_children():
		var at := far + (1.0 if coming else -1.0) * float(car.get_meta(&"behind"))
		car.visible = at > _tunnel and at < _scrap_line.get_baked_length() - 4.0
		if car.visible:
			car.transform = _on_scrap_line(at)
			if coming:
				car.transform = car.transform.rotated_local(Vector3.UP, PI)


## Each block of the plain on its own: then those behind the camera are not drawn, and those far off take a simpler version.
func _draw_places(places: Dictionary[String, Array]) -> void:
	var blocks: Dictionary[Array, Array] = {}
	for kind in places:
		for one: Array in places[kind]:
			blocks.get_or_add([kind, ((one[0] as Vector2) / 160.0).floor()], []).append(one)
	for block in blocks:
		var kind: String = block[0]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _meshes[kind]
		many.instance_count = blocks[block].size()
		for index in blocks[block].size():
			var one: Array = blocks[block][index]
			many.set_instance_transform(index, Transform3D(Basis(Vector3.UP, one[1]) * float(one[2]), terrain.ground(one[0]) + Vector3.UP * (1.5 if kind == "line_deck" else -0.6)))
		var drawn := MultiMeshInstance3D.new()
		drawn.name = "Plain" + kind.to_pascal_case()
		drawn.multimesh = many
		drawn.material_override = _grunge
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drawn)


## The city across the plain: everything Granvale is not. Its trains and cars never stop.
func _build_oreskos() -> void:
	_city_look = PaintKit.bare_material(CITY_LOOK, _in_smog({}))
	_traffic_look = PaintKit.bare_material(CITY_LOOK, _in_smog({&"travels": true}))
	var city := _draw(_meshes["oreskos"], _city_look, Transform3D(Basis.from_scale(Vector3.ONE * GranvaleLand.CITY_SIZE), GranvaleLand.CITY))
	city.name = "Oreskos"
	city.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var notes: Dictionary = _notes["oreskos"]
	for one: Dictionary in notes.smoke:
		_smoke(self, _in_city(_place(one.at).origin), one.size * 1.7, 6000.0)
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
		traffic.custom_aabb = AABB(GranvaleLand.CITY + Vector3(-2700.0, -80.0, -300.0), Vector3(5400.0, 400.0, 1700.0))
		add_child(traffic)
	# At night the whole city lights the smoke behind it, so its towers stand dark and clear against a soft glow.
	_sky_glow = PaintKit.bare_material(SKY_GLOW, {})
	var glow := QuadMesh.new()
	glow.size = Vector2(4600.0, 1500.0)
	_draw(glow, _sky_glow, Transform3D(Basis(), GranvaleLand.CITY + Vector3(0.0, 120.0, -520.0))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for index in rails.size() * 2:
		var line := rails[index / 2].duplicate()
		if index % 2 == 1:
			line.reverse()
		var cars: Array[MeshInstance3D] = []
		for car in 6:
			cars.append(_draw(_meshes["city_carriage"], _city_look, Transform3D(), self))
			cars[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_city_trains.append({"line": line, "cars": cars, "at": 250.0 * index, "speed": 44.0 + index * 4.0})
	_ship_look = PaintKit.bare_material(CITY_LOOK, _in_smog({&"floodlit": 0.1}))
	for index in AIRSHIPS.size():
		var ship := _draw(_meshes["airship"], _ship_look, Transform3D())
		ship.name = "Airship%d" % (index + 1)
		ship.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_airships.append(ship)
		for one: Dictionary in _notes["airship"].turns:
			var screw := _draw(_meshes[one.kind], _ship_look, _place(one.at).scaled_local(Vector3.ONE * float(one.size)), ship)
			screw.set_meta(&"speed", float(one.speed))
			screw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_spinning.append(screw)
	_light_the_sky()


## They glide in front of the towers and come back higher up behind them.
func _fly_airships(delta: float) -> void:
	_airship_at += delta * airship_speed
	for index in _airships.size():
		var way: Array = AIRSHIPS[index]
		var angle: float = _airship_at / float(way[1]) * float(way[4]) + float(way[0])
		var spot := Vector3(sin(angle) * way[1], way[3] + sin(angle * 3.0) * 6.0, way[2] + cos(angle) * 110.0)
		var ahead := (Vector3(cos(angle) * way[1], 0.0, -sin(angle) * 110.0) * signf(way[4])).normalized()
		_airships[index].transform = Transform3D(Basis(ahead, Vector3.UP, ahead.cross(Vector3.UP)) * float(way[5]), _in_city(spot))


## Searchlights that sweep the sky from rooftops, the gate and the foot of the dome.
func _light_the_sky() -> void:
	var cone := CylinderMesh.new()
	cone.bottom_radius = 1.2
	cone.top_radius = 15.0
	cone.height = 420.0
	cone.radial_segments = 20
	cone.rings = 6
	cone.cap_top = false
	cone.cap_bottom = false
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = _standing_on_its_foot(cone)
	many.instance_count = SEARCHLIGHTS.size()
	for index in SEARCHLIGHTS.size():
		many.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * GranvaleLand.CITY_SIZE), _in_city(SEARCHLIGHTS[index])))
		many.set_instance_color(index, Color("fff0cc") if index % 3 != 1 else Color("bff2ec"))
		many.set_instance_custom_data(index, Color(index * 0.381, 0.09 + 0.02 * (index % 4), 0.42 + 0.06 * (index % 3), 0.8 + 0.15 * (index % 3)))
	_beams = PaintKit.bare_material(BEAM, {})
	var drawn := MultiMeshInstance3D.new()
	drawn.name = "Searchlights"
	drawn.multimesh = many
	drawn.material_override = _beams
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.hide()
	_searchlights = drawn
	drawn.custom_aabb = AABB(GranvaleLand.CITY + Vector3(-1500.0, -40.0, -800.0), Vector3(3000.0, 1500.0, 1700.0))
	add_child(drawn)


## The same shape, moved up so that it turns about its lower end.
func _standing_on_its_foot(shape: PrimitiveMesh) -> ArrayMesh:
	var parts := shape.get_mesh_arrays()
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	for index in points.size():
		points[index].y += 210.0
	parts[Mesh.ARRAY_VERTEX] = points
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


func _in_city(spot: Vector3) -> Vector3:
	return GranvaleLand.CITY + spot * GranvaleLand.CITY_SIZE


func _run_city_train(train: Dictionary, delta: float) -> void:
	var line: PackedVector3Array = train.line
	var whole := 0.0
	for index in line.size() - 1:
		whole += line[index].distance_to(line[index + 1])
	train.at = fposmod(train.at + train.speed * delta, whole + 420.0) # Now and then the line is empty.
	for car in 6:
		var at: float = train.at - car * 20.6 * CARRIAGE_SIZE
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
			drawn.global_transform = Transform3D(Basis(ahead, across.cross(ahead), across) * CARRIAGE_SIZE, line[index] + ahead * at + across * 1.75 * CARRIAGE_SIZE)
			break
