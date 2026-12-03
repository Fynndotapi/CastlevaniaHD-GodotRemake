# Observed PS3/RPCS3 behavior, Fynn's confirmed clips at 14.63 s and 19.35 s:
# an outgoing edge contact ends the kick without a landing pose or an upward bounce.
extends SceneTree
var th := TestHarness.new(self)
var p: Player

func _init() -> void:
	ProjectSettings.set_setting("gameplay/intentional_bugs/corner_boosts", true)
	for cid in CharacterRegistry.KITS:
		if CharacterRegistry.kit(cid).player_def().dive_kick:
			await _run(cid)
	th.finish()

func _run(cid: int) -> void:
	var h := StageHit.new()
	h.w = 48; h.h = 40; h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.set_grid_type(tx, 32, 3)
	for ty in [28, 29, 30, 31]:
		for tx in range(10, 20):
			h.set_grid_type(tx, ty, 3)
	var kit := CharacterRegistry.kit(cid)
	p = Player.new(); p.def = kit.player_def(); p.hit = h; p.use_script = true
	root.add_child(p)
	kit.build(p, null, SaveData.new())
	await physics_frame
	print("Corner boost checks: ", p.def.key)
	# Right edge ends at x=319. After the kick's horizontal step only its rear edge touches.
	for direction in [1, -1]:
		var x := 317.0 if direction == 1 else 162.0
		_reset(x, direction)
		await physics_frame
		th.check("edge %d: exits kick airborne" % direction, not p.on_ground and p.air == Player.Air.FALL)
		th.check("edge %d: no landing lock" % direction, p.land == 0)
		th.check("edge %d: no upward launch" % direction, p.vel.y >= 0.0)
		th.check("edge %d: jump available after contact" % direction, not p.air_jump_used)
		var start := p.fx
		for i in 6: await physics_frame
		th.check_near("edge %d: carries kick speed" % direction, (p.fx - start) * direction, 26.0, 0.1)
		th.check("edge %d: remains clear of geometry" % direction, not p._blocked(floori(p.fx), floori(p.fy)))
		for i in 26: await physics_frame
		th.check("edge %d: lands on lower floor" % direction, p.on_ground and p.position.y == 512)
	ProjectSettings.set_setting("gameplay/intentional_bugs/corner_boosts", false)
	_reset(317.0, 1)
	await physics_frame
	th.check("disabled: edge kick lands normally", p.on_ground and p.land != 0)
	ProjectSettings.set_setting("gameplay/intentional_bugs/corner_boosts", true)
	# A supported kick must still land; the boost must not apply to the middle of the platform.
	_reset(240.0, 1)
	await physics_frame
	th.check("flat top: normal landing", p.on_ground and p.air == Player.Air.NONE and p.land != 0)
	# One-way platforms retain their existing landing behavior.
	for tx in range(10, 20): h.set_grid_type(tx, 28, 1)
	_reset(317.0, 1)
	await physics_frame
	th.check("one-way edge: normal landing", p.on_ground and p.land != 0)
	for tx in range(10, 20): h.set_grid_type(tx, 28, 3)
	# A side impact lower than the top must still block, not become a boost.
	_reset(325.0, -1)
	p.fy = 460.0; p.position.y = p.fy
	var wall_x := p.fx
	await physics_frame
	th.check("side wall: cannot pass into platform", p.fx >= wall_x - 1.0 and not p._blocked(floori(p.fx), floori(p.fy)))
	for ty in [28, 29, 30, 31]:
		for tx in range(10, 20): h.set_grid_type(tx, ty, 0)
	var mover := StageMover.new()
	mover.w = 160.0; mover.position = Vector2(240, 448)
	root.add_child(mover); h.movers.append(mover)
	for direction in [1, -1]:
		_reset(317.0 if direction > 0 else 162.0, direction)
		await physics_frame
		th.check("one-way mover corner %s" % direction, not p.on_ground and p.air == Player.Air.FALL)
	mover.queue_free()
	p.queue_free()
	await physics_frame

func _reset(x: float, direction: int) -> void:
	p.fx = x; p.fy = 441.0; p.position = Vector2(p.fx, p.fy)
	p.on_ground = false; p.land = 0; p.land_t = 0.0
	p.slide_t = -1.0; p.dash_t = -1.0
	p.air = Player.Air.KICK; p.air_t = 0.05; p.air_jump_used = true
	p.kick_vx = direction * Player.KICK_VX; p.kick_bounced = false
	p.air_mvx = 0.0; p.air_ax = 0.0; p.vel = Vector2(0, Player.KICK_VY); p.gravity = 0.0
	p.script_in = Vector3(direction, 0, 0); p.jump_held = false
