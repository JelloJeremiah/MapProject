class_name GameMap
extends Node3D
## The base of every map. It asks the map for its land, then builds the ground, river, cliffs,
## landmarks and plants from that. To make a new map, extend this and MapLand:
## see maps/moor for the smallest example.

## Change this number for a different arrangement of hills, trees and rocks.
@export var map_seed: int = 7
@export var colors: MapColors

@export_group("Plants and rocks")
@export_range(0, 200) var tree_count: int = 34
@export_range(0, 200) var rock_count: int = 40
@export_range(0, 6000) var far_tree_count: int = 2600
## More tufts look lusher but need a stronger graphics card.
@export_range(0, 150000, 1000) var grass_tufts: int = 80000
@export_range(0, 400) var bush_count: int = 130
## Ferns, and as many broad-leaved plants.
@export_range(0, 1000) var fern_count: int = 260
@export_range(0, 2000) var wildflower_count: int = 420
@export_range(0, 400) var mushroom_count: int = 90
@export_range(0, 30) var log_count: int = 9

@export_group("Cliffs")
## 0 is nearly smooth rock, 1 is craggy, 2 is wild.
@export_range(0.0, 2.0, 0.05) var cliff_ruggedness: float = 1.0
## How much moss grows on the rock.
@export_range(0.0, 1.0, 0.05) var moss_amount: float = 0.5
## How much ivy hangs from the ledges. 0 means none.
@export_range(0.0, 2.0, 0.05) var hanging_plants: float = 1.0

@export_group("Water")
## How many stones break up the stream. 0 is nearly none.
@export_range(0.0, 3.0, 0.1) var stream_stones: float = 1.0
## Mist and flying drops where a waterfall lands. 0 means none.
@export_range(0.0, 2.0, 0.05) var waterfall_mist: float = 1.0
## How cloudy the river is. 0 is clear as glass, 3 hides the bed.
@export_range(0.0, 4.0, 0.1) var river_murk: float = 0.7
## Size of the ripples on the river. 0 is a mirror.
@export_range(0.0, 3.0, 0.1) var river_ripples: float = 1.0

var terrain: MapLand

@onready var _spawn: Marker3D = $SpawnPoint


func _ready() -> void:
	if colors == null:
		colors = MapColors.new()
	terrain = _make_land()
	terrain.keep_clear(Vector2(_spawn.position.x, _spawn.position.z), 9.0, 0.0, 5.0, 7.0)
	_build_ground()
	_build_lakes()
	if terrain.river != null:
		var river := MapRiver.new()
		river.name = "River"
		add_child(river)
		river.build(self)
	var cliffs := MapCliffs.new()
	cliffs.name = "Cliffs"
	add_child(cliffs)
	cliffs.build(self)
	_lay_cliffs(cliffs)
	_build_landmarks()
	var foliage := MapFoliage.new()
	foliage.name = "Foliage"
	add_child(foliage)
	foliage.build(self)
	var undergrowth := MapUndergrowth.new()
	undergrowth.name = "Undergrowth"
	add_child(undergrowth)
	undergrowth.build(self, foliage.trees, foliage.rocks)
	_spawn.position.y = terrain.height_at(_spawn.position.x, _spawn.position.z) + 0.1


# --- What each map fills in ---

## The shape of the land. Every map needs this one.
func _make_land() -> MapLand:
	return MapLand.new(map_seed)


## Rock over the walls and drops, with `add_wall` and `add_drop`.
func _lay_cliffs(_cliffs: MapCliffs) -> void:
	pass


## Ruins, buildings and anything else that makes the place itself.
func _build_landmarks() -> void:
	pass


# --- Shared by all maps ---

## An unseen barrier along a line, so nobody falls off a cliff.
func add_fence(path: PackedVector2Array) -> void:
	var fence := StaticBody3D.new()
	add_child(fence)
	for index in path.size() - 1:
		var from := Vector3(path[index].x, 0.0, path[index].y)
		var to := Vector3(path[index + 1].x, 0.0, path[index + 1].y)
		var shape := BoxShape3D.new()
		shape.size = Vector3(from.distance_to(to) + 0.6, 120.0, 0.6)
		var turn := Basis(Vector3.UP, -atan2(to.z - from.z, to.x - from.x))
		PaintKit.add_shape(fence, shape, Transform3D(turn, (from + to) * 0.5))


func _build_ground() -> void:
	var heights := terrain.sample_heights()
	var look := PaintKit.material(PaintKit.PAINT, {&"rim_amount": 0.12})
	var shape := HeightMapShape3D.new()
	shape.map_width = terrain.size_x + 1
	shape.map_depth = terrain.size_z + 1
	shape.map_data = heights
	var body := StaticBody3D.new()
	body.name = "Ground"
	var near := terrain.build_near_mesh(heights, colors)
	PaintKit.add_mesh(body, near, look).layers = WaterMirror.UNREFLECTED
	if terrain.river != null:
		# Reflections get their own copy of the ground, cut off at the water.
		var surface := terrain.river.plane()
		var cut := PaintKit.material(PaintKit.PAINT_MIRRORED, {
			&"rim_amount": 0.12, &"water_plane": Vector4(surface.normal.x, surface.normal.y, surface.normal.z, surface.d)})
		var mirrored := PaintKit.add_mesh(body, near, cut)
		mirrored.layers = WaterMirror.ONLY_REFLECTED
		mirrored.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	PaintKit.add_shape(body, shape)
	add_child(body)
	if terrain.far_radius > 0.0:
		PaintKit.add_mesh(self, terrain.build_far_mesh(colors), look)


func _build_lakes() -> void:
	if is_nan(terrain.lake_level):
		return
	var lakes := PlaneMesh.new()
	lakes.size = Vector2(5000.0, 5000.0)
	var look := PaintKit.material(PaintKit.WATER, {
		&"rim_amount": 0.0, &"flows_along_uv": false, &"ripple_scale": 0.006, &"flow_speed": 0.006})
	PaintKit.add_mesh(self, lakes, look, Transform3D(Basis(), Vector3.UP * terrain.lake_level)).layers = WaterMirror.UNREFLECTED
