extends RefCounted
## Saves a test picture twice: full size for the owner, and a small copy for Claude to check cheaply.

const FOLDER: String = "res://test_output/"
const SMALL_WIDTH: int = 800


static func save(picture: Image, title: String) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "small")
	picture.save_png(FOLDER + title + ".png")
	var small := picture.duplicate() as Image
	small.convert(Image.FORMAT_RGB8)
	small.resize(SMALL_WIDTH, roundi(SMALL_WIDTH * picture.get_height() / float(picture.get_width())), Image.INTERPOLATE_LANCZOS)
	small.save_jpg(FOLDER + "small/" + title + ".jpg", 0.85)
