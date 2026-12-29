class_name DmPanel
extends PanelContainer
## The list on the right of the DM screen: what can be put down, and what to do with the chosen creature.

signal kind_wanted(kind: String)
signal title_typed(title: String)
## One of: "hide", "turn", "remove", "copy", "paste", "undo", "view", "join", "side", "sheet", "own_sheet".
signal asked(what: StringName)

const HEADINGS: Array[String] = ["Monsters", "People", "Stand-ins"]
const WIDTH: float = 300.0

var _name: LineEdit
var _about: Label
var _chosen: VBoxContainer
var _hide: Button
var _view: Button
var _join: Button
var _side: Button
var _title: Label
var _paste: Button


## `kinds` gives each name its Creature.Group.
func build(kinds: Dictionary[String, int]) -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -24.0
	offset_left = -24.0
	offset_top = 108.0
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = WIDTH
	rows.add_theme_constant_override("separation", 8)
	margin.add_child(rows)

	for group in HEADINGS.size():
		_add_title(rows, HEADINGS[group])
		var grid := GridContainer.new()
		grid.columns = 2
		rows.add_child(grid)
		for kind in kinds:
			if kinds[kind] == group:
				_add_button(grid, kind, func() -> void: kind_wanted.emit(kind)).custom_minimum_size.x = WIDTH * 0.5 - 4.0

	rows.add_child(HSeparator.new())
	_about = Label.new()
	_about.text = "Click one above, then click the map.\nClick a creature to choose it, or drag a box around several."
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_about)
	_chosen = VBoxContainer.new()
	_chosen.add_theme_constant_override("separation", 8)
	rows.add_child(_chosen)
	_title = _add_title(_chosen, "Chosen")
	_name = LineEdit.new()
	_name.max_length = 40
	_name.text_submitted.connect(func(_words: String) -> void: _name.release_focus())
	_name.focus_exited.connect(func() -> void: title_typed.emit(_name.text.strip_edges()))
	_chosen.add_child(_name)
	var acts := HBoxContainer.new()
	_chosen.add_child(acts)
	_hide = _add_button(acts, "Hide (H)", func() -> void: asked.emit(&"hide"))
	_add_button(acts, "Turn (R)", func() -> void: asked.emit(&"turn"))
	_add_button(acts, "Attack (F)", func() -> void: asked.emit(&"strike"))
	_add_button(acts, "Remove", func() -> void: asked.emit(&"remove"))
	_join = _add_button(_chosen, "", func() -> void: asked.emit(&"join"))
	_side = _add_button(_chosen, "", func() -> void: asked.emit(&"side"))
	_side.tooltip_text = "Click to change sides"
	_add_button(_chosen, "Character sheet (C)", func() -> void: asked.emit(&"sheet"))
	_add_button(_chosen, "Copy (Ctrl+C)", func() -> void: asked.emit(&"copy"))
	rows.add_child(HSeparator.new())
	_paste = _add_button(rows, "Paste at the mouse (Ctrl+V)", func() -> void: asked.emit(&"paste"))
	_add_button(rows, "The player's character sheet", func() -> void: asked.emit(&"own_sheet"))
	var always := HBoxContainer.new()
	rows.add_child(always)
	_view = _add_button(always, "", func() -> void: asked.emit(&"view"))
	_add_button(always, "Undo (Ctrl+Z)", func() -> void: asked.emit(&"undo"))
	show_view("Look down")
	show_chosen([])


## What T would change to.
func show_view(words: String) -> void:
	_view.text = words + " (T)"


## `encounter` is the one being prepared, if any.
func show_chosen(these: Array[Creature], encounter: String = "", can_paste: bool = false, fight: String = "") -> void:
	var fighting := fight != ""
	var creature: Creature = null if these.is_empty() else these[-1]
	_paste.visible = can_paste
	_chosen.visible = creature != null
	_about.visible = creature == null
	if creature != null:
		_title.text = "Chosen" if these.size() == 1 else "%d chosen" % these.size()
		_name.visible = these.size() == 1
		if not _name.has_focus():
			_name.text = creature.title
		_hide.text = "Reveal (H)" if these.all(func(one: Creature) -> bool: return one.secret) else "Hide (H)"
		var side := creature.side_in(fight if fighting else creature.encounter)
		_side.visible = fighting or creature.encounter != ""
		_side.text = ["Fights for the heroes", "Fights against the heroes", "Only stands by"][side]
		_join.visible = not fighting and (encounter != "" or creature.encounter != "")
		_join.text = "Take out of %s" % creature.encounter if creature.encounter != "" else "Add to %s" % encounter
	reset_size.call_deferred() # Only once what was hidden no longer counts.


## Whether somebody is typing, so letters should not fly the camera.
func is_typing() -> bool:
	return _name.has_focus()


func stop_typing() -> void:
	_name.release_focus()


func _add_title(rows: Control, words: String) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_size_override("font_size", 20)
	rows.add_child(label)
	return label


func _add_button(row: Control, words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE # So Space and the arrow keys keep moving the camera.
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	row.add_child(button)
	return button
