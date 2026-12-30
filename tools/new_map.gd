extends SceneTree
## Starts a new map by copying a small example and renaming everything in it.
## Usage: <godot> --headless --path . -s res://tools/new_map.gd -- frozen_lake
## Add `from cave` for a place underground, `from hillfold` for a village that grows from its story, or `from valley` (any map in maps/) to start from a real map.

const EXAMPLES: Dictionary[String, String] = {"map_template": "res://tools/map_template", "cave": "res://tests/places/cave", "crossroads": "res://tests/places/crossroads", "hillfold": "res://tests/places/hillfold"}


func _initialize() -> void:
	var given := OS.get_cmdline_user_args()
	var problem := ""
	if given.size() == 1:
		given.append_array(["from", "map_template"])
	if given.size() != 3 or given[1] != "from":
		problem = "Say what to make, such as: -- frozen_lake, or: -- frozen_lake from cave"
	elif RegEx.create_from_string("^[a-z][a-z0-9]*(_[a-z0-9]+)*$").search(given[0]) == null:
		problem = "Name the map in small letters with underscores, such as frozen_lake"
	elif DirAccess.dir_exists_absolute("res://maps/" + given[0]):
		problem = "maps/%s already exists. Choose another name" % given[0]
	elif not ResourceLoader.exists("%s/%s.tscn" % [_folder(given[2]), given[2]]):
		problem = "There is no map called %s to copy" % given[2]
	if problem != "":
		print("NOT DONE: ", problem)
		quit(1)
		return
	_copy(given[2], given[0])
	print("Made maps/%s from %s. Now run: <godot> --headless --path . --import" % [given[0], given[2]])
	quit()


func _folder(from: String) -> String:
	return EXAMPLES.get(from, "res://maps/" + from)


func _copy(from: String, to: String) -> void:
	var source := _folder(from)
	DirAccess.make_dir_recursive_absolute("res://maps/" + to)
	for file in DirAccess.get_files_at(source):
		if file.get_extension() not in ["gd", "tscn", "tres"]:
			continue
		var words := FileAccess.get_file_as_string(source.path_join(file))
		words = words.replace("%s/%s" % [source.trim_prefix("res://"), from], "maps/%s/%s" % [to, to])
		words = words.replace(from.to_pascal_case(), to.to_pascal_case())
		if file.ends_with(".gd"):
			words = _blank_description(words)
		var path := "res://maps/%s/%s" % [to, file.replace(from, to)]
		FileAccess.open(path, FileAccess.WRITE).store_string(words)
		print("  ", path.trim_prefix("res://"))


## The first comment describes the copied map, which would now be wrong.
func _blank_description(words: String) -> String:
	var lines := Array(words.split("\n"))
	var first := lines.find_custom(func(line: String) -> bool: return line.begins_with("## "))
	if first < 0 or first > 4:
		return words
	while (lines[first] as String).begins_with("## "):
		lines.remove_at(first)
	lines.insert(first, "## TODO: describe this place in a sentence or two.")
	return "\n".join(lines)
