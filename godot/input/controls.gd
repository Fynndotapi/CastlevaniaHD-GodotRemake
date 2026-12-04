# Player control remap (docs/roadmap/M3/17-Control-Remap.md, docs/menus/controller-settings.md).
# Pad (original, Controller Settings page 0x17, 0x823e6eb0 / 0x823e7c60): 9 actions, one byte each in the save block B+0x00..0x08, value 0-8 =
# A, B, X, Y, LB, RB, LT, RT, Back; assigning a button swaps it with the action that had it, so every button stays used once; defaults
# {2,3,5,1,0,6,4,7,8} (SaveData.DEFAULT_BUTTONS). Start, the D-pad and the sticks are fixed. Vibration = B+0x09.
# Keyboard (ours, DECISIONS.md 2026-11-28): one key list per action, the same swap rule, saved in user://controls.cfg; defaults = GameInput.DEFAULT_KEYS.
# Menus keep their own fixed keys / buttons (MenuInput): the original menu reads the raw pad buttons, not the map.
class_name Controls

# map row -> game action (row order of the exe page and the save bytes)
const PAD_ACTIONS: Array[StringName] = [&"attack", &"attack2", &"guardian", &"soul", &"jump", &"item", &"backdash", &"interact", &"phrases"]
const PAD_NAMES := ["Attack 1", "Attack 2", "Personal Skill", "Hunter Skills", "Jump", "Use item", "Back-dash", "Confirm action", "Display phrases"]
const BUTTONS := ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "Back"]   # map value -> pad button name (ButtonPrompts names)
const BUTTON_JOY := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, -1, -1, JOY_BUTTON_BACK]   # -1 = trigger axis
# keyboard rows (ours): movement, the 9 pad actions, the pause menu
const KEY_ACTIONS: Array[StringName] = [&"up", &"down", &"left", &"right", &"attack", &"attack2", &"guardian", &"soul", &"jump", &"item", &"backdash", &"interact", &"phrases", &"pause"]
const KEY_NAMES := {&"up": "Move up", &"down": "Move down", &"left": "Move left", &"right": "Move right", &"attack": "Attack 1", &"attack2": "Attack 2",
	&"guardian": "Personal Skill", &"soul": "Hunter Skills", &"jump": "Jump", &"item": "Use item", &"backdash": "Back-dash", &"interact": "Confirm action",
	&"phrases": "Display phrases", &"pause": "Open menu"}
# keys the keyboard page refuses: Esc cancels the capture, F1..F12 are the debug keys
const RESERVED_KEYS := [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12]
const KEYS_PATH := "user://controls.cfg"

static var keys_path := KEYS_PATH
# headless runs (the test suite) never read the player's file, so a remap on V's PC cannot change a test; tests set this to use their own file
static var use_file := DisplayServer.get_name() != "headless"
static var key_override := {}   # action -> Array[int] physical keycodes (actions not in here use GameInput.DEFAULT_KEYS)
static var _loaded := false

# ---- pad map (save block) ---------------------------------------------------------------------------------------------
static func pad_map(s: SaveData) -> Array:
	var m := []
	for i in PAD_ACTIONS.size():
		var v := int(s.block[SaveData.O_BUTTONS + i]) if s != null else int(SaveData.DEFAULT_BUTTONS[i])
		m.append(v if v >= 0 and v < BUTTONS.size() else int(SaveData.DEFAULT_BUTTONS[i]))
	return m

# 0x823e7c60: give `code` to `row`; the row that had it gets the row's old button. Writes the save block and the InputMap. Returns true when it changed.
static func assign_pad(s: SaveData, row: int, code: int) -> bool:
	if row < 0 or row >= PAD_ACTIONS.size() or code < 0 or code >= BUTTONS.size():
		return false
	var m := pad_map(s)
	if m[row] == code:
		return false
	var j := m.find(code)
	if j >= 0:
		m[j] = m[row]
	m[row] = code
	for i in m.size():
		s.block[SaveData.O_BUTTONS + i] = m[i]
	apply_pad(s)
	return true

# row 10 Defaults: the 9 bytes only (vibration kept)
static func reset_pad(s: SaveData) -> void:
	for i in PAD_ACTIONS.size():
		s.block[SaveData.O_BUTTONS + i] = int(SaveData.DEFAULT_BUTTONS[i])
	apply_pad(s)

