class_name CrashFinder
extends Node
## Helps to find out why a graphics card freezes. Only there when "Find the crash.bat" starts the game.
## It writes down every second what is going on, so the last line of the report tells what was on the screen,
## and it keeps chosen effects switched off: `without=shadows,paint`, or `without=all`.

const EFFECTS: PackedStringArray = ["shadows", "paint", "plants", "particles", "sky"]

var _off: PackedStringArray
var _main: Node
var _look: Atmosphere
var _clouds: Array[GPUParticles3D] = []
var _since: float = 0.0
var _longest: float = 0.0


## The words after `--` that ask for it, or nothing.
static func wanted() -> bool:
	return OS.get_cmdline_user_args().has("find_crash")


func watch(main: Node, look: Atmosphere) -> void:
	_main = main
	_look = look
	process_priority = 1000 # After everybody else, so nothing switches an effect back on.
	for word in OS.get_cmdline_user_args():
		if word.begins_with("without="):
			var names := word.trim_prefix("without=")
			_off = EFFECTS if names == "all" else names.split(",")
	for effect in _off:
		if not EFFECTS.has(effect):
			push_error("There is no effect called %s to switch off." % effect)
	print("REPORT card: %s, driver: %s" % [RenderingServer.get_video_adapter_name(), " ".join(OS.get_video_adapter_driver_info())])
	print("REPORT %s, switched off: %s" % [RenderingServer.get_current_rendering_driver_name(), ", ".join(_off) if _off.size() > 0 else "nothing"])
	if _off.has("particles"):
		get_tree().node_added.connect(_still)
		for node in get_tree().root.find_children("*", "GPUParticles3D", true, false):
			_still(node)
	_switch_off()


func _process(delta: float) -> void:
	_switch_off()
	_longest = maxf(_longest, delta)
	_since += delta
	if _since < 1.0:
		return
	var player: Player = _main.get_node(^"Player")
	print("REPORT %s %s at %s, quality %d, mood %d, weather %d, %d fps, longest frame %d ms, %d MB, %d draws" % [
		Time.get_time_string_from_system(), _main.get_node(^"Map").scene_file_path.get_file().get_basename(),
		player.global_position.snappedf(0.1), _look.quality, _look.mood_index, _look.weather_index,
		Engine.get_frames_per_second(), roundi(_longest * 1000.0),
		roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	_since = 0.0
	_longest = 0.0


func _still(node: Node) -> void:
	if node is GPUParticles3D:
		_clouds.append(node)


## Every frame, because moods, maps and quality set these things again.
func _switch_off() -> void:
	var air := (_look.get_node(^"WorldEnvironment") as WorldEnvironment).environment
	for effect in _off:
		match effect:
			"shadows":
				for child in _look.get_children():
					if child is DirectionalLight3D:
						(child as DirectionalLight3D).shadow_enabled = false
			"paint": # The full-screen passes: paint, outlines, sun rays and bloom.
				(_look.get_node(^"Finish") as Node3D).hide()
				air.glow_enabled = false
			"plants":
				for group: StringName in [&"grass", &"foliage"]:
					for node in get_tree().get_nodes_in_group(group):
						if node is Node3D:
							(node as Node3D).hide()
			"particles":
				_clouds = _clouds.filter(func(cloud: Variant) -> bool: return is_instance_valid(cloud))
				for cloud in _clouds:
					cloud.hide()
				for child in _look.get_children():
					if child is WeatherEffects or child is AirLife:
						(child as Node3D).hide()
			"sky":
				air.background_mode = Environment.BG_COLOR
				air.background_color = Color(0.55, 0.68, 0.8)
				air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
