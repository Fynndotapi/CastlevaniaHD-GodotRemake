# Monster Compendium (Grimoire row 4, Help & Options; page class draws at 0x823f82a0, MENU_REFERENCE.md "Monster Compendium", SAVE.md 2).
# One row per bestiary enemy (EnemyParam rec+0x4c != 0, 51 rows numbered by rec+0x4e); the row and the page show `???` while the kill counter
# (B+0x3700 + index*4) is 0. Page fields from 0x823f82a0: "No. n" (text 16/285 + rec+0x4e), name (cat 9), picture (`enemy_%03d`, rec u32 @0),
# Score (rec+0x18), Kills (counter), Soul rate (rec+0x24 != 0: shown only once the soul is owned, else `???.??%`), Items: common drop (rec+0x1c,
# rate rec+0x46 + LCK, in 0.1 %) and rare drop (rec+0x20, rate rec+0x48), each `???` + `???.??%` until the item was held once; no item = `--------`.
# Formats: "%6.2f%%" of per mille x 0.01 (0x821e8588 / 0x821c8af0). INFERRED: the owned / held tests (functions 0x823ca6d8, 0x823f9370 were not
# read), the soul and rare rate scale (functions 0x823fec10 / 0x823feb30 not decompiled; assumed the same per-mille -> % as the common drop),
# the list order (by No.), page positions, picture hidden while `???`, label names (cat 16 strings 593-596 next to the page's strings).
class_name MonsterCompendium extends MenuFrame
signal closed
const INK := Color(0.1, 0.07, 0.05)
const PIC_DIR := "res://assets/ui/dictionary/enemy_%03d.png"
const UNKNOWN := "???"
const NO_ITEM := "--------"
const UNKNOWN_RATE := "???.??%"
const BASE_LCK := 5   # fStack_1b4: the character's base LCK from player_default (Soma 5); the common drop rate shows rate + LCK
var save: SaveData
var entries: Array = []   # EnemyParam records with a bestiary entry, ordered by No. (rec+0x4e)
var pages := Control.new()
var _pic_cache := {}

static func bestiary() -> Array:
	var out := []
	var d = ItemCatalog._read_json("EnemyParam_named")
	if d is Dictionary:
		for r in d.get("records", []):
			if int(r.get("o4c", 0)) != 0:
				out.append(r)
	out.sort_custom(func(a, b): return int(a.o4e) < int(b.o4e))
	return out

static func create(p_save: SaveData) -> MonsterCompendium:
	var c := MonsterCompendium.new()
	c.save = p_save
	c.entries = bestiary()
	return c

func known(rec: Dictionary) -> bool:
	return save.monster_kills(int(rec.index)) > 0

func row_text(rec: Dictionary) -> String:
	return str(rec.get("display_name", rec.name)) if known(rec) else UNKNOWN

# Item id from a rec u32 reference (hi u16 category, lo u16 index): BASE[hi] + lo; 0 / 0xffffffff = none (COMBAT.md rec+0x1c / +0x20).
static func ref_id(rec: Dictionary, hi_col: String, lo_col: String) -> int:
	var hi := int(rec.get(hi_col, 0)) & 0xffff
	var lo := int(rec.get(lo_col, 0)) & 0xffff
	if hi == 0xffff and lo == 0xffff:
		return 0
	if hi >= ItemCatalog.THRESHOLDS.size() + 1:
		return 0
	var base := 0 if hi == 0 else int(ItemCatalog.THRESHOLDS[hi - 1])
	return base + lo

static func rate_text(permille: int) -> String:
	return "%6.2f%%" % (float(permille) * 0.01 * 10.0)

# The page's strings for a record: {no, name, score, kills, soul, common_name, common_rate, rare_name, rare_rate}
func fields(rec: Dictionary) -> Dictionary:
	var k := known(rec)
	var out := {"no": "No. %d" % int(rec.o4e), "name": row_text(rec), "score": UNKNOWN, "kills": UNKNOWN, "soul": "", "common_name": "", "common_rate": "", "rare_name": "", "rare_rate": ""}
	if k:
		out.score = str(((int(rec.o18) & 0xffff) << 16) | (int(rec.o1a) & 0xffff))
		out.kills = str(save.monster_kills(int(rec.index)))
	var sid := ref_id(rec, "o24", "o26")
	if sid != 0:
		out.soul = rate_text(int(rec.o2c)) if k and save.count(sid) > 0 else UNKNOWN_RATE
	_drop(out, "common", ref_id(rec, "o1c", "o1e"), int(rec.o46) + BASE_LCK, k)
	_drop(out, "rare", ref_id(rec, "o20", "o22"), int(rec.o48), k)
	return out

