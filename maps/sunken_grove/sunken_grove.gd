class_name SunkenGroveMap
extends GameMap
## A wooded sinkhole with a glowing crystal between old pillars.

const SHRINE := Vector2(0.0, -8.0)


func _make_land() -> MapLand:
	return SunkenGroveLand.new(map_seed)


func _build_landmarks() -> void:
	terrain.keep_clear(SHRINE, 8.0, 5.0)
	add_light(MapLights.Kind.CRYSTAL, SHRINE)
	add_light(MapLights.Kind.TORCH, Vector2(-4.0, 6.0))
	add_light(MapLights.Kind.TORCH, Vector2(4.0, 6.0))
	add_light(MapLights.Kind.LANTERN, Vector2(9.0, 20.0), 180.0)
	var random := RandomNumberGenerator.new()
	random.seed = map_seed
	var stone := PaintKit.paint(colors.stone_color, PaintKit.Surface.STONE)
	for index in 7:
		var spot := SHRINE + Vector2.from_angle(index * TAU / 7.0) * 5.0
		var tall := random.randf_range(1.5, 4.5)
		var pillar := StaticBody3D.new()
		pillar.position = terrain.ground(spot) - Vector3.UP * 0.3
		PaintKit.add_mesh(pillar, PaintKit.broken_column(0.5, 0.42, tall, tall * 0.3, 10, random), stone)
		var post := CylinderShape3D.new()
		post.radius = 0.5
		post.height = tall
		PaintKit.add_shape(pillar, post, Transform3D(Basis(), Vector3.UP * tall * 0.5))
		add_child(pillar)
