extends RefCounted
## What tests walk on besides the real maps, without a place of their own: both are the map new ones start from.
## "Open Land" is exactly that map. "Underground" is the same one with a roof of rock over it, made in memory when a test
## asks, because none of the real maps has a roof and the kit, the DM camera and combat must still cope with one.

const TEMPLATE: String = "res://tools/map_template/map_template.tscn"
const ROOFED: String = "res://tests/underground.tscn" ## Only a name to open it by: there is no such file.

static var _roofed: PackedScene


## One round chamber: walls instead of the drop, no stream, and a roof that dips behind the top of the walls.
class RoofedLand extends MapLand:
	func _init(map_seed: int) -> void:
		super(map_seed)
		size_x = 116
		size_z = 116
		far_radius = 0.0
		wall_height = 16.0
		set_play_area(Rect2(-34.0, -34.0, 68.0, 68.0))

	func edge_distance(x: float, z: float) -> float:
		return Vector2(x, z).length() / 36.0 + _noise.get_noise_2d(x * 1.6, z * 1.6 + 500.0) * 0.12

	func wall_at(x: float, z: float) -> float:
		return smoothstep(0.9, 1.16, edge_distance(x, z))

	func height_at(x: float, z: float) -> float:
		return _noise.get_noise_2d(x * 1.4, z * 1.4) * 1.6 + wall_at(x, z) * wall_height

	func ceiling_at(x: float, z: float) -> float:
		return lerpf(11.0 + _noise.get_noise_2d(x * 2.5 + 90.0, z * 2.5) * 2.0, 5.0, smoothstep(0.85, 1.2, edge_distance(x, z)))


class RoofedMap extends MapTemplateMap:
	func _make_land() -> MapLand:
		return RoofedLand.new(map_seed)


## From now on, every map that opens is built in another style: the name of a file in styles/, or "" for its own.
static func build_like(tree: SceneTree, style: String) -> void:
	for old in tree.node_added.get_connections():
		if (old.callable as Callable).get_method() == &"_dress":
			tree.node_added.disconnect(old.callable)
	if style != "":
		tree.node_added.connect(_dress.bind(load("res://styles/%s.tres" % style)))


static func _dress(node: Node, style: BuildStyle) -> void:
	if node is GameMap:
		(node as GameMap).building_style = style


static func rooms() -> Dictionary[String, String]:
	if _roofed == null:
		_roofed = _with_roof()
	return {"Open Land": TEMPLATE, "Underground": ROOFED}


## Lets `change_map` open them. Call it before the first change.
static func open(main: Node) -> void:
	if main.is_node_ready():
		(main.get("_maps") as Dictionary).merge(rooms())
	else: # The game has yet to make its own list.
		main.ready.connect(func() -> void: (main.get("_maps") as Dictionary).merge(rooms()), CONNECT_ONE_SHOT)


static func _with_roof() -> PackedScene:
	var map := (load(TEMPLATE) as PackedScene).instantiate()
	var settings: Dictionary[StringName, Variant] = {}
	for one in map.get_property_list():
		if one.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and one.usage & PROPERTY_USAGE_STORAGE:
			settings[one.name] = map.get(one.name)
	map.set_script(RoofedMap) # Forgets every setting, so they are put back.
	for title in settings:
		map.set(title, settings[title])
	map.set("surroundings", load("res://surroundings/underground.tres"))
	map.set("far_land", "")
	map.set("tree_count", 0)
	map.scene_file_path = ""
	var scene := PackedScene.new()
	scene.pack(map)
	map.free()
	scene.take_over_path(ROOFED)
	return scene
