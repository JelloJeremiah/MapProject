extends RefCounted
## Small rooms that only tests use. They live outside maps/, so nobody sees them in the Tab menu.
## Open Land is the template new maps start from. Crossroads has buildings with several floors, Cave a roof of rock,
## Riding Ground sand drifts to jump from, and Hillfold a village grown by `Settlement` with everything the kit has for one.

const ROOMS: Dictionary[String, String] = {
	"Open Land": "res://tools/map_template/map_template.tscn",
	"Crossroads": "res://tests/places/crossroads/crossroads.tscn",
	"Cave": "res://tests/places/cave/cave.tscn",
	"Riding Ground": "res://tests/places/riding_ground/riding_ground.tscn",
	"Hillfold": "res://tests/places/hillfold/hillfold.tscn",
	"Becks": "res://tests/places/becks/becks.tscn",
}


## From now on, every map that opens is built in another style: the name of a file in styles/, or "" for its own.
## With `only`, the path of a scene, all others keep their own look: needed wherever somebody can go on to the real maps.
static func build_like(tree: SceneTree, style: String, only: String = "") -> void:
	for old in tree.node_added.get_connections():
		if (old.callable as Callable).get_method() == &"_dress":
			tree.node_added.disconnect(old.callable)
	if style != "":
		tree.node_added.connect(_dress.bind(load("res://styles/%s.tres" % style), only))


static func _dress(node: Node, style: BuildStyle, only: String) -> void:
	if node is GameMap and (only == "" or node.scene_file_path == only):
		(node as GameMap).building_style = style


## Lets `change_map` open them. Call it before the first change.
static func open(main: Node) -> void:
	if main.is_node_ready():
		(main.get("_maps") as Dictionary).merge(ROOMS)
	else: # The game has yet to make its own list.
		main.ready.connect(func() -> void: (main.get("_maps") as Dictionary).merge(ROOMS), CONNECT_ONE_SHOT)
