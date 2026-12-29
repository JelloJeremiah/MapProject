class_name ActionMenu
extends PanelContainer
## The menu of whoever has the turn: what they can do, then at whom and with which dice. Turns does what is chosen.

enum Page { MAIN, ATTACK, SPELL, SKILL, ITEM, GEAR }

const WIDTH: float = 300.0
const TALLEST: float = 430.0

var _turns: Turns
var _page: Page = Page.MAIN
var _rows: VBoxContainer
var _scroll: ScrollContainer


func build(turns: Turns) -> void:
	_turns = turns
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 24.0
	offset_right = 24.0
	offset_top = -18.0
	offset_bottom = -18.0
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.custom_minimum_size.x = WIDTH
	_rows.add_theme_constant_override("separation", 6)
	_scroll.add_child(_rows)


func go_to(page: Page) -> void:
	_page = page
	if visible and _turns.speaker() != null:
		show_for(_turns.speaker())


func show_for(who: Node3D) -> void:
	for old in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	var sheet := DmScreen.sheet_of(who)
	var battle := _turns.battle
	_add_words(_turns.name_of(who), 20, DicePanel.GOLD)
	if not _turns.act.is_empty():
		_show_act(sheet)
	elif not _turns.next_follow().is_empty():
		_show_follow(sheet)
	elif battle.acted and _page != Page.GEAR:
		_show_rest(sheet)
	else:
		match _page:
			Page.MAIN:
				_show_main(sheet)
			Page.ATTACK:
				_show_list(ActionRules.attacks_of(sheet), sheet)
			Page.SPELL:
				_show_list(ActionRules.spells_of(sheet), sheet)
			Page.SKILL:
				_show_list(ActionRules.skills_of(sheet), sheet)
			Page.ITEM:
				_show_list(ActionRules.supplies(), sheet)
			Page.GEAR:
				_show_gear(sheet)
	_fit.call_deferred()


func _fit() -> void:
	_scroll.custom_minimum_size = Vector2(WIDTH + (12.0 if _rows.get_combined_minimum_size().y > TALLEST else 0.0), minf(_rows.get_combined_minimum_size().y, TALLEST))
	reset_size.call_deferred()


func _show_main(sheet: CharacterSheet) -> void:
	_add_words(_about_moving(sheet), 14, Turns.DIM)
	var grid := GridContainer.new()
	grid.columns = 2
	_rows.add_child(grid)
	_add_button(grid, "Attack", func() -> void: go_to(Page.ATTACK), "Strike with a weapon")
	_add_button(grid, "Spell", func() -> void: go_to(Page.SPELL), "Cast a spell you know").disabled = ActionRules.spells_of(sheet).is_empty()
	_add_button(grid, "Skill", func() -> void: go_to(Page.SKILL), "A skill that takes an action").disabled = ActionRules.skills_of(sheet).is_empty()
	if not sheet.is_npc:
		_add_button(grid, "Item", func() -> void: go_to(Page.ITEM), "Spend Inventory Points on something useful").disabled = ActionRules.supplies().is_empty()
	_add_button(grid, "Guard", _turns.prepare.bind(ActionRules.guard(sheet)), "Resist everything, and perhaps cover somebody")
	_add_button(grid, "Hinder", _turns.prepare.bind(ActionRules.hinder()), "Leave a foe worse off")
	_add_button(grid, "Study", _turns.prepare.bind(ActionRules.study()), "Find out more")
	_add_button(grid, "Objective", _turns.prepare.bind(ActionRules.objective()), "Work toward a goal")
	_add_button(grid, "Equipment", func() -> void: go_to(Page.GEAR), "Change what you hold")
	_add_button(grid, "Other", _turns.prepare.bind(ActionRules.other()), "Anything else")
	_rows.add_child(HSeparator.new())
	_add_end()


func _show_rest(sheet: CharacterSheet) -> void:
	_add_words("Done acting. " + _about_moving(sheet), 14, Turns.DIM)
	for offer in _turns.offers():
		_add_button(_rows, "%s: free attack" % offer["title"], _turns.take_offer.bind(offer))
		_add_words(offer["text"], 13, Turns.DIM)
	_add_end()


func _about_moving(sheet: CharacterSheet) -> String:
	return "Already moved." if _turns.battle.moved else "Can still move %d squares%s." % [sheet.movement(), "" if _turns.battle.acted else ", before or after acting"]


