extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	for cid in CharacterRegistry.KITS:
		await _run(cid)
	th.finish()

func _run(cid: int) -> void:
	var h := StageHit.new()
	h.w = 60; h.h = 40; h.data.resize(h.w * h.h * 2)
	for tx in h.w: h.set_grid_type(tx, 30, 3)
	var p := Player.new()
	var kit := CharacterRegistry.kit(cid)
	p.def = kit.player_def()
	var label := p.def.key
	p.hit = h; p.use_script = true
	p.fx = 480.0; p.fy = 480.0; p.position = Vector2(480, 480); p.on_ground = true
	root.add_child(p)
	kit.build(p, null, SaveData.new())
	await physics_frame
	var clean := true
	var kept := true
	var last_pos := 0.0
	for i in 16:
		var direction := -1 if i % 2 == 0 else 1
		p.script_in = Vector3(direction, 0, 0)
		await physics_frame
		await physics_frame   # the derived state 5 shows its anim one tick after the reversal
		var pos := p.spr.frame + p.spr.frame_progress
		if i == 0:
			clean = p.spr.animation == "a%03d" % p.def.opd_of(0x11) and p.spr.frame == 0
		else:   # exe: turn Update 0x830af638 re-enters state 5, the same anim keeps its clock (not restarted)
			kept = kept and p.spr.animation == "a%03d" % p.def.opd_of(0x11) and pos >= last_pos
		last_pos = pos
		for tick in 4: await physics_frame
		last_pos = p.spr.frame + p.spr.frame_progress
	th.check(label + ": first reversal starts the turn at frame zero", clean)
	th.check(label + ": a repeated reversal keeps the turn anim clock", kept)
	th.check(label + ": rapid turns do not crouch", not p.crouching and p._cin_t == 0.0)
	p.script_in = Vector3(1, 0, 0)
	for tick in 120: await physics_frame
	th.check(label + ": turn recovers into walking", p.exe_state == 3 and p.spr.animation == "a%03d" % p.def.opd_of(0xc))
	th.check(label + ": walk animation keeps playing", p._body.playing and p.spr.sprite_frames.get_animation_loop(p.spr.animation))
	p._play("a%03d" % Player.A_FALL)
	th.check(label + ": fall uses its own playback mode", p.spr.sprite_frames.get_animation_loop(p.spr.animation) == (p.def.mode_of(0x22) == 2))
	p._play("a%03d" % Player.A_DOUBLE_JUMP)
	th.check(label + ": double jump uses its own playback mode", p.spr.sprite_frames.get_animation_loop(p.spr.animation) == (p.def.mode_of(0x20) == 2))
	p.fx = 480.0; p.fy = 350.0; p.position = Vector2(480, 350)
	p.on_ground = false; p.land = 0; p.turn_t = 0.0
	p.air = Player.Air.DOUBLE; p.air_jump_used = true; p.air_t = 0.2
	p.jump_held = false; p.script_in = Vector3(1, 1, 1)
	await physics_frame
	th.check(label + ": dive kick respects character ability", (p.air == Player.Air.KICK) == p.def.dive_kick)
	p.queue_free()
	await physics_frame
