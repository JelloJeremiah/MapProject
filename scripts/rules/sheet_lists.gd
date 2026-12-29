class_name SheetLists
extends ScrollContainer
## The pages of the character sheet that are long lists: classes with their skills, abilities, and gear.
## Everything on them comes from the Rulebook. Like SheetPanel it only says what somebody did.

signal changed(what: StringName, value: Variant)

enum Page { CLASSES, ABILITIES, GEAR }

const FAINT := Color(0.80, 0.80, 0.86)
const WARNING := Color(1.0, 0.62, 0.50)
const NO_BOOK: String = "There is no rulebook here yet, so there is nothing to choose from.\nPut rulebook.json in the project's rules folder. Until then, write classes and spells in the notes."

var _rows := VBoxContainer.new()
var _page: Page = Page.CLASSES
var _sheet: CharacterSheet
var _shown: Array = [] # What the rows were made from, so they are only made anew when it changes.
var _all: bool = false # Whether abilities that are not learned are listed too.
var _due: bool = false


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size.y = 500.0
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	add_child(_rows)


func show_page(page: Page, sheet: CharacterSheet) -> void:
	if page != _page or sheet != _sheet:
		scroll_vertical = 0
	_page = page
	_sheet = sheet
	if not _due: # A button may have asked for this, and must not be removed while it is still speaking.
		_due = true
		_fill.call_deferred()


func _fill() -> void:
	_due = false
	var now: Array = [_page, _sheet.get_instance_id(), _all, _sheet.state()]
	if now == _shown:
		return
	_shown = now
	var place := scroll_vertical
	var at := get_viewport().gui_get_focus_owner() # Clicking from one box into the next must not end the writing.
	var key: String = at.get_meta(&"key", "") if at != null and is_ancestor_of(at) else ""
	var caret: int = (at as LineEdit).caret_column if at is LineEdit else 0
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	_fill_page()
	if key != "":
		for box: Control in _rows.find_children("*", "Control", true, false):
			if box.get_meta(&"key", "") == key:
				box.grab_focus()
				if box is LineEdit:
					(box as LineEdit).caret_column = caret
	await get_tree().process_frame # The rows have no height before that.
	scroll_vertical = place


func _fill_page() -> void:
	if not Rulebook.is_there():
		_add_words(_rows, NO_BOOK)
	if _page == Page.CLASSES:
		_fill_classes()
	elif _page == Page.ABILITIES:
		_fill_abilities()
	else:
		_fill_gear()


# --- Classes ---

func _fill_classes() -> void:
	var titles: Array[String] = []
	for title: String in Rulebook.classes():
		if not _sheet.classes.has(title):
			titles.append(title)
	var top := _add_row(_rows)
	_add_words(top, "%d of %d levels used" % [_sheet.levels_used(), _sheet.level])
	if not titles.is_empty():
		_add_menu(top, "Add a class", titles, func(index: int) -> void: changed.emit(&"add_class", titles[index]))
	for title: String in _sheet.classes:
		_rows.add_child(HSeparator.new())
		var rule: Dictionary = Rulebook.classes().get(title, {})
		var head := _add_row(_rows)
		_add_words(head, "%s, level %d" % [title, _sheet.class_level(title)]).add_theme_font_size_override("font_size", 20)
		_add_button(head, "Remove", func() -> void: changed.emit(&"drop_class", title))
		if rule.is_empty():
			_add_faint("This class is not in the rulebook here.")
			continue
		_add_free(title, rule)
		if rule["grid"] != "":
			_add_faint("On the grid: " + rule["grid"])
		for skill: Dictionary in rule["skills"]:
			_add_skill(title, skill)


