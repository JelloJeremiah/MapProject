extends SceneTree
## Saves one sheet to test_output/small/fabrics_in_game.jpg: hanging cloth of all six weaves on the moor, near and from walking
## distance, then the clothes of characters up close.
## Usage: <godot> --path . -s res://tests/fabric_pictures.gd -- Beatrice Yuna Jericho

const Places := preload("res://tests/places.gd")
const TILE := Vector2i(900, 506)
const COLORS: Array[Color] = [Color("cbb994"), Color("8a8a68"), Color("44577a"), Color("8a3f38"), Color("7a8f82"), Color("6d4a86")]

var _shots: Array[Image] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	Places.open(main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	await main.call("change_map", "Open Land")
	atmosphere.call("set_mood", 1, true)
	atmosphere.call("set_weather", 0, true)
	var map: Node3D = main.get_node("Map")
	var middle: Vector3 = map.get_node("SpawnPoint").global_position + Vector3.UP * 2.4
	for weave in 6:
		PaintKit.add_mesh(map, _hanging(), PaintKit.fabric(COLORS[weave], weave as PaintKit.Fabric, PaintKit.Grain.Y),
				Transform3D(Basis(Vector3.UP, PI + 0.25), middle + Vector3(weave * 1.05 - 2.6, 0.0, 0.0)))
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.fov = 45.0
	camera.look_at_from_position(middle + Vector3(0.0, 0.3, -5.2), middle)
	await _shoot()
	camera.look_at_from_position(middle + Vector3(-1.55, 0.1, -1.5), middle + Vector3(-1.55, 0.0, 0.0))
	await _shoot()
	camera.look_at_from_position(middle + Vector3(1.55, 0.1, -1.5), middle + Vector3(1.55, 0.0, 0.0))
	await _shoot()
	var camp: Transform3D = (map.get_node("Camp") as Node3D).global_transform
	camera.look_at_from_position(camp * Vector3(1.6, 2.0, -4.4), camp * Vector3(0.0, 1.0, 0.2))
	await _shoot()
	var player: Node3D = main.get_node("Player")
	camera.fov = 35.0
	for who in OS.get_cmdline_user_args():
		main.call("change_character", who)
		await create_timer(1.2).timeout
		var model: Node3D = player.get_node("Model")
		var turn := model.global_basis.orthonormalized()
		var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		for view: Array in [["spine_03", Vector3(0.45, 0.25, -1.0), 0.85], ["thigh_l", Vector3(-0.5, 0.1, -1.0), 0.95]]:
			var at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(view[0])).origin
			camera.look_at_from_position(at + turn * (view[1] as Vector3).normalized() * view[2], at)
			await _shoot()
	var sheet := Image.create_empty(TILE.x * 2, TILE.y * ceili(_shots.size() / 2.0), false, Image.FORMAT_RGB8)
	for index in _shots.size():
		sheet.blit_rect(_shots[index], Rect2i(Vector2i.ZERO, TILE), Vector2i(index % 2, index / 2) * TILE)
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	sheet.save_jpg("res://test_output/small/fabrics_in_game.jpg", 0.92)
	main.queue_free()
	await process_frame
	quit()


## A cloth on a line, with folds that deepen toward the hem.
func _hanging() -> Mesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.95, 1.5)
	plane.orientation = PlaneMesh.FACE_Z
	plane.subdivide_width = 40
	plane.subdivide_depth = 20
	var tool := SurfaceTool.new()
	tool.create_from(plane, 0)
	var data := MeshDataTool.new()
	data.create_from_surface(tool.commit(), 0)
	for point in data.get_vertex_count():
		var at := data.get_vertex(point)
		var low := 0.5 - at.y / 1.5
		at.z += sin(at.x * 17.0 + at.y * 1.3) * 0.055 * low
		data.set_vertex(point, at)
	var folded := ArrayMesh.new()
	data.commit_to_surface(folded)
	tool.create_from(folded, 0)
	tool.generate_normals()
	return tool.commit()


func _shoot() -> void:
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_shots.append(picture)
