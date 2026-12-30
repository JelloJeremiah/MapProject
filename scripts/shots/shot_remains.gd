class_name ShotRemains
extends RefCounted
## What stays for a while after a shot: marks on the ground, spikes of rock, crystals of ice, loose stones, flames and slime.
## Only so many at once, the oldest go first. Nothing here can be bumped into.

const ICE: Shader = preload("res://shaders/shot_ice.gdshader")
const PICTURES: String = "res://effects/gun/pictures/mark_%s.png"
const MOST_MARKS: int = 10
const MOST_GROWTHS: int = 5
const MOST_LINGERING: int = 5
const STONES: int = 9

static var _marks: Array[Node3D] = []
static var _growths: Array[Node3D] = []
static var _lingering: Array[Node3D] = []
static var _shapes: Dictionary[String, Array] = {}
static var _looks: Dictionary[StringName, Material] = {}


static func forget() -> void:
	_shapes.clear()
	_looks.clear()


## Every shape and look, seen once far below the ground.
static func prepare(world: Node3D) -> void:
	var spot := Node3D.new()
	world.add_child(spot)
	spot.global_position = Vector3.DOWN * 80.0
	for kind: String in ["crystal", "spike", "stone", "slug_rock", "slug_ice"]:
		PaintKit.add_mesh(spot, _shapes_of(kind)[0], _look(&"ice" if kind in ["crystal", "slug_ice"] else &"rock"))
	for key in ShotElement.ORDER:
		if ResourceLoader.exists(PICTURES % key):
			load(PICTURES % key)
	spot.get_tree().create_timer(1.0).timeout.connect(spot.queue_free)


## Makes room for one more.
static func _keep(list: Array[Node3D], one: Node3D, most: int) -> void:
	for index in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[index]):
			list.remove_at(index)
	while list.size() >= most:
		(list.pop_front() as Node3D).queue_free()
	list.append(one)


# --- Marks ---

