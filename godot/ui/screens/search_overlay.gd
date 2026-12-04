# Search / join / create pages 5, 8, 0xa, 0xb of the exe (docs/menus/team-search-select.md "Routines", "Search states"): a blank book page that riffles (PageRiffle copy of the
# shared riffle base, period 0.1 s, SE kind 6 at every period end) with a lobby popup on top. It lives above the online menu page that asked (`OnlineMenu`), like the exe's page
# stack: the work runs in the owner, this page only shows it.
#   SEARCH (Quick Match 5 / Custom search 8): popup 16/67 "Searching for teams..." type 3, B = cancel (SE kind 8, `cancelled`);
#   JOIN (0xa) / CREATE (0xb): no popup (16/59 is never shown).
# `stop()` = the work is over: once the page time is >= 0.56 s (0x821dd6a4) the riffle stops at its next period end and `finished` fires. A notice (16/70 "Unable to find any
# teams.", a reason text) replaces the popup (type 3): B = SE kind 8, `closed` (the owner returns to Match Setup and stops the page).
# Quick Match / team search / join / create are all Xbox LIVE session work in the exe; ours is the rendezvous server and the WebRTC / ENet session (M5/32, M5/33).
class_name SearchOverlay extends Node
signal cancelled
signal closed
signal finished
enum Kind { SEARCH, JOIN, CREATE }
const LEAVE_MIN := 0.56
const SE_CLOSE := 8          # kind 8 (SE_SYS_OK2) when a popup is answered with B
const T_SEARCHING := 67      # 16/67 "Searching for teams..."
var kind := Kind.SEARCH
var age := 0.0
var stop_wanted := false
var page: RifflePage = null
var popup: MenuPopup = null
var notice_open := false
var _done := false

func _ready() -> void:
	page = RifflePage.new()
	page.factor = 0.8   # period 0.1 s
	page.leave_forward = true   # the page below shows by a forward turn whatever the target (pages 4, 5, 8, 0xa, 0xb; MN-team-search-select-9)
	page.ready_test = Callable(self, "ready")
	page.done.connect(_riffle_done)
	add_child(page)
	if kind == Kind.SEARCH:
		_popup(GameText.get_text(GameText.CAT_MENU, T_SEARCHING, "Searching for teams..."))

func _popup(text: String) -> void:
	if popup != null and is_instance_valid(popup):
		popup.queue_free()
	popup = MenuPopup.new()
	popup.message = text
	popup.ok_only = true
	popup.lobby_type = LobbyPopup.TYPE_BACK
	popup.open_se = -1   # the lobby popup plays no SE of its own
	popup.answered.connect(func(_yes: bool) -> void: _answered())
	MenuPopup.attach(popup, page)

func _answered() -> void:
	MenuList.sfx(SE_CLOSE)
	if notice_open:
		closed.emit()
	else:
		cancelled.emit()

# a reason / "none found" notice in place of the popup (page state 5 / 8: the popup is replaced, type 3)
func show_notice(text: String) -> void:
	notice_open = true
	_popup(text)

func ready() -> bool:   # vt+0x1c: the work is over and the page is 0.56 s old
	return stop_wanted and age >= LEAVE_MIN

func stop() -> void:
	stop_wanted = true

func _riffle_done() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()

func _process(dt: float) -> void:
	age += dt
