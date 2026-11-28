# Grimoire "Martial Arts" page 0x14 (docs/menus/martial-arts.md; widget table 0x823ecd20, commands 0x823ed2e0 / 0x823ec348, step table 0x821d3700, all CONFIRMED 2026-11-27).
# Left page: "Martial Arts", the character's owned arts (Grimoire.martial_arts, at most 5), the command of each art under its name drawn in the `convsym` button font
# (codes of the exe step table; codes 4..7 follow the save's button map), the description of the cursor art and its "MP n" (always shown). Right page: "Your Equipment" =
# the 15 equipped names with the slot icons (Enchant only for Soma) over the `ui_charaNN` art. All positions are the exe's 1080p values x 2/3 (y = text bottom = baseline).
# Input: Up / Down wrap with hold repeat (kind 1 on a change), A does nothing, B = kind 0 then kind 6. Gaps: the page flip (stand-in: the layer closes), the page pictures
# +0x2a8 / +0x2ac (MenuFrame page art stays), the description wrap width / line gap rule (INFERRED 390 px), the icon art of the 7 defensive slots (kept as a stand-in).
class_name MartialArtsPage extends MenuFrame
signal closed
const INK := Color(0.1, 0.07, 0.05)
const RED := Color(1, 0, 0)   # red copies of the names and commands (255, 0, 0)
const S := 2.0 / 3.0
const ROWS_MAX := 5
const ARROWS := ["7", "3", "1", "5"]   # step codes 0..3: up, down, left, right
const BUTTON_BYTE := {4: 1, 5: 2, 6: 6, 7: 4}   # step codes 4..7 -> save button-map byte index
# 0x821d3700: 5 step codes per art (martialartsset local index = item id - 2221); 8 = '!' (dot), 9 = blank
const STEPS := [[1, 0, 4, 9, 9], [0, 2, 1, 3, 4], [5, 9, 9, 9, 9], [0, 2, 1, 3, 4], [2, 1, 3, 4, 9], [0, 2, 1, 3, 4], [7, 8, 6, 9, 9], [3, 2, 1, 3, 4], [3, 1, 2, 3, 4], [1, 7, 8, 7, 9], [5, 9, 9, 9, 9]]
const HINT := "View a list of Martial Arts you can use."   # 0x100217
const ARRAB := "res://assets/ui/fonts/arrab.fnt"
const GLYPH_PX := 32.0
const GLYPH_B_AT := Vector2(466.67, 648.67)
const ART_AT := Vector2(778.67, 96.0)
const ICON_X := 832.0
const ICON_SIZE := Vector2(42.67, 32.0)
var save: SaveData
var char_id := SaveData.SOMA
var model: DebugInventoryModel
var ids: Array = []
var pages := Control.new()
var slot_icons: Array = []
var art: TextureRect
var arrab: Font = null

static func create(p_save: SaveData, p_char: int) -> MartialArtsPage:
	var p := MartialArtsPage.new()
	p.save = p_save
	p.char_id = p_char
	p.model = DebugInventoryModel.for_save(p_save, p_char)
	p.ids = Grimoire.martial_arts(p_save, p_char).slice(0, ROWS_MAX)   # the exe list stops after 5 (0x823e42b0)
	return p

# The command string of an art as the exe builds it (0x823ed2e0 / 0x823ec348): one convsym character per step code, button codes through the save's button map;
# trailing blanks dropped.
static func command_string(art_index: int, s: SaveData) -> String:
	if art_index < 0 or art_index >= STEPS.size():
		return ""
	var out := ""
	for code in STEPS[art_index]:
		var c := int(code)
		if c < 4:
			out += ARROWS[c]
		elif c < 8:
			var b := int(s.block[SaveData.O_BUTTONS + int(BUTTON_BYTE[c])]) if s != null else int(SaveData.DEFAULT_BUTTONS[int(BUTTON_BYTE[c])])
			out += ButtonPrompts.code_char(b)   # convsym character of the exe button code b (blank for b >= 9)
		elif c == 8:
			out += "!"
		else:
			out += " "
	return out.rstrip(" ")