static func vibration(s: SaveData) -> bool:
	return s != null and s.block[SaveData.O_VIBRATION] != 0

static func set_vibration(s: SaveData, on: bool) -> void:
	s.block[SaveData.O_VIBRATION] = 1 if on else 0
	if on:
		test_rumble()

# switching Vibration on queues one rumble entry (0x82444f20 -> 0x825c4490; reader 0x825c4a98, CONFIRMED 2026-12-04, controller-settings.md MN-controller-settings-9):
# exe motor 1 = the right (high-frequency) motor at amplitude 1.0 for 0.25 s = Godot weak 1.0, strong 0.0
const RUMBLE_WEAK := 1.0
const RUMBLE_STRONG := 0.0
const RUMBLE_SECONDS := 0.25
static func test_rumble() -> void:
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, RUMBLE_WEAK, RUMBLE_STRONG, RUMBLE_SECONDS)

static func _is_pad_bind(e: InputEvent) -> bool:
	return e is InputEventJoypadButton or (e is InputEventJoypadMotion and (e.axis == JOY_AXIS_TRIGGER_LEFT or e.axis == JOY_AXIS_TRIGGER_RIGHT))

static func pad_event(code: int) -> InputEvent:
	if BUTTON_JOY[code] >= 0:
		var j := InputEventJoypadButton.new()
		j.button_index = BUTTON_JOY[code]
		return j
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_TRIGGER_LEFT if BUTTONS[code] == "LT" else JOY_AXIS_TRIGGER_RIGHT
	m.axis_value = 1.0
	return m

# the 9 actions' pad buttons / triggers from the map (sticks and D-pad untouched)
static func apply_pad(s: SaveData) -> void:
	var m := pad_map(s)
	for i in PAD_ACTIONS.size():
		var a := PAD_ACTIONS[i]
		if not InputMap.has_action(a):
			continue
		for e in InputMap.action_get_events(a):
			if _is_pad_bind(e):
				InputMap.action_erase_event(a, e)
		InputMap.action_add_event(a, pad_event(m[i]))

# ---- keyboard (ours) --------------------------------------------------------------------------------------------------
static func keys_of(a: StringName) -> Array:
	return key_override.get(a, GameInput.DEFAULT_KEYS.get(String(a), []))

static func key_label(a: StringName) -> String:
	var out := []
	for k in keys_of(a):
		var e := InputEventKey.new()
		e.physical_keycode = k
		out.append(ButtonPrompts.key_name(e))
	return " / ".join(out) if not out.is_empty() else "---"

# bind `keycode` to `a` (its only key from now on); another action holding that key loses it and, when it has no key left, takes `a`'s old keys.
# Returns false for a reserved key or no change.
static func assign_key(a: StringName, keycode: int) -> bool:
	if keycode in RESERVED_KEYS or not (a in KEY_ACTIONS):
		return false
	var old: Array = keys_of(a).duplicate()
	if old == [keycode]:
		return false
	for o in KEY_ACTIONS:
		if o == a:
			continue
		var ks: Array = keys_of(o).duplicate()
		if keycode in ks:
			ks.erase(keycode)
			if ks.is_empty():
				ks = old.filter(func(k): return k != keycode)
			key_override[o] = ks
	key_override[a] = [keycode]
	apply_keys()
	return true

static func reset_keys() -> void:
	key_override = {}
	apply_keys()

static func apply_keys() -> void:
	for a in KEY_ACTIONS:
		if not InputMap.has_action(a):
			continue
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				InputMap.action_erase_event(a, e)
		for k in keys_of(a):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)

static func load_keys() -> void:
	key_override = {}
	_loaded = true
	var c := ConfigFile.new()
	if c.load(keys_path) != OK:
		return
	for a in KEY_ACTIONS:
		var v = c.get_value("keys", String(a)) if c.has_section_key("keys", String(a)) else null
		if v is Array and not v.is_empty():
			key_override[a] = v.map(func(k): return int(k))

static func save_keys() -> bool:
	var c := ConfigFile.new()
	for a in key_override:
		c.set_value("keys", String(a), key_override[a])
	return c.save(keys_path) == OK

# ---- start-up: GameInput.setup() ends here; SaveData.boot() re-applies the pad map of the loaded save
static func apply() -> void:
	if use_file and not _loaded:
		load_keys()
	apply_keys()
	apply_pad(SaveData._current)
