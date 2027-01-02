class_name TownModels
extends Node3D
## Buildings, street furniture and far cities that were modeled whole in Blender (props/towns, made by art/models/town), for
## styles that name a `town`. Such a house is not a box with things nailed to it: its floors slide, its corners are cut or
## round, and its roof belongs to it. Each set has a list beside it that says where its doors, windows, lamps and solid
## parts are. MapBuildings makes one of these when a style needs it: `buildings.town_models()`.

const FOLDER: String = "res://props/towns/"
const GRUNGE: Shader = preload("res://shaders/grunge.gdshader")
const GRUNGE_COLORS: CompressedTexture2DArray = preload("res://art/grunge/grunge_color.jpg")
const GRUNGE_BUMPS: CompressedTexture2DArray = preload("res://art/grunge/grunge_bumps.jpg")
const GRUNGE_HEIGHTS: CompressedTexture2DArray = preload("res://art/grunge/grunge_heights.png")
const EDGES: Shader = preload("res://shaders/grunge_edges.gdshader")
const EDGE_MARKS: CompressedTexture2DArray = preload("res://art/grunge/edges.png")
const EDGES_SEEN: float = 40.0 ## Metres from the nearest wall where chips and rust have faded out, as EDGE_TO in the shader.
const PROP_CELL: float = 32.0 ## Small things this close together are drawn as one.
const PROPS_SEEN: float = 42.0
const TURNS_SEEN: float = 45.0
const MOST_LIGHTS: int = 38
## Kinds of model for each BuildStyle.Purpose. The first that fits is taken.
const KINDS: Dictionary[int, Array] = {
	BuildStyle.Purpose.HOME: ["home", "small"], BuildStyle.Purpose.SHOP: ["shop", "home", "small"], BuildStyle.Purpose.INN: ["large", "shop", "home"],
	BuildStyle.Purpose.WORKS: ["works", "shop", "home"], BuildStyle.Purpose.STORE: ["shop", "small"], BuildStyle.Purpose.HALL: ["large", "works", "home"]}

static var _notes: Dictionary[String, Dictionary] = {} # Everything in the lists, by set.

## How often each model stands on this map already, so that neighbors differ.
var used: Dictionary[String, int] = {}
## Where street lamps stand, so that no two stand together.
var lamps: PackedVector2Array = []

var _map: GameMap
var _meshes: Dictionary[String, Dictionary] = {}
var _looks: Dictionary[BuildStyle, ShaderMaterial] = {}
var _edge_looks: Dictionary[BuildStyle, ShaderMaterial] = {}
var _props: Dictionary[Array, Array] = {} # Kind, square and look, to where and in what color.
var _solids := StaticBody3D.new()
var _spinning: Array[MeshInstance3D] = []


func build(map: GameMap) -> void:
	_map = map
	name = "TownModels"
	add_to_group(&"vistas") # So that `set_night` and `set_air` are called.


# --- Asking about models, also before there is a map ---

static func notes(file: String) -> Dictionary:
	if not _notes.has(file):
		_notes[file] = (load(FOLDER + file + ".json") as JSON).data
	return _notes[file]


## What the ground floor of a model covers, in its own metres.
static func box_of(file: String, title: String) -> Rect2:
	var box: Array = notes(file)[title].box
	return Rect2(box[0], box[1], box[2] - box[0], box[3] - box[1])


## The model that suits a household best: by what it is for, how rich it is, and which stand here already. `room` is the largest
## plan allowed, or zero for any. If nothing fits, the smallest there is.
static func choose(file: String, purpose: BuildStyle.Purpose, wealth: float, room: Vector2, taken: Dictionary, luck: float) -> String:
	var kinds: Array = KINDS[purpose].duplicate()
	if purpose == BuildStyle.Purpose.HOME and wealth < 0.4:
		kinds.reverse()
	elif purpose == BuildStyle.Purpose.HOME and wealth > 0.8:
		kinds.push_front("large")
	var smallest := ""
	for kind: String in kinds + ["small"]:
		var best := ""
		var least := INF
		var index := 0
		for title: String in notes(file):
			var size := box_of(file, title).size
			if smallest == "" or size.x * size.y < box_of(file, smallest).get_area():
				smallest = title
			if not title.begins_with(kind) or (room != Vector2.ZERO and (size.x > room.x or size.y > room.y)):
				continue
			index += 1
			var cost: float = float(taken.get(title, 0)) + absf(fposmod(index * 0.618 + luck, 1.0)) * 0.9
			if cost < least:
				least = cost
				best = title
		if best != "":
			return best
	return smallest


## Places are written as twelve numbers: the three axes, then the spot.
static func place_of(numbers: Array) -> Transform3D:
	var n := PackedFloat32Array(numbers)
	return Transform3D(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), Vector3(n[6], n[7], n[8]), Vector3(n[9], n[10], n[11]))


