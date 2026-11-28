# Help & Options (page 0x34, ctor 0x82426c78) and its Settings list (page 0x38, ctor 0x82428b20), main menu row 3 (docs/menus/help-options.md,
# settings-list.md, roadmap M3/17). Minimal build (DECISIONS.md 2026-11-28): entries from menus_help_01.jpg / menus_help_settings_01.jpg; only the
# pages that exist are enabled (Settings, both compendiums, Controller Settings); How to Play, Controls and the Sound / Window / Screen / Camera pages
# are greyed until M3/08. Layout, hints and the two lists sharing one frame are ours / INFERRED (no Opus pass of pages 0x34 / 0x38 yet).
class_name HelpOptions extends MenuFrame
signal closed
enum Mode { TOP, SETTINGS }
const TOP_ROWS := [
	{"id": "how_to_play", "text": "How to Play", "hint": "Learn how to play the game.", "enabled": false},
	{"id": "controls", "text": "Controls", "hint": "View the controls.", "enabled": false},
	{"id": "settings", "text": "Settings", "hint": "Change the game settings."},
	{"id": "monsters", "text": "Monster Compendium", "hint": "View a list of monsters you have encountered in the game."},
	{"id": "items", "text": "Item Compendium", "hint": "View a list of items you have obtained."},
]
const SETTINGS_ROWS := [   # texts / hints as the Grimoire's settings rows (grimoire.gd TOP_PAGES)
	{"id": "controller", "text": "Controller Settings", "hint": "Change your button settings."},
	{"id": "sound", "text": "Sound Settings", "hint": "Change sound settings.", "enabled": false},
	{"id": "window", "text": "Window Settings", "hint": "Change window color and transparency.", "enabled": false},
	{"id": "screen", "text": "Screen Settings", "hint": "Change screen settings.", "enabled": false},
	{"id": "camera", "text": "Camera Settings", "hint": "Customize zoom and transition time.", "enabled": false},
]
var mode := Mode.TOP
var save: SaveData
var sub: MenuFrame = null   # open page on top (compendium / Controller Settings)

func _ready() -> void:
	super()
	if save == null:
		save = SaveData.current()
	set_buttons([["A", "OK"], ["B", "Back"]])
	_enter(Mode.TOP)
	list.confirmed.connect(_on_confirm)
	back.connect(_on_back)

func _enter(m: Mode, row := 0) -> void:
	mode = m
	set_rows((TOP_ROWS if m == Mode.TOP else SETTINGS_ROWS).duplicate(true))
	list.index = row
	list._place_pen()
	_on_moved(row)

func _on_back() -> void:
	if mode == Mode.SETTINGS:
		_enter(Mode.TOP, 2)
	else:
		closed.emit()

func _on_confirm(i: int) -> void:
	var id: String = list.rows[i].id
	match id:
		"settings": _enter(Mode.SETTINGS)
		"monsters": _open(MonsterCompendium.create(save))
		"items": _open(ItemCompendium.create(save))
		"controller": _open(ControllerSettings.create(save, false))

func _open(f: MenuFrame) -> void:
	list.set_active(false)
	f.connect("closed", func(_a = null):   # compendiums: closed(); Controller Settings: closed(changed)
		sub = null
		list.set_active(true))
	sub = f
	add_child(f)