func art_index(item_id: int) -> int:
	return item_id - Grimoire.MARTIAL_FIRST

func _icon(path: String, pos: Vector2, sz: Vector2, pal_dir: String) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.position = pos
	r.size = sz
	if ResourceLoader.exists(path):
		r.texture = load(path)
	if ResourceLoader.exists(pal_dir + "/object.json"):
		r.material = OpdLoader.make_material(pal_dir)
	root.add_child(r)
	return r

func _ready() -> void:
	super()
	layer = 32
	set_page_pictures("marshall_L0", "marshall_R0")   # +0x2a8 / +0x2ac (MN-shared-9)
	art = TextureRect.new()   # ui_charaNN (book +0x30c) at (778.67, 96), own size x 2/3, white (the transparency is in the file)
	var ap := Grimoire.ART % (char_id - 1)
	art.texture = load(ap) if ResourceLoader.exists(ap) else null
	art.position = ART_AT
	art.scale = Vector2(S, S)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(art)
	for k in Grimoire.RIGHT_ORDER.size():
		var slot: int = Grimoire.RIGHT_ORDER[k]
		var ic := _icon("%s/frames/%03d.png" % [Grimoire.ICON_PAL, Grimoire.SLOT_FRAME[slot]], Vector2(ICON_X, 192.0 + 32.0 * k), ICON_SIZE, Grimoire.ICON_PAL)
		ic.visible = k < 8 and (slot != 13 or char_id == SaveData.SOMA)   # the Enchant icon / name only for Soma (+0xd8 = save +0xfc1 == 1); rows 8..14 = the 7 defensive slots: no code-drawn icon, they are in marshall_R0 (MN-martial-arts-6)
		slot_icons.append(ic)
	if ResourceLoader.exists(ARRAB):
		arrab = load(ARRAB)
	pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pages.draw.connect(_draw_pages)
	ButtonPrompts.bind_redraw(pages)
	root.add_child(pages)
	root.move_child(art, list.get_index())
	root.move_child(pages, root.get_child_count() - 1)
	back.connect(close)
	list.check_on_confirm = false   # A does nothing (no pen check, no sound)
	list.font = font
	list.font_size = 38
	list.text_scale = Vector2(S, S)   # names mlscv x 1.0 = 25.33 px
	list.tracking = -2.4              # -100 x 36 / 1000 x 2/3
	list.red_offset = Vector2(-0.67, -0.67)
	list.text_x = 52.0                # name x 352
	list.pen_x = 38.67                # pen (338.67, bottom - 8.67)
	list.pen_dy = 38 * 0.35 - 8.67
	list.row_h = 64.0
	list.visible_rows = ROWS_MAX
	list.position = Vector2(300.0, 213.33 - 32.0 - 38 * 0.35)   # first name bottom 213.33, pitch 64
	list.size = Vector2(440, 64.0 * ROWS_MAX)
	list.wrap = true
	set_buttons([])   # the single B cell + "Back" are drawn with the widgets
	var rows := []
	for id in ids:
		rows.append({"text": ItemDef.of(id).item_name, "value": id, "hint": HINT, "confirm_se": -1})
	set_rows(rows)
	hint_label.text = HINT

func current_id() -> int:
	return 0 if list.rows.is_empty() else int(list.current().get("value", 0))

# B: kind 0 (played by the list) then kind 6, back to the Grimoire (the page flip is a stand-in: the layer closes)
func close() -> void:
	MenuList.sfx(MenuList.SE_PAGE)
	closed.emit()
	queue_free()

func _on_moved(_i: int) -> void:
	hint_label.text = HINT
	pages.queue_redraw()

# right page words: equipped name per slot of Grimoire.RIGHT_ORDER (Enchant only for Soma)
func equipped_name(k: int) -> String:
	var slot: int = Grimoire.RIGHT_ORDER[k]
	if slot == 13 and char_id != SaveData.SOMA:
		return ""
	var w := model.word(slot)
	var e := ItemDef.of(w) if w != 0 else null
	return e.item_name if e != null else ""

