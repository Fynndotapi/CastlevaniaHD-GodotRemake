extends SceneTree
var th := TestHarness.new(self)
var p: Player
var m: TestFloor

class TestFloor extends StageMover:
	var step_y := 0.0
	func step(_dt: float) -> void: position.y += step_y

func _init() -> void:
	for cid in CharacterRegistry.KITS:
		await _run(cid)
	th.finish()

func _run(cid: int) -> void:
	var hit := StageHit.new()
	hit.w = 48; hit.h = 40; hit.data.resize(hit.w * hit.h * 2)
	m = TestFloor.new(); m.w = 160.0; m.h = 8.0
	m.position = Vector2(240, 448)
	root.add_child(m); hit.movers.append(m)
	var kit := CharacterRegistry.kit(cid)
	p = Player.new(); p.def = kit.player_def(); p.hit = hit; p.use_script = true
	root.add_child(p); kit.build(p, null, SaveData.new())
	p.set_physics_process(false)
	await physics_frame
	var label := p.def.key + ": "
	for edge_x in [156.9, 323.9]:
		_reset(edge_x, 448.0, 1.0); m.step_y = 0.0
		m.update(Player.DT, [p]); p._physics_process(Player.DT)
		th.check(label + "barely overlapping feet row lands " + str(edge_x), p.on_ground)
		_reset(edge_x, 448.6, 0.0)
		m.position.y = 448.2; m.step_y = -0.5
		m.update(Player.DT, [p]); p._physics_process(Player.DT)
		th.check(label + "fractional rising edge lands " + str(edge_x), p.on_ground)
	for outside_x in [155.99, 324.0]:
		_reset(outside_x, 448.0, 1.0); m.step_y = 0.0
		m.update(Player.DT, [p]); p._physics_process(Player.DT)
		th.check(label + "outside edge stays airborne " + str(outside_x), not p.on_ground)
	_reset(240, 447, 0)
	m.step_y = -2.0; m.update(Player.DT, [p]); p._physics_process(Player.DT)
	th.check(label + "rising top catches feet between row probes", p.on_ground and p.fy == 446.0)
	m.update(Player.DT, [p]); p._physics_process(Player.DT)
	th.check(label + "new rider is carried upward", p.on_ground and p.fy == 444.0)
	_reset(240, 455, -200)
	m.update(Player.DT, [p]); p._physics_process(Player.DT)
	th.check(label + "can jump through from below", not p.on_ground)
	_reset(240, 447, -290)
	m.update(Player.DT, [p]); p._physics_process(Player.DT)
	th.check(label + "faster upward jump stays clear", not p.on_ground and p.fy < 446.0)
	_reset(240, 447, 0); p.drop_y = 448
	m.update(Player.DT, [p]); p._physics_process(Player.DT)
	th.check(label + "intentional drop ignores rising top", not p.on_ground)
	p.queue_free(); m.queue_free()
	await physics_frame

func _reset(x: float, y: float, vy: float) -> void:
	m.position = Vector2(240, 448); m.step_y = -2.0
	p.hit.invalidate_movers()
	p.fx = x; p.fy = y; p.position = Vector2(x, y)
	p.on_ground = false; p.air = Player.Air.FALL
	p.land = 0; p.turn_t = 0.0; p.drop_y = -1
	p.vel = Vector2(0, vy); p.gravity = Player.GRAVITY
	p.kick_vx = 0.0; p.air_mvx = 0.0; p.air_ax = 0.0
	p.script_in = Vector3.ZERO; p.jump_held = false
