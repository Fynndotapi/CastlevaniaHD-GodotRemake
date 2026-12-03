# Select a Team page 0x9 (docs/menus/team-search-select.md "Select a Team (page 0x9)", CONFIRMED): the list of teams found by Custom Match as cards (ResultCards) on the left, the
# widgets of assets/json/menus/select_team.json on the right page. Modes: 0 browse ("Select a team."), 1 "Join this team?" with an inline Yes / No (pen at the widget - (20, 19), red copy
# on the cursor), 2 leaving with B (cards slide out, then back to Custom Match), 3 joining (Yes: pen check, cards slide out, then the join page 0xa).
# Input (0x8240dbd8): mode 0 up / down no wrap (SE 2 when it moved), A -> mode 1 (SE 8), B -> mode 2 (SE 0, then SE 6 at the turn); mode 1 left / right Yes <-> No (wrap, SE 1),
# A SE 4 (Yes -> mode 3 and `join_picked`, No -> mode 0), B SE 0 -> mode 0. The picked card is drawn again at (1376, 496) in modes 1 / 3. Pointer: ui_obj00 anim 0 at (472, 261 + 144 (cursor - top)).
# NOT BUILT (Q8): flag and signal bars on the cards; (Q7) the refused-join message.
class_name TeamSelect extends Control
signal join_picked(index: int)
signal back_requested
const K := MenuWidgetTable.K
const SE_MOVE_LIST := 2
const SE_MOVE_YN := 1
const SE_ASK := 8
const SE_BACK := 0
const PEN_CHECK_TIME := 13.0 / 60.0   # the pen's "check" anim (MenuList)
const W_HINT := 0
const W_TITLE := 1
const W_MODE := 2
const W_PAGE := 3
const W_SELECT := 4
const W_ASK := 5
const W_YES := 6
const W_NO := 7
const PEN_OFFSET := Vector2(20, 19)
const POINTER_AT := Vector2(472, 261)
const POINTER_PITCH := 144.0
const RED_COPY := Vector2(-1.0, -1.0)
enum Mode { BROWSE, ASK, LEAVING, JOINING }
var table: MenuWidgetTable
var cards := ResultCards.new()
var mode := Mode.BROWSE
var yes_no := 0              # 0 Yes, 1 No
var mode_text := ""
var pen: AnimatedSprite2D = null
var pointer: MenuMarker = null
var _wait := 0.0
var _waiting_join := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	table = MenuWidgetTable.load_page("select_team")
	add_child(cards)
	pen = MenuList.make_pen(self)
	pointer = MenuMarker.make(MenuMarker.RIGHT, Vector2.ZERO, self, false)
	if pointer.sprite != null and pointer.sprite.sprite_frames != null:
		pointer.sprite.play("a000")   # karsol
	_refresh()

func setup(records: Array, survival: bool, mode_line: String) -> void:
	cards.survival = survival
	cards.set_records(records)
	mode_text = mode_line
	_refresh()

func hint_text() -> String:
	return table.text(W_HINT)

func yn_widget() -> int:
	return W_YES if yes_no == 0 else W_NO

# pen, pointer and card state follow the mode
func _refresh() -> void:
	if pen == null or pointer == null:
		return
	var ask := mode == Mode.ASK or mode == Mode.JOINING
	cards.selected = mode == Mode.BROWSE
	cards.picked = cards.cursor if ask else -1
	pen.visible = ask
	pen.position = (table.pos(yn_widget()) - PEN_OFFSET * K) if ask else Vector2.ZERO
	pointer.visible = mode == Mode.BROWSE
	pointer.position = (POINTER_AT + Vector2(0, POINTER_PITCH * (cards.cursor - cards.top))) * K
	queue_redraw()

# one menu action (also used by the tests); `fresh` = a new press, not a hold repeat. Returns true when used.
func handle(action: String, fresh := true) -> bool:
	if mode == Mode.LEAVING or mode == Mode.JOINING:
		return true
	match mode:
		Mode.BROWSE:
			_browse(action, fresh)
		Mode.ASK:
			_ask(action, fresh)
	_refresh()
	return action != ""

func _browse(action: String, fresh: bool) -> void:
	match action:
		"menu_up", "menu_down":
			if cards.move(-1 if action == "menu_up" else 1):
				MenuList.sfx(SE_MOVE_LIST)
		"menu_ok":
			if fresh and not cards.records.is_empty():
				mode = Mode.ASK
				yes_no = 0
				MenuList.sfx(SE_ASK)
		"menu_cancel":
			if fresh:
				mode = Mode.LEAVING   # the search session is dropped (nothing to drop here), the cards slide out, then Custom Match backward
				MenuList.sfx(SE_BACK)
				cards.start_slide_out()
				_wait = 0.0

func _ask(action: String, fresh: bool) -> void:
	match action:
		"menu_left", "menu_right":
			yes_no = 1 - yes_no
			MenuList.sfx(SE_MOVE_YN)
		"menu_ok":
			if not fresh:
				return
			MenuList.sfx(MenuList.SE_OK)
			if yes_no == 0:
				mode = Mode.JOINING
				_waiting_join = true
				_wait = 0.0
				MenuList.pen_check(pen)
				cards.start_slide_out()
			else:
				mode = Mode.BROWSE
		"menu_cancel":
			if fresh:
				MenuList.sfx(SE_BACK)
				mode = Mode.BROWSE

func _process(dt: float) -> void:
	if mode == Mode.LEAVING and cards.slide_done():
		mode = Mode.BROWSE
		MenuList.sfx(MenuList.SE_PAGE)
		back_requested.emit()
	elif mode == Mode.JOINING and _waiting_join:
		_wait += dt
		if _wait >= PEN_CHECK_TIME and cards.slide_done():
			_waiting_join = false
			MenuList.sfx(MenuList.SE_PAGE)
			join_picked.emit(cards.cursor)

func _draw() -> void:
	for w in [W_TITLE, W_PAGE]:
		table.draw(self, w, table.text(w), MenuWidgetTable.INK)
	table.draw(self, W_MODE, mode_text, MenuWidgetTable.INK)
	if mode == Mode.BROWSE or mode == Mode.LEAVING:
		table.draw(self, W_SELECT, table.text(W_SELECT), MenuWidgetTable.INK)
		return
	table.draw(self, W_ASK, table.text(W_ASK), MenuWidgetTable.INK)
	for w in [W_YES, W_NO]:
		table.draw(self, w, table.text(w), MenuWidgetTable.INK, NAN, NAN, RED_COPY * K if w == yn_widget() and mode == Mode.ASK else Vector2.ZERO)
