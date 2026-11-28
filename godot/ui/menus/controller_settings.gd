# Controller Settings (page 0x17, ctor 0x823e6af8, update 0x823e6eb0; docs/menus/controller-settings.md, roadmap M3/17).
# Rows (CONFIRMED): 0-8 the actions Attack 1, Attack 2, Personal Skill, Hunter Skills, Jump, Use item, Back-dash, Confirm action, Display phrases;
# Vibration (left / right toggle, test rumble when switched on); Defaults (the 9 bytes only, SE 4 + pen check); Done. 12 rows, wrap, SE 1 on move.
# Ours (DECISIONS.md 2026-11-28): a "Keyboard Settings" row between Defaults and Done opens KeyboardSettings.
# Input (CONFIRMED, 0x823e6eb0 / 0x823e7c60): on an action row A, B, X, Y, LB, RB, LT, RT or Back assigns that button (swap with the row that had it,
# SE 2); A on Defaults / Done acts, B leaves only from Done (SE 0); B is ignored on Vibration / Defaults. The map lives in the save block and is applied
# at once (Controls.assign_pad); leaving saves only when the 9 bytes or vibration changed, never in a stage (S+0xfc7).
# Right page: controller01.png with the highlight controller01_<button> of the cursor row's button (exe icons 0x3a..0x42 indexed by the map, 0x823e75a8).
# INFERRED (no Opus layout pass yet): every position and size, the action / Vibration / Defaults hints (only Done's text is from a capture).
class_name ControllerSettings extends MenuFrame
signal closed(changed: bool)
const INK := Color(0.1, 0.07, 0.05)
const RED := Color(0.75, 0.05, 0.05)
const ROW_VIBRATION := 9
const ROW_DEFAULTS := 10
const ROW_KEYBOARD := 11   # ours
const ROW_DONE := 12
const SE_ASSIGN := 2       # 0x823dc270 kind 2 (SE_SYS_CURSOL)
const HINT_ACTION := "Press the button you want to use for this action."   # INFERRED
const HINT_VIBRATION := "Turn controller vibration on or off."             # INFERRED
const HINT_DEFAULTS := "Restore the default button settings."              # INFERRED
const HINT_KEYBOARD := "Change your keyboard settings."                    # ours
const HINT_DONE := "Accept these settings and exit."                       # menus_controller_01.jpg
const OVERLAY := {"A": "a", "B": "b", "X": "x", "Y": "y", "LB": "lb", "RB": "rb", "LT": "lt", "RT": "rt", "Back": "bk"}
const PIC_DIR := "res://assets/ui/menu/"
const LIST_POS := Vector2(318, 104)   # left page, by eye
const ROW_H := 40.0
const VALUE_X := 300.0                # value column inside the list, by eye
const PIC_POS := Vector2(797, 250)    # controller picture on the right page, 2/3 scale, by eye
var save: SaveData
var in_stage := false
var snapshot := PackedByteArray()     # the 10 bytes (map + vibration) at open: Done compares against them
var pages := Control.new()
var pic := TextureRect.new()
var hilite := TextureRect.new()
var keyboard: MenuFrame = null
var _trig_down := {}

static func create(p_save: SaveData, p_in_stage := false) -> ControllerSettings:
	var c := ControllerSettings.new()
	c.save = p_save
	c.in_stage = p_in_stage
	return c

func _init() -> void:
	var rl := RemapList.new()   # replaces the frame's list before _ready builds the page
	rl.page = self
	list.free()
	list = rl

func _ready() -> void:
	super()
	if save == null:
		save = SaveData.current()
	snapshot = save.block.slice(SaveData.O_BUTTONS, SaveData.O_VIBRATION + 1)
	list.position = LIST_POS
	list.size = Vector2(440, ROW_H * 13)
	list.row_h = ROW_H
	list.visible_rows = 13
	list.font_size = 34
	for k in 2:
		var t := pic if k == 0 else hilite
		t.scale = Vector2(2.0 / 3.0, 2.0 / 3.0)
		t.position = PIC_POS
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(t)
	if ResourceLoader.exists(PIC_DIR + "controller01.png"):
		pic.texture = load(PIC_DIR + "controller01.png")
	pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pages.draw.connect(_draw_pages)
	root.add_child(pages)
	ButtonPrompts.bind_redraw(pages)
	set_buttons([["A", "OK"], ["B", "Back"]])
	set_rows(build_rows())
	list.confirmed.connect(_on_confirm)
	_on_moved(list.index)

func build_rows() -> Array:
	var r := []
	for i in Controls.PAD_NAMES.size():
		r.append({"text": Controls.PAD_NAMES[i], "hint": HINT_ACTION})
	r.append({"text": "Vibration", "hint": HINT_VIBRATION})
	r.append({"text": "Defaults", "hint": HINT_DEFAULTS})
	r.append({"text": "Keyboard Settings", "hint": HINT_KEYBOARD})
	r.append({"text": "Done", "hint": HINT_DONE})
	return r

func _on_moved(i: int) -> void:
	super(i)
	_update_hilite()
	pages.queue_redraw()

func _update_hilite() -> void:
	var i := list.index
	hilite.texture = null
	if i < Controls.PAD_ACTIONS.size():
		var b: String = Controls.BUTTONS[Controls.pad_map(save)[i]]
		var p: String = PIC_DIR + "controller01_%s.png" % OVERLAY[b]
		if ResourceLoader.exists(p):
			hilite.texture = load(p)

# ---- actions -----------------------------------------------------------------------------------------------------------
func assign(row: int, code: int) -> void:
	Controls.assign_pad(save, row, code)
	MenuList.sfx(SE_ASSIGN)
	_update_hilite()
	pages.queue_redraw()

