# Debug render (not headless): godot --path godot/godot --script res://tests/tools/controller_render.gd -- <out_dir>
# Controller Settings with the cursor on Attack 1, Vibration and Done (MN-controller-settings-8).
extends SceneTree
var steps: Array = []
var frame := 0
var out := "user://"
var cur: ControllerSettings = null

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0] + "/"
	SaveData.set_current(SaveData.new_game())
	steps = [_open.bind(0), _rest, _shot.bind("row0"), _open.bind(9), _rest, _shot.bind("row9"), _open.bind(ControllerSettings.ROW_DONE), _rest, _shot.bind("done"), quit]

func _open(row: int) -> void:
	if cur != null:
		cur.queue_free()
	cur = ControllerSettings.create(SaveData.current(), true)
	root.add_child(cur)
	cur.list.index = row
	cur.list._place_pen()
	cur._on_moved(row)

func _rest() -> void:
	cur.book.step(2.0)

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "controller_" + n + ".png")
	print("saved ", out + "controller_" + n + ".png")

func _process(_d: float) -> bool:
	frame += 1
	if frame % 8 == 0 and not steps.is_empty():
		steps.pop_front().call()
	return false
