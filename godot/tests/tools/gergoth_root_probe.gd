# Debug probe (headless): total root motion x (object space, facing right) of Gergoth anims, tick by tick until finished (0x823d0e48).
# godot --headless --path godot --script res://tests/tools/gergoth_root_probe.gd
extends SceneTree
func _init() -> void:
	var jp := JntPlayer.new()
	root.add_child(jp)
	jp.load_dir("res://assets/enemies/boss_fafni_00")
	jp.ground_anchor = true
	for an in [0x31, 0x32, 0x33, 5, 0x2b, 0x2c, 0x2d, 0x23, 0x25, 0xf, 0x10, 0x11, 0x26, 0x29, 0x1c, 0x20, 0x19]:
		jp.play(an, an == 0x32 or an == 0x2c or an == 0x10 or an == 0x1c)
		jp.take_root_dx()
		var tot := 0.0
		var at_step1 := 0.0
		var n := 0
		for t in 400:
			jp.tick()
			tot += jp.take_root_dx()
			if jp.step == 1 and at_step1 == 0.0:
				at_step1 = tot
			n = t + 1
			if jp.finished:
				break
		print("anim 0x%x ticks %d root dx %.1f (until step 1: %.1f)" % [an, n, tot, at_step1])
	quit()
