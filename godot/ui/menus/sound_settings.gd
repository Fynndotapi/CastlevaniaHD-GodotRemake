# Sound Settings (page 0x15; setup 0x823ef8f0, input 0x823f0158, layout 0x823f1840; docs/menus/sound-settings.md, CONFIRMED unless tagged).
# From Help & Options -> Settings (and the Grimoire's settings row). Rows: Music, SFX, Voices (0..100, save B+0x1c..0x1e), Play All SFX (B+0x1f),
# Music Settings (the per-stage jukebox: NOT BUILT yet, drawn grey and skipped as the exe does without a slot), Defaults, Done.
#   - title "Sound Settings" 16/162 (mlscv 1.5, centred on the left page, y 208); rows arrab 1.5 at x 528 (Defaults / Done x 640), text bottoms
#     270 / 323 / 376 / 429 / 507 / 951 / 1014, tracking -50 / -100 per row, red copy at (-1, -1), pen at the row - (20, 12)
#   - values: volumes right-aligned at x 1120 on the row; Play All SFX "Off" / "On" centred at (912, 468)
#   - bars (x 786, y = row - 12, length 242, orange 0xff6900ff, fill = v / 100; track / head sprites INFERRED as the save gauge's ui_guid00 8 / 12)
#   - markers: left / right pairs at (753, y - 29) / (1031, y - 29) for the three volumes and Play All SFX (y 468); a change pulses that side
#   - legend OK / Back at (1354, 1016) / (1594, 1016); hints 12/78..82, 12/181, 12/180
# Input: up / down wrap (Music Settings skipped while unusable), SE kind 1. Volumes: left / right with repeat, +-1, past either end only on a fresh
# press, applied at once, SE kind 2. Play All SFX: left / right flip, SE kind 2. A Defaults: volumes 100, Play All SFX off, SE kind 4. A Done or B:
# the save message when anything changed (outside a stage), then the page leaves (A kind 4, B kind 0 + 6).
class_name SoundSettings extends MenuFrame
signal closed(changed: bool)
const K := 2.0 / 3.0
const ARRAB := "res://assets/ui/fonts/arrab.fnt"
const GUID := "res://assets/ui/opd_menu/ui_guid00"
const ROW_Y := [270.0, 323.0, 376.0, 429.0, 507.0, 951.0, 1014.0]
const ROW_X := 528.0
const PX := 32                                   # arrab x 1.5 x 2/3
const VALUE_X := 1120.0
const TOGGLE_AT := Vector2(912.0, 468.0)
const BAR_X := 786.0
const BAR_LEN := 242.0
const BAR_COLOR := Color8(255, 105, 0)
const MARK_L := 753.0
const MARK_R := 1031.0
const MARK_DY := 29.0
const DEFAULT_VOLUME := 100                     # 0x821d4774
const INK := Color(0.1, 0.07, 0.05)
const ROWS := [
	{"id": "music", "text": "Music", "hint": "Adjust the music volume.", "track": -50},
	{"id": "sfx", "text": "SFX", "hint": "Adjust the volume of sound effects.", "track": -50},
	{"id": "voices", "text": "Voices", "hint": "Adjust the volume of voices.", "track": -100},
	{"id": "play_all", "text": "Play All SFX", "hint": "Set whether all SFX and voices play while in full-screen view.", "track": -100},
	{"id": "jukebox", "text": "Music Settings", "hint": "Customize stage and boss music.", "track": -50, "enabled": false, "dcolor": Color8(96, 96, 96)},
	{"id": "defaults", "text": "Defaults", "hint": "Restore the default settings.", "track": -100, "no_check": true},
	{"id": "done", "text": "Done", "hint": "Accept these settings and exit.", "track": -100},
]
var save: SaveData
var in_stage := false
var arrab: Font = null
var deco := Control.new()
var gauges := Control.new()
var markers: Array = []                          # [left, right] per row 0..3
var _before := PackedByteArray()
var _gtex := {}

static func create(p_save: SaveData, p_in_stage := false) -> SoundSettings:
	var s := SoundSettings.new()
	s.save = p_save
	s.in_stage = p_in_stage
	return s

func _ready() -> void:
	super()
	if save == null:
		save = SaveData.current()
	_before = _snap()
	if ResourceLoader.exists(ARRAB):
		arrab = load(ARRAB)
	set_buttons([["A", "OK", Vector2(1354.0 * K - 24.0, 1016.0 * K - 10.0)], ["B", "Back", Vector2(1594.0 * K - 24.0, 1016.0 * K - 10.0)]])
	legend_size = 25
	for c in [deco, gauges]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
	deco.draw.connect(_draw_deco)
	gauges.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if FileAccess.file_exists(GUID + "/object.json"):
		gauges.material = OpdLoader.make_material(GUID)
	gauges.draw.connect(_draw_gauges)
	if arrab != null:
		list.font = arrab
	list.font_size = PX
	list.row_h = (ROW_Y[1] - ROW_Y[0]) * K
	list.visible_rows = ROWS.size()
	list.position = Vector2(ROW_X * K - list.text_x, ROW_Y[0] * K - 0.35 * PX - list.row_h * 0.5)
	list.pen_x = (ROW_X - 20.0) * K - list.position.x
	list.pen_dy = 0.35 * PX - 12.0 * K
	list.red_offset = Vector2(-K, -K)
	var rows: Array = []
	for i in ROWS.size():
		var r: Dictionary = ROWS[i].duplicate()
		r["track"] = float(r.track) * 0.001 * 24.0 * K
		if i > 0:
			r["gap"] = (ROW_Y[i] - ROW_Y[i - 1]) * K - list.row_h
		if i >= 5:
			r["dx"] = (640.0 - ROW_X) * K
		rows.append(r)
	set_rows(rows)
	list.index = 0
	list._place_pen()
	_on_moved(0)
	for i in 4:
		var y: float = (ROW_Y[i] if i < 3 else TOGGLE_AT.y) - MARK_DY
		markers.append(MenuMarker.pair(Vector2(MARK_L, y) * K, Vector2(MARK_R, y) * K, root, true))
	list.confirmed.connect(_on_confirm)
	back.connect(func(): _leave())

