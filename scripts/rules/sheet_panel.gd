class_name SheetPanel
extends PanelContainer
## The character sheet on the screen. It only shows a sheet and says what somebody changed: DmScreen decides and remembers.

signal changed(field: StringName, value: Variant)
signal closed

const WIDTH: float = 500.0

var _title: Label
var _about: Label
var _attack: Label
var _notes: TextEdit
var _weapon: LineEdit
var _numbers: Dictionary[StringName, SpinBox] = {}
var _choices: Dictionary[StringName, OptionButton] = {}
var _most: Dictionary[StringName, Label] = {}
var _filling: bool = false # Showing numbers must not count as typing them.


func build() -> void:
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var rows := VBoxContainer.new()
	rows.custom_minimum_size.x = WIDTH
	rows.add_theme_constant_override("separation", 8)
	margin.add_child(rows)

	var top := HBoxContainer.new()
	rows.add_child(top)
	_title = _add_words(top, "")
	_title.add_theme_font_size_override("font_size", 22)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_add_words(top, "Level")
	_add_number(top, &"level", 1, 60)
	var close := Button.new()
	close.text = "Close (C)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)

	var stats := _add_grid(rows, 4)
	for field in CharacterSheet.ATTRIBUTES:
		var box := _add_choice(stats, StringName(field))
		for die in CharacterSheet.DICE:
			box.add_item("%s  d%d" % [field.capitalize(), die])
			box.set_item_metadata(-1, die)

	var health := HBoxContainer.new()
	rows.add_child(health)
	for field: StringName in [&"hp", &"mp"]:
		_add_words(health, String(field).to_upper()).add_theme_font_size_override("font_size", 20)
		_add_number(health, field, 0, 999)
		_most[field] = _add_words(health, "")
		_most[field].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_about = _add_words(rows, "")
	_about.add_theme_color_override("font_color", DicePanel.GOLD)

	rows.add_child(HSeparator.new())
	_add_words(rows, "Added by class, armor and gear")
	var extras := _add_grid(rows, 6)
	for one: Array in [[&"hp_bonus", "HP"], [&"defense_bonus", "Defense"], [&"move_bonus", "Movement"], [&"mp_bonus", "MP"], [&"magic_defense_bonus", "Magic def."], [&"initiative_bonus", "Initiative"]]:
		_add_words(extras, one[1])
		_add_number(extras, one[0], -99, 199)

	rows.add_child(HSeparator.new())
	var weapon := HBoxContainer.new()
	rows.add_child(weapon)
	_add_words(weapon, "Weapon")
	_weapon = LineEdit.new()
	_weapon.max_length = 40
	_weapon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon.text_submitted.connect(func(_words: String) -> void: _weapon.release_focus())
	_weapon.focus_exited.connect(func() -> void: _tell(&"weapon", _weapon.text.strip_edges()))
	weapon.add_child(_weapon)
	var hits := HBoxContainer.new()
	rows.add_child(hits)
	_add_words(hits, "To hit")
	for field: StringName in [&"accuracy_first", &"accuracy_second"]:
		var box := _add_choice(hits, field)
		for attribute in CharacterSheet.ATTRIBUTES:
			box.add_item(CharacterSheet.SHORT[attribute])
			box.set_item_metadata(-1, attribute)
	_add_words(hits, "+")
	_add_number(hits, &"accuracy_bonus", -99, 99)
	_add_words(hits, "Damage")
	_add_number(hits, &"damage_bonus", -99, 199)
	_attack = _add_words(rows, "")
	_attack.add_theme_color_override("font_color", DicePanel.GOLD)

	_notes = TextEdit.new()
	_notes.placeholder_text = "Classes, skills, spells, bonds and anything else"
	_notes.custom_minimum_size.y = 96.0
	_notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_notes.focus_exited.connect(func() -> void: _tell(&"notes", _notes.text))
	rows.add_child(_notes)


## `beside` keeps it clear of the list of encounters on the DM screen.
func show_sheet(title: String, sheet: CharacterSheet, beside: bool) -> void:
	_filling = true
	offset_left = 356.0 if beside else 24.0
	offset_top = 108.0
	_title.text = title
	_most[&"hp"].text = "of %d" % sheet.most_hp()
	_most[&"mp"].text = "of %d" % sheet.most_mp()
	_numbers[&"hp"].max_value = sheet.most_hp()
	_numbers[&"mp"].max_value = sheet.most_mp()
	for field in _numbers:
		if not _numbers[field].get_line_edit().has_focus():
			_numbers[field].value = sheet.hp() if field == &"hp" else (sheet.mp() if field == &"mp" else int(sheet.get(field)))
	for field in _choices:
		var box := _choices[field]
		for index in box.item_count:
			if box.get_item_metadata(index) == sheet.get(field):
				box.select(index)
	if not _weapon.has_focus():
		_weapon.text = sheet.weapon
	if not _notes.has_focus() and _notes.text != sheet.notes:
		_notes.text = sheet.notes
	_about.text = "Moves %d squares   |   Defense %d   |   Magic defense %d   |   Initiative %+d%s" % [
			sheet.movement(), sheet.defense(), sheet.magic_defense(), sheet.initiative(), "\nIn Crisis" if sheet.in_crisis() else "\n"]
	_attack.text = "Rolls d%d + d%d %+d to hit. Damage is the higher die %+d." % [
			sheet.get(sheet.accuracy_first), sheet.get(sheet.accuracy_second), sheet.attack_bonus(), sheet.attack_damage()]
	_filling = false
	show()
	reset_size.call_deferred()


func is_typing() -> bool:
	var at := get_viewport().gui_get_focus_owner()
	return visible and at != null and is_ancestor_of(at)


## Whatever was being typed is kept.
func stop_typing() -> void:
	if is_typing():
		get_viewport().gui_get_focus_owner().release_focus()


func _tell(field: StringName, value: Variant) -> void:
	if not _filling:
		changed.emit(field, value)


func _add_grid(rows: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	rows.add_child(grid)
	return grid


func _add_words(row: Control, words: String) -> Label:
	var label := Label.new()
	label.text = words
	row.add_child(label)
	return label


func _add_choice(row: Control, field: StringName) -> OptionButton:
	var box := OptionButton.new()
	box.focus_mode = Control.FOCUS_NONE # So the keys keep moving the camera.
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.item_selected.connect(func(index: int) -> void: _tell(field, box.get_item_metadata(index)))
	row.add_child(box)
	_choices[field] = box
	return box


func _add_number(row: Control, field: StringName, lowest: int, highest: int) -> void:
	var box := SpinBox.new()
	box.min_value = lowest
	box.max_value = highest
	box.rounded = true
	box.value_changed.connect(func(value: float) -> void: _tell(field, int(value)))
	box.get_line_edit().text_submitted.connect(func(_words: String) -> void: box.get_line_edit().release_focus.call_deferred())
	row.add_child(box)
	_numbers[field] = box
