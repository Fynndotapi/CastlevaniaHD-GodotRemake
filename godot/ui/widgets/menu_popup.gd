# Yes / No (or OK) popup. The original shows these through the Xbox system message box (0x822290B8 -> XShowMessageBoxUI):
# no title, buttons "Yes" "No" (text 11/10, 11/11) or "OK" (11/4), focus on the first button (Yes), warning icon; B cancels
# (result -1), which every caller treats like No (pause Exit Game 0x825AB918: 0 = Yes, 1 = No, -1 = B). Ours draws it in-game
# (DECISIONS.md) in the display-window colours from the save (SaveData.window_color 2 / 3) with the menu font. While open it
# takes all menu input; the list under it is set inactive. Result: signal `answered(yes)` (OK-only: always true, B too).
class_name MenuPopup extends Control
signal answered(yes: bool)
var list := MenuList.new()
var message := ""
var ok_only := false
var under: MenuList = null
var open_se := MenuList.SE_POPUP   # kind played on open (-1 none: the Grimoire trial popup plays kind 3 itself)
const COVER := Color(0.30, 0.05, 0.05)          # red book cover edge (wallTest2)
const PAPER := Color(0.86, 0.78, 0.60)          # page paper, flat (the paper texture is not drawn yet)
const PAPER_EDGE := Color(0.35, 0.22, 0.12, 0.7)
const INK := Color(0.10, 0.07, 0.05)

static func ask(parent: Node, text: String, under_list: MenuList = null, ok_button := false) -> MenuPopup:
	var p := MenuPopup.new()
	p.message = text
	p.under = under_list
	p.ok_only = ok_button
	parent.add_child(p)
	return p

func _ready() -> void:
	size = Vector2(640, 260)
	position = Vector2(320, 230)
	list.position = Vector2(240, 140)
	list.size = Vector2(240, 110)
	list.visible_rows = 2
	list.check_on_confirm = false
	list.set_rows([{"text": "OK"}] if ok_only else [{"text": "Yes"}, {"text": "No"}])
	list.confirmed.connect(func(i: int): _close(ok_only or i == 0))
	list.cancelled.connect(func(): _close(ok_only))
	add_child(list)
	if under:
		under.set_active(false)
	if open_se >= 0:
		MenuList.sfx(open_se)

func _close(yes: bool) -> void:
	if under:
		under.set_active(true)
	answered.emit(yes)
	queue_free()

func _draw() -> void:   # V 2026-10-25: matches the book menu (parchment page, red-brown cover edge) instead of the plain white window colours
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, COVER)
	var page := r.grow(-10.0)
	draw_rect(page, PAPER)
	draw_rect(page.grow(-10.0), PAPER_EDGE, false, 2.0)   # thin ink line inside the page, like the page borders
	var f: Font = list.font if list.font else ThemeDB.fallback_font
	draw_multiline_string(f, Vector2(0, 66), message, HORIZONTAL_ALIGNMENT_CENTER, size.x, 38, -1, INK)
