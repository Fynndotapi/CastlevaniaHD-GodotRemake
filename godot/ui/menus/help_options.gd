# Help & Options (page 0x34, ctor 0x82426c78; docs/menus/help-options.md, CONFIRMED unless tagged) and its Settings list (page 0x38, ctor
# 0x82428b20, settings-list.md, roadmap M3/17). From the main menu row 3 and the pause menu row 1 (in a stage: `in_stage`).
# Page 0x34 (layout 0x82427790, widget table 0x821cc364.. / 0x828fc598.., 1080p x 2/3 here):
#   - page pictures play_L0 / play_R0 (book +0x1c4 / +0x1c8) at (464, 144) / (1168, 144) (0x82427590)
#   - title "Help & Options" (16/273) on the left page scroll: scale 1.5, centred, tracking -100 (-2.4 px), text bottom y 575; the table x is 0
#     with the widget's +0x7c = 1, the routine that places it is unread: x 816 = the centre of play_L0 (MEASURED on menus_help_01.jpg)
#   - rows (black widgets 2..6, red cursor copies 7..11 at (-1, -1)): x 1300, text bottoms 470 + 64 k, scale 1.2 x 1.4, no tracking
#   - pen nib at the row widget - (20, 20) (0x824279e0); hints 16/537, 16/193, 16/538, 16/573, 16/574 in the frame hint
#   - legend: A / B cells (ranktex_0 (0, 32)-(48, 80) / (48, 32)-(96, 80)) at (1300, 803) / (1540, 803), "OK" / "Back" scale 1.0 at (1354, 840) / (1594, 840)
# Input (0x82427100): up / down with hold repeat, wrap 0 <-> 4, SE kind 1; A: SE kind 4, page turn, SE kind 6 (MenuList pen check); targets
# 0x35 How to Play, 0x37 (row 1 spawns the in-game controls overlay 0x825a8570 instead), 0x38 Settings, 0x19 / 0x1d the compendiums; B: SE kind 0
# + 6, back to the main menu (0x27) or, in a stage, page 1 = the book closes. Trial only (S+0x4b50, DECISIONS: no trial): compendium rows grey,
# refused with "Not available in the trial." (type 3).
# How to Play = `HowToPlay` / `HowToPlayTopic`; Controls = `ControlsOverlay`. Page 0x38 (layout 0x82429270, input 0x82428e28) = this class in
# SETTINGS mode: the 0x34 layout with title "Settings" 16/236 at y 570, pictures play1_L0 / play1_R0, rows Controller / Sound / Window / Screen /
# Camera Settings (hints 12/45, 12/42, 16/329, 16/354, 16/333), A = SE 4 + turn to 0x17 / 0x15 / 0x16 / 0x39 / 0x3a, B = SE 0 + 6 back to 0x34.
# Ours: Window / Screen Settings are greyed until their pages exist (M3/08).
class_name HelpOptions extends MenuFrame
signal closed
enum Mode { TOP, SETTINGS }
const TOP_ROWS := [
	{"id": "how_to_play", "text": "How to Play", "hint": "View instructions on how to play."},
	{"id": "controls", "text": "Controls", "hint": "View the game's controls.", "no_check": true},   # SE kind 4 + the overlay, no page turn
	{"id": "settings", "text": "Settings", "hint": "Change various game options."},
	{"id": "monsters", "text": "Monster Compendium", "hint": "View a list of monsters you have encountered in the game."},
	{"id": "items", "text": "Item Compendium", "hint": "View a list of items you have obtained."},
]
const SETTINGS_ROWS := [   # texts / hints as the Grimoire's settings rows (grimoire.gd TOP_PAGES)
	{"id": "controller", "text": "Controller Settings", "hint": "Change your button settings."},
	{"id": "sound", "text": "Sound Settings", "hint": "Change sound settings."},
	{"id": "window", "text": "Window Settings", "hint": "Change window color and transparency."},
	{"id": "screen", "text": "Screen Settings", "hint": "Change screen settings."},
	{"id": "camera", "text": "Camera Settings", "hint": "Customize zoom and transition time."},
]
const K := 2.0 / 3.0
const ROW_X := 1300.0 * K                 # 866.67
const ROW_BOTTOM0 := 470.0 * K            # 313.33
const ROW_PITCH := 64.0 * K               # 42.67
const ROW_SCALE := Vector2(1.2, 1.4) * K  # x mlscv 38 px
const PEN_X := (1300.0 - 20.0) * K        # 853.33 (nib)
const TITLE_TEXT := ["Help & Options", "Settings"]                       # 16/273 (page 0x34), 16/236 (page 0x38)
const TITLE_AT := [Vector2(816.0, 575.0) * K, Vector2(816.0, 570.0) * K]    # table y 575 / 570, x MEASURED (see above)
const PICTURES := [["play_L0", "play_R0"], ["play1_L0", "play1_R0"]]        # book +0x1c4 / +0x1c8 (0x34), +0x2b0 / +0x2b4 (0x38)
const TITLE_SCALE := 1.5 * K
const TITLE_TRACK := -100 * 0.001 * 36.0 * K   # -2.4 px
const BASE_TO_CENTER := 13.3              # MenuList: text baseline = row centre + 0.35 x 38 px
var mode := Mode.TOP
var save: SaveData
var in_stage := false
var sub: MenuFrame = null   # open page on top (compendium / Controller Settings)
var title := Control.new()

