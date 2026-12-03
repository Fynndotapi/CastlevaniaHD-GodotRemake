# Network error pages 0x2b / 0x2c and the leave page 0x10 (docs/menus/network-error.md, CONFIRMED unless tagged). Opened when the online session is lost while a book page
# other than the lobby pages is open (Loading, Results; the lobby pages keep their own Match Setup notice): 0x2b = a forward riffle (RifflePage, factor 0.8, SE kind 6 per
# period, ready at page time 0.75 s), then 0x2c = a blank spread (default page pictures; its 4 widgets are hidden every frame, so nothing of the table
# assets/json/menus/network_error.json is drawn) with one lobby popup type 1 (A = OK) carrying the reason. A (fresh press after 0.3 s) = SE kind 8 then 6, a backward riffle =
# the leave page 0x10 (ready once page time >= 0.56 s: the session is dropped by the owner meanwhile), then `finished` (the owner turns back to the main menu 0x27).
# A second request while one notice lives is ignored (the exe ignores page requests while 0x2b / 0x2c is current).
class_name NetworkNotice extends Node
signal finished
const GROUP := &"network_notice"
const LEAVE_MIN := 0.56      # 0x821dd6a4
const SE_OK := 8             # SE_SYS_OK2, then 6 (SE_SYS_PAGE)
const TABLE_PAGE := "network_error"
const WIDGET_X := {2: 1232.0, 3: 816.0}   # x of widgets 2 / 3 are 0 in the image: static init 0x8280f0c8 (1168 + 64, (1168 + 464) / 2); hidden anyway
enum Phase { RIFFLE_IN, NOTICE, LEAVE, DONE }
var text := ""
var leave_only := false   # Online Play B: no notice, straight to the leave page 0x10 (a backward riffle, then the main menu)
var phase := Phase.RIFFLE_IN
var page: Node = null
var popup: MenuPopup = null
var leave_age := 0.0

# the notice for `reason_text` under `parent`, or null while one is already up
static func request(parent: Node, reason_text: String) -> NetworkNotice:
	if parent.get_tree().get_nodes_in_group(GROUP).size() > 0:
		return null
	var n := NetworkNotice.new()
	n.text = reason_text
	parent.add_child(n)
	return n

# widget x (1080p) with the static-init entries filled in
static func widget_x(table: MenuWidgetTable, i: int) -> float:
	return float(WIDGET_X[i]) if float(table.at(i).x) == 0.0 and WIDGET_X.has(i) else float(table.at(i).x)

func _ready() -> void:
	add_to_group(GROUP)
	if leave_only:
		phase = Phase.LEAVE
		_open_riffle(true, Callable(self, "leave_ready"))
		return
	_open_riffle(false, Callable())

func _open_riffle(backward: bool, ready: Callable) -> void:
	var r := RifflePage.new()
	r.backward = backward
	r.ready_test = ready
	r.done.connect(_riffle_done)
	_swap(r)

func _swap(p: Node) -> void:
	var old := page
	page = p
	add_child(p)
	if old != null:
		remove_child(old)
		old.queue_free()

func _riffle_done() -> void:
	if phase == Phase.RIFFLE_IN:
		phase = Phase.NOTICE
		_open_notice()
	elif phase == Phase.LEAVE:
		phase = Phase.DONE
		finished.emit()

func _open_notice() -> void:
	var f := MenuFrame.new()
	_swap(f)
	f.list.visible = false
	f.list.set_active(false)
	f.set_buttons([])
	f.hint_label.text = ""
	popup = MenuPopup.new()
	popup.message = text
	popup.ok_only = true
	popup.lobby_type = LobbyPopup.TYPE_A
	popup.open_se = -1   # the lobby popup plays no SE of its own
	popup.answered.connect(func(_yes: bool) -> void: _ok())
	MenuPopup.attach(popup, f)

# A: SE 8 then 6, back to the leave page (a backward riffle)
func _ok() -> void:
	if phase != Phase.NOTICE:
		return
	phase = Phase.LEAVE
	MenuList.sfx(SE_OK)
	MenuList.sfx(MenuList.SE_PAGE)
	leave_age = 0.0
	_open_riffle(true, Callable(self, "leave_ready"))

func leave_ready() -> bool:
	return leave_age >= LEAVE_MIN

func _process(dt: float) -> void:
	if phase == Phase.LEAVE:
		leave_age += dt
