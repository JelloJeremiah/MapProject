class_name ValleyRuins
extends Node3D
## Stone circle, broken arch and overlook in the meadow, and the colossal tower far away.

const HALO: Shader = preload("res://shaders/halo.gdshader")
const CIRCLE := Vector2(20.0, 14.0)
const ARCH := Vector2(20.0, -44.0)
const TOWER := Vector3(270.0, 0.0, -900.0)

var _halo: Node3D
var _terrain: ValleyTerrain
var _random := RandomNumberGenerator.new()
var _stone: ShaderMaterial
var _rune: ShaderMaterial


func build(terrain: ValleyTerrain, map: ValleyMap) -> void:
	_terrain = terrain
	_random.seed = map.map_seed + 5
	_stone = PaintKit.paint(map.colors.stone_color, PaintKit.Surface.STONE)
	_rune = PaintKit.glowing(map.colors.rune_color.lerp(Color(0.0, 0.8, 0.9), 0.5), 8.0)
	_rune.set_shader_parameter(&"glow_up_close", 0.2)
	_build_circle(map, map.colors.rune_color)
	_build_arch()
	_build_overlook()
	_build_tower(map)


func _process(delta: float) -> void:
	if _halo != null:
		_halo.rotate_y(delta * 0.012)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, _terrain.height_at(x, z), z)


func _build_circle(map: ValleyMap, rune_color: Color) -> void:
	for index in 8:
		var angle := index * TAU / 8.0 + 0.2
		var height := _random.randf_range(2.6, 4.2)
		var place := _ground(CIRCLE.x + cos(angle) * 6.5, CIRCLE.y + sin(angle) * 6.5)
		var turn := Basis(Vector3.UP, -angle + PI * 0.5) * Basis(Vector3.RIGHT, _random.randf_range(-0.1, 0.1))
		if index == 5: # One has fallen.
			turn = Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 1.45)
			PaintKit.add_block(self, Vector3(1.3, height, 0.7), Transform3D(turn, place + Vector3.UP * 0.35), _stone, _random)
			continue
		var center := place + Vector3.UP * (height * 0.5 - 0.3)
		PaintKit.add_block(self, Vector3(1.3, height, 0.7), Transform3D(turn, center), _stone, _random)
		# Runes on the side facing the middle.
		var inward := Vector3(-cos(angle), 0.0, -sin(angle))
		for mark in 3:
			var strip := BoxMesh.new()
			strip.size = Vector3([0.12, 0.42, 0.12][mark], [0.5, 0.1, 0.35][mark], 0.06)
			var up := turn.y * (height * 0.5 - 1.0 - mark * 0.45 - 0.2)
			PaintKit.add_mesh(self, strip, _rune, Transform3D(turn, center + up + inward * 0.34))
		_add_halo(self, center + turn.y * (height * 0.5 - 1.65) + inward * 0.34, rune_color, 1.3, 0.4)
		map.add_glow(center + turn.y * (height * 0.5 - 1.65) + inward * 0.9, rune_color, 6.5, 1.7)
	var slab := CylinderMesh.new()
	slab.top_radius = 1.7
	slab.bottom_radius = 1.9
	slab.height = 0.9
	slab.radial_segments = 10
	var altar := StaticBody3D.new()
	altar.position = _ground(CIRCLE.x, CIRCLE.y) + Vector3.UP * 0.1
	PaintKit.add_mesh(altar, slab, _stone)
	PaintKit.add_shape(altar, slab.create_convex_shape())
	PaintKit.add_mesh(altar, PaintKit.arc(1.15, 0.09, 0.05, 0.0, TAU, 32), _rune, Transform3D(Basis(), Vector3.UP * 0.46))
	var light := OmniLight3D.new()
	light.light_color = rune_color
	light.light_energy = 2.2
	light.omni_range = 11.0
	light.position = Vector3.UP * 1.6
	altar.add_child(light)
	add_child(altar)
	_add_halo(altar, Vector3.UP * 0.5, rune_color, 2.2, 0.25)


