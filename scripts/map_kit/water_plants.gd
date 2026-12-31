class_name WaterPlants
extends Node3D
## Reeds along the shore of a lake and lilies in its quiet corners. They gather in beds with open water between,
## and keep off cleared places, so piers and beaches stay free.

const PATCH: float = 34.0
const SIGHT: float = 190.0


func build(map: GameMap) -> void:
	var land := map.terrain
	var lake := land.lake
	var random := RandomNumberGenerator.new()
	random.seed = map.map_seed + 610
	for kind: Array in [[GraphicPlants.Plant.REEDS, map.reed_count, -4.5, 0.6, 40.0], [GraphicPlants.Plant.LILY, map.lily_count, -9.0, -2.5, 170.0]]:
		var groups: Dictionary[Vector3i, Array] = {}
		var placed := 0
		var squares := land.along_shore(kind[2], kind[3])
		for attempt in int(int(kind[1]) * 60 * squares.size() * 64.0 / (0.88 * land.size_x * land.size_z)):
			if placed >= int(kind[1]):
				break
			var spot := squares[random.randi() % squares.size()] + Vector2(random.randf(), random.randf()) * 8.0
			var away := lake.from_shore(spot.x, spot.y)
			if away < kind[2] or away > kind[3] or land.detail_noise(spot.x * 0.7 + kind[4], spot.y * 0.7) < 0.08:
				continue
			if land.edge_distance(spot.x, spot.y) > 0.98 or not land.is_clear(spot, MapLand.Growth.PLANT):
				continue
			var height := lake.level if kind[0] == GraphicPlants.Plant.LILY else land.height_at(spot.x, spot.y)
			var size := random.randf_range(0.8, 1.25)
			var stand := Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size), Vector3(spot.x, height, spot.y))
			groups.get_or_add(Vector3i(floori(spot.x / PATCH), floori(spot.y / PATCH), placed % 3), []).append(stand)
			placed += 1
		var look := GraphicPlants.look(kind[0], Color.WHITE, Color("5a3d28") if kind[0] == GraphicPlants.Plant.REEDS else Color("f3dfe6"))
		look.set_shader_parameter(&"give", 1.0 if kind[0] == GraphicPlants.Plant.REEDS else 0.0)
		var shapes: Array[ArrayMesh] = []
		for variant in 3:
			shapes.append(GraphicPlants.shape(kind[0], map.map_seed + variant))
		for cell in groups:
			var middle := Vector3((cell.x + 0.5) * PATCH, 0.0, (cell.y + 0.5) * PATCH)
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.mesh = shapes[cell.z]
			many.instance_count = groups[cell].size()
			for index in groups[cell].size():
				many.set_instance_transform(index, (groups[cell][index] as Transform3D).translated(-middle))
			var patch := MultiMeshInstance3D.new()
			patch.multimesh = many
			patch.material_override = look
			patch.position = middle
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.visibility_range_end = SIGHT
			patch.extra_cull_margin = 0.6
			if kind[0] == GraphicPlants.Plant.LILY:
				patch.layers = WaterMirror.UNREFLECTED
			add_child(patch)
