class_name ValleyMap
extends GameMap
## A high meadow that ends in a cliff, overlooking a vast lowland and a ruined tower.
## Play area: the meadow. Midground: cliffs, forest, lakes. Backdrop: mountains, tower, sky.

@export_group("Valley")
## Height of the valley walls, in metres.
@export_range(5.0, 60.0, 1.0) var wall_height: float = 26.0
## Height of the bumps on the meadow, in metres.
@export_range(0.0, 5.0, 0.1) var floor_bumps: float = 1.6
## The first trees in the new graphic style, beside the old ones to compare: x, z and size of each.
@export var graphic_trees: Array[Vector3] = [Vector3(12.0, 26.5, 1.0), Vector3(25.0, 35.0, 1.15), Vector3(16.5, 34.0, 0.85)]


func _ready() -> void:
	super()
	# Planted last, so nothing else on the map moves for them.
	for index in graphic_trees.size():
		var spot := graphic_trees[index]
		var tree := GraphicTree.new()
		tree.name = "GraphicTree%d" % (index + 1)
		tree.position = terrain.ground(Vector2(spot.x, spot.y))
		tree.grow(map_seed + 900 + index, spot.z)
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
