class_name SuitUp
extends Node3D
## Changes a character into their armored form, and back by running the same film backward.
## Both bodies stand in the same spot and move as one (ClipPose). A wave of light burns the clothes away and leaves the body of
## the other form, plates of armor fly in and lock on (shaders/suit.gdshaderinc), the visor closes and the sword is drawn.
## Everything here follows from the time alone, so it can run at any speed and in both directions.

signal done

## How fast the change runs, putting armor on and taking it off.
const PACE_ON: float = 1.0
const PACE_OFF: float = 1.5
## How much faster once T is pressed again.
const HURRY: float = 2.6
## When things happen, in seconds of the clip (art/characters/yuna/moves/change.py).
const WAVE := Vector2(0.98, 1.62)
const WAVE_REACH: float = 1.9
const CROWN := Vector2(4.22, 4.74)
const LAMPS: float = 4.92
const VISOR: float = 4.55 # Its sound starts here and ends with the visor in place.
const GRIP: float = 5.27
const DRAWN: float = 5.50
const BLADE_READY := Vector2(6.45, 7.15)
## How long a plate is on its way.
const FLIGHT: float = 0.80
## For each group of plates: when it locks on, where it comes from (to her side, up, ahead), from how far, and how much it
## turns on the way. Groups on both sides share a line, and the right one locks on [constant RIGHT_LATER] later.
const PLATES: Dictionary[String, Array] = {
	"foot": [1.86, Vector3(0.5, 0.3, 1.0), 0.50, 60.0], "greave": [1.98, Vector3(0.2, 0.1, 1.0), 0.65, -50.0],
	"calf": [2.10, Vector3(0.6, 0.1, -1.0), 0.65, 50.0], "knee": [2.24, Vector3(0.3, 0.4, 1.0), 0.60, 90.0],
	"cuisse": [2.60, Vector3(0.5, 0.0, 1.0), 0.70, -40.0], "thigh": [2.68, Vector3(1.0, 0.1, -0.4), 0.70, 45.0],
	"hip": [2.76, Vector3(1.0, 0.4, 0.2), 0.70, -60.0], "tail": [2.84, Vector3(0.4, 0.2, -1.0), 0.80, 70.0],
	"spine": [2.86, Vector3(0.0, 0.3, -1.0), 0.80, 0.0], "belly": [2.90, Vector3(0.7, -0.2, 1.0), 0.65, 35.0],
	"rib": [2.96, Vector3(1.0, 0.0, 0.5), 0.70, -35.0], "sternum": [3.00, Vector3(0.0, 0.2, 1.0), 0.85, 0.0],
	"breast": [3.06, Vector3(1.0, -0.45, 0.8), 0.80, 30.0], "scapula": [3.12, Vector3(0.8, 0.2, -1.0), 0.75, 40.0],
	"wing": [3.24, Vector3(0.7, 0.5, -1.0), 0.95, -80.0], "collar": [3.32, Vector3(0.7, 1.0, 0.3), 0.60, 40.0],
	"rerebrace": [3.40, Vector3(1.0, 0.1, 0.0), 0.60, 90.0], "couter": [3.48, Vector3(0.8, -0.3, -0.7), 0.60, -90.0],
	"vambrace": [3.56, Vector3(0.6, 0.8, 0.4), 0.65, 120.0], "catcher": [3.62, Vector3(1.0, 0.2, -0.4), 0.70, -120.0],
	"hand": [3.66, Vector3(0.2, 1.0, 0.6), 0.50, 60.0], "pauldron": [3.76, Vector3(0.7, 1.0, 0.0), 0.75, -45.0],
	"vee2": [3.86, Vector3(1.0, 0.3, 0.1), 0.80, 30.0], "vee1": [3.95, Vector3(1.0, 0.6, 0.1), 0.80, -30.0],
	"vee0": [4.04, Vector3(1.0, 0.9, 0.1), 0.80, 30.0],
	# The helmet: its shell comes down over her head, the neck guard laps on plate by plate, the jaw closes, and last of all
	# the brow and the red visor.
	"shell": [4.50, Vector3(0.0, 1.0, -0.35), 0.50, 0.0], "guard0": [4.56, Vector3(0.0, 0.4, -1.0), 0.50, 20.0],
	"guard1": [4.62, Vector3(0.0, 0.1, -1.0), 0.55, -20.0], "guard2": [4.68, Vector3(0.0, -0.3, -1.0), 0.60, 20.0],
	"jaw": [4.70, Vector3(0.0, -0.5, 1.0), 0.40, 0.0], "brow": [4.80, Vector3(0.0, 0.7, 1.0), 0.36, 0.0],
	"visor": [4.88, Vector3(0.0, 0.1, 1.0), 0.30, 0.0],
}
const RIGHT_LATER: float = 0.05
## What the view does: time, turned from straight ahead of her (degrees, to her left), tilt, distance, height it looks at.
const VIEW: Array[Array] = [
	[0.0, 24.0, -4.0, 3.3, 1.15], [0.95, 10.0, -2.0, 2.5, 1.18], [1.35, -4.0, 4.0, 3.7, 1.05], [2.0, -34.0, 6.0, 2.7, 0.62],
	[2.65, -52.0, 3.0, 2.7, 0.85], [3.1, -16.0, 1.0, 2.6, 1.15], [3.65, 34.0, -4.0, 2.2, 1.22], [4.10, 40.0, -2.0, 1.9, 1.32],
	[4.45, 22.0, 1.0, 1.25, 1.47], [4.90, 8.0, 2.0, 1.35, 1.46], [5.35, 6.0, 0.0, 2.9, 1.15], [5.75, -18.0, 5.0, 3.5, 1.02], [7.0, -30.0, 3.0, 3.6, 1.05]]
