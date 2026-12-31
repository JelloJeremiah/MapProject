class_name TurnBar
extends PanelContainer
## The bar at the top of a fight: the round, whose turn it is, and everybody with the turns they have left.

## Roll the initiative.
signal asked
## Somebody else should take this turn.
signal chosen(key: String)

const WIDEST: float = 860.0
const COLORS: Array[Color] = [Color("8ff0a4"), Color("ff9a80"), Color("cfcad8")]

var _round: Label
var _title: Label
var _row: HFlowContainer
var _roll: Button


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 10.0
	offset_bottom = 10.0
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.05, 0.04, 0.07, 0.82)
	dark.border_color = Color(DicePanel.GOLD, 0.55)
	dark.set_border_width_all(1)
	dark.set_corner_radius_all(10)
	dark.set_content_margin_all(8)
	dark.content_margin_left = 18
	dark.content_margin_right = 18
	add_theme_stylebox_override("panel", dark)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 2)
	add_child(rows)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 14)
	rows.add_child(top)
	_round = Label.new()
	_round.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.65))
	top.add_child(_round)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	top.add_child(_title)
	_roll = Button.new()
	_roll.text = "Roll initiative"
	_roll.focus_mode = Control.FOCUS_NONE
	_roll.pressed.connect(func() -> void: asked.emit())
	top.add_child(_roll)
	_row = HFlowContainer.new()
	_row.alignment = FlowContainer.ALIGNMENT_CENTER
	rows.add_child(_row)


func show_turns(turns: Turns, fighters: Array[Battle.Fighter], is_dm: bool, rolling: bool) -> void:
	var battle := turns.battle
	var who := turns.current()
	var now := Battle.find(battle.current, fighters)
	var winner := battle.winner(fighters)
	_round.visible = battle.started
	_round.text = "Round %d" % battle.round
	_roll.visible = not battle.started
	_roll.disabled = rolling
	var color := DicePanel.GOLD
	if not battle.started:
		_title.text = "Combat begins"
	elif who != null:
		color = COLORS[now.side]
		_title.text = "The foes' turn" if _is_unseen(who, is_dm) else "%s's turn" % turns.name_of(who)
	else:
		_title.text = "The heroes have won" if winner == Battle.Side.HEROES else ("The heroes have fallen" if winner == Battle.Side.FOES else "Nobody is left to act")
	_title.add_theme_color_override("font_color", color)
	for old in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	var ready := battle.waiting(battle.last_side, fighters) if who != null and turns.may_command(who) and not battle.moved and not battle.acted else ([] as Array[Battle.Fighter])
	var width := 0.0
	for one in fighters:
		if one.side == Battle.Side.NOBODY or _is_unseen(one.who, is_dm):
			continue
		var chip := Button.new()
		chip.focus_mode = Control.FOCUS_NONE
		chip.text = turns.name_of(one.who) + ("  " + "●".repeat(battle.left(one)) + "○".repeat(one.turns - battle.left(one)) if one.able else "  down")
		chip.flat = one != now
		chip.add_theme_font_size_override("font_size", 14)
		for state: String in ["font_color", "font_hover_color", "font_disabled_color", "font_pressed_color"]:
			chip.add_theme_color_override(state, DicePanel.GOLD if one == now else Color(COLORS[one.side], 1.0 if battle.left(one) > 0 else 0.4))
		chip.disabled = one == now or not one in ready
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE if chip.disabled else Control.MOUSE_FILTER_STOP
		if not chip.disabled:
			chip.tooltip_text = "Let %s go now" % turns.name_of(one.who)
			chip.pressed.connect(func() -> void: chosen.emit(one.key))
		_row.add_child(chip)
		width += chip.get_minimum_size().x + 6.0
	_row.custom_minimum_size.x = minf(width, WIDEST)
	reset_size.call_deferred()


func _is_unseen(who: Node3D, is_dm: bool) -> bool:
	return not is_dm and who is Creature and (who as Creature).is_hidden()
