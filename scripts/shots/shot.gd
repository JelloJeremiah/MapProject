class_name Shot
extends Node3D
## One shot on its way: it flies straight and as fast as a bullet, meets something, and lets its element loose there. Lightning and light arrive at once.
## Nothing here is remembered or random in a way that matters, so a shot can later be sent to other players as who, where from, where to.

const FARTHEST: float = 170.0
## What shots can hit: everything solid, and the rock of cliffs that otherwise only the camera feels.
const SOLID: int = 1 | 2
const ROCK_LAYER: int = 2
const SOUND_SPEED: float = 340.0

var element: ShotElement

var _way: Vector3 # Metres per second.
var _ignored: Array[RID] = []
var _gone: float = 0.0
var _bolt: ShotBolt
var _slug: MeshInstance3D
var _lamp: OmniLight3D


## Fires from `mouth` at `goal`. `chest` is a point inside whoever shoots: nothing between it and the mouth may be shot through.
static func fire(what: ShotElement, mouth: Vector3, goal: Vector3, chest: Vector3, shooter: CollisionObject3D) -> void:
	var world := world_of(shooter)
	var ahead := (goal - mouth).normalized()
	ShotEffects.play(world, StringName(what.key + "_muzzle"), Transform3D(Basis.looking_at(ahead, _up_for(ahead)), mouth))
	ShotEffects.shine(world, mouth + ahead * 0.35, what.color, what.brightness * 0.35, what.reach * 0.6, 0.16)
	ShotSounds.fired(what, mouth)
	world.get_tree().call_group(&"feels_quakes", &"feel_quake", mouth, 0.35 * what.kick)
	var ignored: Array[RID] = [shooter.get_rid()]
	var blocked := _meet(world, chest, mouth, ignored)
	if not blocked.is_empty(): # The barrel is inside a wall.
		ShotImpact.strike(world, what, blocked)
	elif what.speed <= 0.0:
		var end := mouth + ahead * FARTHEST
		var hit := _meet(world, mouth, end, ignored)
		ShotBeam.draw(world, what, mouth, end if hit.is_empty() else hit.position as Vector3)
		if not hit.is_empty():
			ShotImpact.strike(world, what, hit)
	else:
		var shot := Shot.new()
		shot.element = what
		shot._ignored = ignored
		shot._way = ahead * what.speed
		world.add_child(shot)
		shot.global_position = mouth
		shot._set_off()


## Shots belong to the map, so they leave with it.
static func world_of(shooter: Node3D) -> Node3D:
	var stage := SoundKit.stage
	if stage != null and is_instance_valid(stage.map) and stage.map.is_inside_tree():
		return stage.map
	return shooter.get_parent() as Node3D


static func _up_for(ahead: Vector3) -> Vector3:
	return Vector3.UP if absf(ahead.y) < 0.98 else Vector3.RIGHT


## The first thing between two points, water included, or nothing.
static func _meet(world: Node3D, from: Vector3, to: Vector3, ignored: Array[RID]) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var ask := PhysicsRayQueryParameters3D.create(from, to, SOLID, ignored)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ask)
	while not hit.is_empty() and (hit.collider as Node).is_in_group(&"unseen"): # Barriers nobody can see let shots through.
		ask.exclude = ask.exclude + [hit.rid]
		hit = world.get_world_3d().direct_space_state.intersect_ray(ask)
	var wet := _meet_water(world as GameMap, from, to if hit.is_empty() else hit.position as Vector3)
	return hit if wet.is_empty() else wet


## Water has no body to bump into, so its height is asked along the way.
static func _meet_water(map: GameMap, from: Vector3, to: Vector3) -> Dictionary:
	if map == null or to.y >= from.y:
		return {}
	var river := map.get_node_or_null(^"River") as MapRiver
	var lake := map.terrain.lake
	if river == null and lake == null and map.terrain.streams.is_empty():
		return {}
	var steps := clampi(ceili(from.distance_to(to) / 0.5), 1, 400)
	for step in range(1, steps + 1):
		var at := from.lerp(to, float(step) / steps)
		var level := WaterRipples.DRY
		if lake != null and lake.from_shore(at.x, at.z) < 0.0:
			level = lake.level
		elif river != null:
			level = river.surface_at(at.x, at.z)
		if level == WaterRipples.DRY:
			level = map.terrain.stream_level(at.x, at.z)
		if level > WaterRipples.DRY and at.y < level and at.y > level - 3.0 and from.y >= level - 0.05:
			return {&"position": Vector3(at.x, level, at.z), &"normal": Vector3.UP, &"collider": null, &"water": true}
	return {}


func _set_off() -> void:
	look_at(global_position + _way, _up_for(_way.normalized()))
	_bolt = ShotBolt.draw(world_of(self), element, global_position, _way.normalized())
	_lamp = OmniLight3D.new()
	_lamp.light_color = element.color
	_lamp.light_energy = element.brightness * 0.22
	_lamp.omni_range = element.reach * 0.55
	add_child(_lamp)
	if element.slug != ShotElement.Slug.NONE:
		_slug = MeshInstance3D.new()
		_slug.mesh = ShotRemains.slug(element.slug)
		_slug.scale = Vector3.ONE * 0.6
		_slug.layers = WaterMirror.UNREFLECTED
		add_child(_slug)


## With every picture rather than every step of physics: at this speed each one counts.
func _process(delta: float) -> void:
	var from := global_position
	var to := from + _way * delta
	var hit := _meet(world_of(self), from, to, _ignored)
	_gone += _way.length() * delta
	if not hit.is_empty():
		global_position = hit.position
		ShotImpact.strike(world_of(self), element, hit)
		_end()
		return
	global_position = to
	_bolt.reach(to)
	if _slug != null:
		_slug.rotate_z(delta * (25.0 if element.slug == ShotElement.Slug.ROCK else 40.0))
	if _gone > FARTHEST:
		_end()


func _end() -> void:
	if is_instance_valid(_bolt):
		_bolt.reach(global_position)
		_bolt.end()
	queue_free()
