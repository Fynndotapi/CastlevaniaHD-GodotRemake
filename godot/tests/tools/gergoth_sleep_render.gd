# Debug render (not headless): godot --path godot --script res://tests/tools/gergoth_sleep_render.gd -- <out.png>
# Stage 00_00: Soma parked far away, Gergoth asleep; saves a crop around his head after 4 bubbles have appeared.
extends SceneTree
var ticks := 0
var main: Node
var g: EnemyGergoth
func _find(n: Node) -> void:
	if n is EnemyGergoth:
		g = n
	for c in n.get_children():
		_find(c)
func _init() -> void:
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)
func _physics_process(_d: float) -> bool:
	ticks += 1
	var p: Player = main.player
	if p == null or ticks < 5:
		return false
	if g == null:
		_find(main)
	p.position = Vector2(2860, 336); p.fx = 2860.0; p.fy = 330.0
	if ticks == 150:   # ~2.5 s: four bubbles at 0.5 s
		var img := root.get_texture().get_image()
		img.save_png(OS.get_cmdline_user_args()[0])
	return ticks > 152
