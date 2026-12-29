class_name DicePanel
extends Control
## The row of dice at the bottom of the screen, and the display of what was rolled.

signal wanted(dice: Dictionary[int, int], secret: bool)

const GOLD := Color("f7cd72")
## Seconds the result stays.
const STAY: float = 12.0
const WIDEST_LINE: float = 560.0

## What the sum of the dice can be multiplied by. Half is rounded down.
const TIMES: Array[float] = [0.5, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0]
const MOST_BONUS: int = 99
const SECRET := Color("c3a0ff")

var _picked: Dictionary[int, int] = {}
var _times: int = 1 # Which of TIMES.
var _bonus: int = 0
var _secret: CheckButton
var _times_shown: Label
var _bonus_shown: Label
var _rolled_times: float = 1.0 # As they were when the dice were thrown.
var _rolled_bonus: int = 0
var _is_secret: bool = false
var _has_result: bool = false
var _look: StyleBoxFlat
var _sum: Label
var _icons: Dictionary[int, DieIcon] = {}
var _counts: Dictionary[int, Label] = {}
var _roll: Button
var _result: PanelContainer
var _what: Label
var _shown: HFlowContainer
var _total: Label
var _outcome: VBoxContainer # What came of it, line by line.
var _fade: Tween


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_row()
	_build_result()
	_refresh()


func _build_row() -> void:
	var tray := _new_box(Control.PRESET_CENTER_BOTTOM, 12)
	tray.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tray.offset_bottom = -18.0
	tray.offset_top = -18.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	tray.get_child(0).add_child(row)
	for sides in DiceTable.KINDS:
		var button := Button.new()
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(62.0, 78.0)
		button.tooltip_text = "Click to add a D%d, right click to take one away" % sides
		button.gui_input.connect(_on_die_input.bind(sides))
		var icon := DieIcon.of(sides, "D%d" % sides, 56.0, 17)
		icon.position = Vector2(3.0, 0.0)
		icon.size = Vector2(56.0, 56.0)
		button.add_child(icon)
		_icons[sides] = icon
		var count := Label.new()
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.position = Vector2(0.0, 54.0)
		count.size = Vector2(62.0, 24.0)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		count.add_theme_color_override("font_color", GOLD)
		button.add_child(count)
		_counts[sides] = count
		row.add_child(button)
	var extras := VBoxContainer.new()
	extras.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(extras)
	_bonus_shown = _add_stepper(extras, "Bonus", func(step: int) -> void: set_bonus(_bonus + step))
	_times_shown = _add_stepper(extras, "Times", func(step: int) -> void: set_times(_times + step))
	var acts := VBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(acts)
	_roll = Button.new()
	_roll.text = "Roll"
	_roll.focus_mode = Control.FOCUS_NONE
	_roll.custom_minimum_size = Vector2(96.0, 40.0)
	_roll.pressed.connect(func() -> void: throw())
	acts.add_child(_roll)
	_secret = CheckButton.new()
	_secret.text = "Secret"
	_secret.tooltip_text = "Only the DM screen shows the dice and the result"
	_secret.focus_mode = Control.FOCUS_NONE
	_secret.add_theme_color_override("font_pressed_color", SECRET)
	acts.add_child(_secret)
	var clear := Button.new()
	clear.text = "Clear"
	clear.flat = true
	clear.focus_mode = Control.FOCUS_NONE
	clear.pressed.connect(func() -> void:
		_picked.clear()
		_bonus = 0
		_times = 1
		_refresh())
	acts.add_child(clear)


func _build_result() -> void:
	_result = _new_box(Control.PRESET_CENTER_TOP, 14) # Slim and high up, so the dice themselves stay in sight.
	_result.offset_top = 112.0 # Under the bar that says whose turn it is.
	_result.offset_bottom = 112.0
	var dark := StyleBoxFlat.new()
	_look = dark
	dark.bg_color = Color(0.05, 0.04, 0.07, 0.86)
	dark.border_color = Color(GOLD, 0.5)
	dark.set_border_width_all(1)
	dark.set_corner_radius_all(10)
	_result.add_theme_stylebox_override("panel", dark)
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_result.get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result.get_child(0).add_child(rows)
	_what = _new_label(rows, 20, Color(1.0, 1.0, 1.0, 0.8))
	_shown = HFlowContainer.new()
	_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(row)
	row.add_child(_shown)
	_sum = _new_label(row, 30, Color(1.0, 1.0, 1.0, 0.85))
	_total = _new_label(row, 64, GOLD)
	_outcome = VBoxContainer.new()
	_outcome.add_theme_constant_override("separation", 1)
	_outcome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(_outcome)
	_result.hide()