func _add_free(title: String, rule: Dictionary) -> void:
	var gives: Array[String] = []
	var free: Dictionary = rule["free"]
	for what: String in ["hp", "mp", "ip"]:
		if int(free[what]) > 0:
			gives.append("+%d %s" % [int(free[what]), what.to_upper()])
	if not (rule["martial"] as Array).is_empty():
		gives.append("martial " + " and ".join(PackedStringArray(rule["martial"])))
	for other: String in rule["also"]:
		gives.append(other)
	if int(free["choose"]) == 0:
		_add_faint("Gives " + ", ".join(gives))
		return
	var row := _add_row(_rows)
	_add_words(row, "Gives +%d" % int(free["choose"]))
	for what: String in ["hp", "mp"]:
		var button := _add_button(row, what.to_upper(), func() -> void: changed.emit(&"class_choice", [title, what]))
		button.toggle_mode = true
		button.button_pressed = _sheet.classes[title].get("choice", "hp") == what


func _add_skill(title: String, skill: Dictionary) -> void:
	var have := _sheet.skill_level(title, skill["name"])
	var row := _add_row(_rows)
	var fewer := _add_button(row, " - ", func() -> void: changed.emit(&"skill", [title, skill["name"], have - 1]))
	fewer.disabled = have == 0
	var more := _add_button(row, " + ", func() -> void: changed.emit(&"skill", [title, skill["name"], have + 1]))
	more.disabled = have >= int(skill["most"]) or _sheet.class_level(title) >= CharacterSheet.CLASS_LIMIT
	var label := _add_words(row, "%s   %d of %d" % [skill["name"], have, int(skill["most"])])
	if have > 0:
		label.add_theme_color_override("font_color", DicePanel.GOLD)
	_add_faint(Rulebook.words(skill["text"], have))


# --- Abilities ---

func _fill_abilities() -> void:
	var lists := _sheet.learns()
	if lists.is_empty():
		if Rulebook.is_there():
			_add_words(_rows, "None of the skills on the Classes page teaches spells or other abilities yet.")
		return
	var check := CheckButton.new()
	check.text = "Show everything that can be learned"
	check.button_pressed = _all
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(func(on: bool) -> void:
		_all = on
		show_page(_page, _sheet))
	_rows.add_child(check)
	_add_faint("Magic Checks usually roll d%d + d%d (INS + WLP) against Magic Defense." % [_sheet.insight, _sheet.willpower])
	for list in lists:
		_rows.add_child(HSeparator.new())
		var many := lists[list]
		var known: int = (_sheet.learned.get(list, []) as Array).size()
		_add_words(_rows, list if many < 0 else "%s   %d of %d learned" % [list, known, many]).add_theme_font_size_override("font_size", 20)
		for ability: Dictionary in Rulebook.abilities(list):
			if many < 0 or _all or known < many or _sheet.knows(list, ability["name"]):
				_add_ability(list, ability, many < 0)


func _add_ability(list: String, ability: Dictionary, always: bool) -> void:
	var knows := always or _sheet.knows(list, ability["name"])
	var row := _add_row(_rows)
	if not always:
		var check := CheckBox.new()
		check.button_pressed = knows
		check.focus_mode = Control.FOCUS_NONE
		check.tooltip_text = "Learned"
		check.toggled.connect(func(on: bool) -> void: changed.emit(&"learn", [list, ability["name"], on]))
		row.add_child(check)
	var label := _add_words(row, str(ability["name"]) + ("  (offensive)" if ability["offensive"] else ""))
	if knows:
		label.add_theme_color_override("font_color", DicePanel.GOLD)
	var cost := int(ability["mp"])
	if knows and cost > 0:
		for targets: int in ([1, 2, 3] if ability["each"] else [1]):
			var pay := cost * targets
			var button := _add_button(row, "%d MP" % pay, func() -> void: changed.emit(&"pay_mp", pay))
			button.disabled = _sheet.mp() < pay
			button.tooltip_text = "Pay for it" + (" with %d targets" % targets if ability["each"] else "")
	var about: Array[String] = []
	for part: String in ["target", "lasts"]:
		if ability[part] != "":
			about.append(ability[part])
	if ability["cost"] != "" and (not knows or cost == 0):
		about.push_front("%d MP per target" % cost if ability["each"] else str(ability["cost"]) + " MP")
	_add_faint((", ".join(about) + ". " if not about.is_empty() else "") + str(ability["text"]))


# --- Gear ---

