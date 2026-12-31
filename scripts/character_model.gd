class_name CharacterModel
extends Node3D
## The visible, animated character. Puts a head on an outfit, paints both, and blends
## between standing, walking, running, jumping and landing.
## Other characters extend this and build their own body in [method _make_body].

enum Outfit { GREEN, DARK, BROWN }
enum SkinTone { LIGHT, DARK }

const ASSETS: String = "res://assets/quaternius/"
const OUTFIT_SCENE: PackedScene = preload(ASSETS + "Male_Ranger.gltf")
const HEAD_SCENE: PackedScene = preload(ASSETS + "Superhero_Male_FullBody.gltf")
const ANIMATION_SCENES: Array[PackedScene] = [
	preload(ASSETS + "UAL1_Standard.glb"), preload(ASSETS + "UAL2_Standard.glb")]
const OUTFIT_COLORS: Array[Texture2D] = [
	preload(ASSETS + "ranger_green.png"), preload(ASSETS + "ranger_2.png"), preload(ASSETS + "ranger_3.png")]
const SKIN_COLORS: Array[Texture2D] = [preload(ASSETS + "skin_light.png"), preload(ASSETS + "skin_dark.png")]
const EYE_COLOR: Texture2D = preload(ASSETS + "eye_brown.png")

## Ground speed (metres per second) and length (seconds) of each clip, measured from the
## planted foot. Used to match the steps to the real movement so feet do not slide.
const PACES: Array[float] = [0.0, 0.98, 5.89, 8.93]
const LENGTHS: Array[float] = [2.5, 1.333, 0.933, 0.667]
const PACE_CLIPS: Array[StringName] = [&"Idle", &"Walk", &"Jog_Fwd", &"Sprint"]

@export var outfit: Outfit = Outfit.GREEN
@export var skin: SkinTone = SkinTone.LIGHT
## Brightens the outfit so it reads clearly in the painted world.
@export_range(0.5, 4.0, 0.1) var outfit_brightness: float = 1.5
## Seconds to ease between standing, jumping and landing.
@export_range(0.0, 1.0, 0.05) var blend_time: float = 0.2
## How quickly steps speed up and slow down. Lower is weightier.
@export_range(1.0, 20.0, 0.5) var step_response: float = 7.0

## The numbers it starts with, for the rules of the game. Without one it gets plain ones.
@export var sheet: CharacterSheet
@export_group("Own moves")
## A walk only this character has. Empty uses the walk everyone shares.
@export var own_walk: Animation
## How fast this character walks with it, in metres per second. The steps keep up by themselves.
@export_range(0.5, 3.0, 0.05) var own_walk_speed: float = 1.55
## A way of standing only this character has. Empty uses the shared one.
@export var own_stand: Animation
## A run only this character has. Empty uses the shared one.
@export var own_run: Animation
## A faster run only this character has, for running flat out. Empty uses the shared one.
@export var own_sprint: Animation
## How fast this character runs, in metres per second. 0 is the same as everyone.
@export_range(0.0, 12.0, 0.1) var own_run_speed: float = 0.0
## How strongly the view widens and streaks past at full speed. 0 is not at all.
@export_range(0.0, 2.0, 0.05) var speed_rush: float = 0.0
## Seconds from standing to full speed. 0 speeds up like everyone.
@export_range(0.0, 4.0, 0.05) var sprint_build: float = 0.0
## How far the body leans forward on top of its own run, in degrees, at full speed. See scripts/run_lean.gd.
@export_range(0.0, 40.0, 1.0) var run_lean: float = 0.0
## Wind streaming past while sprinting: ribbons of air, dust, sound and a ring at full speed. 0 is none. See scripts/sprint_wind.gd.
@export_range(0.0, 2.0, 0.05) var sprint_wind: float = 0.0
## Runs across lakes and rivers while fast enough, and sinks in when slowing down.
@export var runs_on_water: bool = false
@export_group("Own jump")
## Jumps only this character has. Each says when it fits: "run", "stand" (anything slower) or "walk" (slower, but not standing still). One is chosen at random, never the same twice in a row.
@export var own_jumps: AnimationLibrary
## Jump height, in metres. 0 is the same as everyone.
@export_range(0.0, 5.0, 0.1) var own_jump_height: float = 0.0
## Height of a second jump in mid-air, in metres. 0 is no second jump.
@export_range(0.0, 5.0, 0.1) var air_jump_height: float = 0.0
## With a second jump: which of `own_jumps` the first one may use. The others are kept for the second. When none fits, the first is a plain jump.
@export var first_jumps: PackedStringArray = []
## Extra speed gained when jumping while moving. 0.1 is a tenth more. 0 is the same as everyone (jump_push in player.gd).
@export_range(0.0, 1.0, 0.01) var jump_push: float = 0.0
## How much speed is kept in the air, and for a moment after landing. 0 is the same as everyone (momentum in player.gd), 1 is all of it.
@export_range(0.0, 1.0, 0.05) var momentum: float = 0.0
@export_group("Habits")
## Small things this character does now and then, such as running a hand through their hair.
@export var habits: AnimationLibrary
## Average seconds between habits while standing. The real gaps vary widely.
@export_range(3.0, 120.0, 1.0) var habit_gap_standing: float = 20.0
## Average seconds between habits while walking. Running doubles it.
@export_range(3.0, 120.0, 1.0) var habit_gap_moving: float = 32.0

