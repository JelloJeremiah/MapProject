extends SceneTree
## Copies the pieces we use out of the unpacked Quaternius packs into assets/quaternius/.
## Models lose their own materials (we paint them ourselves) and textures are shrunk.
## Usage: <godot> --headless --path . -s res://tools/import_quaternius.gd -- <folder holding the packs>

const TARGET: String = "res://assets/quaternius/"
const OUTFITS: String = "modular-character-outfits-fantasy/x/Modular Character Outfits - Fantasy[Standard]/"
const BASES: String = "universal-base-characters/x/Universal Base Characters[Standard]/Base Characters/"
const MOVES: String = "universal-animation-library/x/Universal Animation Library[Standard]/"
const MOVES_2: String = "universal-animation-library-2/x/Universal Animation Library 2[Standard]/"

const MODELS: Dictionary[String, String] = {
	OUTFITS + "Exports/glTF (Godot-Unreal)/Outfits/Male_Ranger.gltf": "Male_Ranger.gltf",
	BASES + "Godot - UE/Superhero_Male_FullBody.gltf": "Superhero_Male_FullBody.gltf",
}
const TEXTURES: Dictionary[String, Array] = {
	OUTFITS + "Textures/Ranger/T_Ranger_BaseColor.png": ["ranger_green.png", 1024],
	OUTFITS + "Textures/Ranger/T_Ranger_2_BaseColor.png": ["ranger_2.png", 1024],
	OUTFITS + "Textures/Ranger/T_Ranger_3_BaseColor.png": ["ranger_3.png", 1024],
	BASES + "Textures/T_Superhero_Male_Ligh.png": ["skin_light.png", 1024],
	BASES + "Textures/T_Superhero_Male_Dark.png": ["skin_dark.png", 1024],
	BASES + "Textures/T_Eye_Brown.png": ["eye_brown.png", 256],
	BASES + "Textures/T_Hair_1_BaseColor.png": ["hair.png", 512],
}
const PLAIN_COPIES: Dictionary[String, String] = {
	MOVES + "Unreal-Godot/UAL1_Standard.glb": "UAL1_Standard.glb",
	MOVES_2 + "Unreal-Godot/UAL2_Standard.glb": "UAL2_Standard.glb",
	OUTFITS + "License_Standard.txt": "License_Outfits.txt",
	BASES + "../License_Standard.txt": "License_Base_Characters.txt",
	MOVES + "License.txt": "License_Animations_1.txt",
	MOVES_2 + "License.txt": "License_Animations_2.txt",
}


func _initialize() -> void:
	var source := OS.get_cmdline_user_args()[0].replace("\\", "/").path_join("")
	DirAccess.make_dir_recursive_absolute(TARGET)
	for path: String in MODELS:
		_copy_model(source + path, TARGET + MODELS[path])
	for path: String in TEXTURES:
		var picture := Image.load_from_file(source + path)
		print(TEXTURES[path][0], " was ", picture.get_size())
		var size: int = TEXTURES[path][1]
		picture.resize(size, size, Image.INTERPOLATE_LANCZOS)
		picture.save_png(TARGET + TEXTURES[path][0])
	for path: String in PLAIN_COPIES:
		var result := DirAccess.copy_absolute(source + path, TARGET + PLAIN_COPIES[path])
		if result != OK:
			push_error("Could not copy %s: %s" % [path, error_string(result)])
	quit()


func _copy_model(from: String, to: String) -> void:
	var model: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from))
	for key: String in ["images", "textures", "samplers"]:
		model.erase(key)
	var names: Array = []
	for material: Dictionary in model["materials"]:
		names.append({"name": material["name"]})
	model["materials"] = names
	FileAccess.open(to, FileAccess.WRITE).store_string(JSON.stringify(model, "", false, true))
	for buffer: Dictionary in model["buffers"]:
		var uri: String = (buffer["uri"] as String).uri_decode()
		DirAccess.copy_absolute(from.get_base_dir().path_join(uri), to.get_base_dir().path_join(uri))
