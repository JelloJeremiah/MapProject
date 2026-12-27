extends SceneTree
## Copies the plants we use from the Stylized Nature MegaKit into assets/quaternius/nature/.
## Models lose their own materials (we paint them ourselves) and textures are shrunk.
## Usage: <godot> --headless --path . -s res://tools/import_nature.gd -- <folder of the unpacked pack>
## Without a folder it uses assets/nature/.

const TARGET: String = "res://assets/quaternius/nature/"
const MODELS: Array[String] = [
	"Bush_Common", "Bush_Common_Flowers", "Clover_1", "Clover_2", "Fern_1",
	"Flower_3_Group", "Flower_3_Single", "Flower_4_Group", "Flower_4_Single",
	"Mushroom_Common", "Mushroom_Laetiporus", "Plant_1", "Plant_1_Big", "Plant_7", "Plant_7_Big",
]
## Name in the pack, and the size we keep.
const TEXTURES: Dictionary[String, int] = {
	"Leaves": 1024, "Flowers": 512, "Mushrooms": 512, "Leaves_NormalTree": 512, "Leaves_TwistedTree": 512,
}
## Mipmaps stop leaves from shimmering in the distance, and coverage stops them from thinning out.
const TEXTURE_SETTINGS: String = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="%s"

[params]

mipmaps/generate=true
mipmaps/preserve_alpha_test_coverage=true
detect_3d/compress_to=0
"""


func _initialize() -> void:
	var given := OS.get_cmdline_user_args()
	var source := (given[0].replace("\\", "/") if given.size() > 0 else "res://assets/nature").path_join("glTF")
	DirAccess.make_dir_recursive_absolute(TARGET)
	for title in MODELS:
		_copy_model(source.path_join(title), TARGET + title)
	for title: String in TEXTURES:
		var picture := Image.load_from_file(source.path_join(title + ".png"))
		picture.resize(TEXTURES[title], TEXTURES[title], Image.INTERPOLATE_LANCZOS)
		var path := TARGET + title + ".png"
		picture.save_png(path)
		if not FileAccess.file_exists(path + ".import"):
			FileAccess.open(path + ".import", FileAccess.WRITE).store_string(TEXTURE_SETTINGS % path)
	quit()


func _copy_model(from: String, to: String) -> void:
	var model: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from + ".gltf"))
	for key: String in ["images", "textures", "samplers"]:
		model.erase(key)
	var names: Array = []
	for material: Dictionary in model["materials"]:
		names.append({"name": material["name"]})
	model["materials"] = names
	FileAccess.open(to + ".gltf", FileAccess.WRITE).store_string(JSON.stringify(model, "", false, true))
	var result := DirAccess.copy_absolute(from + ".bin", to + ".bin")
	if result != OK:
		push_error("Could not copy %s: %s" % [from, error_string(result)])
