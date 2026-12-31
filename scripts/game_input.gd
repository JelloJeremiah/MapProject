class_name GameInput
## Defines the game's controls in one place.

const KEYS: Dictionary[StringName, Array] = {
	&"move_forward": [KEY_W, KEY_UP],
	&"move_back": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"run": [KEY_SHIFT],
	&"jump": [KEY_SPACE],
	&"interact": [KEY_E],
	&"summon_gun": [KEY_F],
	&"switch_gun": [KEY_Q],
	&"element_1": [KEY_1], # Fire, earth, ice, air, lightning, light, dark and poison.
	&"element_2": [KEY_2],
	&"element_3": [KEY_3],
	&"element_4": [KEY_4],
	&"element_5": [KEY_5],
	&"element_6": [KEY_6],
	&"element_7": [KEY_7],
	&"element_8": [KEY_8],
	&"change_form": [KEY_T],
	&"release_mouse": [KEY_ESCAPE],
	&"toggle_look_panel": [KEY_TAB],
	&"toggle_dm_screen": [KEY_G],
	&"toggle_sheet": [KEY_C],
	&"dm_down": [KEY_Q],
	&"dm_up": [KEY_E],
	&"dm_view": [KEY_T],
	&"dm_turn": [KEY_R],
	&"dm_strike": [KEY_F],
	&"dm_hide": [KEY_H],
	&"dm_remove": [KEY_DELETE],
}

const BUTTONS: Dictionary[StringName, MouseButton] = {
	&"aim": MOUSE_BUTTON_RIGHT,
	&"fire": MOUSE_BUTTON_LEFT,
}


static func ensure_actions() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			# Physical keys keep WASD in the same place on any keyboard layout.
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	for action: StringName in BUTTONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventMouseButton.new()
		event.button_index = BUTTONS[action]
		InputMap.action_add_event(action, event)