const LIGHT := Color(0.37, 0.85, 0.96)

var _plain: CharacterModel
var _armed: CharacterModel
var _armed_bones: Skeleton3D
var _next: CharacterModel
var _last: CharacterModel
var _clips: Array[ClipPose] = []
var _length: float = 1.0
var _time: float = 0.0
var _way: float = 1.0
var _hurried: bool = false
var _plan: ArmorPlan
var _locks: PackedFloat32Array = [] # When each group locks on, 0 for the body.
var _ways: PackedVector3Array = [] # Where each group comes from, with the distance.
var _spins: PackedFloat32Array = []
var _group_bones: PackedInt32Array = []
var _binds: Dictionary[String, Transform3D] = {} # From the resting mesh to each bone.
var _burning: Array[ShaderMaterial] = [] # What the plain form is made of.
var _forming: Array[ShaderMaterial] = [] # What the armored form is made of.
var _plates: Array[ShaderMaterial] = []
var _lamps: Array[ShaderMaterial] = []
var _lamp_energy: float = 1.0
var _light := OmniLight3D.new()
var _sparks: Array[GPUParticles3D] = []
var _spark: int = 0
var _embers: GPUParticles3D
var _camera: FollowCamera
var _view: float = 0.0


## Starts the change of [param last] into [param next]. Both are already in the scene.
func begin(last: CharacterModel, next: CharacterModel) -> void:
	_last = last
	_next = next
	_armed = next if next.armor != null else last
	_plain = last if _armed == next else next
	_plan = _armed.armor
	_armed_bones = _armed.bones()
	_length = _plain.change_move.length
	_way = PACE_ON if _armed == next else -PACE_OFF
	_time = 0.0 if _way > 0.0 else _length
	for model: CharacterModel in [_plain, _armed]:
		model.set_led(true)
		var pose := ClipPose.new()
		pose.name = "ClipPose"
		pose.clip = model.change_move if model.change_move != null else _plain.change_move
		model.bones().add_child(pose)
		model.bones().move_child(pose, 0) # Before cloth and the sword arm.
		_clips.append(pose)
	_burning = _materials(_plain)
	_forming = _materials(_armed)
	for shine in _lamps:
		_lamp_energy = shine.get_shader_parameter(&"glow_energy")
	for skin: MeshInstance3D in _armed_bones.find_children("*", "MeshInstance3D", true, false):
		if skin.name == &"Armor":
			_plates = _of(skin)
		for bind in (skin.skin.get_bind_count() if skin.skin != null else 0):
			var bone := skin.skin.get_bind_bone(bind)
			_binds[String(skin.skin.get_bind_name(bind)) if bone < 0 else _armed_bones.get_bone_name(bone)] = skin.skin.get_bind_pose(bind)
	for look in _plates:
		look.set_shader_parameter(&"suit_flies", true)
	_plan_flights()
	_make_effects()
	_armed_bones.skeleton_updated.connect(_place_plates)
	_camera = get_viewport().get_camera_3d().get_parent() as FollowCamera
	_say(_time, _time)
	_show()


