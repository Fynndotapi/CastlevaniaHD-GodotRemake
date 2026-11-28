# The six player cards of the multiplayer lobby (exe card manager [0x8291d950], ctor 0x823fffe0, draw 0x824008a8; MENU_REFERENCE.md "Player cards").
# Card i at x 64, y 128 + 96 i (720p = the exe's 1080p x 2/3). From `mem_card.png` (336 x 832): empty = lion crest strip (0, 0, 336 x 144),
# member = strip (0, 288, 336 x 144) holding portrait frame, signal box and the red X (= not ready). Ready = the green circle badge (208, 576,
# 80 x 48) drawn over the X at card + (244, 87) x 2/3. Signal bars = 5 - min(ping / 60 ms, 5), each a 16 px slice of mem_card x 256 + 16 i,
# y 624..656 at card + (210 + 6 i, 94) x 2/3. Character icon (exe: the ui_card00 anim with the member's palette) = the g_face portrait here
# (INFERRED, the anim is not built). A requested chapter shows the speech bubble (0, 576, 208 x 64) at card + (8, 80) x 2/3 alternating
# "Chapter N" / "Normal" | "Hard" every 1 s. Country flag, speaker icon and the gamertag bitmap font are not drawn (no PSN / voice).
# Slide in from x - 512 (x 2/3): each frame the offset is x 0.7, card i + 1 starts when card i is past -256 (x 2/3). Selected card (Remove a
# Member) shifts 40 px right. Roster entry layout: NetSession.R_*.
class_name LobbyCards extends Control
const SHEET := "res://assets/ui/menu/mem_card.png"
const FACE := "res://assets/ui/menu/g_face%02d.png"
const X0 := 64.0
const Y0 := 128.0
const PITCH := 96.0
const SIZE := Vector2(224, 96)
const START_OFF := -341.0   # -512 x 2/3
const NEXT_AT := -171.0     # -256 x 2/3
const INK := Color(0.1, 0.07, 0.05)
var roster: Array = []
var local_slot := -1
var selected := -1           # Remove a Member: the card under the pointer
var offsets := [START_OFF, START_OFF, START_OFF, START_OFF, START_OFF, START_OFF]
var _started := [true, false, false, false, false, false]
var _shift := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var font: Font = null
var _t := 0.0
var _tex := {}               # textures stay referenced: a texture loaded inside _draw() is freed after it and the canvas item draws white

func _tex_of(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://assets/ui/fonts/mlscv.fnt"):
		font = load("res://assets/ui/fonts/mlscv.fnt")

func set_roster(r: Array, slot: int) -> void:
	roster = r
	local_slot = slot
	queue_redraw()

func slide_done() -> bool:
	return offsets.all(func(o): return o >= 0.0)

func finish_slide() -> void:   # tests / screenshots: no animation
	for i in 6:
		offsets[i] = 0.0
		_started[i] = true
	queue_redraw()

func _process(dt: float) -> void:
	_t += dt
	var k := pow(0.7, dt * 60.0)
	for i in 6:
		if _started[i] and offsets[i] < 0.0:
			offsets[i] *= k
			if offsets[i] > -0.5:
				offsets[i] = 0.0
		if i < 5 and _started[i] and offsets[i] > NEXT_AT:
			_started[i + 1] = true
		var want := 40.0 if i == selected else 0.0
		_shift[i] += (want - _shift[i]) * (1.0 - pow(0.75, dt * 60.0))
	queue_redraw()

func _draw() -> void:
	var sheet := _tex_of(SHEET)
	var f: Font = font if font else ThemeDB.fallback_font
	for i in 6:
		var at := Vector2(X0 + offsets[i] + _shift[i], Y0 + PITCH * i)
		var member := i < roster.size()
		if sheet != null:
			draw_texture_rect_region(sheet, Rect2(at, SIZE), Rect2(0, 288 if member else 0, 336, 144))
		if not member:
			continue
		var r: Array = roster[i]
		draw_string(f, at + Vector2(8, 18), str(r[NetSession.R_NAME]), HORIZONTAL_ALIGNMENT_LEFT, 150, 20, INK)   # gamertag position (12, 8) x 2/3
		var info := SoloLobby.char_info(int(r[NetSession.R_CHAR]))
		draw_string(f, at + Vector2(139 - 70, 57), str(info.get("short", "")), HORIZONTAL_ALIGNMENT_CENTER, 140, 22, INK)   # centred at card + (209, 76) x 2/3
		var fp := FACE % (int(r[NetSession.R_CHAR]) - 1)
		if _tex_of(fp) != null:
			var c := at + Vector2(35, 53)   # a textured disc inside the portrait frame (the g_face art has a square background)
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for k in 28:
				var a := TAU * k / 28.0
				pts.append(c + Vector2(cos(a), sin(a)) * 25.0)
				uvs.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.44)
			draw_colored_polygon(pts, Color.WHITE, uvs, _tex_of(fp))
		if sheet != null:
			if bool(r[NetSession.R_READY]):
				draw_texture_rect_region(sheet, Rect2(at + Vector2(163, 58), Vector2(53, 32)), Rect2(208, 576, 80, 48))
			var bars := NetSession.ping_bars(int(r[NetSession.R_PING]))
			for b in bars:
				draw_texture_rect_region(sheet, Rect2(at + Vector2(140 + 4 * b, 63), Vector2(11, 21)), Rect2(256 + 16 * b, 624, 16, 32))
			if int(r[NetSession.R_REQ_CH]) > 0:   # the client's requested chapter
				draw_texture_rect_region(sheet, Rect2(at + Vector2(5, 53), Vector2(139, 43)), Rect2(0, 576, 208, 64))
				var txt := "Chapter %d" % int(r[NetSession.R_REQ_CH]) if int(_t) % 2 == 0 else GameText.difficulty(bool(r[NetSession.R_REQ_HARD]))
				draw_string(f, at + Vector2(72 - 60, 90), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 20, INK)
		if i == local_slot:
			draw_string(f, at + Vector2(-4, 12), "V", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.9, 0.8))   # own card marker (solo card 1 has it too)
		if i == selected:   # pointer (exe: ui_obj00 anim 102 at (472, 261 + 144 i) x 2/3)
			var p := Vector2(at.x + SIZE.x + 6, at.y + 45)
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -9), p + Vector2(-14, 0), p + Vector2(0, 9)]), Color(0.9, 0.7, 0.1))