func toggle_vibration() -> void:
	Controls.set_vibration(save, not Controls.vibration(save))
	MenuList.sfx(SE_ASSIGN)
	pages.queue_redraw()

func defaults() -> void:
	Controls.reset_pad(save)
	MenuList.sfx(MenuList.SE_OK)
	if list.pen != null:   # the pen check plays (0x823dca50) but the page stays
		list.pen.play("a001")
		list.pen.animation_finished.connect(func(): list.pen.play("a000"), CONNECT_ONE_SHOT)
	_update_hilite()
	pages.queue_redraw()

func changed() -> bool:
	return save.block.slice(SaveData.O_BUTTONS, SaveData.O_VIBRATION + 1) != snapshot

func _on_confirm(i: int) -> void:
	if i == ROW_KEYBOARD:
		open_keyboard()
	elif i == ROW_DONE:
		leave()

# Done (A after the pen check, or B on the Done row): save when something changed, outside a stage only
func leave() -> void:
	var c := changed()
	if c and not in_stage:
		await SaveMessage.save(self)   # "Saving…" popup (0x823dbcc0)
	closed.emit(c)
	queue_free()

func open_keyboard() -> void:
	var k := KeyboardSettings.new()
	list.set_active(false)
	k.closed.connect(func(_c):
		keyboard = null
		list.set_active(true))
	keyboard = k
	add_child(k)

# raw pad input the list does not see as a menu action: Back (map value 8), and the triggers only on their press edge
func raw_input(e: InputEvent) -> bool:
	if not list.active or list.busy():
		return false
	if e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_BACK:
		if list.index < Controls.PAD_ACTIONS.size():
			assign(list.index, 8)
		return true
	if e is InputEventJoypadMotion and (e.axis == JOY_AXIS_TRIGGER_LEFT or e.axis == JOY_AXIS_TRIGGER_RIGHT):
		var down: bool = e.axis_value > 0.5
		var was := bool(_trig_down.get(e.axis, false))
		_trig_down[e.axis] = down
		if down and not was:
			list.handle("menu_lt" if e.axis == JOY_AXIS_TRIGGER_LEFT else "menu_rt")
		return true
	return false

# ---- drawing -----------------------------------------------------------------------------------------------------------
func _draw_pages() -> void:
	var f: Font = font if font else ThemeDB.fallback_font
	var m := Controls.pad_map(save)
	for i in list.rows.size():
		if i > ROW_VIBRATION:
			break
		var base := list.position.y + list.row_y(i) + ROW_H * 0.5 + list.font_size * 0.35
		var x := list.position.x + VALUE_X
		var col := RED if i == list.index else INK
		if i == ROW_VIBRATION:
			var on := Controls.vibration(save)
			pages.draw_string(f, Vector2(x, base), "< %s >" % ("On" if on else "Off"), HORIZONTAL_ALIGNMENT_LEFT, -1, list.font_size, col)
			continue
		draw_button(pages, Controls.BUTTONS[m[i]], Vector2(x, base), col)

# glyph of a pad button at a text baseline: the convsym character on Xbox (and keyboard: this page is the pad's), our own cell art on other pads
static func draw_button(c: CanvasItem, button: String, at: Vector2, col: Color) -> void:
	var l := ButtonPrompts.layout
	if l == ButtonPrompts.Layout.XBOX or l == ButtonPrompts.Layout.KEYBOARD:
		var cf := ButtonPrompts.convsym()
		var ch: String = ButtonPrompts.XBOX_CHARS.get(button, "")
		if cf != null and ch != "":
			c.draw_string(cf, at + Vector2(0, 2), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
			return
		c.draw_string(ThemeDB.fallback_font, at, button, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)
		return
	var g := ButtonPrompts.glyph_for_button(button)
	if g.texture != null:
		var h := 32.0
		var w: float = h * g.region.size.x / maxf(g.region.size.y, 1.0)
		c.draw_texture_rect_region(g.texture, Rect2(at + Vector2(0, -h * 0.8), Vector2(w, h)), g.region)

# The page's list: on the action rows the menu buttons are pad buttons to assign (A = 0 .. RT = 7); Done / Defaults / Vibration as the exe.
class RemapList extends MenuList:
	const CODE := {"menu_ok": 0, "menu_cancel": 1, "menu_x": 2, "menu_y": 3, "menu_lb": 4, "menu_rb": 5, "menu_lt": 6, "menu_rt": 7}
	var page: ControllerSettings = null

	func handle(action: String, fresh := true) -> bool:
		if not active or busy() or page == null:
			return false
		if action == "menu_up" or action == "menu_down":
			return super(action, fresh)
		var row := index
		if row < Controls.PAD_ACTIONS.size():
			if CODE.has(action):
				page.assign(row, int(CODE[action]))
				return true
			return action == "menu_left" or action == "menu_right"
		match row:
			ControllerSettings.ROW_VIBRATION:
				if action == "menu_left" or action == "menu_right":
					page.toggle_vibration()
			ControllerSettings.ROW_DEFAULTS:
				if action == "menu_ok":
					page.defaults()
			ControllerSettings.ROW_KEYBOARD:
				if action == "menu_ok":
					return super(action, fresh)
			ControllerSettings.ROW_DONE:
				if action == "menu_ok":
					check_page_se = true
					return super(action, fresh)
				if action == "menu_cancel":
					MenuList.sfx(MenuList.SE_CANCEL)
					MenuList.sfx(MenuList.SE_PAGE)
					page.leave()
		return CODE.has(action) or action == "menu_left" or action == "menu_right"

	func _unhandled_input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if page != null and page.raw_input(e):
			get_viewport().set_input_as_handled()
			return
		super(e)
