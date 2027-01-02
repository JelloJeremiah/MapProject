extends SceneTree
## Opens the game in one of the small rooms from tests/places, to walk around in it. They are not in the Tab menu.
## Usage: <godot> --path . -s res://tests/open_place.gd -- hillfold
##        add the name of a file in styles/ to see the place built that way: -- hillfold steam_slum
##        Other maps opened from there with Tab keep their own look.

const Places := preload("res://tests/places.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var title := (OS.get_cmdline_user_args() + PackedStringArray(["hillfold"]))[0].capitalize()
	if not Places.ROOMS.has(title):
		print("There is no place called %s. There are: %s" % [title, ", ".join(Places.ROOMS.keys())])
		quit(1)
		return
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	Places.open(main)
	var first := main.get_node("Map")
	var place := first.get_index()
	main.remove_child(first) # Or the game builds the valley first.
	first.free()
	var map := (load(Places.ROOMS[title]) as PackedScene).instantiate()
	map.name = "Map"
	if OS.get_cmdline_user_args().size() > 1:
		Places.build_like(self, OS.get_cmdline_user_args()[1], Places.ROOMS[title])
	main.add_child(map)
	main.move_child(map, place)
	root.add_child(main)
	current_scene = main
