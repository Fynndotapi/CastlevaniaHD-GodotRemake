# Layout of the online pages from the exe widget tables (assets/json/menus/<page>.json via MenuWidgetTable; docs/menus/online-play.md,
# custom-match-create-team.md "Exe data"): Online Play 0x2, Match Setup 0x3, Create a Team 0x7, Custom Match 0x6. The pages share one shape: head widgets
# (title, mode line, page name, centred at x 816), label rows at a fixed pitch (black text + a red copy at (-1, -1) on the cursor row only), value widgets
# (arrab, centred at x 1520) and left / right marker pairs on the value rows. `key` is the page: "online", "match", "create", "custom".
# A row = {text, id, slot, kind, hint}: `slot` = the exe's row slot, so a row of ours (Team Type, Port, Nickname) takes the slot of a row our build hides.
class_name OnlineLayout extends RefCounted
const K := MenuWidgetTable.K
const COPY := Vector2(-1.0, -1.0) * K   # the red copy widgets sit 1 px up-left of the black ones (1080p)
const VALUE_X := 1520.0
# per page: table, head widgets (fixed text), mode line widget (-1 = none), black label widgets by slot, value widgets by slot (-1 = none), pen offset (1080p),
# legend A / B cell centres (720p; the "OK" / "Back" widget - (54, 37), glyph 32 px), arrow rows (1080p y of the marker tops by slot, arrow half widths by slot)
const SPECS := {
	"online": {"table": "online_play", "head": [1, 2], "mode": -1, "black": [3, 4, 5], "value": [], "pen": Vector2(17, 22),
		"legend": [Vector2(878.67, 646.67), Vector2(1038.67, 646.67)]},
	"match": {"table": "match_setup", "head": [1, 3], "mode": 2, "black": [4, 5, 6], "value": [], "pen": Vector2(20, 19),
		"legend": [Vector2(878.67, 646.67), Vector2(1038.67, 646.67)]},
	"create": {"table": "create_team", "head": [1, 4], "mode": 2, "black": [5, 8, 11, 14, 17, 20], "value": [7, 10, 13, 16, 19, -1], "pen": Vector2(20, 19),
		"legend": [Vector2(412.0, 646.67), Vector2(572.0, 646.67)], "arrow_y": [258, 382, 506, 630, 754], "arrow_w": [90, 90, 184, 184, 184]},
	"custom": {"table": "custom_match", "head": [1, 3], "mode": 2, "black": [4, 9, 12, 5], "value": [8, 11, 14, -1], "pen": Vector2(20, 19),
		"legend": [Vector2(878.67, 646.67), Vector2(1038.67, 646.67)], "arrow_y": [382, 506, 630], "arrow_w": [184, 184, 184]},
}
const ROW_PITCH := {"online": 71.0, "match": 71.0, "create": 122.0, "custom": 122.0}   # 1080p, the table's row spacing

static func has(key: String) -> bool:
	return SPECS.has(key)

static func table(key: String) -> MenuWidgetTable:
	return MenuWidgetTable.load_page(SPECS[key].table)

# 1080p y of the label baseline of slot `slot`; a slot past the table's (Match Setup's Nickname row) continues at the page's pitch
static func slot_y(key: String, slot: int) -> float:
	var black: Array = SPECS[key].black
	var t := table(key)
	if slot < black.size():
		return float(t.at(int(black[slot])).y)
	return float(t.at(int(black[black.size() - 1])).y) + ROW_PITCH[key] * (slot - black.size() + 1)

# the label widget a slot draws with (the last one's style for a slot of ours)
static func label_widget(key: String, slot: int) -> int:
	var black: Array = SPECS[key].black
	return int(black[mini(slot, black.size() - 1)])

