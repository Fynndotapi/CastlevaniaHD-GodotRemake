# Menu actions (keyboard + Xbox pad). The original menu is driven by the pad: D-pad / left stick move, A = OK, B = Back, X, Y,
# LB / RB (tabs), LT / RT (page, chapter list) (MENU_REFERENCE.md "Navigation", "Flow from the code"). Keyboard keys are ours.
class_name MenuInput
const ACTIONS := ["menu_up", "menu_down", "menu_left", "menu_right", "menu_ok", "menu_cancel", "menu_x", "menu_y", "menu_lb", "menu_rb", "menu_lt", "menu_rt"]

static func setup() -> void:
	var keys := {"menu_up": [KEY_UP, KEY_W], "menu_down": [KEY_DOWN, KEY_S], "menu_left": [KEY_LEFT, KEY_A], "menu_right": [KEY_RIGHT, KEY_D],
		"menu_ok": [KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_SPACE], "menu_cancel": [KEY_ESCAPE, KEY_BACKSPACE, KEY_X], "menu_x": [KEY_C], "menu_y": [KEY_V],
		"menu_lb": [KEY_Q], "menu_rb": [KEY_E], "menu_lt": [KEY_PAGEUP], "menu_rt": [KEY_PAGEDOWN]}
	var btns := {"menu_up": JOY_BUTTON_DPAD_UP, "menu_down": JOY_BUTTON_DPAD_DOWN, "menu_left": JOY_BUTTON_DPAD_LEFT, "menu_right": JOY_BUTTON_DPAD_RIGHT,
		"menu_ok": JOY_BUTTON_A, "menu_cancel": JOY_BUTTON_B, "menu_x": JOY_BUTTON_X, "menu_y": JOY_BUTTON_Y, "menu_lb": JOY_BUTTON_LEFT_SHOULDER, "menu_rb": JOY_BUTTON_RIGHT_SHOULDER}
	var axes := {"menu_up": [JOY_AXIS_LEFT_Y, -1.0], "menu_down": [JOY_AXIS_LEFT_Y, 1.0], "menu_left": [JOY_AXIS_LEFT_X, -1.0], "menu_right": [JOY_AXIS_LEFT_X, 1.0],
		"menu_lt": [JOY_AXIS_TRIGGER_LEFT, 1.0], "menu_rt": [JOY_AXIS_TRIGGER_RIGHT, 1.0]}
	for a in ACTIONS:
		if InputMap.has_action(a):
			InputMap.erase_action(a)
		InputMap.add_action(a, GameInput.LSTICK_DZ)
		for k in keys.get(a, []):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if btns.has(a):
			var j := InputEventJoypadButton.new()
			j.button_index = btns[a]
			InputMap.action_add_event(a, j)
		if axes.has(a):
			var m := InputEventJoypadMotion.new()
			m.axis = axes[a][0]
			m.axis_value = axes[a][1]
			InputMap.action_add_event(a, m)

# first menu action an event triggers ("" = none); key echo only repeats up / down
static func action_of(e: InputEvent) -> String:
	if e is InputEventKey and e.echo and not (e.physical_keycode in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]):
		return ""
	for a in ACTIONS:
		if InputMap.has_action(a) and e.is_action_pressed(a, true):
			return a
	return ""
