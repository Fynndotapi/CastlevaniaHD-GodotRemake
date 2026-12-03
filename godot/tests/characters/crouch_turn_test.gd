extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	for cid in CharacterRegistry.KITS:
		var kit := CharacterRegistry.kit(cid)
		var h := StageHit.new()
		h.w = 60; h.h = 40; h.data.resize(h.w * h.h * 2)
		for tx in h.w: h.set_grid_type(tx, 30, 3)
		var p := Player.new()
		p.def = kit.player_def(); p.hit = h; p.use_script = true
		p.fx = 480.0; p.fy = 480.0; p.position = Vector2(480, 480); p.on_ground = true
		root.add_child(p); kit.build(p, null, SaveData.new())
		p.script_in = Vector3(0, 0, 1)
		for tick in 60: await physics_frame
		var start_x := p.fx
		var crouch_animation := p.spr.animation
		for side in [-1, 1, -1, 1]:
			p.script_in = Vector3(side, 0, 1)
			await physics_frame
			th.check(p.def.key + ": crouch faces " + str(side), p.facing == side and p.crouching)
			th.check(p.def.key + ": crouch stays in place without standing turn", p.fx == start_x and p.turn_t == 0.0 and p.spr.animation == crouch_animation)
		p.script_in = Vector3(0, 0, 1)   # facing is 1 (last loop side)
		await physics_frame
		p.script_in = Vector3(-1, 1, 1)
		await physics_frame
		th.check(p.def.key + ": crouch + opposite side + jump slides toward the new side (0x830aec60 turns before the slide check)", p.facing == -1 and p.slide_t >= 0.0 and p.slide_vx < 0.0, "%d %f %f" % [p.facing, p.slide_t, p.slide_vx])
		p.queue_free()
		await physics_frame
	th.finish()
