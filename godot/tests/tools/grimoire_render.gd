# Debug render (not headless): godot --path godot --script res://tests/tools/grimoire_render.gd -- <out.png> [char id] [action,action...] [capture tick, default 30]
# Opens the Grimoire for a character on the user's save (read only, nothing is written) and saves the view; actions = menu_down / menu_ok / menu_cancel ...
extends SceneTree
var ticks := 0
var g: Node
var acts: Array = []
var shot := 30
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var a := OS.get_cmdline_user_args()
	var ch := int(a[1]) if a.size() > 1 else 1
	if a.size() > 2:
		acts = a[2].split(",")
	if a.size() > 3:
		shot = int(a[3])
	var s := SaveData.load_file(SaveData.path)
	if s == null:
		s = SaveData.new_game()
	g = Grimoire.create(s, false, Callable(), ch)
	root.add_child(g)
func _process(_d: float) -> bool:
	ticks += 1
	if ticks >= 6 and ticks < 6 + acts.size() * 45 and (ticks - 6) % 45 == 0:
		g.list.handle(acts[(ticks - 6) / 45]) if "list" in g and g.list != null else null
	if ticks == shot:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return ticks > shot + 2