## Pressing the key again: the rest goes by faster.
func hurry() -> void:
	_hurried = true


func time() -> float:
	return _time


## Ends it at once, with the new form whole.
func finish() -> void:
	set_process(false) # It lives on until the end of this frame.
	set_physics_process(false)
	for look: ShaderMaterial in _burning + _forming:
		look.set_shader_parameter(&"suit_wave", 0.0)
	for look in _plates:
		look.set_shader_parameter(&"suit_flies", false)
	for shine in _lamps:
		shine.set_shader_parameter(&"glow_energy", _lamp_energy)
	if _armed_bones.skeleton_updated.is_connected(_place_plates):
		_armed_bones.skeleton_updated.disconnect(_place_plates)
	for pose in _clips:
		pose.get_parent().remove_child(pose)
		pose.queue_free()
	_clips.clear()
	_loosen_hands(_next, 1.0)
	if _next == _armed:
		for part: String in ["Sword", "SwordGlow"]:
			(_armed_bones.get_node(part) as Node3D).transform = Transform3D.IDENTITY
		for part: String in ["Sword", "SwordGlow", "Glow"]:
			(_armed_bones.get_node(part) as Node3D).show()
		_armed.blade_pose().influence = 1.0
	_next.show()
	_next.set_led(false)
	if _camera != null:
		_camera.staged = 0.0
		_camera.punch = 0.0
	_last.get_parent().remove_child(_last)
	_last.queue_free()
	done.emit()
	queue_free()


func _physics_process(delta: float) -> void:
	_last.rotation = _next.rotation
	_last.animate(0.0, true, delta)


func _process(delta: float) -> void:
	var before := _time
	_time = clampf(_time + delta * _way * (HURRY if _hurried else 1.0), 0.0, _length)
	_say(before, _time)
	_show()
	_lead_camera(delta)
	if _time >= _length if _way > 0.0 else _time <= 0.0:
		finish()


## Puts everything where it belongs at this time. Plates follow in [method _place_plates], once the body has moved.
func _show() -> void:
	var weight := smoothstep(0.0, 0.32, _time) * (1.0 - smoothstep(_length - 0.55, _length, _time))
	for pose in _clips:
		pose.time = _time
		pose.weight = weight
	for model: CharacterModel in [_plain, _armed]:
		_loosen_hands(model, 1.0 - weight)
	_armed.blade_pose().influence = smoothstep(BLADE_READY.x, BLADE_READY.y, _time)
	_plain.visible = _time < CROWN.y + 0.15
	_armed.visible = _time > WAVE.x - 0.05
	var chest := _armed_bones.global_transform * _armed_bones.get_bone_global_pose(_armed_bones.find_bone("spine_03")).origin
	var passed := inverse_lerp(WAVE.x, WAVE.y, _time)
	var reach := Vector4(chest.x, chest.y, chest.z, -0.3 if passed <= 0.0 else (WAVE_REACH * passed ** 1.4 if passed < 1.0 else 9.0))
	var ahead := -_next.global_basis.z.normalized()
	var over := (ahead * 0.5 + Vector3.DOWN * 0.86).normalized()
	var closed := inverse_lerp(CROWN.x, CROWN.y, _time)
	var crown := Vector4(over.x, over.y, over.z, -9.0 if closed <= 0.0 else (lerpf(-0.62, 0.22, closed) if closed < 1.0 else 9.0))
	var neck := _armed_bones.global_transform * _armed_bones.get_bone_global_pose(_armed_bones.find_bone("neck_01")).origin
	for look in _burning:
		_set_wave(look, 1.0, reach, crown, neck.y)
	for look in _forming:
		_set_wave(look, -1.0, reach, crown, neck.y)
	(_plain.bones().get_node("Glow") as Node3D).visible = _time < WAVE.x + 0.25
	(_armed_bones.get_node("Glow") as Node3D).visible = _time > LAMPS
	(_armed_bones.get_node("SwordGlow") as Node3D).visible = _time > DRAWN
	# The lamps stutter, flare and settle.
	var on := _time - LAMPS
	var lit := 0.0 if on < 0.0 else (absf(sin(on * 55.0)) * 1.6 if on < 0.16 else 1.0 + 2.2 * exp(-(on - 0.16) * 5.0))
	for shine in _lamps:
		shine.set_shader_parameter(&"glow_energy", _lamp_energy * lit)
	var gather := smoothstep(0.35, WAVE.x, _time) * float(_time < WAVE.x) * 1.2
	var blast := exp(-(_time - WAVE.x) * 4.5) * 2.6 if _time >= WAVE.x else 0.0
	var flare := exp(-on * 5.0) * 2.0 if on > 0.0 else 0.0
	_light.light_energy = gather + blast + flare + _brightest() * 0.5
	_light.global_position = chest + ahead * 0.55 + Vector3.UP * 0.05
	_embers.global_position = chest