@export_group("Guns")
## Guns this character can summon, the first one first. See scripts/gun.gd.
@export var guns: Array[PackedScene] = []
## How the right arm reaches out for a gun. See SUMMON in art/characters/jericho/moves/make_moves.py.
@export var summon_move: Animation

@export_group("Second form")
## The folder of the character this one can turn into with T, such as yuna_battle. Give that one this folder's name in turn.
@export var other_form: String = ""
## How the body moves meanwhile, on both forms. Only the form without armor needs it. See scripts/suit_up.gd.
@export var change_move: Animation
## The plates of this form's armor. Only the form with armor has it.
@export var armor: ArmorPlan

@export_group("Sword")
## Carries a drawn sword in both hands: the mesh called Sword in body.glb. See scripts/blade_pose.gd.
@export var drawn_sword: bool = false

@export_group("Sound")
## Whose recordings to use for breath, effort, greetings and the rare sigh.
@export var voice: Voice = Voice.NONE
## Above 1 is a smaller, younger voice and below 1 a bigger one.
@export_range(0.7, 1.4, 0.01) var voice_pitch: float = 1.0
## Below 1 is a heavier walk, above 1 a lighter one.
@export_range(0.6, 1.5, 0.01) var step_pitch: float = 1.0
## Louder or quieter feet, in decibels.
@export_range(-12.0, 6.0, 0.5) var step_loudness: float = 0.0

enum Voice { NONE, FEMALE_1, FEMALE_2, MALE_1, MALE_2 }

## What somebody does in their turn of a fight, and the move that shows it.
const DEEDS: Dictionary[StringName, StringName] = {&"strike": &"Sword_Attack", &"shoot": &"OverhandThrow", &"cast": &"Spell_Simple_Shoot",
		&"use": &"Interact", &"guard": &"Sword_Block", &"hurt": &"Hit_Chest"}

static var _moves: AnimationLibrary
static var _head: ArrayMesh

## Fine-tuning for step speed while walking, set so the planted foot stays put.
var walk_step_trim: float = 1.3

## The shared paces and lengths, with this character's own walk in place of the shared one.
var _paces: Array[float] = PACES.duplicate()
var _lengths: Array[float] = LENGTHS.duplicate()
## How fast the walk plays at walking speed.
var _walk_rate: float = 1.0
## What this character is busy with while standing, such as "engine". Only habits made for it then play. See scripts/helper.gd.
var busy_with: StringName = &""
var _habits: Habits
var _sounds: BodySounds
var _held: bool = false
var _other_files: PackedStringArray = []
var _other_kept: Array[Resource] = []
var _gun_pose: GunPose
var _blade_pose: BladePose
var _lean: RunLean
var _wind: SprintWind
var _gun: int = 0 # Which of the guns comes next.
var _tree: AnimationTree
var _pace: float = 0.0
var _state: StringName = &"ground"
var _landing_left: float = 0.0
var _jump_clips: Array[AnimationNodeAnimation] = [] # The second follows a first that may still be playing.
var _jump_left: float = 0.0
var _deed_clip: AnimationNodeAnimation
var _last_jump: StringName = &""


