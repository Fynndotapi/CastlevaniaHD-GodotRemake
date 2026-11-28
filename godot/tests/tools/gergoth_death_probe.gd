# Debug probe (headless): body joint 0 and head-most joint y per 10 ticks of the death anim 0x19, with step and anchor.
extends SceneTree
func _init() -> void:
	var jp := JntPlayer.new()
	root.add_child(jp)
	jp.ground_anchor = true
	jp.load_dir("res://assets/enemies/boss_fafni_00")
	jp.play(0x19, false)
	var t := 0
	while not jp.finished and t < 400:
		if t % 10 == 0:
			var ys := []
			for j in jp.wx.size():
				ys.append(snappedf(jp.joint_pos(j).y, 1))
			print("t%d step%d pose%d anchor%d y %s" % [t, jp.step, jp.from_pose, int(jp.sk.poses[jp.from_pose].anchor), ys])
		jp.tick()
		t += 1
	print("finished at ", t)
	quit()
