class_name MapTemplateMap
extends GameMap
## A small, plain moor on a high rock, made only from the map kit. New maps start as a copy of it (tools/new_map.gd).


func _make_land() -> MapLand:
	return MapTemplateLand.new(map_seed)


func _build_landmarks() -> void:
	add_light(MapLights.Kind.CAMPFIRE, Vector2(9.0, 15.0))
	add_light(MapLights.Kind.LANTERN, Vector2(-1.5, 15.0), 140.0)
	add_light(MapLights.Kind.TORCH, Vector2(17.0, 2.0))
	add_light(MapLights.Kind.TORCH, Vector2(19.0, -6.0))
	add_light(MapLights.Kind.CRYSTAL, Vector2(1.0, -24.0))
	_build_camp(Vector2(12.6, 17.2))


## A traveler's camp beside the fire: a canvas shelter, crates and an iron-bound chest.
## It shows how to use wood, planks, cloth and metal.
func _build_camp(spot: Vector2) -> void:
	terrain.keep_clear(spot, 4.0, 2.6)
	terrain.keep_bare(spot, 1.8)
	var camp := Node3D.new()
	camp.name = "Camp"
	camp.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-120.0)), terrain.ground(spot)) # Its open side faces the fire.
	add_child(camp)
	var random := RandomNumberGenerator.new()
	random.seed = map_seed + 7
	var wood := PaintKit.paint(Color("7a5c40"), PaintKit.Surface.WOOD, PaintKit.Grain.Y)
	var beam := PaintKit.paint(Color("7a5c40"), PaintKit.Surface.WOOD, PaintKit.Grain.X)
	var planks := PaintKit.paint(Color("8a6a48"), PaintKit.Surface.PLANKS, PaintKit.Grain.X)
	var iron := PaintKit.metal(Color("5a5c62"), 0.4, PaintKit.Grain.Y)
	# Two tall posts at the front (-Z), two short ones behind, and a beam along the front.
	for side: float in [-1.0, 1.0]:
		PaintKit.add_block(camp, Vector3(0.11, 2.7, 0.11), Transform3D(Basis(), Vector3(side * 1.5, 0.95, -1.1)), wood, random)
		PaintKit.add_block(camp, Vector3(0.1, 1.5, 0.1), Transform3D(Basis(), Vector3(side * 1.5, 0.25, 1.2)), wood, random)
	PaintKit.add_block(camp, Vector3(3.5, 0.1, 0.1), Transform3D(Basis(), Vector3(0.0, 2.25, -1.1)), beam, random, false)
	PaintKit.add_mesh(camp, _canvas(), PaintKit.fabric(Color("b39a72"), PaintKit.Fabric.CANVAS))
	# A plank floor, two crates and the chest.
	PaintKit.add_block(camp, Vector3(2.7, 0.3, 1.9), Transform3D(Basis(), Vector3(0.0, 0.0, 0.1)), planks, random)
	PaintKit.add_block(camp, Vector3(0.75, 0.7, 0.7), Transform3D(Basis(Vector3.UP, 0.15), Vector3(-0.85, 0.48, 0.55)), planks, random)
	PaintKit.add_block(camp, Vector3(0.5, 0.45, 0.5), Transform3D(Basis(Vector3.UP, -0.3), Vector3(-0.85, 1.04, 0.55)), planks, random)
	var chest := Transform3D(Basis(Vector3.UP, -0.2), Vector3(0.65, 0.4, 0.5))
	PaintKit.add_block(camp, Vector3(1.0, 0.55, 0.6), chest, planks, random)
	for across: float in [-0.32, 0.32]:
		PaintKit.add_block(camp, Vector3(0.09, 0.59, 0.64), chest.translated_local(Vector3.RIGHT * across), iron, random, false)
	PaintKit.add_block(camp, Vector3(0.16, 0.2, 0.08), chest.translated_local(Vector3(0.0, 0.08, -0.3)), iron, random, false)


## Cloth hung from the front beam to the short posts, sagging between them.
func _canvas() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 13:
		for column in 17:
			var across := column / 16.0 * 2.0 - 1.0
			var back := row / 12.0
			var sag := (1.0 - across * across) * (0.1 + 0.2 * sin(back * PI)) + 0.03 * sin(across * 14.0) * back
			tool.add_vertex(Vector3(across * 1.7, lerpf(2.34, 0.98, back) - sag * smoothstep(0.0, 0.2, back), lerpf(-1.25, 1.4, back)))
	for row in 12:
		for column in 16:
			var at := row * 17 + column
			for index: int in [at, at + 1, at + 17, at + 1, at + 18, at + 17]:
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()