# the description / MP of the cursor art (always "MP n", also MP 0)
func mp_text() -> String:
	var d := ItemDef.of(current_id()) if current_id() != 0 else null
	return "" if d == null else "MP %d" % d.mp_cost()

# the draw list: {text, font (0 mlscv, 1 arrab, 6 convsym), x, y (720p baseline), px, scale, track, col}
func widgets() -> Array:
	var w: Array = []
	w.append({"key": "title", "text": "Martial Arts", "font": 0, "x": 530.0 * S, "y": 254.0 * S, "px": 38, "scale": 1.5 * S, "track": -2.4, "col": INK})
	w.append({"key": "equipment", "text": "Your Equipment", "font": 0, "x": 1237.0 * S, "y": 244.0 * S, "px": 38, "scale": 1.2 * S, "track": -2.4, "col": INK})
	var d := ItemDef.of(current_id()) if current_id() != 0 else null
	if d != null:
		w.append({"key": "desc", "text": d.desc, "font": 1, "x": 528.0 * S, "y": (832.0 - 1.5) * S, "px": 32, "scale": 1.5 * S, "track": -1.6, "col": INK})
		w.append({"key": "mp", "text": mp_text(), "font": 1, "x": 806.0 * S, "y": 930.0 * S, "px": 32, "scale": 1.5 * S, "track": -1.6, "col": INK})
	for r in ids.size():
		var cmd := command_string(art_index(ids[r]), save)
		var y := (360.0 + 96.0 * r) * S
		w.append({"key": "cmd%d" % r, "text": cmd, "font": 6, "x": 688.0 * S, "y": y, "px": 28, "scale": 1.8 * S, "track": 100.0 * 0.001 * 24.0 * S, "col": INK, "red": r == list.index})
	for k in Grimoire.RIGHT_ORDER.size():
		w.append({"key": "eq%d" % k, "text": equipped_name(k), "font": 1, "x": 1328.0 * S, "y": (323.0 + 48.0 * k) * S, "px": 32, "scale": 1.5 * S, "track": -1.6, "col": INK})
	w.append({"key": "back", "text": "Back", "font": 0, "x": 754.0 * S, "y": 1010.0 * S, "px": 38, "scale": 1.0 * S, "track": -2.4, "col": INK})
	return w

func widget(key: String) -> Dictionary:
	for t in widgets():
		if t.key == key:
			return t
	return {}

func _draw_pages() -> void:
	for t in widgets():
		var f: Font = font if t.font == 0 else (arrab if t.font == 1 else ButtonPrompts.convsym())
		if f == null:
			f = ThemeDB.fallback_font
		var at := Vector2(t.x, t.y)
		var sc := Vector2(t.scale, t.scale)
		if t.key == "desc":
			pages.draw_multiline_string(f, at, t.text, HORIZONTAL_ALIGNMENT_LEFT, 390, 32, 3, t.col)   # wrap width INFERRED
		else:
			if t.font == 6:   # convsym commands: other layouts carry glyph characters (ButtonPrompts.draw_font_text)
				ButtonPrompts.draw_font_text(pages, f, at, t.text, t.px, t.col, sc, t.track)
			else:
				MenuList.draw_text(pages, f, at, t.text, t.px, t.col, sc, t.track)
			if t.get("red", false):
				if t.font == 6:
					ButtonPrompts.draw_font_text(pages, f, at + Vector2(-0.67, -0.67), t.text, t.px, RED, sc, t.track)
				else:
					MenuList.draw_text(pages, f, at + Vector2(-0.67, -0.67), t.text, t.px, RED, sc, t.track)
	ButtonPrompts.draw_glyph(pages, &"menu_cancel", Rect2(GLYPH_B_AT, Vector2(GLYPH_PX, GLYPH_PX)))   # B cell at (700, 973) x 2/3, own size
