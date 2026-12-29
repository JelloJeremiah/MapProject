class_name SheetPanel
extends PanelContainer
## The character sheet on the screen. It only shows a sheet and says what somebody changed: DmScreen decides and remembers.

signal changed(field: StringName, value: Variant)
signal closed
signal import_wanted
signal said_away

const WIDTH: float = 540.0
const PAGES: Array[String] = ["Sheet", "Classes", "Abilities", "Gear"]
const SHOWN_PROBLEMS: int = 2
const SAID_HEIGHT: float = 190.0 # More than that scrolls.

var _title: Label
var _about: Label
var _attack: Label
var _notes: TextEdit
var _weapon: LineEdit
var _numbers: Dictionary[StringName, SpinBox] = {}
var _choices: Dictionary[StringName, OptionButton] = {}
var _most: Dictionary[StringName, Label] = {}
var _tabs: Array[Button] = []
var _page: int = 0
var _first: VBoxContainer # The sheet itself. The other pages are lists.
var _lists := SheetLists.new()
var _npc := NpcPages.new() # NPCs have pages of their own instead.
var _problems: Label
var _import: Button
var _said: PanelContainer
var _said_words: Label
var _statuses: HFlowContainer
var _sheet: CharacterSheet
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
	_import = Button.new()
	_import.text = "Import picture"
	_import.tooltip_text = "Fills this sheet from a picture saved in Fultimator"
	_import.focus_mode = Control.FOCUS_NONE
	_import.pressed.connect(func() -> void: import_wanted.emit())
	top.add_child(_import)
	var close := Button.new()
	close.text = "Close (C)"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)

	var tabs := HBoxContainer.new()
	rows.add_child(tabs)
	for index in maxi(PAGES.size(), NpcPages.PAGES.size()):
		var tab := Button.new()
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(turn_to.bind(index))
		tabs.add_child(tab)
		_tabs.append(tab)
	_problems = _add_words(rows, "")
	_problems.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problems.add_theme_color_override("font_color", SheetLists.WARNING)
	_build_said(rows)
	_statuses = HFlowContainer.new()
	rows.add_child(_statuses)
	rows.add_child(_lists)
	_lists.changed.connect(func(what: StringName, value: Variant) -> void: changed.emit(what, value))
	rows.add_child(_npc)
	_npc.changed.connect(func(what: StringName, value: Variant) -> void: changed.emit(what, value))
	_first = VBoxContainer.new()
	_first.add_theme_constant_override("separation", 8)
	rows.add_child(_first)
	rows = _first

	var stats := _add_grid(rows, 4)
	for field in CharacterSheet.ATTRIBUTES:
		var box := _add_choice(stats, StringName(field))
		for die in CharacterSheet.DICE:
			box.add_item("%s  d%d" % [field.capitalize(), die])
			box.set_item_metadata(-1, die)

	var health := HBoxContainer.new()
	rows.add_child(health)
	for field: StringName in [&"hp", &"mp", &"ip"]:
		_add_words(health, String(field).to_upper()).add_theme_font_size_override("font_size", 20)
		_add_number(health, field, 0, 999)
		_most[field] = _add_words(health, "")
		_most[field].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_about = _add_words(rows, "")
	_about.add_theme_color_override("font_color", DicePanel.GOLD)

	rows.add_child(HSeparator.new())
	_add_words(rows, "Added by anything the other pages do not know")
	var extras := _add_grid(rows, 6)
	for one: Array in [[&"hp_bonus", "HP"], [&"defense_bonus", "Defense"], [&"move_bonus", "Movement"], [&"mp_bonus", "MP"], [&"magic_defense_bonus", "Magic def."], [&"initiative_bonus", "Initiative"], [&"ip_bonus", "IP"], [&"zenit", "Zenit"]]:
		_add_words(extras, one[1])
		_add_number(extras, one[0], 0 if one[0] == &"zenit" else -99, 999999 if one[0] == &"zenit" else 199)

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


