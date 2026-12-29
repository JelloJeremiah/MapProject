class_name DicePanel
extends Control
## The row of dice at the bottom of the screen, and the display of what was rolled.

signal wanted(dice: Dictionary[int, int])

const GOLD := Color("f7cd72")
## Seconds the result stays.
const STAY: float = 12.0

var _picked: Dictionary[int, int] = {}
var _icons: Dictionary[int, DieIcon] = {}
var _counts: Dictionary[int, Label] = {}
var _roll: Button
var _result: PanelContainer
var _what: Label
var _shown: HFlowContainer
var _total: Label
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
	var acts := VBoxContainer.new()
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(acts)
	_roll = Button.new()
	_roll.text = "Roll"
	_roll.focus_mode = Control.FOCUS_NONE
	_roll.custom_minimum_size = Vector2(96.0, 40.0)
	_roll.pressed.connect(func() -> void: wanted.emit(_picked.duplicate()))
	acts.add_child(_roll)
	var clear := Button.new()
	clear.text = "Clear"
	clear.flat = true
	clear.focus_mode = Control.FOCUS_NONE
	clear.pressed.connect(func() -> void:
		_picked.clear()
		_refresh())
	acts.add_child(clear)


func _build_result() -> void:
	_result = _new_box(Control.PRESET_CENTER_TOP, 14) # Slim and high up, so the dice themselves stay in sight.
	_result.offset_top = 104.0
	_result.offset_bottom = 104.0
	var dark := StyleBoxFlat.new()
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
	_total = _new_label(row, 64, GOLD)
	_result.hide()


## While they roll, everybody sees what is being rolled.
func show_rolling(dice: Dictionary[int, int]) -> void:
	_open()
	_what.text = "Rolling " + _name_of(dice)
	_total.hide()


func show_result(rolls: Array[Vector2i]) -> void:
	var dice: Dictionary[int, int] = {}
	var sum := 0
	_open()
	for roll in rolls:
		dice[roll.x] = dice.get(roll.x, 0) + 1
		sum += roll.y
		_shown.add_child(DieIcon.of(roll.x, str(roll.y), 72.0, 30))
	_shown.custom_minimum_size.x = mini(rolls.size(), 10) * 76.0
	_what.text = _name_of(dice)
	_total.text = "= %d" % sum
	_total.show()
	_result.reset_size.call_deferred()
	_fade = create_tween()
	_fade.tween_interval(STAY)
	_fade.tween_property(_result, "modulate:a", 0.0, 0.8)
	_fade.tween_callback(_result.hide)


func forget() -> void:
	if _fade != null:
		_fade.kill()
	_result.hide()


func _open() -> void:
	if _fade != null:
		_fade.kill()
	for old in _shown.get_children():
		_shown.remove_child(old)
		old.queue_free()
	_shown.custom_minimum_size.x = 0.0
	_result.modulate.a = 1.0
	_result.show()
	_result.reset_size.call_deferred()


## "2D6 + 1D20"
func _name_of(dice: Dictionary[int, int]) -> String:
	var words: Array[String] = []
	for sides in DiceTable.KINDS:
		if dice.get(sides, 0) > 0:
			words.append("%dD%d" % [dice[sides], sides])
	return " + ".join(words)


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