func _ready() -> void:
	var body := _make_body()
	body.rotation.y = PI # The models face +Z, our characters face -Z.
	add_child(body)
	_set_up_animation(body)
	if habits != null:
		_habits = Habits.new()
		_habits.name = "Habits"
		_habits.moves = habits
		_habits.gap_standing = habit_gap_standing
		_habits.gap_moving = habit_gap_moving
		_habits.expression = _show_look
		var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
		skeleton.add_child(_habits)
		var cloth := skeleton.get_node_or_null("Cloth")
		if cloth != null:
			skeleton.move_child(_habits, cloth.get_index()) # Before cloth, so coats follow the moves.
	if not guns.is_empty():
		_gun_pose = GunPose.new()
		_gun_pose.name = "GunPose"
		var bones := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
		bones.add_child(_gun_pose)
		bones.move_child(_gun_pose, 0) # Before cloth, so coats and scarves follow the arms.
		_gun_pose.set_up(self, summon_move)
	if drawn_sword:
		_blade_pose = BladePose.new()
		_blade_pose.name = "BladePose"
		_blade_pose.frame = self
		(body.find_children("*", "Skeleton3D")[0] as Skeleton3D).add_child(_blade_pose)
	if run_lean > 0.0:
		_lean = RunLean.new()
		_lean.name = "RunLean"
		_lean.frame = self
		var bones := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
		bones.add_child(_lean)
		bones.move_child(_lean, 0) # Before the arms, cloth and hair, so they follow it.
	if sprint_wind > 0.0:
		_wind = SprintWind.new()
		_wind.name = "SprintWind"
		_wind.strength = sprint_wind
		add_child(_wind)
	if other_form != "":
		_fetch_other_form()
	_sounds = BodySounds.new()
	_sounds.name = "Sounds"
	_sounds.model = self
	add_child(_sounds)


## Loads the other form in the background, so the change starts without a hitch.
func _fetch_other_form() -> void:
	var folder := "res://characters/%s/" % other_form
	var files := PackedStringArray([folder + other_form + ".tscn", folder + "body.glb"])
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with(".png"):
			files.append(folder + file)
	for file in files:
		if not ResourceLoader.has_cached(file):
			ResourceLoader.load_threaded_request(file)
	_other_files = files


## Files on their way are held on to here, or they would be forgotten again at once.
func _keep_other_form() -> void:
	for file in _other_files:
		if ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_LOADED:
			_other_kept.append(ResourceLoader.load_threaded_get(file))
			_other_files.erase(file)
			return


func bones() -> Skeleton3D:
	return find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D


## While true, something else decides how this body moves: no habits and no footsteps.
func set_led(led: bool) -> void:
	_held = led
	if _habits != null:
		_habits.stop()


func blade_pose() -> BladePose:
	return _blade_pose


## The body must hold the shared skeleton at Armature/Skeleton3D, so every animation fits it.
func _make_body() -> Node3D:
	var body := OUTFIT_SCENE.instantiate() as Node3D
	var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
	_paint_all(skeleton, OUTFIT_COLORS[outfit], outfit_brightness)
	_add_head(skeleton)
	return body


## Whether the body is in deep water. Set it before `animate`.
var swims: bool = false


