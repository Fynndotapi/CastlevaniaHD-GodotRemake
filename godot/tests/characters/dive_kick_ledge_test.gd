extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	ProjectSettings.set_setting("gameplay/intentional_bugs/dive_kick_ledge_correction", true)
	for cid in CharacterRegistry.KITS:
		var kit := CharacterRegistry.kit(cid)
		if not kit.player_def().dive_kick: continue
		for side in [-1, 1]: await _run(cid, side)
	th.finish()

func _run(cid: int, side: int) -> void:
	var hit := StageHit.new()
	hit.w = 48; hit.h = 40; hit.data.resize(hit.w * hit.h * 2)
	var first := 10 if side < 0 else 20
	for tx in range(first, first + 10):
		for ty in range(22, 24): hit.set_grid_type(tx, ty, 3)
	for tx in hit.w: hit.set_grid_type(tx, 30, 3)
	var kit := CharacterRegistry.kit(cid)
	var p := Player.new()
	p.def = kit.player_def(); p.hit = hit; p.use_script = true
	root.add_child(p); kit.build(p, null, SaveData.new())
	p.set_physics_process(false)
	await physics_frame
	var label := p.def.key + " side " + str(side)
	# Chapter 6-sized gap: the normal two jumps plus an incoming kick must reach the 128 px ledge.
	_reset(p, side, 480.0, false)
	p.on_ground = true; p.air = Player.Air.NONE; p.air_jump_used = false; p.vel = Vector2.ZERO
	p.script_in = Vector3(0, 1, 0)
	p._physics_process(Player.DT)
	for tick in 90:
		if p.vel.y >= 0.0: break
		p._physics_process(Player.DT)
	p.script_in = Vector3.ZERO; p._physics_process(Player.DT)
	p.script_in = Vector3(0, 1, 0); p._physics_process(Player.DT)
	for tick in 90:
		if p.vel.y >= 0.0: break
		p._physics_process(Player.DT)
	p.script_in = Vector3(0, 0, 1); p._physics_process(Player.DT)
	p.script_in = Vector3(side, 1, 1); p._physics_process(Player.DT)
	th.check(label + ": two full jumps then kick reaches 128 px ledge", p.on_ground and p.position.y == 352, "pos=%s fy=%s air=%s kick=%s" % [p.position, p.fy, p.air, p.kick_vx])
	ProjectSettings.set_setting("gameplay/intentional_bugs/dive_kick_ledge_correction", false)
	_reset(p, side, 356.0, true)
	p._physics_process(Player.DT)
	th.check(label + ": disabled correction does not catch lip", not p.on_ground and p.fy > 352)
	ProjectSettings.set_setting("gameplay/intentional_bugs/dive_kick_ledge_correction", true)
	for gap in [4.0, 10.0]:
		_reset(p, side, 352.0 + gap, true)
		p._physics_process(Player.DT)
		th.check(label + ": kick catches lip gap " + str(gap), p.on_ground and p.position.y == 352)
		th.check(label + ": lifted body stays clear", not p._blocked(floori(p.fx), floori(p.fy)))
	_reset(p, side, 363.0, true)
	p._physics_process(Player.DT)
	th.check(label + ": cannot climb a taller wall", not p.on_ground and p.fy > 362)
	_reset(p, side, 356.0, false)
	for tick in 4: p._physics_process(Player.DT)
	th.check(label + ": ordinary airborne movement cannot catch the lip", not p.on_ground and p.fy > 352)
	var ceiling_column := 19 if side < 0 else 20
	hit.set_grid_type(ceiling_column, 20, 3)
	_reset(p, side, 356.0, true)
	p._physics_process(Player.DT)
	th.check(label + ": blocked headroom prevents the catch", not p.on_ground and p.fy > 352)
	p.queue_free()
	await physics_frame

func _reset(p: Player, side: int, y: float, kick: bool) -> void:
	p.fx = 327.0 if side < 0 else 312.0; p.fy = y; p.position = Vector2(p.fx, y)
	p.on_ground = false; p.land = 0; p.turn_t = 0.0; p.drop_y = -1
	p.air = Player.Air.KICK if kick else Player.Air.FALL
	p.air_t = 0.02; p.air_jump_used = true
	p.kick_vx = side * Player.KICK_VX if kick else 0.0
	p.air_mvx = side * Player.WALK; p.air_ax = 0.0
	p.vel = Vector2(0, Player.KICK_VY if kick else 1.0)
	p.gravity = 0.0 if kick else Player.GRAVITY
	p.script_in = Vector3(side, 0, 0); p.jump_held = false
