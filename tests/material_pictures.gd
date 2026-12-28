extends SceneTree
## Saves one sheet to test_output/small/materials_in_game.jpg: blocks of wood, planks, metal, cloth and bone by day,
## the same in rain, the camp on the moor, and the ribs of The Waking.
## Usage: <godot> --path . --quit-after 2500 -s res://tests/material_pictures.gd

const TILE := Vector2i(900, 506)

var _sheet := Image.create_empty(TILE.x * 2, TILE.y * 2, false, Image.FORMAT_RGB8)
var _shots: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(main.get_node("Hud") as CanvasLayer).hide()
	var atmosphere: Node = main.get_node("Atmosphere")
	atmosphere.call("set_quality", 2)
	await main.call("change_map", "Moor")
	var map: Node3D = main.get_node("Map")
	var middle: Vector3 = map.get_node("SpawnPoint").global_position + Vector3.UP * 2.6
	var looks: Array[ShaderMaterial] = [
		PaintKit.paint(Color("8a6a48"), PaintKit.Surface.WOOD, PaintKit.Grain.Y), PaintKit.paint(Color("8a6a48"), PaintKit.Surface.PLANKS, PaintKit.Grain.Y),
		PaintKit.metal(Color("7c8088"), 0.0, PaintKit.Grain.Y), PaintKit.metal(Color("7c8088"), 0.5, PaintKit.Grain.Y),
		PaintKit.paint(Color("9a4038"), PaintKit.Surface.CLOTH, PaintKit.Grain.Y), PaintKit.paint(Color("c8bb9e"), PaintKit.Surface.BONE, PaintKit.Grain.Y)]
	for index in looks.size():
		var box := BoxMesh.new()
		box.size = Vector3(0.95, 1.9, 0.5)
		# Every other block leans, to show that the grain leans with it.
		var turn := Basis.from_euler(Vector3(0.0, 0.35, 0.18 * (index % 2)))
		PaintKit.add_mesh(map, box, looks[index], Transform3D(turn, middle + Vector3(index * 1.25 - 3.1, 0.0, 0.0)))
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.current = true
	camera.look_at_from_position(middle + Vector3(0.4, 0.4, 4.4), middle)
	atmosphere.call("set_mood", 1, true)
	for weather: int in [0, 2]:
		atmosphere.call("set_weather", weather, true)
		await _shoot()
	atmosphere.call("set_weather", 0, true)
	var camp: Transform3D = (map.get_node("Camp") as Node3D).global_transform
	camera.look_at_from_position(camp * Vector3(1.6, 2.0, -4.4), camp * Vector3(0.0, 1.0, 0.2))
	await _shoot()
	await main.call("change_map", "The Waking")
	camera.current = true
	var start: Vector3 = main.get_node("Map/SpawnPoint").global_position
	camera.look_at_from_position(start + Vector3(0.0, 1.8, 0.0), start + Vector3(4.0, 2.4, -2.0))
	await _shoot()
	DirAccess.make_dir_recursive_absolute("res://test_output/small")
	_sheet.save_jpg("res://test_output/small/materials_in_game.jpg", 0.9)
	main.queue_free()
	await process_frame
	quit()


func _shoot() -> void:
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, TILE), Vector2i(_shots % 2, _shots / 2) * TILE)
	_shots += 1
