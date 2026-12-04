# Debug render (not headless): godot --path godot --script res://tests/tools/frank_render.gd -- <out prefix>
# The Creature (docs/enemies/frank.md): two copies (facing right and left) held in a representative OPD frame of every anim 0..25, then LIVE
# cycles: a full attack cycle (bolt held + running along the floor, cannon aimed + cannonball, a grab attempt, a leap), then the death (fade,
# chunk pieces + impact burst, scatter) + 5 s with extra late-death snapshots; nothing may be left 5 s after.
extends SceneTree
var f := 0
var ms: Array = []
var ps: Array = []
var stage := Node2D.new()
var pre := "user://frank"
const FLOOR := 336.0   # a StageHit floor row: the Creature is on the base terrain (BT-2f)
const XS := [300.0, 820.0]
var _t_gone := -1

# a representative OPD frame of each anim (0..25)
const ANIM_FRAMES := [0, 6, 64, 47, 49, 16, 15, 24, 28, 18, 33, 42, 54, 59, 67, 67, 71, 72, 76, 82, 86, 83, 79, 70, 91, 93]

func _make(pos: Vector2, facing: int, target: Node2D) -> EnemyCreature:
	var e := EnemyCreature.new()
	e.position = pos
	e.facing = facing
	e.hit = TestHarness.flat_floor(int(FLOOR), 100)
	e.is_solid = e.hit.point
	e.on_se = func(_id: int, _p: Vector2) -> void: pass
	stage.add_child(e)
	e.setup("res://assets/enemies/frank", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/frank/enemy.json")), target)
	e.spawn_shot = func(s: Node) -> void: stage.add_child(s)
	return e

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.35, 0.35, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.22, 0.2)
	fl.position = Vector2(-400, FLOOR)
	fl.size = Vector2(2000, 200)
	stage.add_child(fl)
	var cam := Camera2D.new()
	cam.position = Vector2(560, 230)
	cam.zoom = Vector2(1.0, 1.0)
	stage.add_child(cam)
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(XS[i] + (200.0 if i == 0 else -200.0), FLOOR)
		stage.add_child(t)
		ps.append(t)
		var m := _make(Vector2(XS[i], FLOOR), 1 if i == 0 else -1, t)
		ms.append(m)
	print("out: ", ProjectSettings.globalize_path(pre))

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _hold(frame: int) -> void:
	for m in ms:
		m.state = EnemyCreature.S_GONE
		m.arm.visible = false
		m.chunk.visible = false
		m.show_frame(frame)

func _live() -> void:
	for m in ms:
		if m.bolt != null and is_instance_valid(m.bolt):
			m.bolt.finish()
		m._reset()
		m._init_state()

func _physics_process(_d: float) -> bool:
	f += 1
	# every anim 0..25, one representative frame, both facings
	if f >= 20 and f < 20 + 26 * 14:
		var k := (f - 20) / 14
		if (f - 20) % 14 == 0:
			_hold(ANIM_FRAMES[k])
		if (f - 20) % 14 == 9:
			_snap("anim%02d_f%02d" % [k, ANIM_FRAMES[k]])
	var m0: EnemyCreature = ms[0]
	if f > 3800 and _t_gone < 0 and ms.all(func(m): return m.removed):
		_t_gone = f
	if _t_gone > 0 and f == _t_gone + 5:
		_snap("gone")
	match f:
		400:
			_live()
			for i in 2: ps[i].position = Vector2(XS[i] + (150.0 if i == 0 else -150.0), FLOOR)
		440: _snap("idle")
		# bolt: made at the hand, raised, launched, runs along the floor
		500:
			for i in 2: ps[i].position = Vector2(XS[i] + (120.0 if i == 0 else -120.0), FLOOR)
			for m in ms:
				if m.bolt != null and is_instance_valid(m.bolt):
					m.bolt.finish()   # the AI may already hold a bolt; the forced state below would orphan it (the exe never re-enters while holding)
				m.state = EnemyCreature.S_IDLE   # force a fresh entry (the AI may be in the bolt state already)
				m._go(EnemyCreature.S_BOLT)
		520: _snap("bolt_hold")
		600: _snap("bolt_raise")
		680: _snap("bolt_run")
		780: _snap("bolt_end")
		# cannon: up, aim, fire, ball, recoil
		860:
			for i in 2: ps[i].position = Vector2(XS[i] + (150.0 if i == 0 else -150.0), FLOOR - 60)
			_force(EnemyCreature.S_CANNON)
		880: _snap("cannon_up")
		940: _snap("cannon_aim")
		1040: _snap("cannon_fire")
		1120: _snap("cannon_ball")
		1180: _snap("cannon_recoil")
		1260: _snap("cannon_end")
		# grab attempt (no player body: the grab anim plays, no hold)
		1360:
			for i in 2: ps[i].position = Vector2(XS[i] + (54.0 if i == 0 else -54.0), FLOOR)
			_force(EnemyCreature.S_GRAB)
		1420: _snap("grab")
		# leap onto the player's floor
		1520:
			for i in 2: ps[i].position = Vector2(XS[i] + (150.0 if i == 0 else -150.0), FLOOR)
			for m in ms: m.landing_spot()
			_force(EnemyCreature.S_JUMP)
		1560: _snap("jump")
		1580: _snap("jump_apex")
		1595: _snap("jump_fall")
		1600: _snap("jump_air")
		1612: _snap("jump_touch")
		1700: _snap("jump_land")
		# death: fade (1.85..2.15 s), chunk effect (2.15..3.15 s), scatter pieces (3.15..4.15 s), then late snapshots
		2000:
			for m in ms: m.kill()
		2030: _snap("death_anim")
		2120: _snap("death_fade")
		2160: _snap("death_chunk")
		2195: _snap("death_scatter")
		2215: _snap("death_pieces1")
		2240: _snap("death_pieces2")
		2270: _snap("death_pieces3")
		2300: _snap("death_pieces4")
		2340: _snap("death_pieces5")
		2400: _snap("death_late1")
		2700: _snap("death_late2")
		3000: _snap("death_late3")
		3500: _snap("death_late4")
	if f == 3900:   # 5 s after the bodies are gone: nothing may be left
		_snap("end")
		var left := stage.get_children().filter(func(c): return c is FxSprite or c is FxBurst or c is CreatureChunk or (c is EnemyCreature and not c.removed)).size()
		print("left: ", left, " gone at frame ", _t_gone, " other nodes: ", stage.get_children().filter(func(c): return not (c is ColorRect or c is Camera2D or c is EnemyCreature or (c is Node2D and c.get_script() == null))).map(func(c): return "%s@%s" % [c.get_class() if c.get_script() == null else c.get_script().resource_path.get_file(), c.position]))
		return true
	return false

# A forced state while the AI holds a bolt would orphan it (the exe never leaves the bolt states while holding): end it first.
func _force(s: int) -> void:
	for m in ms:
		if m.bolt != null and is_instance_valid(m.bolt) and not m.bolt.launched:
			m.bolt.finish()
		# A forced entry while the AI is mid-leap would keep +0x11d = 0 and the climbing vel (the exe never enters a state from S_AIR): start from a clean ground state.
		m.exe_terrain.gravity_on = true
		m.vel = Vector2.ZERO
		m.state = EnemyCreature.S_IDLE
		m._go(s)
