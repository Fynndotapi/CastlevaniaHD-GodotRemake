# Yes / No (or OK) popup. The original shows these through the Xbox system message box (0x822290B8 -> XShowMessageBoxUI):
# no title, buttons "Yes" "No" (text 11/10, 11/11) or "OK" (11/4), focus on the first button (Yes), icon per caller (1 error, 2 warning, 3 alert; docs/menus/save-popups-notices.md table), not drawn here (DECISIONS); B cancels
# (result -1), which every caller treats like No (pause Exit Game 0x825AB918: 0 = Yes, 1 = No, -1 = B). Ours draws it in-game
# (DECISIONS.md) in the display-window colours from the save (SaveData.window_color 2 / 3) with the menu font. While open it
# takes all menu input; the list under it is set inactive. Under a MenuFrame it is drawn flat on screen ABOVE the book (child of
# the frame after the book, outside the page SubViewport): the book shows its page only through the two curled half-page meshes, so a
# popup on the page was warped / notched along the spine (V 2026-11-28). The frame then stops pushing input into the page (MenuFrame._input),
# the popup's list takes it from the main viewport, and the popup is freed with its owner page. Result: signal `answered(yes)` (OK-only: always true, B too).
# Lobby mode (`lobby_type` 1 / 2 / 3): the exe's in-game lobby popup 0x823ddba0 instead (main menu "Return to the title screen?", team
# questions and notices, trial refusals): drawn by a `LobbyPopup` child (err_card0 card, bats, A / B glyphs), no cursor: type 2 A = Yes,
# B = No; type 1 A only; type 3 B only; nothing before 0.3 s. The system-box look above stays for the Xbox system message box callers.
class_name MenuPopup extends Control
signal answered(yes: bool)
var list := MenuList.new()
var message := ""
var ok_only := false
var under: MenuList = null
var lobby_type := 0                # 0 = system message box stand-in; 1 / 2 / 3 = lobby popup type (LobbyPopup.TYPE_*)
var lobby: LobbyPopup = null
var open_se := MenuList.SE_POPUP   # kind played on open (-1 none: the Grimoire trial popup plays kind 3 itself)
const COVER := Color(0.30, 0.05, 0.05)          # red book cover edge (wallTest2)
const PAPER := Color(0.86, 0.78, 0.60)          # page paper, flat (the paper texture is not drawn yet)
const PAPER_EDGE := Color(0.35, 0.22, 0.12, 0.7)
const INK := Color(0.10, 0.07, 0.05)

static func ask(parent: Node, text: String, under_list: MenuList = null, ok_button := false, p_lobby_type := 0) -> MenuPopup:
	var p := MenuPopup.new()
	p.message = text
	p.under = under_list
	p.ok_only = ok_button or p_lobby_type == LobbyPopup.TYPE_A or p_lobby_type == LobbyPopup.TYPE_BACK
	p.lobby_type = p_lobby_type
	attach(p, parent)
	return p

# Add `p` flat above the book when `owner_node` is inside a MenuFrame (else a plain child of owner_node, e.g. in-game pause)
static func attach(p: MenuPopup, owner_node: Node) -> void:
	var f := owner_node
	while f != null and not (f is MenuFrame):
		f = f.get_parent()
	if f == null:
		owner_node.add_child(p)
		return
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # the page root's filter, which the popup no longer inherits
	f.add_child(p)
	owner_node.tree_exiting.connect(p._owner_gone, CONNECT_ONE_SHOT)   # a freed popup drops the connection by itself

func _ready() -> void:
	if lobby_type != 0:
		lobby = LobbyPopup.new()
		list.visible = false   # unused here (callers still touch it); in the tree so it is freed with the popup, not an orphan
		add_child(list)
		add_child(lobby)
		lobby.show_popup(lobby_type, 0, message)
		lobby.answered.connect(func(r: int): _close(lobby_type != LobbyPopup.TYPE_YES_NO or r == 1))
		if under:
			under.set_active(false)
		if open_se >= 0:
			MenuList.sfx(open_se)
		return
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

## Answers as a press would (tests and callers without real input): lobby mode honours the 0.3 s delay and the type's buttons.
func press(action: String, force := false) -> void:   # force: past the 0.3 s input delay (tests)
	if lobby == null:
		list.handle(action)
		return
	if force:
		lobby.age = maxf(lobby.age, LobbyPopup.INPUT_DELAY)
	var r := lobby.result_of(action)
	if r != 0:
		lobby.answered.emit(r)

func _owner_gone() -> void:   # the page that asked left the tree (freed or turned): no orphan popup
	queue_free()

var _closed := false
func _close(yes: bool) -> void:
	if _closed:
		return
	_closed = true
	if under:
		under.set_active(true)
	answered.emit(yes)
	queue_free()

func _draw() -> void:   # V 2026-10-25: matches the book menu (parchment page, red-brown cover edge) instead of the plain white window colours
	if lobby_type != 0:
		return
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, COVER)
	var page := r.grow(-10.0)
	draw_rect(page, PAPER)
	draw_rect(page.grow(-10.0), PAPER_EDGE, false, 2.0)   # thin ink line inside the page, like the page borders
	var f: Font = list.font if list.font else ThemeDB.fallback_font
	draw_multiline_string(f, Vector2(0, 66), message, HORIZONTAL_ALIGNMENT_CENTER, size.x, 38, -1, INK)
