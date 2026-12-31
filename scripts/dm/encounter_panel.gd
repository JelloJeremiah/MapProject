class_name EncounterPanel
extends PanelContainer
## The list on the left of the DM screen: fights prepared ahead of time, and the button that starts one.

signal chosen(title: String)
signal title_typed(title: String)
## One of: "new", "go", "delete", "begin", "end", "back", "free".
signal asked(what: StringName)

const WIDTH: float = 280.0

var _list: VBoxContainer
var _prepare: VBoxContainer
var _open: VBoxContainer
var _fight: VBoxContainer
var _name: LineEdit
var _begin: Button
var _about: Label
var _fighting: Label
var _note: Label
var _free: CheckButton


func build() -> void:
	offset_left = 24.0
	offset_top = 108.0
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var rows := _add_rows(margin)
	rows.custom_minimum_size.x = WIDTH

	_prepare = _add_rows(rows)
	_add_title(_prepare, "Encounters")
	_list = _add_rows(_prepare)
	_add_button(_prepare, "New encounter", &"new")
	_open = _add_rows(_prepare)
	_open.add_child(HSeparator.new())
	_name = LineEdit.new()
	_name.max_length = 40
	_name.text_submitted.connect(func(_words: String) -> void: _name.release_focus())
	_name.focus_exited.connect(func() -> void: title_typed.emit(_name.text.strip_edges()))
	_open.add_child(_name)
	_about = _add_words(_open, "")
	var acts := HBoxContainer.new()
	_open.add_child(acts)
	_add_button(acts, "Go there", &"go")
	_add_button(acts, "Delete", &"delete")
	_begin = _add_button(_open, "Initiate combat", &"begin")
	_begin.custom_minimum_size.y = 44.0
	_begin.add_theme_font_size_override("font_size", 20)

	_fight = _add_rows(rows)
	_add_title(_fight, "Combat")
	_fighting = _add_words(_fight, "")
	_free = CheckButton.new()
	_free.text = "Move freely, without turns"
	_free.focus_mode = Control.FOCUS_NONE
	_free.pressed.connect(func() -> void: asked.emit(&"free"))
	_fight.add_child(_free)
	_add_button(_fight, "End combat", &"end")
	_add_button(_fight, "Put everything back", &"back").tooltip_text = "Ends combat and returns everybody to where they were before it started."
	_note = _add_words(rows, "")


## `counts` gives each encounter how many are in it. `current` is the one being prepared, `fought` the one being fought.
func show_all(counts: Dictionary[String, int], current: String, fought: String, note: String, free: bool = false) -> void:
	_prepare.visible = fought == ""
	_fight.visible = fought != ""
	_fighting.text = "%s\nCreatures you add now join in. Hold Shift to move anybody at any time." % fought
	_free.set_pressed_no_signal(free)
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	for title in counts:
		var button := Button.new()
		button.text = "%s  (%d)" % [title, counts[title]]
		button.toggle_mode = true
		button.button_pressed = title == current
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: chosen.emit("" if title == current else title))
		_list.add_child(button)
	_open.visible = current != ""
	if current != "":
		if not _name.has_focus():
			_name.text = current
		_begin.disabled = counts[current] == 0
		_about.text = "Whatever you put down now joins this encounter. It waits, unseen by the players, until combat starts."
	_note.text = note
	_note.visible = note != ""
	reset_size.call_deferred()


func is_typing() -> bool:
	return _name.has_focus()


func stop_typing() -> void:
	_name.release_focus()


func _add_rows(holder: Control) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	holder.add_child(rows)
	return rows


func _add_title(rows: Control, words: String) -> void:
	_add_words(rows, words).add_theme_font_size_override("font_size", 20)


func _add_words(rows: Control, words: String) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH
	rows.add_child(label)
	return label


func _add_button(rows: Control, words: String, what: StringName) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE # So Space and the arrow keys keep moving the camera.
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func() -> void: asked.emit(what))
	rows.add_child(button)
	return button