static func create(p_save: SaveData, p_in_stage := false, p_mode := Mode.TOP) -> HelpOptions:
	var h := HelpOptions.new()
	h.mode = p_mode
	h.save = p_save
	h.in_stage = p_in_stage
	return h

func _ready() -> void:
	super()
	MenuMusic.select_group(2)   # BGM_004 (Help & Options outside a stage, INFERRED)
	if save == null:
		save = SaveData.current()
	set_page_pictures(PICTURES[mode][0], PICTURES[mode][1])
	set_buttons([["A", "OK", Vector2(1354.0 * K - 24.0, 840.0 * K - 10.0)], ["B", "Back", Vector2(1594.0 * K - 24.0, 840.0 * K - 10.0)]])
	legend_size = 25   # scale 1.0: 38 x 2/3
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.draw.connect(_draw_title)
	root.add_child(title)
	list.row_h = ROW_PITCH
	list.position = Vector2(ROW_X - list.text_x, ROW_BOTTOM0 - BASE_TO_CENTER - ROW_PITCH * 0.5)
	list.pen_x = PEN_X - list.position.x
	list.text_scale = ROW_SCALE
	list.red_offset = Vector2(-K, -K)
	list.visible_rows = 5
	_enter(mode)
	list.confirmed.connect(_on_confirm)
	back.connect(_on_back)

func _draw_title() -> void:
	if font == null:
		return
	MenuList.draw_text(title, font, TITLE_AT[mode], TITLE_TEXT[mode], 38, Color(0.1, 0.07, 0.05), Vector2.ONE * TITLE_SCALE, TITLE_TRACK, true)

func _enter(m: Mode, row := 0) -> void:
	mode = m
	set_rows((TOP_ROWS if m == Mode.TOP else SETTINGS_ROWS).duplicate(true))
	list.index = row
	list._place_pen()
	_on_moved(row)
	title.queue_redraw()

func _on_back() -> void:
	closed.emit()   # page 0x34: to the main menu / the book closes; page 0x38: back to 0x34 (its frame turns back on row 2)

func _on_confirm(i: int) -> void:
	var id: String = list.rows[i].id
	match id:
		"how_to_play": _open_how_to_play(false)
		"controls": _open_controls()
		"settings": _open(HelpOptions.create(save, in_stage, Mode.SETTINGS))   # page 0x38 (0x82428b20): its own page
		"monsters": _open(MonsterCompendium.create(save))
		"items": _open(ItemCompendium.create(save))
		"controller": _open(ControllerSettings.create(save, in_stage))
		"sound": _open(SoundSettings.create(save, in_stage))
		"window": _open(WindowSettings.create(save, in_stage))   # page 0x16 (MN-window-settings-7)
		"screen": _open(ScreenSettings.create(save, in_stage))   # page 0x39 (MN-screen-settings-4)
		"camera": _open(CameraSettings.create(save, in_stage))   # page 0x3a (MN-camera-settings-5)

# How to Play: topic list (page 0x35) <-> topic pages (0x36); each new page turns from the one it replaces
var htp: MenuFrame = null
func _open_how_to_play(from_topic: bool) -> void:
	list.set_active(false)
	var h := HowToPlay.create(from_topic)
	h.closed.connect(func():   # B on the list: back to Help & Options row 0
		h.queue_free()
		htp = null
		list.set_active(true))
	h.list.confirmed.connect(func(i: int): _open_topic(i, false))
	_swap_htp(h)

func _open_topic(t: int, backward: bool) -> void:
	var p := HowToPlayTopic.create(t, backward)
	p.closed.connect(func(): _open_how_to_play(true))
	p.flip.connect(func(to: int): _open_topic(to, to < t))
	_swap_htp(p)

func _swap_htp(f: MenuFrame) -> void:
	var old := htp
	htp = f
	add_child(f)
	if old != null and is_instance_valid(old):
		old.queue_free()

var controls: ControlsOverlay = null
func _open_controls() -> void:   # 0x82427100 row 1: the overlay object 0x825a8570; the list waits until it is gone (sub-state 1)
	list.set_active(false)
	controls = ControlsOverlay.create(save)
	controls.closed.connect(func():
		controls = null
		list.set_active(true))
	add_child(controls)

func _open(f: MenuFrame) -> void:
	list.set_active(false)
	f.connect("closed", func(_a = null):   # compendiums: closed(); Controller Settings: closed(changed); the Settings page: closed()
		if is_instance_valid(f) and not f.is_queued_for_deletion():
			f.queue_free()
		sub = null
		list.set_active(true))
	sub = f
	add_child(f)