## What the import has to say, until somebody clicks it away.
func _build_said(rows: Control) -> void:
	_said = PanelContainer.new()
	rows.add_child(_said)
	var row := HBoxContainer.new()
	_said.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(scroll)
	_said_words = _add_words(scroll, "")
	_said_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_said_words.add_theme_color_override("font_color", DicePanel.GOLD)
	_said_words.minimum_size_changed.connect(func() -> void: scroll.custom_minimum_size.y = minf(_said_words.get_minimum_size().y, SAID_HEIGHT))
	var away := Button.new()
	away.text = "OK"
	away.focus_mode = Control.FOCUS_NONE
	away.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	away.pressed.connect(func() -> void:
		say("", _import.disabled)
		said_away.emit())
	row.add_child(away)
	_said.hide()


## Nothing hides it again. While `busy`, no other picture can be chosen.
func say(words: String, busy: bool = false) -> void:
	_said_words.text = words
	_said.visible = words != ""
	_import.disabled = busy
	reset_size.call_deferred()


## `beside` keeps it clear of the list of encounters on the DM screen.
func show_sheet(title: String, sheet: CharacterSheet, beside: bool) -> void:
	_filling = true
	if _sheet == null or _sheet.is_npc != sheet.is_npc:
		_page = 0
	_sheet = sheet
	offset_left = 356.0 if beside else 24.0
	offset_top = 108.0
	_title.text = title
	_most[&"hp"].text = "of %d" % sheet.most_hp()
	_most[&"mp"].text = "of %d" % sheet.most_mp()
	_most[&"ip"].text = "of %d" % sheet.most_ip()
	_numbers[&"ip"].max_value = sheet.most_ip()
	_numbers[&"hp"].max_value = sheet.most_hp()
	_numbers[&"mp"].max_value = sheet.most_mp()
	for field in _numbers:
		if not _numbers[field].get_line_edit().has_focus():
			_numbers[field].value = int(sheet.call(field)) if _most.has(field) else int(sheet.get(field))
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
	_attack.text = "Rolls d%d + d%d %+d to hit. Damage is the higher die %+d.\nReaches %d %s%s." % [
			sheet.die(sheet.accuracy_first), sheet.die(sheet.accuracy_second), sheet.attack_bonus(), sheet.attack_damage(),
			sheet.reach().x, "square" if sheet.reach().x == 1 else "squares", ", but not within %d" % sheet.reach().y if sheet.reach().y > 0 else ""]
	var problems := sheet.problems()
	if sheet.is_npc and problems.size() > SHOWN_PROBLEMS: # The page Profile has all of them.
		problems = problems.slice(0, SHOWN_PROBLEMS)
		problems.append("and %d more, listed on the page Profile" % (sheet.problems().size() - SHOWN_PROBLEMS))
	_problems.text = "\n".join(problems)
	_problems.visible = not problems.is_empty()
	_show_statuses()
	turn_to(_page)
	_filling = false
	show()
	reset_size.call_deferred()


## A button for every status effect the rulebook knows, pressed in while somebody suffers it.
func _show_statuses() -> void:
	for old in _statuses.get_children():
		_statuses.remove_child(old)
		old.queue_free()
	for status: String in Rulebook.npc_list("statuses"):
		var button := Button.new()
		button.text = status.capitalize()
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 13)
		button.set_pressed_no_signal(status in _sheet.statuses)
		var dice := Rulebook.status_dice(status).map(func(one: String) -> String: return CharacterSheet.SHORT[one])
		button.tooltip_text = "Makes the die of %s one size smaller" % " and ".join(dice)
		button.toggled.connect(func(on: bool) -> void: _tell(&"status", [status, on]))
		_statuses.add_child(button)


## 0 is the sheet itself, then as in PAGES, or for NPCs in NpcPages.PAGES.
func turn_to(page: int) -> void:
	_page = page
	var pages := NpcPages.PAGES if _sheet.is_npc else PAGES
	for index in _tabs.size():
		_tabs[index].visible = index < pages.size()
		_tabs[index].text = pages[index] if index < pages.size() else ""
		_tabs[index].set_pressed_no_signal(index == page)
	_first.visible = page == 0 and not _sheet.is_npc
	_lists.visible = page > 0 and not _sheet.is_npc
	_npc.visible = _sheet.is_npc
	if _sheet.is_npc:
		_npc.show_npc(page, _sheet)
	elif page > 0:
		_lists.show_page((page - 1) as SheetLists.Page, _sheet)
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
