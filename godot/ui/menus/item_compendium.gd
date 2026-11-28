# Item Compendium (Grimoire row 5, Help & Options; list builder 0x823fc8a0 called by page 0x1d 0x823fb078, MENU_REFERENCE.md "Item Compendium").
# Eight tabs (LB / RB, `0xd0` 0..7): 0 Weapons (ids 51..), 1 magic and skills (subweapons, souls, dark magic, learning spells, glyphs, spirits,
# beasts, martial arts: the eight id ranges 1551, 1651, 1851, 1861, 2061, 2161, 2211, 2221), 2..6 guards of class 1 / 2 / 4 / 3 / 5
# (Head, Chest, Legs, Back, Accessory), 7 use items (2321..). A row is listed only when the item has a name and save bit 0x1 (held at least
# once, `0x82224b48`) is set; there are no `???` rows. Left page = name, stat block ATK DEF STR CON INT MND LCK and the description; X = Sort.
# INFERRED: tab names (the original uses icons), the stat block contents (page class 0x823fd200 not read: weapon ATK / DEF / bonus columns,
# guard DEF / bonus columns), the list position, only two sort orders (the original cycles By Type / By Value / By Strength and a type filter).
# Ranges without a table in the Godot catalogue (kinds 10, 11) have no names and list nothing.
class_name ItemCompendium extends MenuFrame
signal closed
const INK := Color(0.1, 0.07, 0.05)
const TAB_NAMES := ["Weapons", "Skills", "Head", "Chest", "Legs", "Back", "Accessories", "Items"]
const GUARD_CLASS := {2: 1, 3: 2, 4: 4, 5: 3, 6: 5}   # tab -> guard class (o0c): Head 1, Chest 2, Legs 4, Back 3, Accessory 5
const SKILL_KINDS := [5, 6, 7, 8, 9, 10, 11, 12]
const WEAPON_BONUS := {"STR": "o0e", "INT": "o10", "CON": "o12", "MND": "o14", "LCK": "o16"}
const STAT_ORDER := ["ATK", "DEF", "STR", "CON", "INT", "MND", "LCK"]
var save: SaveData
var tab_index := 0
var sort_alpha := false
var pages := Control.new()

static func create(p_save: SaveData) -> ItemCompendium:
	var c := ItemCompendium.new()
	c.save = p_save
	return c

# Ids of a tab in id order that were held at least once (bit 0x1) and have a name.
func tab_ids(t: int) -> Array:
	var out := []
	var kinds := []
	match t:
		0: kinds = [3]
		1: kinds = SKILL_KINDS
		7: kinds = [13]
		_: kinds = [4]
	for k in kinds:
		var first := int(ItemCatalog.THRESHOLDS[k - 1])
		var n := ItemCatalog.table(k).size()
		for i in n:
			var id := first + i
			if not save.seen(id):
				continue
			var d := ItemDef.of(id)
			if d == null or d.item_name == "":
				continue
			if t in GUARD_CLASS and d.guard_class() != int(GUARD_CLASS[t]):
				continue
			out.append(id)
	return out

const ART := "res://assets/ui/menu/%s.png"
const MENU_PAL := "res://assets/ui/opd_menu/p_ui_menu0"   # frames 0 / 2 = the corner vines (LEFT_UP / right_DOWN)
const TAB_FRAMES := [161, 163, 20, 21, 22, 23, 24, 26]   # p_ui_equip0: sword, arts, head, body, foot, back, ring, Item flask
const HEADER := "Item Compendium"
var tab_icons: Array = []
var grid_icons: Array = []
var _icons: Array = []   # [TextureRect, ...] built in _ready

func _icon(pos: Vector2, pal_dir: String, frame: int, variant := 0, sz := Shop.ICON_SIZE) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.position = pos
	r.size = sz
	var p := pal_dir + "/frames/%03d.png" % frame
	if ResourceLoader.exists(p):
		r.texture = load(p)
		var m := OpdLoader.make_material(pal_dir)
		m.set_shader_parameter("palette_offset", variant)
		r.material = m
	root.add_child(r)
	return r

