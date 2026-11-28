# Debug probe (headless): joint positions (node space, facing right, ground anchor on) used by the exe: 16 = mouth (0x40), 5 = leg (0x14), 17 / 19 = organ lash ends (0x44 / 0x4c).
extends SceneTree
func _init() -> void:
	var jp := JntPlayer.new()
	root.add_child(jp)
	jp.load_dir("res://assets/enemies/boss_fafni_00")
	jp.ground_anchor = true
	for an in [0x20, 0x24, 0x2f, 0x32, 0x33, 0x10, 0x27, 0x29]:
		jp.play(an, true)
		for t in 100:
			jp.tick()
		print("anim 0x%x j16 %s j5 %s j17 %s j19 %s" % [an, jp.joint_pos(16), jp.joint_pos(5), jp.joint_pos(17), jp.joint_pos(19)])
	quit()
