# The team cards of Select a Team (page 0x9; docs/menus/team-search-select.md "Result cards", CONFIRMED unless tagged). Up to 6 cards at (96, 192 + 144 i) 1080p (x 2/3 here), a ring of 7
# slots in the exe; the cursor card shifts 40 px right, the pointer (ui_obj00 anim 0) stands at (472, 261 + 144 (cursor - top)). One card (`mem_card` sheet): strip (0, 144)-(336, 288)
# for a record, (0, 0)-(336, 144) for an empty crest; host name from (x + 12, y + 8); digit cells (n mod 5 x 64, n < 5 ? 656 : 720), 64 x 64, filled at (x + 128, y + 56) and max at
# (x + 256, y + 56); info bubble (0, 576)-(208, 640) at (x + 230, y + 84) with the text centred at (x + 330, y + 128) scale 1.5, stepping every 1.0 s: nothing, difficulty, chapter
# (Survival: nothing, difficulty). Slide (0x8240dfb8, MN-team-search-select-10, CONFIRMED): one pass per frame over 7 offsets with a gate g (in: starts 0, row moves when g > -256, offset x 0.9; out: starts -512, row
# moves when g < -256, (offset + 512) x 0.9 - 512); a row that moves sets g to its offset as it was before the step, so row k + 1 starts the frame after row k crossed -256; no latch, no snap.
# Selection shift s -> 40 - (40 - s) x 0.75 per frame on the cursor card (snaps at 39), other cards s x 0.75 (snaps to 0 below 1).
# NOT BUILT (Q8): country flag (our server has no country), signal bars (no round-trip time in the server rows). INFERRED: the host name is drawn in the text font (mlscv, the exe's
# `gamertag0` bitmap font has no glyphs for our nicknames' full range), the bubble text in arrab.
# Record = {name, players, max, hard, chapter}; the owner moves the cursor (`move`) and reads `cursor`.
class_name ResultCards extends Control
const K := 2.0 / 3.0
const SHEET := LobbyCards.SHEET
const X0 := 96.0
const Y0 := 192.0
const PITCH := 144.0
const SIZE := Vector2(336, 144)
const VISIBLE := 6
const RING := 7                 # offsets walked per frame (the seventh = the hidden ring slot)
const START_OFF := -512.0
const NEXT_AT := -256.0
const BUBBLE_STEP := 1.0
const SHIFT_MAX := 40.0
const INK := Color(0.1, 0.07, 0.05)
var records: Array = []
var survival := false
var cursor := 0
var top := 0
var selected := true          # mode 0: the cursor card shifts (modes 1 / 3: it is picked and stays)
var slide_out := false
var picked := -1              # modes 1 / 3: the card drawn a second time at (1376, 496)
var offsets: Array = []
var shifts: Array = []
var _t := 0.0
var _tex: Texture2D = null

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in RING:
		offsets.append(START_OFF)
	for i in VISIBLE:
		shifts.append(0.0)

func _ready() -> void:
	if ResourceLoader.exists(SHEET):
		_tex = load(SHEET)

func set_records(r: Array) -> void:
	records = r
	cursor = 0
	top = 0
	queue_redraw()

# cursor up / down without wrap, the list scrolls when the cursor would pass row top + 2 (up) / top + 3 (down) of the six shown (0x8240ea68 / 0x8240ec28); true when it moved
func move(d: int) -> bool:
	var n := records.size()
	if d > 0:
		if cursor + 1 >= n:
			return false
		cursor += 1
		if cursor - top > 3 and top + VISIBLE < n:
			top += 1
	else:
		if cursor <= 0:
			return false
		cursor -= 1
		if cursor - top < 2 and top > 0:
			top -= 1
	queue_redraw()
	return true

func start_slide_out() -> void:
	slide_out = true

func slide_done() -> bool:
	for i in mini(records.size(), VISIBLE):
		if (offsets[i] > -511.5 if slide_out else offsets[i] < -0.5):
			return false
	return true

# one frame of the slide and the selection shift (dt x 60 frames, exe per-frame factors)
func step(dt: float) -> void:
	var f := dt * 60.0
	_slide(f)
	for i in VISIBLE:
		_shift_card(i, f)
	_t += dt
	queue_redraw()

func _slide(f: float) -> void:
	var g := START_OFF if slide_out else 0.0
	var k := pow(0.9, f)
	for i in RING:
		var o := float(offsets[i])
		if slide_out:
			if g < NEXT_AT:
				offsets[i] = (o + 512.0) * k - 512.0
				g = o
		elif g > NEXT_AT:
			offsets[i] = o * k
			g = o

func _shift_card(i: int, f: float) -> void:
	var want := SHIFT_MAX if (selected and top + i == cursor) else 0.0
	var s := float(shifts[i])
	s += (want - s) * (1.0 - pow(0.75, f))
	if want == 0.0 and s < 1.0:
		s = 0.0
	elif want > 0.0 and s > 39.0:
		s = SHIFT_MAX
	shifts[i] = s

func _process(dt: float) -> void:
	step(dt)

# the bubble state of a card now: 0 nothing, 1 difficulty, 2 chapter (Co-op)
func bubble_state() -> int:
	return int(floor(_t / BUBBLE_STEP)) % (2 if survival else 3)

func _draw() -> void:
	for i in VISIBLE:
		var at := Vector2(X0 + float(offsets[i]) + float(shifts[i]), Y0 + PITCH * i)
		draw_card(self, _tex, at, records[top + i] if top + i < records.size() else {}, bubble_state(), survival)
	if picked >= 0 and picked < records.size():
		draw_card(self, _tex, Vector2(1376, 496), records[picked], bubble_state(), survival)

static func field(rec: Dictionary, key: String, fallback: Variant) -> Variant:   # a record value or its default
	return rec[key] if rec.has(key) else fallback

# one card at 1080p position `at` (drawn at x 2/3); `rec` empty = the crest strip
static func draw_card(c: CanvasItem, sheet: Texture2D, at: Vector2, rec: Dictionary, state: int, surv: bool) -> void:
	var p := at * K
	if sheet != null:
		c.draw_texture_rect_region(sheet, Rect2(p, SIZE * K), Rect2(0, 144 if not rec.is_empty() else 0, 336, 144))
	if rec.is_empty():
		return
	MenuList.draw_text(c, MenuWidgetTable.font_of(0), p + Vector2(12, 38) * K, str(field(rec, "name", "?")).substr(0, 16), 38, INK, Vector2(0.8, 0.8), -1.0)
	var bubble := state > 0 and not (surv and state > 1)
	if sheet != null:
		for k in 2:
			var n := clampi(int(field(rec, "players", 1) if k == 0 else field(rec, "max", 6)), 0, 9)
			c.draw_texture_rect_region(sheet, Rect2(p + Vector2(128 + 128 * k, 56) * K, Vector2(64, 64) * K), Rect2((n % 5) * 64, 656 if n < 5 else 720, 64, 64))
		if bubble:
			c.draw_texture_rect_region(sheet, Rect2(p + Vector2(230, 84) * K, Vector2(208, 64) * K), Rect2(0, 576, 208, 64))
	if bubble:
		var txt := GameText.difficulty(bool(field(rec, "hard", false))) if state == 1 else "%s %d" % [GameText.get_text(12, 179, "Chapter"), int(field(rec, "chapter", 1))]
		MenuList.draw_text(c, MenuWidgetTable.font_of(1), p + Vector2(330, 128) * K, txt, 32, INK, Vector2(1.5, 1.5) * K, 0.0, true)
