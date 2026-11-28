# Keyboard Settings (ours, DECISIONS.md 2026-11-28, roadmap M3/17): opened from the Controller Settings row "Keyboard Settings".
# Rows: Move up / down / left / right, the 9 pad actions, Open menu (Controls.KEY_ACTIONS), Defaults, Done. A on an action row waits for a key
# ("Press a key..."): that key becomes the action's only key; another action holding it loses it and, left without a key, takes this action's old
# keys (the pad page's swap rule). Esc or pad B cancels the wait; F1..F12 are refused (debug keys, SE 3). Defaults = GameInput.DEFAULT_KEYS.
# Done or B leave and write user://controls.cfg when something changed (our own file, so also inside a stage). Menus keep their fixed keys (MenuInput).
# Layout as Controller Settings (by eye).
class_name KeyboardSettings extends MenuFrame
signal closed(changed: bool)
const INK := Color(0.1, 0.07, 0.05)
const RED := Color(0.75, 0.05, 0.05)
const HINT_ACTION := "Press A, then the key you want to use for this action."
const HINT_WAIT := "Press a key. Esc cancels."
const HINT_DEFAULTS := "Restore the default keyboard settings."
const HINT_DONE := "Accept these settings and exit."
const LIST_POS := Vector2(318, 104)
const ROW_H := 40.0
const VALUE_X := 250.0
var row_defaults := Controls.KEY_ACTIONS.size()
var row_done := Controls.KEY_ACTIONS.size() + 1
var capturing := -1          # row waiting for a key, -1 = none
var snapshot := {}
var pages := Control.new()

func _ready() -> void:
	super()
	snapshot = Controls.key_override.duplicate(true)
	list.position = LIST_POS
	list.size = Vector2(450, ROW_H * 12)
	list.row_h = ROW_H
	list.visible_rows = 12
	list.font_size = 34
	pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pages.draw.connect(_draw_pages)
	root.add_child(pages)
	set_buttons([["A", "OK"], ["B", "Back"]])
	var r := []
	for a in Controls.KEY_ACTIONS:
		r.append({"text": Controls.KEY_NAMES[a], "hint": HINT_ACTION})
	r.append({"text": "Defaults", "hint": HINT_DEFAULTS})
	r.append({"text": "Done", "hint": HINT_DONE})
	set_rows(r)
	list.confirmed.connect(_on_confirm)
	back.connect(leave)

func _on_moved(i: int) -> void:
	super(i)
	pages.queue_redraw()

func _on_confirm(i: int) -> void:
	if i < Controls.KEY_ACTIONS.size():
		start_capture(i)
	elif i == row_defaults:
		Controls.reset_keys()
		pages.queue_redraw()
	elif i == row_done:
		leave()

func start_capture(i: int) -> void:
	capturing = i
	list.set_active(false)
	hint_label.text = HINT_WAIT
	pages.queue_redraw()

func end_capture() -> void:
	capturing = -1
	list.set_active(true)
	_on_moved(list.index)

# a key while waiting: bind it (refused keys play SE 3 and keep waiting); Esc / pad B cancel
func capture_key(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B:
		MenuList.sfx(MenuList.SE_CANCEL)
		end_capture()
		return
	if not (e is InputEventKey):
		return
	var kc: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	if kc == KEY_ESCAPE:
		MenuList.sfx(MenuList.SE_CANCEL)
		end_capture()
		return
	if kc in Controls.RESERVED_KEYS:
		MenuList.sfx(MenuList.SE_NG)
		return
	Controls.assign_key(Controls.KEY_ACTIONS[capturing], kc)
	MenuList.sfx(ControllerSettings.SE_ASSIGN)
	end_capture()

func _input(e: InputEvent) -> void:
	if capturing >= 0:
		if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventJoypadButton and e.pressed):
			capture_key(e)
		if not (e is InputEventMouse):
			get_viewport().set_input_as_handled()
		return
	super(e)

func changed() -> bool:
	return Controls.key_override != snapshot

func leave() -> void:
	var c := changed()
	if c:
		Controls.save_keys()
	closed.emit(c)
	queue_free()

func _draw_pages() -> void:
	var f: Font = font if font else ThemeDB.fallback_font
	for k in list.visible_rows:
		var i := list.top + k
		if i >= Controls.KEY_ACTIONS.size():
			break
		var base := list.position.y + list.row_y(i) + ROW_H * 0.5 + list.font_size * 0.35
		var txt := "Press a key..." if i == capturing else Controls.key_label(Controls.KEY_ACTIONS[i])
		pages.draw_string(f, Vector2(list.position.x + VALUE_X, base), txt, HORIZONTAL_ALIGNMENT_LEFT, 180, list.font_size, RED if i == list.index else INK)