func _fill_gear() -> void:
	var adds := _add_row(_rows)
	if Rulebook.is_there():
		for one: Array in [["Weapon", "weapons"], ["Armor", "armor"], ["Shield", "shields"]]:
			var items: Array = Rulebook.book()[one[1]]
			var names: Array[String] = []
			for item: Dictionary in items:
				names.append("%s   %d zenit%s" % [item["name"], int(item["cost"]), "   martial" if item["martial"] else ""])
			_add_menu(adds, "+ " + one[0], names, func(index: int) -> void: changed.emit(&"add_item", Rulebook.item(items[index])))
	_add_button(adds, "+ Something else", func() -> void: changed.emit(&"add_item", {"type": "other", "name": "New item", "worn": false}))
	if _sheet.gear.is_empty():
		_add_faint("Nothing carried yet.")
	for index in _sheet.gear.size():
		_add_item(index, _sheet.gear[index])
	if not Rulebook.is_there():
		return
	_rows.add_child(HSeparator.new())
	_add_words(_rows, "Supplies   %d of %d IP left" % [_sheet.ip(), _sheet.most_ip()]).add_theme_font_size_override("font_size", 20)
	for supply: Dictionary in Rulebook.book()["supplies"]:
		var row := _add_row(_rows)
		_add_words(row, "%s: %s" % [supply["name"], supply["text"]])
		var button := _add_button(row, "Use, %d IP" % int(supply["cost"]), func() -> void: changed.emit(&"pay_ip", int(supply["cost"])))
		button.disabled = _sheet.ip() < int(supply["cost"])


func _add_item(index: int, item: Dictionary) -> void:
	var row := _add_row(_rows)
	var check := CheckBox.new()
	check.text = "Equipped"
	check.button_pressed = item.get("worn", false)
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(func(on: bool) -> void: changed.emit(&"wear", [index, on]))
	row.add_child(check)
	var title := LineEdit.new()
	title.text = item["name"]
	title.max_length = 40
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_submitted.connect(func(_words: String) -> void: title.release_focus())
	title.focus_exited.connect(func() -> void:
		if title.text.strip_edges() != item["name"]:
			changed.emit(&"name_item", [index, title.text.strip_edges()]))
	row.add_child(title)
	_add_button(row, "Remove", func() -> void: changed.emit(&"drop_item", index))
	var about: Array[String] = []
	if item["type"] == "weapon":
		about = [str(item.get("kind", "Weapon")), "two hands" if int(item.get("hands", 1)) == 2 else "one hand",
				"%s + %s %+d" % [CharacterSheet.SHORT[item["accuracy_first"]], CharacterSheet.SHORT[item["accuracy_second"]], int(item["accuracy_bonus"])],
				"higher die + %d" % int(item["damage_bonus"])]
		if str(Rulebook.kind(str(item.get("kind", ""))).get("text", "")) != "":
			about.append(str(Rulebook.kind(item["kind"])["text"]))
	elif item["type"] != "other":
		about.append("Defense %d" % int(item["fixed"]) if int(item["fixed"]) > 0 else "Defense %+d" % int(item["defense"]))
		about.append("Magic Defense %+d" % int(item["magic_defense"]))
		if int(item["initiative"]) != 0:
			about.append("Initiative %+d" % int(item["initiative"]))
	if item.get("martial", false):
		about.append("martial")
	if not about.is_empty():
		_add_faint("  |  ".join(about))


# --- Pieces ---

func _add_row(holder: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	holder.add_child(row)
	return row


func _add_words(holder: Control, words: String) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_child(label)
	return label


func _add_faint(words: String) -> void:
	var label := _add_words(_rows, words)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", FAINT)


func _add_button(row: Control, words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(action)
	row.add_child(button)
	return button


func _add_menu(row: Control, words: String, names: Array[String], action: Callable) -> void:
	var button := MenuButton.new()
	button.text = words
	button.flat = false
	button.focus_mode = Control.FOCUS_NONE
	for title in names:
		button.get_popup().add_item(title)
	button.get_popup().index_pressed.connect(action)
	row.add_child(button)
