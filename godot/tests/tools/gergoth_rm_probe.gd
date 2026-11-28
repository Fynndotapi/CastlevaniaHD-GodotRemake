# Debug probe (headless): total x motion of the anchor joint per anim (prev-solve delta of the same joint).
extends SceneTree
func _init() -> void:
	var jp := JntPlayer.new()
	root.add_child(jp)
	jp.load_dir("res://assets/enemies/boss_fafni_00")
	for an in jp.sk.anims.size():
		jp.play(an, false)
		var tot := 0.0
		var ymax := 0.0
		var sw := 0
		var n := 0
		while not jp.finished and n < 1000:
			var pw: PackedFloat32Array = jp.wx.duplicate()
			var pa := int(jp.sk.poses[jp.from_pose].anchor)
			jp.tick()
			var a := int(jp.sk.poses[jp.from_pose].anchor)
			if a >= 0:
				tot += jp.wx[a] - pw[a]
			if a != pa: sw += 1
			n += 1
		print("anim %d (0x%x) ticks %d anchor x travel %.1f switches %d" % [an, an, n, tot, sw])
	quit()
