# Debug render (not headless): godot --path godot --script res://tests/tools/treant_render.gd -- <out prefix>
# Treant (docs/enemies/ent.md): two copies (facing right and left) held in every jnt anim 0..5, then LIVE cycles: walk forward (dust), walk back,
# club swing A and swing B (with the swing-B dust), then death (smoke bursts at the joints, leaves, pieces fall and fade); nothing may be left 5 s after.
# Red cross = the exe object point (root joint, ep()), yellow = the hurt boxes (even / odd pts8 half), blue = the floor line.
extends SceneTree
var f := 0
var ms: Array = []
var ps: Array = []
var stage := Node2D.new()
var pre := "user://treant"
const FLOOR := 320.0   # a StageHit floor row: the Treant is on the base terrain (BT-6)
const XS := [300.0, 820.0]
var _t_pieces := -1
var _t_gone := -1

class Ov extends Node2D:
	var ms: Array = []
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		for m in ms:
			if m.removed:
				continue
			var e: Vector2 = m.ep()
			draw_line(e + Vector2(-6, 0), e + Vector2(6, 0), Color.RED, 2.0)
			draw_line(e + Vector2(0, -6), e + Vector2(0, 6), Color.RED, 2.0)
			draw_line(Vector2(m.position.x - 40, FLOOR), Vector2(m.position.x + 40, FLOOR), Color.BLUE, 1.0)
			for b in m.hurt_boxes():
				draw_rect(b, Color(1, 1, 0, 0.9), false, 1.0)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.25, 0.3)
	fl.position = Vector2(-600, FLOOR)
	fl.size = Vector2(2600, 200)
	stage.add_child(fl)
	var cam := Camera2D.new()
	cam.position = Vector2(560, 230)
	cam.zoom = Vector2(1.0, 1.0)
	stage.add_child(cam)
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(XS[i] + (200 if i == 0 else -200), FLOOR - 40)
		stage.add_child(t)
		ps.append(t)
		var m := EnemyTreant.new()
		m.position = Vector2(XS[i], FLOOR - 25.0)
		m.facing = 1 if i == 0 else -1
		m.hit = TestHarness.flat_floor(int(FLOOR), 100)
		m.is_solid = m.hit.point
		m.on_se = func(_id: int, _p: Vector2) -> void: pass
		stage.add_child(m)
		m.setup("res://assets/enemies/ent00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/ent00/enemy.json")), t)
		ms.append(m)
	var ov := Ov.new()
	ov.ms = ms
	ov.z_index = 4000
	stage.add_child(ov)
	print("out: ", ProjectSettings.globalize_path(pre))

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _hold(anim: int, step: int) -> void:   # both copies: a still pose of the anim
	for i in 2:
		var m: EnemyTreant = ms[i]
		m.state = EnemyTreant.S_GONE
		m.position = Vector2(XS[i], FLOOR)
		m.jp.play(anim, false, step)
		m.jp.speed = 0.0

func _live() -> void:   # back to the real state machine, awake, next to the player
	for i in 2:
		var m: EnemyTreant = ms[i]
		m.jp.speed = 1.0
		m.position = Vector2(XS[i], FLOOR - 25.0)
		m._init_state()
		m.latched = true

func _target_ahead(dx: float) -> void:
	for i in 2:
		var m: EnemyTreant = ms[i]
		ps[i].position = m.ep() + Vector2(dx * m.facing, 0)

func _physics_process(_d: float) -> bool:
	f += 1
	# anims 0..5, three steps each (first, middle, last), 16 frames apart
	if f >= 20 and f < 20 + 18 * 16:
		var k := (f - 20) / 16
		var anim := k / 3
		var n: int = ms[0].jp.sk.anims[anim].steps.size()
		var st: int = [0, n / 2, n - 1][k % 3]
		if (f - 20) % 16 == 0:
			_hold(anim, st)
		if (f - 20) % 16 == 10:
			_snap("anim%d_step%d" % [anim, st])
	var m0: EnemyTreant = ms[0]
	if m0.state == EnemyTreant.S_PIECES and _t_pieces < 0: _t_pieces = f
	if m0.state == EnemyTreant.S_GONE and f > 800 and _t_gone < 0: _t_gone = f
	if _t_pieces > 0 and f == _t_pieces + 25: _snap("pieces_fly")
	if _t_pieces > 0 and f == _t_pieces + 75: _snap("pieces_land")
	if _t_gone > 0 and f == _t_gone + 5: _snap("gone")
	match f:
		330:
			_live()
		400: _snap("idle_live")
		420:
			for m in ms: m._enter(EnemyTreant.S_FWD)
		470: _snap("walk_fwd")
		560: _snap("walk_dust")     # 0.9..1.0 s window
		700:
			for m in ms: m._enter(EnemyTreant.S_BACK)
		760: _snap("walk_back")
		900:
			for m in ms: m._enter(EnemyTreant.S_ATK_A)
		960: _snap("swing_a_mid")
		1010: _snap("swing_a_hit")
		1250:
			for m in ms: m._enter(EnemyTreant.S_ATK_B)
		1320: _snap("swing_b_up")
		1400: _snap("swing_b_hit")
		1430: _snap("swing_b_dust")
		1700:
			for m in ms: m.kill()
		1740: _snap("death_start")
		1800: _snap("death_smoke")
		1860: _snap("death_leaves")
	if f == 2300:   # 5 s after the body is gone: nothing may be left
		_snap("end")
		var left := stage.get_children().filter(func(c): return c is FxSprite or c is FxBlob or c is FxBurst or (c is EnemyTreant and not c.removed)).size()
		print("left: ", left, " gone at frame ", _t_gone, " pieces at ", _t_pieces)
		return true
	return false