## Call every physics frame with the real movement. Walking `backward` plays the steps in reverse.
func animate(speed: float, on_ground: bool, delta: float, backward: bool = false) -> void:
	if not _other_files.is_empty():
		_keep_other_form()
	_pace = lerpf(_pace, speed, 1.0 - exp(-step_response * delta))
	_landing_left = maxf(_landing_left - delta, 0.0)
	_jump_left = maxf(_jump_left - delta, 0.0)
	if _wind != null:
		_wind.live(0.0 if _held or swims else smoothstep(_paces[2], run_speed(_paces[3]) * 0.98, speed), on_ground, delta)
	if _lean != null:
		# Deeper still while gaining speed. In the air the jump decides.
		var gaining := clampf((speed - _pace) / 1.5, 0.0, 1.0) * 0.35
		var goal := smoothstep(_paces[1] + 0.5, run_speed(_paces[3]), _pace) + gaining * smoothstep(1.0, 4.0, _pace)
		_lean.amount = lerpf(_lean.amount, 0.0 if _held or swims or backward or not on_ground else deg_to_rad(run_lean) * goal, 1.0 - exp(-8.0 * delta))
	if swims:
		_change_state(&"swim")
		_tree.set(&"parameters/stroke/blend_position", _pace)
		if _habits != null:
			_habits.live(&"", delta)
		return
	if _state == &"swim":
		_change_state(&"ground" if on_ground else &"air")
	if not on_ground:
		if _jump_left <= 0.0:
			_change_state(&"air")
		elif _state != &"jump_again":
			_change_state(&"jump")
	elif _state in [&"air", &"jump", &"jump_again"]:
		_jump_left = 0.0
		if speed < 0.5:
			_landing_left = 0.75
			_change_state(&"land")
		else:
			_change_state(&"ground")
	elif _state == &"land" and (_landing_left <= 0.0 or speed > 0.5):
		_change_state(&"ground")
	if own_stand != null:
		_tree.set(&"parameters/moving/blend_amount", smoothstep(0.05, 0.9, _pace / _paces[1]))
	_tree.set(&"parameters/pace/blend_position", _pace if own_stand == null else maxf(_pace, _paces[1]))
	_tree.set(&"parameters/rate/scale", _step_rate(_pace) * (-1.0 if backward else 1.0))
	if _gun_pose != null:
		_gun_pose.live(delta, smoothstep(_paces[1] + 0.3, _paces[1] + 2.2, _pace), not on_ground)
	if _blade_pose != null:
		_blade_pose.live(delta, smoothstep(0.1, _paces[1], _pace), smoothstep(_paces[1] + 0.3, _paces[1] + 2.5, _pace), not on_ground)
	if _habits != null:
		var gait := &"stand" if _pace < 0.2 else (&"walk" if _pace < _paces[1] + 1.0 else &"run")
		if gait == &"stand" and busy_with != &"":
			gait = busy_with
		_habits.live(&"" if _held or gun_out() or _state != &"ground" else gait, delta)
	if not _held:
		_sounds.live(speed, on_ground, delta)


func has_guns() -> bool:
	return _gun_pose != null


func gun_out() -> bool:
	return _gun_pose != null and _gun_pose.shown


## The gun gathers from dust in the hand, or falls apart again.
func show_gun(out: bool) -> void:
	if _gun_pose == null or out == _gun_pose.shown:
		return
	if out:
		_gun_pose.take(guns[_gun])
	else:
		_gun_pose.drop()
	_rest_hands(_gun_pose.get_skeleton(), not out)
	if _habits != null:
		_habits.stop()


## Swaps the gun for the next one, and summons it if none is out.
func switch_gun() -> void:
	if _gun_pose == null:
		return
	if gun_out():
		_gun = (_gun + 1) % guns.size()
		_gun_pose.take(guns[_gun])
	else:
		show_gun(true)


## Raises the gun at a point in the world, or lowers it.
func aim_gun(aiming: bool, point: Vector3) -> void:
	if _gun_pose != null:
		_gun_pose.wants_aim = aiming
		_gun_pose.aim_point = point


## Whether the gun is whole, raised and steady enough to fire.
func gun_ready() -> bool:
	return gun_out() and is_instance_valid(_gun_pose.gun) and _gun_pose.gun.built >= 1.0 and _gun_pose.raised() >= 1.0


## The gun turns its drum to this element.
func choose_element(element: ShotElement, aloud: bool = true) -> void:
	if gun_out() and is_instance_valid(_gun_pose.gun):
		_gun_pose.gun.choose(element, aloud)


## Fires at a point in the world.
func fire_gun(element: ShotElement, point: Vector3, shooter: CollisionObject3D) -> void:
	var gun := _gun_pose.gun
	gun.choose(element, false)
	Shot.fire(element, gun.mouth(), point, global_position + Vector3.UP * 1.35, shooter)
	gun.go_off(element.kick)
	_gun_pose.kick(element.kick)


## 0 with the gun lowered or away, 1 with it fully raised.
func aimed() -> float:
	return _gun_pose.raised() if _gun_pose != null else 0.0