func _set_wave(look: ShaderMaterial, way: float, reach: Vector4, crown: Vector4, neck: float) -> void:
	look.set_shader_parameter(&"suit_wave", way)
	look.set_shader_parameter(&"suit_reach", reach)
	look.set_shader_parameter(&"suit_crown", crown)
	look.set_shader_parameter(&"suit_neck", neck)


func _place_plates() -> void:
	var rows := PackedVector4Array()
	var flashes := PackedFloat32Array()
	rows.resize(192)
	flashes.resize(64)
	for group in range(1, _plan.titles.size()):
		var place: Variant = _flight(group)
		flashes[group] = _flash(group)
		if place == null:
			continue
		var at: Transform3D = place
		for row in 3:
			rows[group * 3 + row] = Vector4(at.basis.x[row], at.basis.y[row], at.basis.z[row], at.origin[row])
	for look in _plates:
		look.set_shader_parameter(&"suit_rows", rows)
		look.set_shader_parameter(&"suit_flash", flashes)
	# Until it is drawn the sword sits in the scabbard, though it is made to follow the hand.
	var hand := _armed_bones.get_bone_global_pose(_armed_bones.find_bone("hand_r")) * _binds["hand_r"]
	var hips := _armed_bones.get_bone_global_pose(_armed_bones.find_bone("pelvis")) * _binds["pelvis"]
	var stowed := hips * _plan.sheathed * hand.affine_inverse()
	var out := smoothstep(GRIP, DRAWN, _time)
	var there := Transform3D.IDENTITY if out >= 1.0 else (stowed if out <= 0.0 else stowed.interpolate_with(Transform3D.IDENTITY, out))
	if out > 0.0 and out < 1.0: # The grip stays in the hand while the blade swings free.
		var held := hand * _hold()
		there.origin += held.lerp(stowed * held, (1.0 - out) ** 3) - there * held
	for part: String in ["Sword", "SwordGlow"]:
		(_armed_bones.get_node(part) as Node3D).transform = there


## The middle of the grip, on the resting mesh.
func _hold() -> Vector3:
	return (_binds["hand_r"].affine_inverse() * _armed_bones.get_bone_rest(_armed_bones.find_bone("middle_01_r")).origin)