func mesh(file: String, title: String) -> Mesh:
	if not _meshes.has(file):
		_meshes[file] = {}
		var scene := (load(FOLDER + file + ".glb") as PackedScene).instantiate()
		for found: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[file][String(found.name)] = found.mesh
		scene.free()
	return _meshes[file].get(title)


## The material of everything in a style: the same models can be sooty or spotless.
func look_of(style: BuildStyle) -> ShaderMaterial:
	if not _looks.has(style):
		_looks[style] = PaintKit.bare_material(GRUNGE, {&"rim_amount": 0.3, &"colors": GRUNGE_COLORS, &"bumps": GRUNGE_BUMPS, &"heights": GRUNGE_HEIGHTS,
				&"shared_surfaces": PaintKit.SURFACES, &"shared_bumps": PaintKit.BUMPS, &"fabrics": PaintKit.FABRICS, &"noise": PaintKit.NOISE,
				&"dust": style.grime * 0.45, &"dust_color": _map.colors.earth_color.lerp(Color("9a8a74"), 0.5), &"plaster_wear": 0.15 + style.grime * 0.65,
				&"crumble": maxf(style.grime - 0.2, 0.0) * 0.55, &"soot": style.grime})
	return _looks[style]


## The same material for the strips along the edges of a building (art/models/town/edges.py). Every style is worn alike,
## clean ones too: the owner's choice.
func edge_look_of(style: BuildStyle) -> ShaderMaterial:
	if not _edge_looks.has(style):
		_edge_looks[style] = edges_like(look_of(style), _map.edge_wear)
	return _edge_looks[style]


## The material of sooty models, as in Granvale.
static func plain_look() -> ShaderMaterial:
	return PaintKit.bare_material(GRUNGE, {&"rim_amount": 0.3, &"colors": GRUNGE_COLORS, &"bumps": GRUNGE_BUMPS, &"heights": GRUNGE_HEIGHTS,
			&"shared_surfaces": PaintKit.SURFACES, &"shared_bumps": PaintKit.BUMPS, &"fabrics": PaintKit.FABRICS, &"noise": PaintKit.NOISE})


## The material of strips that lie on walls drawn with `look`, a material of shaders/grunge.gdshader.
static func edges_like(look: ShaderMaterial, wear: float) -> ShaderMaterial:
	var worn := look.duplicate() as ShaderMaterial
	worn.shader = EDGES
	worn.set_shader_parameter(&"edges", EDGE_MARKS)
	worn.set_shader_parameter(&"edge_wear", wear)
	return worn


## Lays the strips of one building over it. `spot` is where it stands on the map, and decides how much it has been through.
static func lay_edges(parent: Node3D, strips: Mesh, look: ShaderMaterial, place: Transform3D, spot: Vector3) -> void:
	var laid := PaintKit.add_mesh(parent, strips, look, place)
	laid.name = "WornEdges"
	laid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laid.layers = WaterMirror.UNREFLECTED
	laid.lod_bias = 16.0 # Simpler versions would leave the wall.
	laid.visibility_range_end = EDGES_SEEN + strips.get_aabb().size.length() * 0.5
	laid.set_instance_shader_parameter(&"age", absi(hash(Vector2(spot.x, spot.z).round())) % 100 / 100.0)


# --- Putting them down ---

## One model with everything that belongs to it. `parent` holds it, `body` its solid parts, both in the world's own metres
## unless `within` says where they stand.
func raise(file: String, title: String, place: Transform3D, style: BuildStyle, parent: Node3D = self, body: StaticBody3D = _solids, within: Transform3D = Transform3D()) -> void:
	var look := look_of(style)
	var drawn := PaintKit.add_mesh(parent, mesh(file, title), look, place)
	drawn.name = title.to_pascal_case()
	var worn := mesh(file, title + "_edges") if _map.edge_wear > 0.0 else null
	if worn != null:
		lay_edges(parent, worn, edge_look_of(style), place, (within * place).origin)
	var list: Dictionary = notes(file)[title]
	var world := within * place
	for one: Dictionary in list.get("solids", []):
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(one.size[0], 0.02), maxf(one.size[1], 0.02), maxf(one.size[2], 0.02))
		PaintKit.add_shape(body, shape, (place * place_of(one.at)).orthonormalized())
	for one: Dictionary in list.get("props", []):
		_drop(one.kind, world * place_of(one.at), Color(one.color as String), style)
	for one: Dictionary in list.get("turns", []):
		var wheel := PaintKit.add_mesh(self, mesh("props", one.kind), look, world * place_of(one.at) * Transform3D(Basis.from_scale(Vector3(1.0, 2.0, 2.0) * float(one.size)), Vector3.ZERO))
		wheel.set_meta(&"speed", float(one.speed))
		wheel.visibility_range_end = TURNS_SEEN
		_spinning.append(wheel)
	# One real light for each house, and as many street lamps as the map can bear. The others only glow.
	var spare := MOST_LIGHTS - _map.lights.lit.size() - (_map.buildings.all.size() if file == "street" else 0)
	for one: Dictionary in list.get("lamps", []).slice(0, 1 if spare > 0 else 0):
		_map.lights._add_omni(self, (world * place_of(one.at)).origin + Vector3.DOWN * (0.0 if file == "street" else 0.5), Color(one.color as String), one.power, one.reach, one.flicker)
	for one: Dictionary in list.get("glows", []):
		_map.lights._add_glow(self, (world * place_of(one.at)).origin, Color(one.color as String), one.size, 0.14)
	for one: Dictionary in list.get("smoke", []):
		smoke((world * place_of(one.at)).origin, one.size)
	for one: Dictionary in list.get("windows", []):
		_glaze(world * place_of(one.at), one, style.bare_glass)