## Call when jumping, with the speed over the ground. Characters with jumps of their own choose one.
## `again` is a second jump in mid-air, and `lasts` how long this one will take on level ground, in seconds.
func jumped(speed: float, again: bool = false, lasts: float = 0.0) -> void:
	_jump_left = 0.0
	if again:
		_sounds.leap_again()
		if _wind != null:
			_wind.burst(Vector3(0.0, 0.05, 0.0), Vector3.UP, 2.6)
	else:
		_sounds.leap()
	if own_jumps == null:
		return
	var fast := speed > _paces[1] + 1.5
	var when := PackedStringArray(["run" if fast else "stand"])
	if speed > 0.6 and not fast:
		when.append("walk")
	var fitting: Array[StringName] = []
	for jump in own_jumps.get_animation_list():
		if own_jumps.get_animation(jump).get_meta(&"when") in when and (air_jump_height <= 0.0 or again != (jump in first_jumps)):
			fitting.append(jump)
	if fitting.is_empty():
		return
	if fitting.size() > 1:
		fitting.erase(_last_jump)
	_last_jump = fitting.pick_random()
	var length := own_jumps.get_animation(_last_jump).length
	var rate := clampf(length / lasts, 0.7, 1.6) if air_jump_height > 0.0 and lasts > 0.0 else 1.0 # A flip must be over before landing.
	_jump_clips[int(again)].animation = &"own_jumps/" + _last_jump
	_tree.set(&"parameters/jump_again_rate/scale" if again else &"parameters/jump_rate/scale", rate)
	_jump_left = length / rate + 0.3 # Then an ordinary fall, if the ground is far below.
	if again:
		_change_state(&"jump_again")


func run_speed(usual: float) -> float:
	return usual if own_run_speed <= 0.0 else own_run_speed


func jump_height(usual: float) -> float:
	return usual if own_jump_height <= 0.0 else own_jump_height


## Gives the wind of a sprint the colors of the map.
func enter_map(colors: MapColors) -> void:
	if _wind != null and colors != null:
		_wind.color_dust(colors)


## How much faster a jump makes this character, and how much of that speed lasts. Nobody has less than everyone's.
func push_of(usual: float) -> float:
	return maxf(usual, jump_push)


func momentum_of(usual: float) -> float:
	return maxf(usual, momentum)


