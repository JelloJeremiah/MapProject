class_name ValleyMap
extends GameMap
## A high meadow that ends in a cliff, overlooking a vast lowland and a ruined tower.
## Play area: the meadow. Midground: cliffs, forest, lakes. Backdrop: mountains, tower, sky.

@export_group("Valley")
## Height of the valley walls, in metres.
@export_range(5.0, 60.0, 1.0) var wall_height: float = 26.0
## Height of the bumps on the meadow, in metres.
@export_range(0.0, 5.0, 0.1) var floor_bumps: float = 1.6
@export_group("Graphic trees")
## Trees in the new graphic style, beside the old ones to compare: x, z and size of each. These are the oaks.
@export var graphic_trees: Array[Vector3] = [Vector3(12.0, 26.5, 1.0), Vector3(25.0, 35.0, 1.15), Vector3(16.5, 34.0, 0.85)]
@export var graphic_pines: Array[Vector3] = [Vector3(29.0, 29.5, 1.0), Vector3(33.0, 19.5, 1.12), Vector3(24.0, 41.0, 0.88)]
@export var graphic_spruces: Array[Vector3] = [Vector3(-18.0, 37.0, 1.1), Vector3(13.0, 44.0, 0.95), Vector3(16.5, 47.5, 0.7)]
@export var graphic_birches: Array[Vector3] = [Vector3(-6.9, 33.5, 1.0), Vector3(-8.3, 36.5, 0.82)]


func _ready() -> void:
	super()
	# Planted last, so nothing else on the map moves for them.
	_plant(graphic_trees, GraphicTree.Species.OAK)
	_plant(graphic_pines, GraphicTree.Species.PINE)
	_plant(graphic_spruces, GraphicTree.Species.SPRUCE)
	_plant(graphic_birches, GraphicTree.Species.BIRCH)


func _plant(spots: Array[Vector3], species: GraphicTree.Species) -> void:
	for index in spots.size():
		var spot := spots[index]
		var tree := GraphicTree.new()
		tree.name = "Graphic%s%d" % [(GraphicTree.Species.keys()[species] as String).capitalize(), index + 1]
		tree.position = terrain.ground(Vector2(spot.x, spot.y))
		tree.grow(map_seed + 900 + species * 50 + index, spot.z, species)
		add_child(tree)


func _make_land() -> MapLand:
	var land := ValleyTerrain.new(map_seed)
	land.wall_height = wall_height
	land.floor_bumps = floor_bumps
	land.keep_clear(ValleyRuins.CIRCLE, 11.0, 9.0)
	land.keep_clear(ValleyRuins.ARCH, 9.0, 5.0)
	return land


func _lay_cliffs(cliffs: MapCliffs) -> void:
	# The walls: up the west side, around the south end and back up the east side.
	var path := PackedVector2Array()
	var outward := PackedVector2Array()
	var step := 0.5
	var z := -68.0
	while z < 0.0:
		path.append(Vector2(-44.0 + z * 0.16, z))
		outward.append(Vector2(-1.0, 0.0))
		z += step
	var angle := PI
	while angle > 0.0:
		path.append(Vector2(cos(angle) * 44.0, sin(angle) * 62.0))
		outward.append(Vector2(cos(angle) / 44.0, sin(angle) / 62.0).normalized())
		angle -= step / Vector2(sin(angle) * 44.0, cos(angle) * 62.0).length()
	z = 0.0
	while z > -68.0:
		path.append(Vector2(44.0 - z * 0.16, z))
		outward.append(Vector2(1.0, 0.0))
		z -= step
	cliffs.add_wall(path, outward)

	# The drop at the north end.
	var land := terrain as ValleyTerrain
	path = PackedVector2Array()
	outward = PackedVector2Array()
	var x := 78.0
	while x > -78.0:
		path.append(Vector2(x, land.cliff_line(x)))
		outward.append(Vector2(0.0, 1.0))
		x -= 0.9
	cliffs.add_drop(path, outward)
	path = PackedVector2Array()
	for post in 40:
		x = -78.0 + post * 4.0
		path.append(Vector2(x, land.cliff_line(x) + 1.6))
	add_fence(path)


func _build_landmarks() -> void:
	var ruins := ValleyRuins.new()
	ruins.name = "Ruins"
	add_child(ruins)
	ruins.build(terrain as ValleyTerrain, self)