func _add_end() -> void:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var end := _add_button(row, "End turn", _turns.end_turn)
	end.add_theme_color_override("font_color", DicePanel.GOLD)
	if _turns._dm.open and (_turns.battle.acted or _turns.battle.moved):
		_add_button(row, "Act again", _turns.act_again, "Gives the move and the action back")


## A free attack to be made: with which weapon, or not at all.
func _show_follow(sheet: CharacterSheet) -> void:
	var next := _turns.next_follow()
	var choices := _turns.choices_of(next)
	_add_words(next["title"], 17, Color.WHITE)
	_add_words("Now a free attack." if not choices.is_empty() else "Nothing they hold can make this free attack.", 14, Turns.DIM)
	_show_list(choices, sheet, false)
	_add_button(_rows, "Skip it", _turns.skip_follow)


func _show_list(these: Array[Dictionary], sheet: CharacterSheet, can_go_back: bool = true) -> void:
	for one in these:
		var cost := ""
		if int(one["mp"]) > 0:
			cost = "   %d MP%s" % [one["mp"], " each" if one["each"] else ""]
		elif int(one["ip"]) > 0:
			cost = "   %d IP" % one["ip"]
		var button := _add_button(_rows, one["name"] + cost, _turns.prepare.bind(one), one["text"])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = int(one["mp"]) > sheet.mp() or int(one["ip"]) > sheet.ip()
		_add_words(_summary(one, sheet), 13, Turns.DIM)
	if can_go_back:
		_add_button(_rows, "Back", func() -> void: go_to(Page.MAIN))


func _show_gear(sheet: CharacterSheet) -> void:
	_add_words("Change as much as you like, except armor. It takes your action.", 14, Turns.DIM)
	for index in sheet.gear.size():
		var item: Dictionary = sheet.gear[index]
		if item["type"] in ["weapon", "shield", "accessory"]:
			var box := CheckBox.new()
			box.text = item["name"]
			box.focus_mode = Control.FOCUS_NONE
			box.set_pressed_no_signal(item.get("worn", false))
			box.toggled.connect(func(on: bool) -> void: _turns.wear(index, on))
			_rows.add_child(box)
	_add_button(_rows, "Done" if _turns.battle.acted else "Back", func() -> void: go_to(Page.MAIN))


## What it rolls, deals and reaches, in one line.
func _summary(one: Dictionary, sheet: CharacterSheet) -> String:
	var words: Array[String] = []
	if one["rolls"]:
		words.append("d%d + d%d%s" % [sheet.die(one["first"]), sheet.die(one["second"]), " %+d" % one["bonus"] if int(one["bonus"]) != 0 else ""])
	if one["deals"]:
		words.append(("%d %s" % [one["damage"], one["type"]] if one["flat"] or one["no_high"] else "high die %+d %s" % [one["damage"], one["type"]]).strip_edges())
	var reach: Vector2i = one["reach"]
	if reach.x >= 0 and int(one["many"]) > 0:
		words.append("%d square%s%s" % [reach.x, "" if reach.x == 1 else "s", ", not within %d" % reach.y if reach.y > 0 else ""])
	return "   ".join(words) if not words.is_empty() else str(one["text"])


# --- At whom, and with which dice ---