func _ready() -> void:
	super()
	layer = 32
	hint_label.text = HEADER
	var art := TextureRect.new()   # framed list box over the right page (game art equip_R0)
	art.texture = load(ART % "equip_R0") if ResourceLoader.exists(ART % "equip_R0") else null
	art.scale = Vector2(PAGE_SCALE, PAGE_SCALE)
	art.position = PAGE_R
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(art)
	root.move_child(art, list.get_index())
	var vine_l := _icon(Vector2(318, 92), MENU_PAL, 0, 0, Vector2(178, 178))
	var vine_r := _icon(Vector2(PAGE_L.x + 468 - 178 - 6, 92), MENU_PAL, 0, 0, Vector2(178, 178))
	vine_r.flip_h = true
	var dsc := TextureRect.new()   # description frame (shop2_l0 lower ornate frame)
	if ResourceLoader.exists(ART % "shop2_l0"):
		var at := AtlasTexture.new()
		at.atlas = load(ART % "shop2_l0")
		at.region = Rect2(14, 626, 624, 212)
		dsc.texture = at
	dsc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dsc.position = Vector2(322, 528)
	dsc.size = Vector2(440, 142)
	dsc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dsc)
	for k in 11:   # resist / bonus grid, 4 x 3 (as the shop list)
		var gi := _icon(Vector2(344 + 100.0 * (k / 3), 428 + 28.0 * (k % 3)), Shop.ICON_PAL, Shop.GRID_FRAME, 0, Vector2(26, 26))
		var at := AtlasTexture.new()
		at.atlas = gi.texture
		at.region = Rect2(16 + 144 * (k / 3), Shop.GRID_CELL * (k % 3), Shop.GRID_CELL, Shop.GRID_CELL)
		gi.texture = at if at.atlas else null
		grid_icons.append(gi)
	for k in TAB_FRAMES.size():
		tab_icons.append(_icon(Vector2(846 + 42.0 * k, 100), Shop.ICON_PAL, TAB_FRAMES[k], 1, Vector2(40, 30)))
	_icon(Vector2(316, 98), Shop.ICON_PAL, Shop.KEY_FRAMES.LB)
	_icon(Vector2(1204, 98), Shop.ICON_PAL, Shop.KEY_FRAMES.RB)
	pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pages.draw.connect(_draw_pages)
	root.add_child(pages)
	back.connect(close)
	list.tab.connect(func(d: int): set_tab((tab_index + d + TAB_NAMES.size()) % TAB_NAMES.size()))
	list.button.connect(func(a: String):
		if a == "menu_x":
			sort_alpha = not sort_alpha
			set_tab(tab_index, true))
	list.check_on_confirm = false
	list.position = Vector2(791, 214)
	list.size = Vector2(400, 396)
	list.row_h = 33.0
	list.font_size = 30
	list.visible_rows = 11
	set_buttons([["B", "Back"], ["X", "Sort"]])
	set_tab(0)

func set_tab(t: int, keep := false) -> void:
	var cur := current_id() if keep else 0
	tab_index = t
	var ids := tab_ids(t)
	if sort_alpha:
		ids.sort_custom(func(a, b): return ItemDef.of(a).item_name.naturalnocasecmp_to(ItemDef.of(b).item_name) < 0)
	var rows := []
	var sel := 0
	for id in ids:
		rows.append({"text": ItemDef.of(id).item_name, "value": id, "hint": HEADER})
		if id == cur:
			sel = rows.size() - 1
	set_rows(rows)
	if not rows.is_empty():
		list.index = sel
		list._scroll()
		list._place_pen()
		_on_moved(sel)
	else:
		hint_label.text = HEADER
	pages.queue_redraw()

func current_id() -> int:
	return 0 if list.rows.is_empty() else int(list.current().get("value", 0))

func close() -> void:
	closed.emit()
	queue_free()

func _on_moved(_i: int) -> void:
	hint_label.text = HEADER   # the top bar always reads "Item Compendium"
	pages.queue_redraw()

# Stat block values of an item: weapons ATK (rec+0x1c) / DEF (rec+0x20) / bonus columns, guards DEF (o3c) / bonus columns; {} for the rest.
static func stat_block(d: ItemDef) -> Dictionary:
	var out := {}
	if d.kind == ItemDef.KIND_WEAPON:
		out["ATK"] = d.weapon_attack()
		out["DEF"] = int(d.row.get("o20", 0))
		for k in WEAPON_BONUS:
			out[k] = int(d.row.get(WEAPON_BONUS[k], 0))
	elif d.kind == ItemDef.KIND_GUARD:
		out["ATK"] = 0
		out["DEF"] = d.guard_def()
		for k in ItemDef.GUARD_BONUS:
			if k in WEAPON_BONUS:
				out[k] = int(d.row.get(ItemDef.GUARD_BONUS[k], 0))
	return out

func _draw_pages() -> void:
	var id := current_id()
	var f: Font = font if font else ThemeDB.fallback_font
	for k in tab_icons.size():
		(tab_icons[k].material as ShaderMaterial).set_shader_parameter("palette_offset", 0 if k == tab_index else 1)
	pages.draw_string(f, Vector2(362, 238), HEADER, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, INK)
	var d := ItemDef.of(id) if id != 0 else null
	var sb := stat_block(d) if d != null else {}
	var cols := [["ATK", "STR", "INT", "LCK"], ["DEF", "CON", "MND"]]
	for c in 2:
		for r in cols[c].size():
			var y: float = 304.0 + 27.0 * r
			var x: float = 384.0 + 175.0 * c
			pages.draw_string(f, Vector2(x, y), cols[c][r], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
			pages.draw_string(f, Vector2(x + 105, y), str(sb.get(cols[c][r], 0)) if d != null else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	var rv := Shop.resist_values(id)
	for k in 11:
		pages.draw_string(f, Vector2(344 + 100.0 * (k / 3) + 30, 428 + 28.0 * (k % 3) + 21), "%+d" % rv[k], HORIZONTAL_ALIGNMENT_LEFT, 60, 24, INK)
	if d != null:
		pages.draw_string(f, Vector2(372, 566), d.item_name, HORIZONTAL_ALIGNMENT_LEFT, 360, 28, INK)
		pages.draw_multiline_string(f, Vector2(346, 596), d.desc, HORIZONTAL_ALIGNMENT_LEFT, 390, 24, 3, INK)