# Row heights and gaps so MenuList's pen lands on the exe's pen position (black label x / y - pen offset): the list sits at the first row, `gap` carries the
# distance a hidden slot leaves (Survival's Chapter, the Create Team row's extra 61 px).
static func place_list(list: MenuList, key: String, rows: Array) -> void:
	var pitch := float(ROW_PITCH[key])
	var pen: Vector2 = SPECS[key].pen
	var t := table(key)
	list.row_h = pitch * K
	list.text_dy = 0.0
	list.pen_dy = 0.0
	list.pen_x = 0.0
	list.draw_enabled = false
	var y0 := slot_y(key, int(rows[0].slot)) if not rows.is_empty() else 0.0
	var x0 := float(t.at(label_widget(key, 0)).x)
	list.position = Vector2((x0 - pen.x) * K, (y0 - pen.y) * K - list.row_h * 0.5)
	list.size = Vector2(420, 520)
	list.visible_rows = maxi(rows.size(), 1)
	var prev := y0 - pitch
	for r in rows:
		var y := slot_y(key, int(r.slot))
		r["gap"] = (y - prev - pitch) * K if y - prev > pitch + 0.5 else 0.0
		prev = y
	list.set_rows(rows)

# page head: title, mode line, page name (black); `mode_text` is the mode line ("Co-op Mode" / "Survival Mode")
static func draw_head(c: CanvasItem, key: String, mode_text: String) -> void:
	var t := table(key)
	var spec: Dictionary = SPECS[key]
	for w in spec.head:
		t.draw(c, int(w), t.text(int(w)), MenuWidgetTable.INK)
	if int(spec.mode) >= 0:
		t.draw(c, int(spec.mode), mode_text, MenuWidgetTable.INK)

# label rows (black; the cursor row also red) and the value widgets (black); `vals` = the value text by row index ("" = none)
static func draw_rows(c: CanvasItem, key: String, rows: Array, cursor: int, vals: Array, cursor_on := true) -> void:
	var t := table(key)
	var spec: Dictionary = SPECS[key]
	for i in rows.size():
		var slot := int(rows[i].slot)
		var w := label_widget(key, slot)
		var y := slot_y(key, slot) * K
		t.draw(c, w, str(rows[i].text), MenuWidgetTable.INK, NAN, y, COPY if (i == cursor and cursor_on) else Vector2.ZERO)
		var vw: int = int(spec.value[slot]) if slot < spec.value.size() else -1
		if vw >= 0 and i < vals.size() and str(vals[i]) != "":
			t.draw(c, vw, str(vals[i]), MenuWidgetTable.INK)

# the legend glyph cells as MenuFrame.set_buttons wants them
static func legend(key: String) -> Array:
	var l: Array = SPECS[key].legend
	return [["A", "OK", l[0]], ["B", "Back", l[1]]]

# ---- arrow markers (MenuMarker left / right pairs; docs "Pictures, arrows, glyphs")
# one pair per arrow row: id -> [left, right]; x = 1520 -/+ w (right marker 32 px wide), bobbing only on the cursor row
static func make_markers(parent: Node, key: String, rows: Array) -> Dictionary:
	var out := {}
	var spec: Dictionary = SPECS[key]
	if not spec.has("arrow_y"):
		return out
	for r in rows:
		if str(r.get("kind", "")) != "arrow":
			continue
		var slot := int(r.slot)
		var ay: Array = spec.arrow_y
		if slot >= ay.size():
			continue
		var w := float(r.get("arrow_w", spec.arrow_w[slot]))
		var y := float(ay[slot]) * K
		out[r.id] = [MenuMarker.make(MenuMarker.LEFT, Vector2((VALUE_X - w) * K, y), parent, false),
			MenuMarker.make(MenuMarker.RIGHT, Vector2((VALUE_X + w - 32.0) * K, y), parent, false)]
	return out

# the row under the cursor bobs, the others stand still (static anim 9 / 11, bobbing 10 / 12)
static func animate_markers(markers: Dictionary, cursor_id: String) -> void:
	for id in markers:
		for m in markers[id]:
			var on: bool = str(id) == cursor_id
			if m.animated == on:
				continue
			m.animated = on
			if m.sprite != null and m.sprite.sprite_frames != null:
				m.sprite.play("a%03d" % MenuMarker.anim_id(m.kind, on))

static func pulse(markers: Dictionary, id: String, dir: int) -> void:   # dir -1 = left marker, +1 = right
	if markers.has(id):
		markers[id][0 if dir < 0 else 1].pulse()