func _drop(out: Dictionary, key: String, id: int, rate: int, k: bool) -> void:
	if id == 0:
		out[key + "_name"] = NO_ITEM
		return
	if k and save.seen(id):
		var d := ItemDef.of(id)
		out[key + "_name"] = d.item_name if d != null else "#%d" % id
		out[key + "_rate"] = rate_text(rate)
	else:
		out[key + "_name"] = UNKNOWN
		out[key + "_rate"] = UNKNOWN_RATE

const HEADER := "Monster Compendium"

# Same book look as the Item Compendium: corner vines, framed list box on the right page (equip_R0), ornate description frame (shop2_l0).
func _ready() -> void:
	super()
	layer = 32
	hint_label.text = HEADER
	var art := TextureRect.new()
	art.texture = load("res://assets/ui/menu/equip_R0.png") if ResourceLoader.exists("res://assets/ui/menu/equip_R0.png") else null
	art.scale = Vector2(PAGE_SCALE, PAGE_SCALE)
	art.position = PAGE_R
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(art)
	root.move_child(art, list.get_index())
	for side in 2:
		var v := TextureRect.new()
		var p := ItemCompendium.MENU_PAL + "/frames/000.png"
		if ResourceLoader.exists(p):
			v.texture = load(p)
			v.material = OpdLoader.make_material(ItemCompendium.MENU_PAL)
		v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		v.size = Vector2(178, 178)
		v.position = Vector2(318 if side == 0 else PAGE_L.x + 468 - 178 - 6, 92)
		v.flip_h = side == 1
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(v)
	pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pages.draw.connect(_draw_pages)
	root.add_child(pages)
	back.connect(close)
	set_buttons([["B", "Back"]])
	list.check_on_confirm = false
	list.position = Vector2(791, 214)
	list.size = Vector2(400, 396)
	list.row_h = 33.0
	list.font_size = 30
	list.visible_rows = 11
	var rows := []
	for r in entries:
		rows.append({"text": row_text(r), "value": int(r.index), "hint": HEADER})
	set_rows(rows)

func close() -> void:
	closed.emit()
	queue_free()

func current_record() -> Dictionary:
	if list.rows.is_empty():
		return {}
	return entries[list.index]

func _on_moved(_i: int) -> void:
	hint_label.text = HEADER
	pages.queue_redraw()

func _pic(rec: Dictionary) -> Texture2D:
	var n := ((int(rec.o00) & 0xffff) << 16) | (int(rec.o02) & 0xffff)
	if not _pic_cache.has(n):
		var p := PIC_DIR % n
		_pic_cache[n] = load(p) if ResourceLoader.exists(p) else null
	return _pic_cache[n]

func _draw_pages() -> void:
	var rec := current_record()
	var f: Font = font if font else ThemeDB.fallback_font
	pages.draw_string(f, Vector2(362, 238), HEADER, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, INK)
	if rec.is_empty():
		return
	var fl := fields(rec)
	var x := 372.0
	pages.draw_string(f, Vector2(x, 290), fl.no, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, INK)
	pages.draw_string(f, Vector2(x + 90, 290), fl.name, HORIZONTAL_ALIGNMENT_LEFT, 300, 30, INK)
	if known(rec):
		var t := _pic(rec)
		if t != null:
			pages.draw_texture_rect(t, Rect2(560, 296, 192, 136), false)
	var y := 330.0
	for line in [["Score", fl.score], ["Kills", fl.kills], ["Soul", fl.soul]]:
		if line[0] == "Soul" and line[1] == "":
			continue
		pages.draw_string(f, Vector2(x, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, INK)
		pages.draw_string(f, Vector2(x + 80, y), line[1], HORIZONTAL_ALIGNMENT_LEFT, 110, 24, INK)
		y += 28.0
	pages.draw_string(f, Vector2(x, y), "Items", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, INK)
	y += 28.0
	for key in ["common", "rare"]:
		pages.draw_string(f, Vector2(x + 20, y), fl[key + "_name"], HORIZONTAL_ALIGNMENT_LEFT, 250, 22, INK)
		pages.draw_string(f, Vector2(x + 280, y), fl[key + "_rate"], HORIZONTAL_ALIGNMENT_LEFT, 110, 22, INK)
		y += 26.0
	if known(rec):
		pages.draw_multiline_string(f, Vector2(x, 570), str(rec.get("desc", "")), HORIZONTAL_ALIGNMENT_LEFT, 390, 24, 4, INK)