## Plays one of DEEDS once, on top of standing.
func show_deed(what: StringName) -> void:
	if not DEEDS.has(what) or _state != &"ground" or _held or gun_out():
		return
	if _habits != null:
		_habits.stop()
	_deed_clip.animation = DEEDS[what]
	_tree.set(&"parameters/deed/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Whether the last step is over.
func is_still() -> bool:
	return _pace < 0.2


func habits_now() -> Habits:
	return _habits


## Says something in this character's voice: hello, laugh, breath, jump, land or idle.
func say(what: String) -> void:
	_sounds.say(what)


## Characters with a face show an expression here.
func _show_look(_expression: String, _amount: float, _ease_in: float, _hold: float, _ease_out: float) -> void:
	pass


## How fast this character walks, where [param usual] is everyone's speed.
func walk_speed(usual: float) -> float:
	return usual if own_walk == null else own_walk_speed


## How much faster than normal to play the blended clips so the feet keep up.
func _step_rate(pace: float) -> float:
	if pace <= _paces[1]:
		return _walk_rate
	for index in range(1, PACES.size() - 1):
		if pace <= _paces[index + 1]:
			var slow := _paces[index] / (_walk_rate if index == 1 else 1.0)
			var share := inverse_lerp(_paces[index], _paces[index + 1], pace)
			var stride := lerpf(slow * _lengths[index], _paces[index + 1] * _lengths[index + 1], share)
			var natural := stride / lerpf(_lengths[index], _lengths[index + 1], share)
			var trim := lerpf(walk_step_trim, 1.0, clampf((pace - 2.0) / 2.8, 0.0, 1.0))
			return clampf(pace / natural * trim, 0.7, 2.2)
	return pace / _paces[-1]


## Lets something else, such as a vehicle, pose the body on top of the animation.
func hold_pose(pose: SkeletonModifier3D) -> void:
	var skeleton := find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skeleton.add_child(pose)
	skeleton.move_child(pose, 0) # Before cloth, so coats and scarves follow the new pose.
	_rest_hands(skeleton, false)
	_held = true
	_put_sword_away(true)
	if _wind != null:
		_wind.still()
	if _lean != null:
		_lean.amount = 0.0
	if _habits != null:
		_habits.stop()


## Both hands are needed for riding, so the sword goes out of sight.
func _put_sword_away(away: bool) -> void:
	if _blade_pose != null:
		_blade_pose.firm = 0.0 if away else 1.0
		for part: String in ["Sword", "SwordGlow"]:
			(_blade_pose.get_skeleton().get_node(part) as Node3D).visible = not away


func release_pose(pose: SkeletonModifier3D) -> void:
	_held = false
	_put_sword_away(false)
	if is_instance_valid(pose):
		_rest_hands(pose.get_parent() as Skeleton3D, true)
		pose.get_parent().remove_child(pose)
		pose.queue_free()


## Characters whose hands hang open must close them to hold on to something.
func _rest_hands(skeleton: Skeleton3D, relaxed: bool) -> void:
	var hands := skeleton.get_node_or_null("OpenHands") as SkeletonModifier3D
	if hands != null:
		hands.active = relaxed


func current_state() -> StringName:
	return _state


func _change_state(state: StringName) -> void:
	if state == _state:
		return
	_state = state
	_tree.set(&"parameters/state/transition_request", state)


func _paint_all(parent: Node, picture: Texture2D, brightness: float) -> void:
	var look := _painted(picture, brightness)
	for part: MeshInstance3D in parent.find_children("*", "MeshInstance3D", true, false):
		part.material_override = look


func _painted(picture: Texture2D, brightness: float) -> ShaderMaterial:
	return PaintKit.material(PaintKit.PAINT, {
		&"base_color": Color.WHITE, &"picture": picture, &"picture_brightness": brightness, &"picture_lift": 0.72,
		&"strokes_follow_uv": true, &"stroke_scale": 1.6, &"rim_amount": 1.3})


func _add_head(skeleton: Skeleton3D) -> void:
	var source := HEAD_SCENE.instantiate()
	for part: MeshInstance3D in source.find_children("*", "MeshInstance3D"):
		var copy := MeshInstance3D.new()
		copy.name = part.name
		copy.skin = part.skin
		copy.mesh = part.mesh
		match str(part.name):
			"Eyes":
				copy.material_override = _painted(EYE_COLOR, 1.3)
			"Eyebrows":
				copy.material_override = PaintKit.paint(Color("3a2a22"))
			_:
				if _head == null:
					_head = _only_head(part)
				copy.mesh = _head
				copy.material_override = _painted(SKIN_COLORS[skin], 1.15)
		skeleton.add_child(copy)
		copy.skeleton = copy.get_path_to(skeleton)
	source.free()


## The base model is a whole body. Keep only what the head and neck bones move,
## so nothing pokes through the outfit.
static func _only_head(part: MeshInstance3D) -> ArrayMesh:
	var arrays := part.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var per_point := bones.size() / points.size()
	var keep_bones: Array[int] = []
	for bind in part.skin.get_bind_count():
		if part.skin.get_bind_name(bind) in [&"Head", &"neck_01"]:
			keep_bones.append(bind)
	var keep := PackedByteArray()
	for point in points.size():
		var share := 0.0
		for slot in per_point:
			if bones[point * per_point + slot] in keep_bones:
				share += weights[point * per_point + slot]
		keep.append(1 if share > 0.35 else 0)
	var kept := PackedInt32Array()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for corner in range(0, indices.size(), 3):
		if keep[indices[corner]] and keep[indices[corner + 1]] and keep[indices[corner + 2]]:
			kept.append_array([indices[corner], indices[corner + 1], indices[corner + 2]])
	arrays[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per_point == 8 else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


func _set_up_animation(body: Node3D) -> void:
	if _moves == null:
		_moves = AnimationLibrary.new()
		for scene in ANIMATION_SCENES:
			var source := scene.instantiate()
			var clips := source.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
			for clip in clips.get_animation_list():
				if not _moves.has_animation(clip):
					_moves.add_animation(clip, clips.get_animation(clip))
			source.free()
	var player := AnimationPlayer.new()
	player.name = "Moves"
	body.add_child(player)
	player.add_animation_library(&"", _moves)
	var pace_clips := PACE_CLIPS.duplicate()
	if own_walk != null:
		var own := AnimationLibrary.new()
		own.add_animation(&"Walk", own_walk)
		player.add_animation_library(&"own", own)
		pace_clips[1] = &"own/Walk"
		_paces[1] = own_walk_speed
		_lengths[1] = own_walk.length
		_walk_rate = own_walk_speed / float(own_walk.get_meta(&"speed", own_walk_speed))
		walk_step_trim = 1.0
	if own_run != null:
		var own := AnimationLibrary.new()
		own.add_animation(&"Run", own_run)
		player.add_animation_library(&"own_run", own)
		pace_clips[2] = &"own_run/Run"
		_paces[2] = own_run.get_meta(&"speed", PACES[2])
		_lengths[2] = own_run.length

	if own_sprint != null:
		var own := AnimationLibrary.new()
		own.add_animation(&"Sprint", own_sprint)
		player.add_animation_library(&"own_sprint", own)
		pace_clips[3] = &"own_sprint/Sprint"
		_paces[3] = own_sprint.get_meta(&"speed", PACES[3])
		_lengths[3] = own_sprint.length

	var pace := AnimationNodeBlendSpace1D.new()
	pace.min_space = 0.0
	pace.max_space = _paces[-1]
	# Keeps left and right steps lined up while blending from one gait to the next.
	pace.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE
	for index in PACES.size():
		pace.add_blend_point(_clip(pace_clips[index]), _paces[index], -1, PACE_CLIPS[index])

	var state := AnimationNodeTransition.new()
	state.xfade_time = blend_time
	for input: String in ["ground", "air", "land", "swim"] + (["jump", "jump_again"] if own_jumps != null else []):
		state.add_input(input)

	var graph := AnimationNodeBlendTree.new()
	graph.add_node(&"pace", pace)
	graph.add_node(&"rate", AnimationNodeTimeScale.new())
	graph.add_node(&"fall", _clip(&"Jump"))
	graph.add_node(&"touch_down", _clip(&"Jump_Land"))
	graph.add_node(&"state", state)
	graph.connect_node(&"rate", 0, &"pace")
	if own_stand == null:
		graph.connect_node(&"state", 0, &"rate")
	else:
		# Kept apart from the steps, so its slow breathing does not slow the feet when setting off.
		var still := AnimationLibrary.new()
		still.add_animation(&"Stand", own_stand)
		player.add_animation_library(&"own_stand", still)
		graph.add_node(&"stand", _clip(&"own_stand/Stand"))
		graph.add_node(&"moving", AnimationNodeBlend2.new())
		graph.connect_node(&"moving", 0, &"stand")
		graph.connect_node(&"moving", 1, &"rate")
		graph.connect_node(&"state", 0, &"moving")
	graph.connect_node(&"state", 1, &"fall")
	graph.connect_node(&"state", 2, &"touch_down")
	var stroke := AnimationNodeBlendSpace1D.new()
	stroke.min_space = 0.0
	stroke.max_space = 1.2
	stroke.add_blend_point(_clip(&"Swim_Idle"), 0.0, -1, &"Float")
	stroke.add_blend_point(_clip(&"Swim_Fwd"), 1.2, -1, &"Swim")
	graph.add_node(&"stroke", stroke)
	graph.connect_node(&"state", 3, &"stroke")
	if own_jumps != null:
		player.add_animation_library(&"own_jumps", own_jumps)
		for slot in 2:
			var title: StringName = [&"jump", &"jump_again"][slot]
			_jump_clips.append(_clip(&"own_jumps/" + own_jumps.get_animation_list()[0]))
			graph.add_node(title + "_clip", _jump_clips[slot])
			graph.add_node(title + "_rate", AnimationNodeTimeScale.new())
			graph.connect_node(title + "_rate", 0, title + "_clip")
			graph.connect_node(&"state", 4 + slot, title + "_rate")
	var deed := AnimationNodeOneShot.new()
	deed.fadein_time = 0.15
	deed.fadeout_time = 0.3
	_deed_clip = _clip(DEEDS[&"strike"])
	graph.add_node(&"deed", deed)
	graph.add_node(&"deed_clip", _deed_clip)
	graph.connect_node(&"deed", 0, &"state")
	graph.connect_node(&"deed", 1, &"deed_clip")
	graph.connect_node(&"output", 0, &"deed")

	_tree = AnimationTree.new()
	_tree.name = "MoveBlender"
	_tree.tree_root = graph
	body.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true
	_tree.set(&"parameters/state/transition_request", _state)


func _clip(clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node
