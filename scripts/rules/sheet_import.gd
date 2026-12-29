class_name SheetImport
extends Node
## Lets somebody choose a picture from Fultimator and reads it on another thread, so the game goes on meanwhile.

signal said(who: Node3D, words: String)
signal finished(who: Node3D, picture: FultimatorPicture)

var _choose: FileDialog
var _who: Node3D
var _thread: Thread


func _ready() -> void:
	_choose = FileDialog.new()
	_choose.title = "Choose a picture from Fultimator"
	_choose.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_choose.access = FileDialog.ACCESS_FILESYSTEM
	_choose.use_native_dialog = true
	_choose.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Pictures"])
	_choose.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	_choose.file_selected.connect(func(place: String) -> void: read(_who, place))
	add_child(_choose)


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()


func is_reading() -> bool:
	return _thread != null


## Opens the window to choose a picture for somebody's sheet.
func choose(who: Node3D) -> void:
	if is_reading():
		return
	_who = who
	_choose.popup_centered_ratio(0.7)


func read(who: Node3D, place: String) -> void:
	if is_reading():
		return
	_who = who
	said.emit(who, "Reading the picture. This takes a few seconds, up to about 15 for a long sheet.")
	_thread = Thread.new()
	_thread.start(func() -> void:
		var why: Array[String] = []
		var picture := FultimatorPicture.read(place, why)
		_done.call_deferred(picture, why))


func _done(picture: FultimatorPicture, why: Array[String]) -> void:
	_thread.wait_to_finish()
	_thread = null
	if not is_instance_valid(_who): # Removed in the meantime.
		return
	if picture == null:
		said.emit(_who, " ".join(why))
	else:
		finished.emit(_who, picture)
