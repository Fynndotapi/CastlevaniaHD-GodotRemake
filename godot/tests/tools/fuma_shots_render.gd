# Debug render (not headless): godot --path godot --script res://tests/tools/fuma_shots_render.gd -- <out.png>
# Fuma shots sanity render (attack checklist step 12, docs/characters/fuma.md fix list 6): pulse, star, War Drum level 1 and 9, bomb, spark,
# facing right (top row) and left (bottom row); red = the hit box of each shot (the drum at level 9 is 28 x 28 about its point), cross = the shot point.
# Scaled x3. The wall / enemy end rules are asserted in tests/characters/fuma_shots_test.gd.
extends SceneTree
var frames := 0
var cv: Node2D
var shots: Array = []

class Boxes extends Node2D:
	var items: Array = []
	func _draw() -> void:
		for s in items:
			if not is_instance_valid(s):
				continue
			draw_rect(s.world_box(), Color.RED, false, 1.0)
			draw_line(s.position + Vector2(-3, 0), s.position + Vector2(3, 0), Color.GREEN, 1.0)
			draw_line(s.position + Vector2(0, -3), s.position + Vector2(0, 3), Color.GREEN, 1.0)

func _init() -> void:
	cv = Node2D.new()
	cv.scale = Vector2(3, 3)
	root.add_child(cv)

func _mk(kind: int, face: int) -> BelmontShot:
	match kind:
		0:
			var s := FumaPulse.new(); s.setup_fuma(face, 1.0, Vector2.ZERO); return s
		1:
			var s := FumaStar.new(); s.setup_fuma(0, 1, face, 1.0, Vector2.ZERO, 0); return s
		2:
			var s := FumaDrum.new(); s.setup_fuma(17, 1, face, 1.0, Vector2.ZERO); return s
		3:
			var s := FumaDrum.new(); s.setup_fuma(17, 9, face, 1.0, Vector2.ZERO); return s
		4:
			var s := FumaHexplosive.new(); s.setup_bomb(18, 1, face, 1.0, Vector2.ZERO); return s
	var sp := FumaHexplosive.new(); sp.setup_bomb(18, 1, face, 1.0, Vector2.ZERO); sp.setup_spark(45.0); return sp

func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		var b := Boxes.new()
		for kind in 6:
			for fi in 2:
				var s := _mk(kind, 1 if fi == 0 else -1)
				s.position = Vector2(30 + kind * 50, 30 + fi * 50)
				s.vel = Vector2.ZERO
				s.process_mode = Node.PROCESS_MODE_DISABLED
				cv.add_child(s)
				b.items.append(s)
		cv.add_child(b)
	if frames == 4:
		var args := OS.get_cmdline_user_args()
		var out: String = args[0] if args.size() > 0 else "user://fuma_shots.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