func _snap() -> PackedByteArray:
	return save.block.slice(SaveData.O_VOLUMES, SaveData.O_VOLUMES + 4)

func volume(i: int) -> int:
	return clampi(int(save.block[SaveData.O_VOLUMES + i]), 0, 100)

func play_all() -> bool:
	return int(save.block[SaveData.O_VOLUMES + 3]) != 0

func set_volume(i: int, v: int) -> void:   # 0x823df8a0: the byte and the bus at once
	save.block[SaveData.O_VOLUMES + i] = clampi(v, 0, 100)
	if i == SoundVolume.Group.MUSIC and is_inside_tree():
		SoundVolume.apply(get_tree())
	_redraw()

func _redraw() -> void:
	deco.queue_redraw()
	gauges.queue_redraw()

## left / right on the cursor row; `fresh` = a new press (not a held repeat)
func step(dir: int, fresh := true) -> void:
	var i := list.index
	if i <= 2:
		var v := volume(i) + dir
		if v > 100:
			v = 0 if fresh else 100
		elif v < 0:
			v = 100 if fresh else 0
		if v == volume(i):
			return
		set_volume(i, v)
		markers[i][0 if dir < 0 else 1].pulse_t = MenuMarker.PULSE_TIME
		MenuList.sfx(2)
	elif i == 3:
		save.block[SaveData.O_VOLUMES + 3] = 0 if play_all() else 1
		markers[3][0 if dir < 0 else 1].pulse_t = MenuMarker.PULSE_TIME
		_redraw()
		MenuList.sfx(2)

func defaults() -> void:   # 0x823f28c8
	for i in 3:
		set_volume(i, DEFAULT_VOLUME)
	save.block[SaveData.O_VOLUMES + 3] = 0
	_redraw()

func changed() -> bool:
	return _snap() != _before

func _on_confirm(i: int) -> void:
	match ROWS[i].id:
		"defaults": defaults()
		"done": _leave()

var _leaving := false
func _leave() -> void:   # 0x823f2b78 commit, then the save message when changed (0x823f2c08), then the page goes
	if _leaving:
		return
	_leaving = true
	list.set_active(false)
	var c := changed()
	if c and not in_stage:
		await SaveMessage.save(self)
	closed.emit(c)
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if _leaving or not list.active:
		return
	var a := MenuInput.action_of(e)
	if a == "menu_left" or a == "menu_right":
		get_viewport().set_input_as_handled()
		step(-1 if a == "menu_left" else 1, not MenuInput.is_repeat(e))

func _cached(p: String) -> Texture2D:
	if not _gtex.has(p):
		_gtex[p] = load(p) if ResourceLoader.exists(p) else null
	return _gtex[p]

func _draw_deco() -> void:
	if font != null:
		MenuList.draw_text(deco, font, Vector2(816.0, 208.0) * K, "Sound Settings", 38, INK, Vector2.ONE, -100 * 0.001 * 36.0 * K, true)
	if arrab == null:
		return
	for i in 3:
		var t := str(volume(i))
		var w := MenuList.text_width(arrab, t, PX, 1.0, -0.8)
		MenuList.draw_text(deco, arrab, Vector2(VALUE_X * K - w, ROW_Y[i] * K), t, PX, INK, Vector2.ONE, -0.8)
	MenuList.draw_text(deco, arrab, TOGGLE_AT * K, "On" if play_all() else "Off", PX, INK, Vector2.ONE, -0.8, true)
	for i in 3:   # the orange fill (no palette: drawn on the plain layer)
		var f := volume(i) / 100.0
		if f > 0.0:
			var at := Vector2(BAR_X, ROW_Y[i] - 12.0)
			deco.draw_rect(Rect2((at + Vector2(2, -10)) * K, Vector2(BAR_LEN * f - 2.0, 9.0) * K), BAR_COLOR)

func _draw_gauges() -> void:   # track (frame 8 turned -90 deg, scaled to the bar length) and head (frame 12) per bar, INFERRED as the save gauge
	var track := _cached(GUID + "/frames/008.png")
	var head := _cached(GUID + "/frames/012.png")
	for i in 3:
		var at := Vector2(BAR_X, ROW_Y[i] - 12.0)
		if track != null:
			gauges.draw_set_transform(at * K, -PI * 0.5, Vector2(1.2142857 * K, BAR_LEN / track.get_height() * K))
			gauges.draw_texture(track, Vector2.ZERO)
		if head != null:
			gauges.draw_set_transform((at + Vector2(BAR_LEN * volume(i) / 100.0, -8.0)) * K, 0.0, Vector2.ONE * K)
			gauges.draw_texture(head, Vector2.ZERO)
	gauges.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
