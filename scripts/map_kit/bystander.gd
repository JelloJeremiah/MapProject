class_name Bystander
extends StaticBody3D
## Somebody busy with one thing, in one place: chopping wood, sowing, sitting with a friend. For small scenes (MapScenes).
## They are the plain stand-in in one of three outfits. For a real character who works and greets, see `Helper`.

const MODEL: PackedScene = preload("res://characters/ranger/ranger.tscn")
const AWAKE: float = 45.0 ## Beyond this they hold still, and beyond twice this they are not drawn.

## A clip of the shared skeleton, such as `Farm_Harvest`, `Fixing_Kneeling`, `TreeChopping`, `Sitting_Talking`, `Idle_FoldArms`.
var doing: StringName = &"Idle"
var outfit: CharacterModel.Outfit = CharacterModel.Outfit.BROWN
var tool_held: Node3D ## Shown in the right hand.

static var _clips: Dictionary[StringName, Animation] = {}

var _model: CharacterModel
var _until_look: float = 0.0
var _is_awake: bool = true


static func _clip(title: StringName) -> Animation:
	if _clips.is_empty():
		for scene in CharacterModel.ANIMATION_SCENES:
			var source := scene.instantiate()
			var player := source.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
			for clip in player.get_animation_list():
				_clips.get_or_add(clip, player.get_animation(clip))
			source.free()
	if not _clips.has(title):
		push_error("There is no move called %s" % title)
		return _clips[&"Idle"]
	var own := _clips[title].duplicate() as Animation
	own.loop_mode = Animation.LOOP_LINEAR
	return own


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.2 if doing.begins_with("Sitting") or doing.begins_with("Fixing") else 1.7
	PaintKit.add_shape(self, shape, Transform3D(Basis(), Vector3.UP * shape.height * 0.5))
	_model = MODEL.instantiate() as CharacterModel
	_model.outfit = outfit
	_model.voice = CharacterModel.Voice.NONE
	if doing != &"Idle":
		_model.own_stand = _clip(doing)
	add_child(_model)
	if tool_held != null:
		var hand := BoneAttachment3D.new()
		hand.bone_name = "hand_r"
		_model.bones().add_child(hand)
		hand.add_child(tool_held)
	_model.animate(0.0, true, 0.016)
	# No two breathe or chop in time.
	(_model.find_child("MoveBlender", true, false) as AnimationTree).advance(fposmod(position.x * 1.7 + position.z * 2.3, 3.0))


func _process(delta: float) -> void:
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = 0.5
		var camera := get_viewport().get_camera_3d()
		var away := 0.0 if camera == null else camera.global_position.distance_to(global_position)
		visible = away < AWAKE * 2.0
		if _is_awake != (away < AWAKE):
			_is_awake = away < AWAKE
			_model.process_mode = Node.PROCESS_MODE_INHERIT if _is_awake else Node.PROCESS_MODE_DISABLED
	if _is_awake:
		_model.animate(0.0, true, delta)