## Where a group of plates is now compared to where it belongs, or null while it is nowhere to be seen.
func _flight(group: int) -> Variant:
	var left := _locks[group] - _time # Seconds until it locks on.
	if left >= FLIGHT:
		return null
	var bone := _group_bones[group]
	var middle := _armed_bones.get_bone_global_pose(bone) * _binds[_plan.bones[group]] * _plan.middles[group]
	var size := 1.0
	var off := Vector3.ZERO
	var turned := 0.0
	if left > 0.0:
		var gone := 1.0 - left / FLIGHT
		size = smoothstep(0.0, 0.30, gone)
		# It appears, hangs in the air for a moment, and then leaps home.
		var leap := smoothstep(0.55, 1.0, gone)
		leap = leap * leap * leap
		var loose := (1.0 - 0.18 * smoothstep(0.0, 0.6, gone)) * (1.0 - leap)
		var own := float(group) * 2.4
		off = _ways[group] * loose + Vector3(sin(_time * 5.0 + own), sin(_time * 6.0 + own * 1.7), sin(_time * 4.0 + own * 2.3)) * 0.018 * loose
		turned = deg_to_rad(_spins[group]) * loose
	elif left > -0.25:
		off = _ways[group].normalized() * 0.014 * exp(left * 16.0) * sin(-left * 42.0) # It rings a little.
	var turn := Basis(Vector3(sin(float(group)), 1.0, cos(float(group) * 1.7)).normalized(), turned).scaled(Vector3.ONE * maxf(size, 0.001))
	return Transform3D(turn, middle + off - turn * middle)


func _flash(group: int) -> float:
	var since := _time - _locks[group]
	if since >= 0.0:
		return 1.5 * exp(-since * 9.0)
	return 0.45 * (1.0 - smoothstep(-FLIGHT, -FLIGHT * 0.45, since)) # Still made of light when it appears.


func _brightest() -> float:
	var most := 0.0
	for group in range(1, _locks.size()):
		if _time >= _locks[group]:
			most = maxf(most, _flash(group))
	return most


## Sounds, sparks and expressions, for everything that happened between two moments.
func _say(from: float, to: float) -> void:
	var here := _next.global_position + Vector3.UP
	var on := _way > 0.0
	var hit := func(moment: float) -> bool: return (from < moment and moment <= to) if on else (to <= moment and moment < from)
	for group in range(1, _locks.size()):
		if hit.call(_locks[group]):
			var bone := _armed_bones.get_bone_global_pose(_group_bones[group]) * _binds[_plan.bones[group]]
			_spray(_armed_bones.global_transform * (bone * _plan.middles[group]))
			if not _plan.titles[group].ends_with("_r"): # Both sides sound as one.
				SoundKit.play("suit/lock", here, -7.0, 1.0 if on else 0.86, 1.3)
		if hit.call(_locks[group] - FLIGHT * 0.45) and group % 5 == 0:
			SoundKit.play("suit/rush", here, -13.0, 1.0, 1.5)
	if hit.call(0.12) and on:
		SoundKit.play("suit/charge", here, -5.0, 1.0, 0.3)
		_plain._show_look("focus", 1.0, 0.3, 0.6, 0.2)
	if hit.call(WAVE.x):
		SoundKit.play("suit/burst", here, -2.0, 1.0, 0.4)
		if on:
			_plain._show_look("grit", 1.0, 0.08, 2.6, 0.5)
			_plain.say("jump")
		_embers.restart()
	for stomp: float in [2.12, 2.56]:
		if hit.call(stomp):
			SoundKit.play("steps/metal_land", here + Vector3.DOWN, -2.0, 0.8)
	if hit.call(VISOR):
		SoundKit.play("suit/visor", here, -5.0, 1.0 if on else 0.9, 0.4)
	if hit.call(GRIP + 0.04):
		SoundKit.play("suit/draw", here, -4.0, 1.0 if on else 0.82, 0.5)


func _lead_camera(delta: float) -> void:
	if _camera == null:
		return
	var left := _length - _time if _way > 0.0 else _time
	_view = move_toward(_view, 1.0 if left / absf(_way) > 0.85 else 0.0, delta / (0.8 * (1.0 / HURRY if _hurried else 1.0)))
	_camera.staged = smoothstep(0.0, 1.0, _view)
	var step := 1
	while step < VIEW.size() - 1 and _time > float(VIEW[step][0]):
		step += 1
	var share := smoothstep(0.0, 1.0, inverse_lerp(VIEW[step - 1][0], VIEW[step][0], _time))
	var at: Array[float] = []
	for part in range(1, 5):
		at.append(lerpf(VIEW[step - 1][part], VIEW[step][part], share))
	_camera.stage = Vector4(_next.global_rotation.y + PI + deg_to_rad(at[0]), deg_to_rad(at[1]), at[2], at[3])
	var blast := _time - WAVE.x
	_camera.punch = 0.9 * exp(-blast * 4.0) if blast > 0.0 else 0.0


