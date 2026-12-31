class_name ShotImpact
extends RefCounted
## What happens where a shot lands: the effect, light, shaking ground, marks, growths, sounds, and what the element does to what it met.

## How big impacts and what they leave are. A hit is usually 20 m or more away, and must still look heavy from there.
const SIZE: float = 1.4
## How thick snow must lie to count.
const SNOWY: float = 0.45
## How wet the open ground must be before lightning runs through it and fire hisses.
const SOAKED: float = 0.45


## `hit` is what a ray found: position, normal and collider, and `water` for water.
static func strike(world: Node3D, element: ShotElement, hit: Dictionary) -> void:
	var place: Vector3 = hit.position
	var normal: Vector3 = hit.normal if hit.normal != Vector3.ZERO else Vector3.UP
	var made_of := material_at(hit)
	var lean := normal if normal.y > 0.5 else (normal + Vector3.UP * 0.55).normalized()
	ShotEffects.play(world, StringName(element.key + "_impact"), ShotEffects.standing(place + normal * 0.05, lean, randf() * TAU), SIZE)
	ShotSounds.landed(element, place, made_of)
	if element.hold > 0.0:
		var stage := SoundKit.stage # The map may be gone by then, the stage never is.
		var clock := stage if stage != null else world
		clock.get_tree().create_timer(element.hold).timeout.connect(func() -> void:
			if is_instance_valid(world) and world.is_inside_tree():
				_break_loose(world, element, place, normal, hit, made_of))
	else:
		_break_loose(world, element, place, normal, hit, made_of)


static func _break_loose(world: Node3D, element: ShotElement, place: Vector3, normal: Vector3, hit: Dictionary, made_of: String) -> void:
	ShotEffects.shine(world, place + normal * 0.9, element.color, element.brightness, element.reach, element.fading)
	world.get_tree().call_group(&"feels_quakes", &"feel_quake", place, element.quake)
	var flows := made_of == "water"
	var alive := made_of == "body" # People and monsters keep no marks, and nothing grows out of them.
	if not flows and not alive:
		ShotRemains.mark(world, element, place, normal)
	if flows:
		ShotEffects.play(world, &"splash", Transform3D(Basis.IDENTITY, place), SIZE)
	if element.growth != ShotElement.Growth.NONE and not alive and (not flows or element.growth == ShotElement.Growth.CRYSTALS):
		ShotRemains.grow(world, element, place, normal)
	var damp := flows or made_of == "snow" or (SoundKit.stage != null and SoundKit.stage.wetness() > SOAKED and not SoundKit.stage.is_covered(place + normal * 0.3))
	if element.lingers and not flows and not alive and normal.y > 0.35 and not (damp and element.key == &"fire"):
		ShotRemains.linger(world, element, place, normal)
	_react(world, element, place, normal, made_of, damp)


## Fire on anything wet turns to steam. Lightning runs along water, wet ground and metal. Ice on water becomes a floe that cracks. Poison eats into metal.
static func _react(world: Node3D, element: ShotElement, place: Vector3, normal: Vector3, made_of: String, damp: bool) -> void:
	match element.key:
		&"fire":
			if damp:
				ShotEffects.play(world, &"steam", Transform3D(Basis.IDENTITY, place), SIZE)
				ShotSounds.reacted("steam", place)
		&"lightning":
			if damp or made_of == "metal":
				if normal.y > 0.5:
					ShotEffects.play(world, &"lightning_spread", ShotEffects.standing(place + normal * 0.04, normal, randf() * TAU))
				ShotSounds.reacted("conduct", place)
		&"ice":
			if made_of == "water":
				ShotSounds.reacted("freeze", place)
		&"poison":
			if made_of == "metal":
				ShotSounds.reacted("corrode", place)
		&"air":
			if made_of == "grass" or made_of == "leaves":
				ShotSounds.reacted("rustle", place)


## What was hit, as a word the sounds know: body, water, snow, wood, metal, rock, dirt, sand or grass.
static func material_at(hit: Dictionary) -> String:
	if hit.get(&"water", false):
		return "water"
	var thing := hit.collider as Node
	if thing == null:
		return "dirt"
	if thing is Creature or thing is CharacterBody3D:
		return "body"
	if thing.has_meta(&"footing") and (hit.normal as Vector3).y > 0.5:
		return thing.get_meta(&"footing")
	if thing is Vehicle:
		return "wood" if thing.has_meta(&"footing") else "metal"
	if thing is CollisionObject3D and (thing as CollisionObject3D).collision_layer & Shot.SOLID == Shot.ROCK_LAYER:
		return "rock"
	if thing.has_meta(&"struck"):
		return thing.get_meta(&"struck")
	if (hit.normal as Vector3).y > 0.5 and SoundKit.stage != null:
		return SoundKit.stage.footing((hit.position as Vector3) + Vector3.UP * 0.05, null)
	return "rock"
