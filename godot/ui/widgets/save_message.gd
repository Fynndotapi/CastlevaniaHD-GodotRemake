# Save message (exe 0x823dbcc0, request 0x823dbc00; docs/menus/save-popups-notices.md, CONFIRMED unless tagged): every save point
# (Results Next, Exit Shop after a trade, Grimoire B on change, settings Done on change) writes through this.
#   - save flag 0 (no save written yet, S+0x4b18): "Create save data now?" (16/404, Yes / No); No = nothing saved.
#   - "Saving…" (11/21) gauge popup: for 1.0 s the gauge value = clamp((1 - timer) x 100, 0, 100) (value from the timer before it
#     counts down), then the write; success -> save flag 1, popup gone; a failed write -> 16/389 (type 3, B closes), nothing saved.
#   - never inside a stage (S+0xfc7) and never before boot (headless tests): returns false at once, no popup.
# Ours: no storage device step (Xbox device pick / create jobs 1 / 4 and their 16/391, 16/591, 16/601 messages do not exist on PC);
# the write itself is synchronous.
class_name SaveMessage extends LobbyPopup
signal done(saved: bool)
const SAVE_TIME := 1.0
enum St { ASK, SAVING, ERROR, DONE }
var st := St.SAVING
var timer := SAVE_TIME
var saved := false

## Runs the save message above `owner_node` (its MenuFrame when it has one); returns whether the file was written.
static func save(owner_node: Node, in_stage := false) -> bool:
	if in_stage or not SaveData._booted or owner_node == null or not owner_node.is_inside_tree():
		return false
	var m := SaveMessage.new()
	var f := owner_node
	while f != null and not (f is MenuFrame):
		f = f.get_parent()
	(f if f != null else owner_node).add_child(m)
	return await m.done

func _ready() -> void:
	super()
	if not SaveData.save_exists:
		st = St.ASK
		show_popup(TYPE_YES_NO, 0x100194)
	else:
		_start_saving()
	answered.connect(_on_answer)

func _start_saving() -> void:
	st = St.SAVING
	timer = SAVE_TIME
	show_popup(TYPE_GAUGE, 0xb0015)

func _on_answer(r: int) -> void:
	match st:
		St.ASK:
			if r == 1:
				_start_saving()
			else:
				_finish(false)
		St.ERROR:
			_finish(false)

func _process(dt: float) -> void:
	super(dt)
	if st != St.SAVING:
		return
	if timer > 0.0:   # state 7
		value = clampf((1.0 - timer) * 100.0, 0.0, 100.0)
		timer -= dt
		return
	if SaveData.write_current():
		SaveData.save_exists = true
		_finish(true)
	else:
		st = St.ERROR
		show_popup(TYPE_BACK, 0x100185)   # 16/389 "Unable to save because there is not enough free space." (the exe's write-failure text, error 0x70)

func _finish(ok: bool) -> void:
	if st == St.DONE:
		return
	st = St.DONE
	saved = ok
	hide_popup()
	done.emit(ok)
	queue_free()
