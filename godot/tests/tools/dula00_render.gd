# Debug render (not headless): godot --path godot --script res://tests/tools/dula00_render.gd -- <out prefix>
# Dullahan (docs/enemies/dula00.md): two copies (facing right and left) held in every skeleton anim 0..19 (a few steps each), then LIVE cycles:
# a full attack cycle (throw + head toss/roam, head attack + the Ghost Chaser, lunge, jump stab + ground blades), then the death (burning head,
# 20 pieces, fade) + 5 s; nothing may be left 5 s after.
extends SceneTree
var f := 0
var ms: Array = []
var ps: Array = []
var stage := Node2D.new()
var pre := "user://dula00"
const FLOOR := 336.0   # a row boundary: the base terrain (BT-6d) lands on this StageHit floor
const XS := [300.0, 820.0]
var _t_gone := -1

func _world() -> StageHit:
	var h := StageHit.new()
	h.w = 200
	h.h = (int(FLOOR) >> 4) + 8
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		for ty in range(int(FLOOR) >> 4, h.h):
			h.data[(ty * h.w + tx) * 2 + 1] = 3
	for ty in int(FLOOR) >> 4:   # a wall at x 1504: the blade run ends there (the old render's x >= 1500)
		h.data[(ty * h.w + 94) * 2 + 1] = 3
	return h

func _make(pos: Vector2, facing: int, target: Node2D) -> EnemyDullahan:
	var e := EnemyDullahan.new()
	e.position = pos
	e.facing = facing
	e.hit = _world()
	e.is_solid = e.hit.point
	e.on_se = func(_id: int, _p: Vector2) -> void: pass
	e.spawn_shot = func(s: Node) -> void: stage.add_child(s)
	stage.add_child(e)
	e.setup("res://assets/enemies/dula00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/dula00/enemy.json")), target)
	return e

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.4, 0.45)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.22, 0.2, 0.18)
	fl.position = Vector2(-600, FLOOR)
	fl.size = Vector2(2600, 200)
	stage.add_child(fl)
	var cam := Camera2D.new()
	cam.position = Vector2(560, 200)
	cam.zoom = Vector2(0.8, 0.8)
	stage.add_child(cam)
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(XS[i] + (200 if i == 0 else -200), FLOOR)
		stage.add_child(t)
		ps.append(t)
		ms.append(_make(Vector2(XS[i], FLOOR), 1 if i == 0 else -1, t))
	print("out: ", ProjectSettings.globalize_path(pre))

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _hold(anim: int, step: int) -> void:   # both copies: a still pose of the anim
	for i in 2:
		var m: EnemyDullahan = ms[i]
		m.state = EnemyDullahan.S_GONE
		m.position = Vector2(XS[i], FLOOR)
		m.jp.play(anim, false, step)

func _live() -> void:   # back to the real state machine, awake, the player ahead
	for i in 2:
		var m: EnemyDullahan = ms[i]
		m.position = Vector2(XS[i], FLOOR)
		m._init_state()
		m.awake = true

func _physics_process(_d: float) -> bool:
	f += 1
	# anims 0..19, three steps each (first, middle, last), 14 frames apart, both facings
	var n_anim: int = ms[0].jp.sk.anims.size()
	if f >= 20 and f < 20 + n_anim * 3 * 14:
		var k := (f - 20) / 14
		var anim := k / 3
		var n: int = ms[0].jp.sk.anims[anim].steps.size()
		var st: int = [0, n / 2, n - 1][k % 3]
		if (f - 20) % 14 == 0:
			_hold(anim, st)
		if (f - 20) % 14 == 8:
			_snap("anim%02d_step%d" % [anim, st])
	var m0: EnemyDullahan = ms[0]
	if f > 2200 and _t_gone < 0 and ms.all(func(m): return m.removed):
		_t_gone = f
	if _t_gone > 0 and f == _t_gone + 5:
		_snap("gone")
	match f:
		940:
			_live()
			for i in 2: ps[i].position = Vector2(XS[i] + (150 if i == 0 else -150), FLOOR)
		980: _snap("idle")
		1000:
			for i in 2: ps[i].position = Vector2(XS[i] + (120 if i == 0 else -120), FLOOR)   # within 200: wake
		1100: _snap("throw_start")
		1150: _snap("head_toss")
		1250: _snap("head_roam")
		# head attack -> ghost head
		1300:
			for m in ms: m._go(EnemyDullahan.S_HEAD_ATK)
		1400: _snap("head_recall")
		1500: _snap("ghost_head")
		1550: _snap("head_rest")
		# lunge
		1600:
			for m in ms: m._go(EnemyDullahan.S_LUNGE)
		1660: _snap("lunge_thrust")
		1750:
			for m in ms: m._go(EnemyDullahan.S_LUNGE_UP)
		1800: _snap("short_lunge")
		# jump stab -> ground blades
		1850:
			for m in ms: m._go(EnemyDullahan.S_JUMP)
		1900: _snap("jump_rise")
		1960: _snap("jump_stab")
		2000: _snap("ground_blades")
		2100: _snap("stuck_pull")
		# death: burning head, pieces, fade
		2200:
			for m in ms: m.kill()
		2220: _snap("death_burn0")
		2235: _snap("death_burn1")
		2250: _snap("death_burn")
		2270: _snap("death_neck")
		2300: _snap("death_pieces")
		2400: _snap("death_fade")
		2500: _snap("death_late1")
		2650: _snap("death_late2")
		2800: _snap("death_late3")
		2900: _snap("death_late4")
	if f == 3000:   # 5 s after the body is gone: nothing may be left
		_snap("end")
		var left := stage.get_children().filter(func(c): return c is FxSprite or c is FxBurst or (c is EnemyGroundBlade and not c.dead) or (c is EnemyGhostChaser and not c.dead) or (c is EnemyDullahan and not c.removed)).size()
		print("left: ", left, " gone at frame ", _t_gone)
		return true
	return false
