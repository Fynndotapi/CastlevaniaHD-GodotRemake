# Debug probe (headless): per-tick body / leg joints in world space (node space + summed root motion) per anim and facing:
# prints the largest per-tick jump and the total travel (M7/11 twitch check).
extends SceneTree
func _init() -> void:
	var jp := JntPlayer.new()
	root.add_child(jp)
	jp.ground_anchor = true
	jp.load_dir("res://assets/enemies/boss_fafni_00")
	for an in [4, 0, 0x20, 0x1a, 0x31, 0x32, 0x33, 0x1b, 0x1c, 0x1d, 0x19]:
		for fl in [false, true]:
			jp.flip = fl
			jp.play(an, true)
			jp.take_root_dx()
			var prev := []
			var cum := 0.0
			var maxd := [0.0, 0.0, 0.0]
			var worst := ""
			for t in 400:
				var o := Vector2(cum, 0)
				var cur := [jp.joint_pos(0) + o, jp.joint_pos(5) + o, jp.joint_pos(13) + o]
				if t > 0:
					for k in 3:
						var d: float = (cur[k] - prev[k]).length()
						if d > maxd[k]:
							maxd[k] = d
							if d > 3.0:
								worst = "t%d step%d pose%d anchor%d" % [t, jp.step, jp.from_pose, int(jp.sk.poses[jp.from_pose].anchor)]
				prev = cur
				jp.tick()
				cum += jp.take_root_dx()
			print("anim ", an, " flip ", fl, " max d body/legA/legB = ", maxd, " ", worst, " travel ", cum)
	quit()
