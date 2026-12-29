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
