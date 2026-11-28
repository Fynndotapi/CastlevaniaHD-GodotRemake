# Debug render (not headless): godot --path godot --script res://tests/tools/martial_arts_render.gd -- <out.png> [char id, default 3]
# Opens the Martial Arts page on a fresh save that owns Jonathan's five arts and saves the view (compare with docs/ref/v_2026-10-27/martial_arts_xenia.webp).
extends SceneTree
var ticks := 0
var g: Grimoire
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var a := OS.get_cmdline_user_args()
	var ch := int(a[1]) if a.size() > 1 else 3
	var s := SaveData.new_game()
	for idx in [0, 4, 5, 8, 10]:
		s.acquire(Grimoire.MARTIAL_FIRST + idx, 1)
	g = Grimoire.create(s, false, Callable(), ch)
	root.add_child(g)
func _process(_d: float) -> bool:
	ticks += 1
	if ticks == 6:
		g.list.index = 2
		g.list.confirm()
	if ticks == 60:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return ticks > 62
