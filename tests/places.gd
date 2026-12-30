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
}


## Lets `change_map` open them. Call it before the first change.
static func open(main: Node) -> void:
	if main.is_node_ready():
		(main.get("_maps") as Dictionary).merge(ROOMS)
	else: # The game has yet to make its own list.
		main.ready.connect(func() -> void: (main.get("_maps") as Dictionary).merge(ROOMS), CONNECT_ONE_SHOT)
