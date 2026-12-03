extends SceneTree
var th := TestHarness.new(self)

class EndlagSkill extends CharacterSkill:
	var running := true
	func busy() -> bool: return running

func _init() -> void:
	GameInput.setup(); GameInput.menu_mode = 1
	for cid in CharacterRegistry.KITS: await _run(cid)
	th.finish()

func _run(cid: int) -> void:
	var kit := CharacterRegistry.kit(cid)
	var h := StageHit.new()
	h.w = 60; h.h = 40; h.data.resize(h.w * h.h * 2)
	for tx in h.w: h.set_grid_type(tx, 30, 3)
	var world := Node2D.new()
	root.add_child(world)
	var p := Player.new()
	p.def = kit.player_def(); p.hit = h; p.use_script = true
	world.add_child(p); kit.build(p, null, SaveData.new())
	p.soul.world = world
	p.set_physics_process(false); p.attack.set_physics_process(false); p.soul.set_physics_process(false)
	await physics_frame
	var a := p.attack
	for posture in ["stand", "crouch", "air"]:
		a.cancel(); p.soul.cancel(); a.cooldowns = [0.0, 0.0]
		_reset(p, posture)
		a.request()
		var primary_cast := not a.attacking and p.soul.cast_busy()   # Maria's X attack is a Doves cast.
		th.check(p.def.key + " " + posture + ": primary attack starts", a.attacking or primary_cast)
		var locked := true
		var saw_busy := false
		var open_turn := false
		for tick in 240:
			if not a.attacking and not p.soul.cast_busy(): break
			if posture == "crouch" and p.def.key == "Alucard" and tick == 5: a.busy_open = true; a.lock_t = 0.0   # force the busy-dropped window (the default weapon never opens)
			var busy := p.soul.cast_busy() or not a.press_open()
			saw_busy = saw_busy or busy
			p.script_in = Vector3(-1, 0, 1 if posture == "crouch" else 0)
			p._physics_process(Player.DT)
			if busy and not open_turn: locked = locked and p.facing == 1
			elif posture == "crouch" and a.attacking and p.facing == -1: open_turn = true   # Alucard 0x8301c498: crouch swing turns once press_open
			if primary_cast: p.soul._cast_step(Player.DT)
			else: a._physics_process(Player.DT)
		th.check(p.def.key + " " + posture + ": swing/endlag cannot turn", saw_busy and locked)
		if posture == "crouch" and p.def.key == "Alucard":
			th.check("alucard crouch swing turns once busy drops", open_turn)
		th.check(p.def.key + " " + posture + ": attack ends", not a.attacking and not p.soul.cast_busy())
		p.script_in = Vector3(-1, 0, 0)   # Release crouch: free crouch turning is a separate PR.
		p._physics_process(Player.DT)
		th.check(p.def.key + " " + posture + ": turns after endlag", p.facing == -1)
	for posture in ["stand", "air"]:
		a.cancel(); p.soul.cancel()
		_reset(p, posture)
		# Exercise the shared cast state even when this kit has no spell equipped by default.
		p.soul._start_cast(); p.soul.cast_opd = p.def.opd_of(0x22); p.soul.cast_ticks = 12.0
		var locked := true
		for tick in 12:
			p.script_in = Vector3(-1, 0, 0)
			p._physics_process(Player.DT)
			locked = locked and p.facing == 1
			p.soul._cast_step(Player.DT)
		th.check(p.def.key + " " + posture + ": cast/endlag cannot turn", locked)
		p._physics_process(Player.DT)
		th.check(p.def.key + " " + posture + ": turns after cast ends", not p.soul.cast_busy() and p.facing == -1)
	_reset(p, "air")
	var original_skill := p.skill
	var endlag_skill := EndlagSkill.new()
	p.add_child(endlag_skill); p.skill = endlag_skill
	p.script_in = Vector3(-1, 0, 0); p._physics_process(Player.DT)
	th.check(p.def.key + ": skill busy does not hold the facing lock (skills run their own states)", p.facing == -1)
	p.skill = original_skill
	world.queue_free()
	await physics_frame

func _reset(p: Player, posture: String) -> void:
	p.fx = 480.0; p.fy = 300.0 if posture == "air" else 480.0
	p.position = Vector2(p.fx, p.fy); p.on_ground = posture != "air"
	p.air = Player.Air.FALL if posture == "air" else Player.Air.NONE
	p.facing = 1; p.land = 0; p.turn_t = 0.0; p.drop_y = -1
	p.vel = Vector2.ZERO; p.gravity = 0.0
	p.air_mvx = 0.0; p.air_ax = 0.0
	p.script_in = Vector3(0, 0, 1 if posture == "crouch" else 0)
	p._physics_process(Player.DT)