## Something of the street on the ground, such as `stand("steam_lamp", ...)`. `turn` is in degrees.
func stand(title: String, spot: Vector2, turn: float, style: BuildStyle) -> void:
	var here := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), _map.terrain.ground(spot))
	raise("street", title, here, style)
	var box := box_of("street", title)
	_map.terrain.keep_clear(spot, 3.4, box.size.length() * 0.5 + 0.3)


func has_piece(title: String) -> bool:
	return notes("street").has(title)


## A street lamp, unless another stands within `apart` metres.
func stand_lamp(spot: Vector2, turn: float, style: BuildStyle, apart: float = 8.0) -> bool:
	for other in lamps:
		if other.distance_to(spot) < apart:
			return false
	lamps.append(spot)
	stand(style.town + "_lamp", spot, turn - (90.0 if style.town == "future" else 0.0), style)
	return true


## Many of one model far away, without windows, lamps or anything to bump into.
func scatter(file: String, title: String, places: Array[Transform3D], style: BuildStyle, seen: float = 0.0, shadows: bool = false) -> void:
	if places.is_empty():
		return
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh(file, title)
	many.instance_count = places.size()
	for index in places.size():
		many.set_instance_transform(index, places[index])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = "Many" + title.to_pascal_case()
	drawn.multimesh = many
	drawn.material_override = look_of(style)
	drawn.visibility_range_end = seen
	if not shadows:
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drawn, true)


func smoke(place: Vector3, size: float, reach: float = 170.0) -> void:
	var look := PaintKit.bare_material(MapRiver.SPRAY, {&"noise": PaintKit.NOISE, &"drops": false, &"size": size, &"strength": 0.34})
	var cloud := WeatherEffects.make_swarm(self, QuadMesh.new(), 12, look)
	cloud.position = place
	cloud.custom_aabb = AABB(Vector3(-6.0, -1.0, -6.0) * size, Vector3(12.0, 12.0, 12.0) * size)
	cloud.visibility_range_end = reach


func _glaze(place: Transform3D, one: Dictionary, bare: bool) -> void:
	var size := Vector2(one.size[0], one.size[1])
	bare = bare or one.has("bare")
	var frame := Color.TRANSPARENT if bare else MapWindows.FRAME
	var panes := Vector2i(1, 1) if bare else Vector2i.ZERO
	if one.clear:
		_map.windows.add_clear_window(place, size, 0.8, frame, panes)
	else:
		_map.windows.add_window(place, size, MapWindows.Room.ANY, 1.0, frame, panes, one.lit)


func _drop(kind: String, place: Transform3D, color: Color, style: BuildStyle) -> void:
	if not notes("props").has(kind):
		return
	var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / PROP_CELL).floor())
	_props.get_or_add([kind, cell, style], []).append([place, color])


## Called by MapBuildings once everything stands.
func finish() -> void:
	for key in _props:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = mesh("props", key[0])
		many.instance_count = _props[key].size()
		for index in _props[key].size():
			many.set_instance_transform(index, _props[key][index][0])
			many.set_instance_color(index, (_props[key][index][1] as Color).srgb_to_linear() * 2.0)
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = many
		drawn.material_override = look_of(key[2])
		drawn.visibility_range_end = PROPS_SEEN
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drawn)
	_props.clear()
	add_child(_solids) # Only now: a body already in the world works itself out anew with every box it gets.


func _process(delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	for wheel in _spinning:
		if wheel.global_position.distance_squared_to(eye.global_position) < TURNS_SEEN * TURNS_SEEN:
			wheel.rotate_object_local(Vector3.RIGHT, wheel.get_meta(&"speed") * delta)


## Lamps and signs are brighter after dark.
func set_night(stars: float) -> void:
	for look: ShaderMaterial in _looks.values() + _edge_looks.values():
		look.set_shader_parameter(&"glow", lerpf(0.8, 1.25, clampf(stars, 0.0, 1.0)))


## Glass mirrors the air of the hour.
func set_air(color: Color, _thick: float) -> void:
	for look: ShaderMaterial in _looks.values() + _edge_looks.values():
		look.set_shader_parameter(&"sky_color", color)
