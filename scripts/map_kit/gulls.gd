class_name Gulls
extends Node3D
## Gulls that wheel over a harbor: long glides in wide circles, a few beats of the wings now and then.

const SIGHT: float = 260.0


class Bird:
	var body: Node3D
	var wings: Array[Node3D]
	var circle: Vector4 # Its middle, and how wide it is.
	var pace: float
	var luck: float


var _birds: Array[Bird] = []
var _clock: float = 0.0


func build(count: int, haunt: Vector3, luck: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = luck + 930
	for index in count:
		var bird := Bird.new()
		bird.body = Node3D.new()
		add_child(bird.body)
		PropKit.stand(bird.body, "harbor", "gull_flying", Transform3D.IDENTITY)
		for side: float in [1.0, -1.0]:
			var wing := Node3D.new()
			wing.position = Vector3(side * 0.05, 0.03, 0.0)
			bird.body.add_child(wing)
			PropKit.stand(wing, "harbor", "gull_wing", Transform3D(Basis() if side > 0.0 else Basis(Vector3.BACK, PI), Vector3.ZERO))
			bird.wings.append(wing)
		for part: MeshInstance3D in bird.body.find_children("*", "MeshInstance3D", true, false):
			part.visibility_range_end = SIGHT
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var out := Vector2.from_angle(random.randf() * TAU) * random.randf_range(0.0, 34.0)
		bird.circle = Vector4(haunt.x + out.x, haunt.y + random.randf_range(-5.0, 10.0), haunt.z + out.y, random.randf_range(9.0, 26.0))
		bird.pace = random.randf_range(6.0, 8.5) * (1.0 if random.randf() < 0.7 else -1.0)
		bird.luck = random.randf() * 100.0
		_birds.append(bird)


func _process(delta: float) -> void:
	_clock += delta
	for bird in _birds:
		var t := _clock + bird.luck
		var wide := bird.circle.w * (1.0 + 0.25 * sin(t * 0.13))
		var angle := t * bird.pace / bird.circle.w
		var place := Vector3(bird.circle.x + cos(angle) * wide, bird.circle.y + sin(t * 0.21) * 2.5, bird.circle.z + sin(angle) * wide)
		var turning := signf(bird.pace)
		var ahead := Vector3(-sin(angle), 0.0, cos(angle)) * turning
		bird.body.transform = Transform3D(Basis.looking_at(ahead) * Basis(Vector3.BACK, -turning * 0.35), place)
		var beats := smoothstep(0.35, 0.6, sin(t * 0.5))
		var lift := 0.12 + sin(t * 11.0) * 0.55 * beats + sin(t * 1.7) * 0.03
		bird.wings[0].rotation.z = lift
		bird.wings[1].rotation.z = -lift
