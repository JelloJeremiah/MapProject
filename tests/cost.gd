extends SceneTree
## Shows what each effect costs, by switching them off one at a time. Run it alone.
## Add `-- quality=2 place=river` to choose where, `only=nothing,reflections` for some effects,
## `map=cave` for another map, or `run` to run about while measuring. `first=msaa,mist` switches those
## off for good before anything is measured, to find out which effect makes a graphics card crash.
## `msaa=0`, `1` or `2` picks no, 2x or 4x edge smoothing instead of the quality's own.
## `switch` changes the quality nine times instead of measuring, which has crashed a Radeon RX 5700 XT.

const EFFECTS: Array[StringName] = [
	&"nothing", &"msaa", &"mist", &"ssao", &"shadows", &"soft_shadows", &"wide_sun", &"four_splits", &"half_msaa", &"glow", &"paint_pass",
	&"grass", &"undergrowth", &"far_forest", &"reflections", &"trees", &"air", &"nothing",
]

var _main: Node
var _look: Atmosphere
var _quality: int = 2


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var place := "start"
	var chosen := EFFECTS
	var title := ""
	var running := false
	var switching := false
	var smoothing := -1
	var first := PackedStringArray()
	for word in OS.get_cmdline_user_args():
		var pair := word.split("=")
		match pair[0]:
			"quality": _quality = int(pair[1])
			"place": place = pair[1]
			"map": title = pair[1]
			"run": running = true
			"msaa": smoothing = int(pair[1])
			"switch": switching = true
			"first": first = pair[1].split(",")
			"only":
				chosen = []
				for effect in pair[1].split(","):
					chosen.append(StringName(effect))
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_look = _main.get_node("Atmosphere")
	if title != "":
		await _main.call("change_map", title.capitalize())
	_look.set_weather(0, true)
	_look.set_quality(_quality)
	for effect in first:
		_switch(StringName(effect), false)
	if place == "river":
		var land: RefCounted = _main.get_node("Map").get("terrain")
		var x: float = land.get("river").call("center", 6.0)
		_main.get_node("Player").call("place_at", Vector3(x, float(land.call("height_at", x, 6.0)) + 0.1, 6.0))
		(_main.get_node("FollowCamera") as Node3D).rotation_degrees = Vector3(-28.0, 20.0, 0.0)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if smoothing >= 0:
		root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][smoothing]
	await create_timer(1.0).timeout
	if switching:
		# Changing quality rebuilds every picture the graphics card draws into.
		for turn in 9:
			_quality = (turn + 1) % 3
			_look.set_quality(_quality)
			for effect in first:
				_switch(StringName(effect), false)
			await create_timer(0.4).timeout
			if RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) > 100000.0:
				print("CRASHED at switch %d, to quality %d (switched off first: %s)" % [turn + 1, _quality, ", ".join(first)])
				OS.kill(OS.get_process_id())
		print("Nine changes of quality went well (switched off first: %s)" % ", ".join(first))
		OS.kill(OS.get_process_id())
	print("%s, quality %d, window %s, 3D scale %.2f" % [place, _quality, root.size, root.scaling_3d_scale])
	for effect in chosen:
		_switch(effect, false)
		if running:
			Input.action_press(&"run")
			Input.action_press(&"move_forward")
		await create_timer(0.5).timeout
		var frames := Engine.get_frames_drawn()
		var began := Time.get_ticks_usec()
		var gpu := 0.0
		var cpu := 0.0
		var count := 0
		while Time.get_ticks_usec() - began < 1000000:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
			count += 1
		if gpu / count > 100000.0: # Nonsense times are the sign that the graphics card gave up.
			print("CRASHED: the graphics card stopped answering (switched off first: %s)" % ", ".join(first))
			OS.kill(OS.get_process_id())
		var each := (Time.get_ticks_usec() - began) / 1000.0 / (Engine.get_frames_drawn() - frames)
		print("without %-13s %6.2f ms a frame (%d fps), main view: graphics card %.2f, processor %.2f, %d draws, %.1f M triangles" % [
			effect, each, roundi(1000.0 / each), gpu / count, cpu / count,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0])
		Input.action_release(&"move_forward")
		_switch(effect, true)
	_main.queue_free()
	await process_frame
	quit()


func _switch(effect: StringName, on: bool) -> void:
	var air := (_look.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sun: DirectionalLight3D = _look.get_node("Sun")
	match effect:
		&"msaa": root.msaa_3d = ([Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][_quality] if on else Viewport.MSAA_DISABLED) as Viewport.MSAA
		&"mist": air.volumetric_fog_enabled = on and _quality > 0
		&"ssao": air.ssao_enabled = on and _quality == 2
		&"shadows": sun.shadow_enabled = on
		&"soft_shadows":
			RenderingServer.directional_soft_shadow_filter_set_quality((
				[RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][_quality]
				if on else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW) as RenderingServer.ShadowQuality)
		&"wide_sun": sun.light_angular_distance = 0.6 if on else 0.0 # Shadows that blur with distance.
		&"four_splits": sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		&"half_msaa": root.msaa_3d = ([Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][_quality] if on else Viewport.MSAA_2X) as Viewport.MSAA
		&"glow": air.glow_enabled = on
		&"paint_pass": (_look.get_node("Finish") as Node3D).visible = on
		&"reflections": call_group(&"mirrors", &"set_mirror", [0.0, 0.35, 0.42][_quality] if on else 0.0, _look.reflections)
		&"air":
			for child in _look.get_children():
				if child is WeatherEffects or child is AirLife:
					(child as Node3D).visible = on
		&"grass", &"undergrowth", &"far_forest", &"trees":
			for node in get_nodes_in_group(&"foliage"):
				if effect == &"undergrowth":
					if node is MapUndergrowth:
						(node as Node3D).visible = on
				elif node is MapFoliage:
					for child in node.get_children():
						var kind := &"trees"
						if child is MultiMeshInstance3D:
							kind = &"grass" if (child as MultiMeshInstance3D).layers == WaterMirror.UNREFLECTED else &"far_forest"
						if kind == effect:
							(child as Node3D).visible = on
