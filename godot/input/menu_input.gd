# Menu actions (keyboard + Xbox pad). The original menu is driven by the pad: D-pad / left stick move, A = OK, B = Back, X, Y,
# LB / RB (tabs), LT / RT (page, chapter list) (MENU_REFERENCE.md "Navigation", "Flow from the code"). Keyboard keys are ours.
class_name MenuInput
const ACTIONS := ["menu_up", "menu_down", "menu_left", "menu_right", "menu_ok", "menu_cancel", "menu_x", "menu_y", "menu_lb", "menu_rb", "menu_lt", "menu_rt"]
const AXES := {"menu_up": [JOY_AXIS_LEFT_Y, -1.0], "menu_down": [JOY_AXIS_LEFT_Y, 1.0], "menu_left": [JOY_AXIS_LEFT_X, -1.0], "menu_right": [JOY_AXIS_LEFT_X, 1.0],
	"menu_lt": [JOY_AXIS_TRIGGER_LEFT, 1.0], "menu_rt": [JOY_AXIS_TRIGGER_RIGHT, 1.0]}

# ---- hold repeat (CONFIRMED, docs/menus/shared-widgets.md "Hold repeat"): the pad object counts each button's held time in ms
# (0x825c3670: timer 0x825fcf60 = timebase / 49875000 / 0.001); the repeat bit (queried by 0x824452a0 / 0x825c4068) is set on the first
# pressed frame, when the count crosses the delay, then every `rate` ms (count wrapped back to delay + remainder). Delay 500 ms always;
# rate 20 ms by default (0x825c46e8) and after the book closes (0x82417208), 100 ms while the book is open (0x82416fc8).
# The menus pick per input whether they read the press or the repeat; A / B / X / Y are only ever read as presses, so only these repeat here.
# Ours: the first press is the real event; MenuRepeat (a node of SceneFlow) pushes the later repeats as InputEventAction with `repeating` set,
# for keyboard and pad alike (the OS key echo is ignored).
const REPEAT_ACTIONS := ["menu_up", "menu_down", "menu_left", "menu_right", "menu_lb", "menu_rb", "menu_lt", "menu_rt"]
const REPEAT_DELAY_MS := 500.0
const RATE_BOOK_MS := 100.0
const RATE_PLAY_MS := 20.0
static var repeating := false              # true while MenuRepeat dispatches a repeat
static var rate_override := -1.0           # >= 0: a page's own repeat rate (Window Settings edit mode 50 ms, repeat object +0x1c)
static var pressed_of: Callable = Callable()   # tests: action -> bool (default Input.is_action_pressed)
static var _held := {}                     # action -> held ms (absent = not held)
static var _stick := {}                    # action -> stick / trigger past the dead zone (for the press edge)

static func setup() -> void:
	var keys := {"menu_up": [KEY_UP, KEY_W], "menu_down": [KEY_DOWN, KEY_S], "menu_left": [KEY_LEFT, KEY_A], "menu_right": [KEY_RIGHT, KEY_D],
		"menu_ok": [KEY_ENTER, KEY_KP_ENTER, KEY_Z, KEY_SPACE], "menu_cancel": [KEY_ESCAPE, KEY_BACKSPACE, KEY_X], "menu_x": [KEY_C], "menu_y": [KEY_V],
		"menu_lb": [KEY_Q], "menu_rb": [KEY_E], "menu_lt": [KEY_PAGEUP], "menu_rt": [KEY_PAGEDOWN]}
	var btns := {"menu_up": JOY_BUTTON_DPAD_UP, "menu_down": JOY_BUTTON_DPAD_DOWN, "menu_left": JOY_BUTTON_DPAD_LEFT, "menu_right": JOY_BUTTON_DPAD_RIGHT,
		"menu_ok": JOY_BUTTON_A, "menu_cancel": JOY_BUTTON_B, "menu_x": JOY_BUTTON_X, "menu_y": JOY_BUTTON_Y, "menu_lb": JOY_BUTTON_LEFT_SHOULDER, "menu_rb": JOY_BUTTON_RIGHT_SHOULDER}
	var axes := AXES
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

# first menu action an event triggers ("" = none). Repeats come from MenuRepeat, so the OS key echo is dropped; a stick / trigger counts
# only on the edge past the dead zone (every motion event above it used to count as a fresh press).
static func action_of(e: InputEvent) -> String:
	if e is InputEventKey and e.echo:
		return ""
	if e is InputEventJoypadMotion:
		return _stick_edge(e)
	for a in ACTIONS:
		if InputMap.has_action(a) and e.is_action_pressed(a, true):
			return a
	return ""

# the event is a held repeat, not a fresh press
static func is_repeat(e: InputEvent) -> bool:
	return repeating or e.is_echo()

static func _stick_edge(e: InputEventJoypadMotion) -> String:
	var hit := ""
	for a in AXES:
		if AXES[a][0] != e.axis:
			continue
		var on: bool = e.axis_value * AXES[a][1] >= GameInput.LSTICK_DZ
		if on and not _stick.get(a, false) and hit == "":
			hit = a
		_stick[a] = on
	return hit

static func rate_ms() -> float:
	if rate_override >= 0.0:
		return rate_override
	return RATE_BOOK_MS if MenuFrame.book_open() else RATE_PLAY_MS

static func _pressed(a: String) -> bool:
	if pressed_of.is_valid():
		return pressed_of.call(a)
	return InputMap.has_action(a) and Input.is_action_pressed(a)

# one frame of the held counters (0x825c3670); returns the actions whose repeat fires this frame (not the first press)
static func repeat_step(dt_ms: float, rate := -1.0) -> Array:
	if rate < 0.0:
		rate = rate_ms()
	var out := []
	for a in REPEAT_ACTIONS:
		if not _pressed(a):
			_held.erase(a)
			continue
		if not _held.has(a):
			_held[a] = dt_ms   # first pressed frame: the press itself (the real event)
			continue
		var old: float = _held[a]
		var now := old + dt_ms
		if old < REPEAT_DELAY_MS and REPEAT_DELAY_MS <= now + 0.001:   # the exe counts whole ms; float frame times land a hair short
			out.append(a)
		elif REPEAT_DELAY_MS + rate <= now + 0.001:
			out.append(a)
			now = REPEAT_DELAY_MS + maxf(fmod(now - REPEAT_DELAY_MS + 0.001, rate) - 0.001, 0.0)
		_held[a] = now
	return out

static func reset_repeat() -> void:
	_held.clear()
	_stick.clear()

## Pushes the hold repeats into the viewport every frame (also while the tree is paused: the pause menu).
class MenuRepeat extends Node:
	func _init() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(dt: float) -> void:
		for a in MenuInput.repeat_step(dt * 1000.0):
			var ev := InputEventAction.new()
			ev.action = a
			ev.pressed = true
			ev.strength = 1.0
			MenuInput.repeating = true
			get_viewport().push_input(ev)
			MenuInput.repeating = false