## While the dice of a check roll.
func show_check(title: String, secret: bool) -> void:
	_is_secret = secret
	_open()
	_what.text = title
	_sum.hide()
	_total.hide()


## What came of something. Each line is {text, color, dm}, and those with `dm` are only for the DM. Without dice it is just told.
func show_outcome(title: String, rolls: Array[Vector2i], bonus: int, lines: Array[Dictionary], secret: bool) -> void:
	_is_secret = secret
	_open()
	_what.text = title
	var sum := bonus
	for roll in rolls:
		sum += roll.y
		_shown.add_child(DieIcon.of(roll.x, str(roll.y), 58.0, 25))
	_shown.custom_minimum_size.x = rolls.size() * 62.0
	_sum.text = _bonus_words(bonus)
	_sum.visible = bonus != 0 and not rolls.is_empty()
	_total.text = "= %d" % sum
	_total.visible = not rolls.is_empty()
	for line in lines:
		var label := _new_label(_outcome, 17, line["color"])
		label.text = line["text"]
		label.set_meta(&"dm", line["dm"])
		label.visible = _secret.visible or not line["dm"]
		if get_theme_default_font().get_string_size(line["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > WIDEST_LINE:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = WIDEST_LINE
	_result.reset_size.call_deferred()
	_fade_after(STAY + lines.size())


func has_result() -> bool:
	return is_visible_in_tree() and _result.visible


## While they roll, everybody sees what is being rolled.
func show_rolling(dice: Dictionary[int, int], secret: bool = false) -> void:
	_is_secret = secret
	_open()
	_what.text = ("Rolling in secret: " if secret else "Rolling ") + _name_of(dice)
	_sum.hide()
	_total.hide()


## Throws what has been put together.
func throw() -> void:
	_rolled_times = TIMES[_times]
	_rolled_bonus = _bonus
	wanted.emit(_picked.duplicate(), _secret.button_pressed and _secret.visible)


func set_bonus(value: int) -> void:
	_bonus = clampi(value, -MOST_BONUS, MOST_BONUS)
	_refresh()


## `which` of TIMES.
func set_times(which: int) -> void:
	_times = clampi(which, 0, TIMES.size() - 1)
	_refresh()


func set_secret(on: bool) -> void:
	_secret.button_pressed = on


## The DM sees everything here. In the players' view, secret rolls leave no trace.
func show_for(is_dm: bool) -> void:
	_secret.visible = is_dm
	_result.visible = _has_result and (is_dm or not _is_secret)
	for label: Label in _outcome.get_children():
		label.visible = is_dm or not label.get_meta(&"dm")
	_result.reset_size.call_deferred()


func show_result(rolls: Array[Vector2i]) -> void:
	var dice: Dictionary[int, int] = {}
	var sum := 0
	_open()
	for roll in rolls:
		dice[roll.x] = dice.get(roll.x, 0) + 1
		sum += roll.y
		_shown.add_child(DieIcon.of(roll.x, str(roll.y), 72.0, 30))
	_shown.custom_minimum_size.x = mini(rolls.size(), 10) * 76.0
	_what.text = ("Secret roll: " if _is_secret else "") + _name_of(dice)
	# The dice are added up first, then multiplied, and the bonus comes last.
	var words := ""
	if _rolled_times != 1.0:
		words += " " + _times_words(_rolled_times)
	if _rolled_bonus != 0:
		words += " " + _bonus_words(_rolled_bonus)
	_sum.text = ("(%d)%s" % [sum, words] if rolls.size() > 1 else words.strip_edges()) if words != "" else ""
	_sum.visible = words != ""
	_total.text = "= %d" % (floori(sum * _rolled_times) + _rolled_bonus)
	_total.show()
	_result.reset_size.call_deferred()
	_fade_after(STAY)


func _fade_after(time: float) -> void:
	_fade = create_tween()
	_fade.tween_interval(time)
	_fade.tween_property(_result, "modulate:a", 0.0, 0.8)
	_fade.tween_callback(_put_away)


func _put_away() -> void:
	_has_result = false
	_result.hide()


func forget() -> void:
	_has_result = false
	if _fade != null:
		_fade.kill()
	_result.hide()


func _open() -> void:
	if _fade != null:
		_fade.kill()
	for old in _shown.get_children():
		_shown.remove_child(old)
		old.queue_free()
	for old in _outcome.get_children():
		_outcome.remove_child(old)
		old.queue_free()
	_shown.custom_minimum_size.x = 0.0
	_result.modulate.a = 1.0
	_has_result = true
	_look.border_color = SECRET if _is_secret else Color(GOLD, 0.5)
	_look.set_border_width_all(2 if _is_secret else 1)
	_result.visible = _secret.visible or not _is_secret
	_result.reset_size.call_deferred()


## "2D6 + 1D20"
func _name_of(dice: Dictionary[int, int]) -> String:
	var words: Array[String] = []
	for sides in DiceTable.KINDS:
		if dice.get(sides, 0) > 0:
			words.append("%dD%d" % [dice[sides], sides])
	var name := " + ".join(words)
	if _rolled_times != 1.0:
		name = ("(%s) %s" if words.size() > 1 else "%s %s") % [name, _times_words(_rolled_times)]
	return name if _rolled_bonus == 0 else "%s %s" % [name, _bonus_words(_rolled_bonus)]


func _times_words(times: float) -> String:
	return "× ½" if times == 0.5 else "× %d" % int(times)


func _bonus_words(bonus: int) -> String:
	return "%s %d" % ["+" if bonus > 0 else "−", absi(bonus)]


func _on_die_input(event: InputEvent, sides: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		add(sides, 1)
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		add(sides, -1)


func add(sides: int, count: int) -> void:
	var all := 0
	for kind in _picked:
		all += _picked[kind]
	_picked[sides] = clampi(_picked.get(sides, 0) + count, 0, _picked.get(sides, 0) + DiceTable.MOST - all)
	_refresh()


func _refresh() -> void:
	var any := false
	for sides in _icons:
		var count: int = _picked.get(sides, 0)
		any = any or count > 0
		_icons[sides].bright = count > 0
		_counts[sides].text = "×%d" % count if count > 0 else ""
	_roll.disabled = not any
	_bonus_shown.text = "+0" if _bonus == 0 else _bonus_words(_bonus).replace(" ", "")
	_times_shown.text = _times_words(TIMES[_times]).replace(" ", "")
	_bonus_shown.modulate.a = 0.5 if _bonus == 0 else 1.0
	_times_shown.modulate.a = 0.5 if TIMES[_times] == 1.0 else 1.0


## A word, and a number between a minus and a plus. The mouse wheel turns it too.
func _add_stepper(rows: Control, words: String, step: Callable) -> Label:
	var row := HBoxContainer.new()
	rows.add_child(row)
	var name_label := Label.new()
	name_label.text = words
	name_label.custom_minimum_size.x = 50.0
	row.add_child(name_label)
	var value := Label.new()
	for way: int in [-1, 1]:
		var button := Button.new()
		button.text = "−" if way < 0 else "+"
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(30.0, 30.0)
		button.pressed.connect(step.bind(way))
		row.add_child(button)
		if way < 0:
			value.custom_minimum_size.x = 46.0
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			value.add_theme_color_override("font_color", GOLD)
			row.add_child(value)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.gui_input.connect(func(event: InputEvent) -> void:
		var wheel := event as InputEventMouseButton
		if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step.call(1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -1))
	return value


func _new_box(preset: Control.LayoutPreset, edge: int) -> PanelContainer:
	var box := PanelContainer.new()
	box.set_anchors_and_offsets_preset(preset)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, edge)
	box.add_child(margin)
	add_child(box)
	return box


func _new_label(rows: Control, text_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(label)
	return label