func _add_halo(parent: Node3D, place: Vector3, color: Color, size: float, strength: float) -> void:
	var look := PaintKit.bare_material(HALO, {&"color": color, &"size": size, &"strength": strength})
	var halo := PaintKit.add_mesh(parent, QuadMesh.new(), look, Transform3D(Basis(), place))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.extra_cull_margin = 6.0


func _build_arch() -> void:
	var base := _ground(ARCH.x, ARCH.y)
	# Turned to frame the far tower as seen from the start.
	var facing := Basis(Vector3.UP, -0.27)
	var radius := 4.2
	for side: float in [-1.0, 1.0]:
		for level in 4:
			var size := Vector3(1.7, 1.45, 1.7) * _random.randf_range(0.95, 1.05)
			var place := facing * Vector3(side * radius, level * 1.38 + 0.2, 0.0)
			PaintKit.add_block(self, size, Transform3D(facing * Basis(Vector3.UP, _random.randf_range(-0.05, 0.05)), base + place), _stone, _random)
	for wedge in 9:
		if wedge == 6:
			continue # A missing stone.
		var angle := (wedge + 0.5) * PI / 9.0
		var place := facing * Vector3(cos(angle) * radius, sin(angle) * radius + 5.1, 0.0)
		var turn := facing * Basis(Vector3.BACK, angle)
		PaintKit.add_block(self, Vector3(1.5, 1.5, 1.6), Transform3D(turn, base + place), _stone, _random)
	for piece in 6:
		var angle := _random.randf() * TAU
		var place := _ground(ARCH.x + cos(angle) * _random.randf_range(3.0, 7.5), ARCH.y + 2.0 + sin(angle) * 4.0)
		var turn := Basis.from_euler(Vector3(_random.randf(), _random.randf() * TAU, _random.randf()) * 0.6)
		PaintKit.add_block(self, Vector3.ONE * _random.randf_range(0.6, 1.3), Transform3D(turn, place + Vector3.UP * 0.2), _stone, _random)


## Broken pillars and low wall along the cliff.
func _build_overlook() -> void:
	var x := -78.0
	while x < 78.0:
		var from := Vector3(x, 0.0, _terrain.cliff_line(x) + 1.6)
		var to := Vector3(x + 4.0, 0.0, _terrain.cliff_line(x + 4.0) + 1.6)
		var turn := Basis(Vector3.UP, -atan2(to.z - from.z, to.x - from.x))
		var on_meadow := _terrain.edge_distance(x, from.z) < 0.95
		var in_stream := absf(x + 2.0 - _terrain.river.center(from.z)) < 5.0
		if on_meadow and not in_stream:
			var middle := (from + to) * 0.5
			var ground := _ground(middle.x, middle.z + 0.9)
			if _random.randf() < 0.55:
				var height := _random.randf_range(0.5, 1.1)
				PaintKit.add_block(self, Vector3(3.6, height, 0.8), Transform3D(turn, ground + Vector3.UP * (height * 0.5 - 0.25)), _stone, _random)
			elif _random.randf() < 0.6:
				var tall := _random.randf_range(2.0, 5.5)
				var pillar := StaticBody3D.new()
				pillar.position = ground - Vector3.UP * 0.3
				PaintKit.add_mesh(pillar, PaintKit.broken_column(0.6, 0.5, tall, tall * 0.25, 10, _random), _stone)
				var post := CylinderShape3D.new()
				post.radius = 0.58
				post.height = tall * 0.85
				PaintKit.add_shape(pillar, post, Transform3D(Basis(), Vector3.UP * tall * 0.42))
				add_child(pillar)
		x += 4.0


func _build_tower(map: ValleyMap) -> void:
	var tower := GreatTower.new()
	tower.name = "GreatTower"
	tower.position = Vector3(TOWER.x, ValleyTerrain.LOWLAND - 10.0, TOWER.z)
	add_child(tower)
	tower.build(map.map_seed + 6, map.colors.far_stone_color, map.colors.rune_color.lerp(Color(0.0, 0.8, 0.9), 0.5))
	_halo = tower.halo
