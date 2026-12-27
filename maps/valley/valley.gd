class_name ValleyMap
extends Node3D
## A high meadow that ends in a cliff, overlooking a vast lowland and a ruined tower.
## Play area: the meadow. Midground: cliffs, forest, lakes. Backdrop: mountains, tower, sky.

## Change this number for a different arrangement of hills, trees and rocks.
@export var map_seed: int = 7
## Height of the valley walls, in metres.
@export_range(5.0, 60.0, 1.0) var wall_height: float = 26.0
## Height of the bumps on the meadow, in metres.
@export_range(0.0, 5.0, 0.1) var floor_bumps: float = 1.6
@export_range(0, 200) var tree_count: int = 34
@export_range(0, 200) var rock_count: int = 40
@export_range(0, 6000) var far_tree_count: int = 2600
## More tufts look lusher but need a stronger graphics card.
@export_range(0, 150000, 1000) var grass_tufts: int = 80000

@export_group("Undergrowth")
@export_range(0, 400) var bush_count: int = 130
## Ferns, and as many broad-leaved plants.
@export_range(0, 1000) var fern_count: int = 260
@export_range(0, 2000) var wildflower_count: int = 420
@export_range(0, 400) var mushroom_count: int = 90
@export_range(0, 30) var log_count: int = 9

@export_group("Cliff walls")
## 0 is nearly smooth rock, 1 is craggy, 2 is wild.
@export_range(0.0, 2.0, 0.05) var cliff_ruggedness: float = 1.0
## How much moss grows on the rock.
@export_range(0.0, 1.0, 0.05) var moss_amount: float = 0.5
## How much ivy hangs from the ledges. 0 means none.
@export_range(0.0, 2.0, 0.05) var hanging_plants: float = 1.0

@export_group("Water")
## How many stones break up the stream. 0 is nearly none.
@export_range(0.0, 3.0, 0.1) var stream_stones: float = 1.0
## Mist and flying drops where the waterfall lands. 0 means none.
@export_range(0.0, 2.0, 0.05) var waterfall_mist: float = 1.0
## How cloudy the river is. 0 is clear as glass, 3 hides the bed.
@export_range(0.0, 4.0, 0.1) var river_murk: float = 0.7
## Size of the ripples on the river. 0 is a mirror.
@export_range(0.0, 3.0, 0.1) var river_ripples: float = 1.0

@export_group("Colors")
@export var shore_color: Color = Color("8d8069")
@export var grass_color: Color = Color("6f9a4a")
@export var dry_grass_color: Color = Color("b9a855")
@export var cliff_color: Color = Color("86706c")
@export var moss_color: Color = Color("6b8040")
@export var ivy_color: Color = Color("4f7d42")
@export var leaf_colors: Array[Color] = [Color("5f8f4a"), Color("c98a3a"), Color("b9543a"), Color("7fa04a")]
@export var bush_colors: Array[Color] = [Color("5d8a45"), Color("4c7a48"), Color("7f9a48"), Color("a8703a")]
@export var fern_color: Color = Color("5a8a48")
@export var pine_color: Color = Color("3f6650")
@export var trunk_color: Color = Color("5e4338")
@export var stone_color: Color = Color("a09890")
@export var far_stone_color: Color = Color("6d6680")
@export var far_mountain_color: Color = Color("6a6a8c")
@export var snow_color: Color = Color("d8d4e0")
@export var rune_color: Color = Color("5fe0e0")
@export var flower_colors: Array[Color] = [Color("f2e9d8"), Color("e8a0b0"), Color("f0c050"), Color("9a8ae0")]

var terrain: ValleyTerrain

@onready var _spawn: Marker3D = $SpawnPoint


func _ready() -> void:
	terrain = ValleyTerrain.new(map_seed)
	terrain.wall_height = wall_height
	terrain.floor_bumps = floor_bumps
	_build_land()
	_build_water()
	var cliffs := ValleyCliffs.new()
	cliffs.name = "Cliffs"
	add_child(cliffs)
	cliffs.build(terrain, self)
	var ruins := ValleyRuins.new()
	ruins.name = "Ruins"
	add_child(ruins)
	ruins.build(terrain, self)
	var foliage := ValleyFoliage.new()
	foliage.name = "Foliage"
	add_child(foliage)
	foliage.build(terrain, self)
	var undergrowth := ValleyUndergrowth.new()
	undergrowth.name = "Undergrowth"
	add_child(undergrowth)
	undergrowth.build(terrain, self, foliage.trees, foliage.rocks)
	_spawn.position.y = terrain.height_at(_spawn.position.x, _spawn.position.z) + 0.1


func _build_land() -> void:
	var heights := terrain.sample_heights()
	var look := PaintKit.material(PaintKit.PAINT, {&"rim_amount": 0.12})
	var shape := HeightMapShape3D.new()
	shape.map_width = ValleyTerrain.SIZE_X + 1
	shape.map_depth = ValleyTerrain.SIZE_Z + 1
	shape.map_data = heights
	var body := StaticBody3D.new()
	body.name = "Ground"
	var near := terrain.build_near_mesh(heights, self)
	PaintKit.add_mesh(body, near, look).layers = WaterMirror.UNREFLECTED
	# Reflections get their own copy of the ground, cut off at the water.
	var river := terrain.river_plane()
	var cut := PaintKit.material(PaintKit.PAINT_MIRRORED, {
		&"rim_amount": 0.12, &"water_plane": Vector4(river.normal.x, river.normal.y, river.normal.z, river.d)})
	var mirrored := PaintKit.add_mesh(body, near, cut)
	mirrored.layers = WaterMirror.ONLY_REFLECTED
	mirrored.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	PaintKit.add_shape(body, shape)
	add_child(body)
	PaintKit.add_mesh(self, terrain.build_far_mesh(self), look)


func _build_water() -> void:
	var river := ValleyWater.new()
	river.name = "River"
	add_child(river)
	river.build(terrain, self)
	var lakes := PlaneMesh.new()
	lakes.size = Vector2(5000.0, 5000.0)
	var look := PaintKit.material(PaintKit.WATER, {
		&"rim_amount": 0.0, &"flows_along_uv": false, &"ripple_scale": 0.006, &"flow_speed": 0.006})
	PaintKit.add_mesh(self, lakes, look, Transform3D(Basis(), Vector3.UP * ValleyTerrain.LAKE_LEVEL)).layers = WaterMirror.UNREFLECTED
