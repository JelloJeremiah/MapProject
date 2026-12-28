extends SceneTree
## Copies the pieces we use from the Medieval Village MegaKit into assets/quaternius/village/.
## Models lose their own materials, because maps paint them with their own.
## Usage: <godot> --headless --path . -s res://tools/import_village.gd -- <the pack's zip file>
## Without a file it uses the zip in assets/, which Git ignores.

const ZIP: String = "res://assets/Medieval Village MegaKit[Standard].zip"
const TARGET: String = "res://assets/quaternius/village/"
const MODELS: Array[String] = [
	"Corner_Exterior_Brick", "DoorFrame_Flat_Brick", "Prop_Chimney", "Prop_Brick1", "Prop_Brick3",
	"Prop_MetalFence_Ornament", "Prop_MetalFence_Simple", "Prop_Crate", "Prop_Wagon",
	"Roof_Wooden_2x1", "WindowShutters_Wide_Flat_Open",
]


func _initialize() -> void:
	var given := OS.get_cmdline_user_args()
	var pack := ZIPReader.new()
	if pack.open(ProjectSettings.globalize_path(given[0] if given.size() > 0 else ZIP)) != OK:
		push_error("Could not open the zip file")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(TARGET)
	for path in pack.get_files():
		var file := path.get_file()
		if path.get_extension() == "bin" and file.get_basename() in MODELS:
			FileAccess.open(TARGET + file, FileAccess.WRITE).store_buffer(pack.read_file(path))
		elif path.get_extension() == "gltf" and file.get_basename() in MODELS:
			_save_model(pack.read_file(path).get_string_from_utf8(), TARGET + file)
		elif file == "License_Standard.txt":
			FileAccess.open("res://assets/quaternius/License_Village.txt", FileAccess.WRITE).store_buffer(pack.read_file(path))
	quit()


func _save_model(text: String, to: String) -> void:
	var model: Dictionary = JSON.parse_string(text)
	for key: String in ["images", "textures", "samplers"]:
		model.erase(key)
	var names: Array = []
	for material: Dictionary in model["materials"]:
		names.append({"name": material["name"]})
	model["materials"] = names
	FileAccess.open(to, FileAccess.WRITE).store_string(JSON.stringify(model, "", false, true))