func _show_act(sheet: CharacterSheet) -> void:
	var act := _turns.act
	_add_words(act["name"], 17, Color.WHITE)
	if act["text"] != "":
		_add_words(act["text"], 13, Turns.DIM)
	if int(act["many"]) > 0 and not act["selfish"]:
		_show_targets(act)
	if act["free_dice"]:
		var row := HBoxContainer.new()
		_rows.add_child(row)
		for which: String in ["first", "second"]:
			var names: Array = CharacterSheet.ATTRIBUTES.map(func(one: String) -> String: return "%s d%d" % [CharacterSheet.SHORT[one], sheet.die(one)])
			_add_choice(row, names, CharacterSheet.ATTRIBUTES, act[which], func(value: String) -> void:
				act[which] = value
				_turns.refresh())
	if act["against"] == "fixed" and act["what"] != "hinder" and _turns.targets.is_empty():
		if _turns._dm.open:
			_add_stepper("Difficulty", int(act["level"]), func(step: int) -> void: act["level"] = clampi(int(act["level"]) + step, 1, 30))
		else:
			_add_words("Difficulty %d. The DM can change it." % act["level"], 14, Turns.DIM)
	if act["what"] == "hinder" and not (act["choose_status"] as Array).is_empty():
		_add_choice(_rows, act["choose_status"], act["choose_status"], _turns.chosen_status, func(value: String) -> void: _turns.chosen_status = value)
	if int(act["cure"]) == 1 and not _turns.targets.is_empty():
		var has := DmScreen.sheet_of(_turns.targets[0]).statuses
		if not _turns.chosen_status in has:
			_turns.chosen_status = has[0] if not has.is_empty() else ""
		if has.size() > 1:
			_add_choice(_rows, has, has, _turns.chosen_status, func(value: String) -> void: _turns.chosen_status = value)
	if (act["types"] as Array).size() > 1:
		_add_choice(_rows, act["types"], act["types"], act["type"], func(value: String) -> void: act["type"] = value)
	if act["rolls"]:
		_add_stepper("Other bonus", _turns.extra_bonus, func(step: int) -> void: _turns.extra_bonus = clampi(_turns.extra_bonus + step, -30, 30))
	if act["deals"]:
		_add_stepper("Extra damage", _turns.extra_damage, func(step: int) -> void: _turns.extra_damage = clampi(_turns.extra_damage + step, -99, 99))
	var missing := _turns.missing()
	if missing != "":
		_add_words(missing, 14, SheetLists.WARNING)
	var words := "Do it"
	if act["rolls"]:
		var bonus: int = int(act["bonus"]) + _turns.extra_bonus
		words = "Roll d%d + d%d%s" % [sheet.die(act["first"]), sheet.die(act["second"]), " %+d" % bonus if bonus != 0 else ""]
	elif act["price"] != "":
		words = "Roll d%d, and lose that much HP" % sheet.die(act["price"])
	if _turns.mp_cost() > 0:
		words += "   (%d MP)" % _turns.mp_cost()
	elif int(act["ip"]) > 0:
		words += "   (%d IP)" % act["ip"]
	var go := _add_button(_rows, words, _turns.confirm)
	go.custom_minimum_size.y = 40.0
	go.disabled = missing != ""
	go.add_theme_color_override("font_color", DicePanel.GOLD)
	if act["free"]:
		_add_button(_rows, "Skip it", _turns.skip_follow)
	if not act["free"] or _turns.choices_of(_turns.next_follow()).size() > 1:
		_add_button(_rows, "Back", _turns.put_back)


func _show_targets(act: Dictionary) -> void:
	var these := _turns.possible_targets()
	var many := int(act["many"])
	var needed := "Choose a target" if many == 1 else ("Choose any targets" if many > 20 else "Choose up to %d targets" % many)
	if int(act["needs"]) == 0:
		needed += ", or nobody"
	_add_words(needed + (", here or on the map:" if not these.is_empty() else ". Nobody is in reach."), 14, DicePanel.GOLD)
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = WIDTH
	_rows.add_child(flow)
	for one in these:
		var button := _add_button(flow, _turns.name_of(one), _turns.press_on.bind(one))
		button.size_flags_horizontal = Control.SIZE_FILL
		button.toggle_mode = true
		button.set_pressed_no_signal(one in _turns.targets)


func _add_words(words: String, text_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", color)
	_rows.add_child(label)
	return label


func _add_button(rows: Control, words: String, act: Callable, about: String = "") -> Button:
	var button := Button.new()
	button.text = words
	button.tooltip_text = about
	button.focus_mode = Control.FOCUS_NONE # So the keys keep moving the camera.
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = rows == _rows
	button.pressed.connect(func() -> void: act.call())
	rows.add_child(button)
	return button


func _add_choice(rows: Control, names: Array, values: Array, now: String, choose: Callable) -> void:
	var box := OptionButton.new()
	box.focus_mode = Control.FOCUS_NONE
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in names.size():
		box.add_item(str(names[index]))
		if values[index] == now:
			box.select(index)
	box.item_selected.connect(func(index: int) -> void: choose.call(values[index]))
	rows.add_child(box)


func _add_stepper(words: String, now: int, step: Callable) -> void:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var label := Label.new()
	label.text = words
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 14)
	row.add_child(label)
	for way: int in [-1, 1]:
		var button := Button.new()
		button.text = "−" if way < 0 else "+"
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(30.0, 28.0)
		button.pressed.connect(func() -> void:
			step.call(way)
			_turns.refresh())
		row.add_child(button)
		if way < 0:
			var value := Label.new()
			value.text = "%d" % now if words == "Difficulty" else "%+d" % now
			value.custom_minimum_size.x = 40.0
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(value)
