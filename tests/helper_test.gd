extends SceneTree
## Checks that somebody who works on a map (scripts/helper.gd) greets a visitor, goes back to work, and walks to the next station.
## Usage: <godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/helper_test.gd -- undercity Beatrice


func _initialize() -> void:
	_run()


func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	await process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	await main.call("change_map", asked[0].capitalize())
	var helper := main.get_node("Map").find_child(asked[1], true, false) as Helper
	var player := main.get_node("Player") as Player
	var failed := 0
	player.global_position = helper.global_position + Vector3(1.5, 0.2, 0.8)
	await _wait(1.0)
	failed += _check("offers a hello", player.prompt() == "E   say hello to " + helper.title)
	player.interact()
	var waved := false
	for step in 80:
		await _wait(0.1)
		waved = waved or (helper._model.habits_now().busy() and helper._model.habits_now()._lately[-1] == &"hello")
	failed += _check("waves", waved)
	var to := (player.global_position - helper.global_position).slide(Vector3.UP).normalized()
	failed += _check("turns to the visitor", to.dot(-helper.global_basis.z) > 0.95)
	player.global_position += Vector3(8.0, 0.0, 0.0)
	await _wait(0.5)
	failed += _check("goes back to work", helper._model.busy_with == helper._names[0])
	for station: int in [1, 0]:
		helper._left = 0.0
		var took := 0.0
		while took < 60.0 and (helper._at != station or not helper._path.is_empty()):
			await _wait(0.25)
			took += 0.25
		var off := helper.global_position.distance_to(helper._places[station].origin)
		failed += _check("walks to %s (%.0f s, %.2f m off)" % [helper._names[station], took, off], off < 0.1)
	quit(failed)


func _check(what: String, good: bool) -> int:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	return 0 if good else 1


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout
