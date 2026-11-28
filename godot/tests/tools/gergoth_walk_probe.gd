# Debug probe (headless): godot --headless --path godot --script res://tests/tools/gergoth_walk_probe.gd
# Prints the anchor joint x (object space, facing right) per tick of walk anim 0 and step-back anim 0x1a (root motion of 0x823d0e48).
extends SceneTree
func _init() -> void:
	var jp := JntPlayer.new()
	root.add_child(jp)
	jp.load_dir("res://assets/enemies/boss_fafni_00")
	for an in [0, 0x1a]:
		jp.play(an, true)
		var line := []
		var tot := 0
		var prev_a := -2
		var prev_x := 0.0
		var run := 0.0
		for t in 200:
			var a := int(jp.sk.poses[jp.from_pose].anchor)
			var x: float = jp.wx[a]
			if a == prev_a:
				run += x - prev_x
			else:
				line.append("t%d:a%d jump(%.1f)" % [t, a, x - prev_x if prev_a >= 0 else 0.0])
			prev_a = a; prev_x = x
			tot += 1
			jp.tick()
			if t % 20 == 19:
				line.append("t%d step%d anchor%d x=%.1f run=%.1f" % [t, jp.step, a, x, run])
		print("anim ", an, ": ", " | ".join(line))
	quit()