static func mark(world: Node3D, element: ShotElement, place: Vector3, normal: Vector3) -> void:
	if element.mark <= 0.0:
		return
	var decal := Decal.new()
	decal.texture_albedo = load(PICTURES % element.key)
	decal.size = Vector3(element.mark, 1.3, element.mark) * ShotImpact.SIZE * randf_range(0.9, 1.12)
	decal.normal_fade = 0.25
	decal.upper_fade = 0.6
	decal.lower_fade = 0.6
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 60.0
	decal.distance_fade_length = 20.0
	_keep(_marks, decal, MOST_MARKS)
	world.add_child(decal)
	decal.global_transform = ShotEffects.standing(place, normal, randf() * TAU)
	if element.key == &"fire" or element.key == &"lightning": # Glows until it has cooled.
		decal.texture_emission = decal.texture_albedo
		decal.modulate = Color.WHITE
		decal.emission_energy = 0.0
	var full := decal.size
	decal.size = Vector3(full.x * 0.25, full.y, full.z * 0.25)
	var tween := decal.create_tween()
	tween.tween_property(decal, ^"size", full, 0.7 if element.key == &"ice" or element.key == &"poison" else 0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(element.stays + 1.0)
	tween.tween_property(decal, ^"albedo_mix", 0.0, 2.5)
	tween.tween_callback(decal.queue_free)


# --- Flames and slime ---

static func linger(world: Node3D, element: ShotElement, place: Vector3, normal: Vector3) -> void:
	var spot := Node3D.new()
	_keep(_lingering, spot, MOST_LINGERING)
	world.add_child(spot)
	spot.global_transform = ShotEffects.standing(place, normal)
	ShotEffects.play(spot, StringName(element.key + "_rest"), Transform3D(spot.global_basis, place), ShotImpact.SIZE)
	ShotSounds.lingering(element, spot)
	var lamp := OmniLight3D.new()
	lamp.light_color = element.color
	lamp.omni_range = 5.5
	lamp.light_energy = 0.0
	spot.add_child(lamp)
	lamp.position = Vector3.UP * 0.7
	var strength := 2.2 if element.key == &"fire" else 0.6
	var tween := spot.create_tween()
	tween.tween_property(lamp, ^"light_energy", strength, 0.5)
	for flicker in 16:
		tween.tween_property(lamp, ^"light_energy", strength * randf_range(0.7, 1.1) * (1.0 - flicker / 20.0), 0.25)
	tween.tween_property(lamp, ^"light_energy", 0.0, 0.8)
	tween.tween_interval(2.5)
	tween.tween_callback(spot.queue_free)


# --- Rock and ice that grow out of the spot ---

static func grow(world: Node3D, element: ShotElement, place: Vector3, normal: Vector3) -> void:
	var icy := element.growth == ShotElement.Growth.CRYSTALS
	var spot := Node3D.new()
	_keep(_growths, spot, MOST_GROWTHS)
	world.add_child(spot)
	spot.global_transform = ShotEffects.standing(place, normal, randf() * TAU).scaled_local(Vector3.ONE * ShotImpact.SIZE)
	var count := 12 if icy else 8
	var shapes := _shapes_of("crystal" if icy else "spike")
	for index in count:
		var middle := index < (3 if icy else 2)
		var around := index * 2.4 + randf_range(-0.4, 0.4) # The golden angle never lines them up.
		var out := randf_range(0.0, 0.22) if middle else randf_range(0.35, 1.0)
		var tall := randf_range(1.15, 1.7) if middle else randf_range(0.35, 1.0) * (1.15 - out * 0.35)
		var spike := PaintKit.add_mesh(spot, shapes[randi() % shapes.size()], _look(&"ice" if icy else &"rock"))
		var way := Vector3(cos(around), 0.0, sin(around))
		var tilt := out * randf_range(0.55, 0.85) + (0.08 if middle else 0.0)
		var basis := Basis(Vector3.UP.cross(way).normalized(), tilt) * Basis(Vector3.UP, randf() * TAU)
		var thick := randf_range(0.8, 1.25) * (1.25 if middle else 0.9)
		var full := basis.scaled_local(Vector3(thick, tall, thick))
		spike.transform = Transform3D(basis.scaled_local(Vector3(thick * 0.6, 0.02, thick * 0.6)), way * out - Vector3.UP * 0.5)
		var tween := spike.create_tween()
		tween.tween_interval((0.02 if icy else 0.0) + out * (0.16 if icy else 0.07))
		tween.tween_property(spike, ^"transform", Transform3D(full, way * out - Vector3.UP * 0.12), 0.13 if icy else 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if not icy: # Rock sinks back one by one. Ice stands until it bursts.
			tween.tween_interval(element.stays + randf_range(0.0, 0.8))
			tween.tween_property(spike, ^"position", way * out - Vector3.UP * (tall + 0.4), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var life := spot.create_tween()
	life.tween_interval(element.stays)
	if icy:
		life.tween_callback(func() -> void:
			ShotEffects.play(world, &"ice_break", ShotEffects.standing(place, normal), ShotImpact.SIZE)
			ShotSounds.reacted("shatter", place))
	else:
		_throw_stones(world, place, normal)
		life.tween_callback(func() -> void: ShotSounds.reacted("rubble", place))
		life.tween_interval(2.6)
	life.tween_callback(spot.queue_free)


## Real stones that bounce, roll and lie there for a while.
static func _throw_stones(world: Node3D, place: Vector3, normal: Vector3) -> void:
	var shapes := _shapes_of("stone")
	for index in STONES:
		var stone := RigidBody3D.new()
		var size := randf_range(0.12, 0.42)
		stone.collision_layer = 0
		stone.collision_mask = 1
		stone.mass = 40.0 * size
		stone.angular_damp = 1.2
		var ball := SphereShape3D.new()
		ball.radius = size * 0.42
		PaintKit.add_shape(stone, ball)
		var body := PaintKit.add_mesh(stone, shapes[index % shapes.size()], _look(&"rock"))
		body.scale = Vector3.ONE * size
		world.add_child(stone)
		var way := (normal * randf_range(0.7, 1.4) + Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 0.7), randf_range(-1.0, 1.0))).normalized()
		stone.global_position = place + normal * 0.35 + way * 0.2
		stone.linear_velocity = way * randf_range(4.0, 9.0)
		stone.angular_velocity = Vector3(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		var tween := stone.create_tween()
		tween.tween_interval(randf_range(4.5, 7.0))
		tween.tween_property(body, ^"scale", Vector3.ONE * 0.01, 0.6)
		tween.tween_callback(stone.queue_free)


# --- Shapes and looks ---

static func slug(kind: ShotElement.Slug) -> Mesh:
	return _shapes_of("slug_rock" if kind == ShotElement.Slug.ROCK else "slug_ice")[0]


## A few of each kind, the same every time.
static func _shapes_of(kind: String) -> Array:
	if not _shapes.has(kind):
		var made: Array[Mesh] = []
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(kind)
		for index in 1 if kind.begins_with("slug") else 5:
			made.append(_shape(kind, dice))
			made[-1].surface_set_material(0, _look(&"ice" if kind == "slug_ice" or kind == "crystal" else &"rock"))
		_shapes[kind] = made
	return _shapes[kind]


static func _shape(kind: String, dice: RandomNumberGenerator) -> Mesh:
	var points := PackedVector3Array()
	match kind:
		"spike", "slug_rock", "stone": # A lump: rings of uneven corners, narrower or not toward the top.
			var rings: Array = [[0.0, 0.30], [0.45, 0.27], [0.8, 0.15], [1.0, 0.04]] if kind == "spike" else [[-0.45, 0.22], [-0.1, 0.5], [0.3, 0.42], [0.5, 0.14]]
			for ring: Array in rings:
				var corners := 5
				var turn := dice.randf() * TAU
				for corner in corners:
					var around := turn + TAU * corner / corners + dice.randf_range(-0.3, 0.3)
					var wide: float = ring[1] * dice.randf_range(0.75, 1.15)
					points.append(Vector3(cos(around) * wide, ring[0] + dice.randf_range(-0.05, 0.05), sin(around) * wide))
			if kind == "slug_rock":
				for index in points.size():
					points[index] = Vector3(points[index].x * 0.36, points[index].z * 0.36, -points[index].y * 0.62)
		"crystal", "slug_ice": # Six long faces and a slanted point.
			var lean := Vector2(dice.randf_range(-0.07, 0.07), dice.randf_range(-0.07, 0.07))
			var shoulder := dice.randf_range(0.62, 0.8)
			for corner in 6:
				var around := TAU * corner / 6.0 + dice.randf_range(-0.12, 0.12)
				var wide := 0.15 * dice.randf_range(0.8, 1.15)
				points.append(Vector3(cos(around) * wide * 0.72, 0.0, sin(around) * wide * 0.72))
				points.append(Vector3(cos(around) * wide, shoulder + dice.randf_range(-0.09, 0.09), sin(around) * wide))
			points.append(Vector3(lean.x, 1.0, lean.y))
			if kind == "slug_ice":
				points.append(Vector3(0.0, -0.35, 0.0))
				for index in points.size():
					points[index] = Vector3(points[index].x * 0.55, points[index].z * 0.55, 0.30 - points[index].y * 0.75)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	return PaintKit.faceted(hull)


static func _look(kind: StringName) -> Material:
	if not _looks.has(kind):
		_looks[kind] = PaintKit.material(ICE) if kind == &"ice" else PaintKit.paint(Color("c4ad8c"), PaintKit.Surface.ROCK)
	return _looks[kind]