func _plan_flights() -> void:
	for group in _plan.titles.size():
		var title := _plan.titles[group]
		var side := 1.0 if title.ends_with("_l") else (-1.0 if title.ends_with("_r") else 0.0)
		var kind := title.trim_suffix("_l").trim_suffix("_r")
		var flight: Array = PLATES.get(kind, [0.0, Vector3.ZERO, 0.0, 0.0])
		var way := (flight[1] as Vector3).normalized() if flight[1] != Vector3.ZERO else Vector3.ZERO
		_locks.append(float(flight[0]) + (RIGHT_LATER if side < 0.0 else 0.0))
		_ways.append(Vector3(way.x * side, way.y, way.z) * float(flight[2]))
		_spins.append(float(flight[3]) * (side if side != 0.0 else 1.0))
		_group_bones.append(_armed_bones.find_bone(_plan.bones[group]))
		if group > 0 and not PLATES.has(kind):
			push_error("SuitUp has no flight for the plates called %s" % kind)


func _loosen_hands(model: CharacterModel, share: float) -> void:
	var hands := model.bones().get_node_or_null("OpenHands") as SkeletonModifier3D
	if hands != null and model is InkCharacter:
		hands.influence = (model as InkCharacter).open_hands * share


func _materials(model: CharacterModel) -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	for part: MeshInstance3D in model.bones().find_children("*", "MeshInstance3D", true, false):
		if String(part.name).ends_with("Glow"):
			if model == _armed:
				_lamps.append_array(_of(part))
			continue
		found.append_array(_of(part))
	return found


func _of(part: MeshInstance3D) -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	for surface in part.mesh.get_surface_count():
		var look := part.get_active_material(surface) as ShaderMaterial
		while look != null:
			found.append(look)
			look = look.next_pass as ShaderMaterial
	return found


func _make_effects() -> void:
	_light.light_color = LIGHT
	_light.omni_range = 7.0
	_light.light_energy = 0.0
	add_child(_light)
	_embers = _emitter(260, 1.1, Vector2(0.4, 2.6), 0.45, 0.35)
	(_embers.process_material as ParticleProcessMaterial).gravity = Vector3(0.0, 0.9, 0.0)
	for index in 12:
		_sparks.append(_emitter(18, 0.34, Vector2(1.2, 4.0), 0.03, 1.0))


## Small streaks of light that fly apart from a point.
func _emitter(count: int, life: float, speed: Vector2, around: float, long: float) -> GPUParticles3D:
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = around
	how.direction = Vector3.UP
	how.spread = 180.0
	how.initial_velocity_min = speed.x
	how.initial_velocity_max = speed.y
	how.damping_min = 2.0
	how.damping_max = 5.0
	how.gravity = Vector3(0.0, -4.0, 0.0)
	how.scale_min = 0.5
	how.scale_max = 1.4
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	var shrinking := CurveTexture.new()
	shrinking.curve = shrink
	how.scale_curve = shrinking
	var streak := QuadMesh.new()
	streak.size = Vector2(0.007, 0.007 + 0.045 * long)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.disable_fog = true
	look.albedo_color = Color(0.65, 0.95, 1.0) * 1.6
	streak.material = look
	var made := GPUParticles3D.new()
	made.process_material = how
	made.draw_pass_1 = streak
	made.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	made.amount = count
	made.lifetime = life
	made.one_shot = true
	made.explosiveness = 0.95
	made.emitting = false
	made.layers = WaterMirror.UNREFLECTED
	made.visibility_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	add_child(made)
	return made


func _spray(place: Vector3) -> void:
	var emitter := _sparks[_spark]
	_spark = (_spark + 1) % _sparks.size()
	emitter.global_position = place
	emitter.restart()
