# Debug render (not headless): godot --path godot --script res://tests/tools/majo_render.gd -- <out prefix>
# Witch (docs/enemies/majo.md): two copies (facing right and left) held in the float / cast / turn / death anims (several OPD frames each),
# then LIVE cycles: a full attack (fly + turn + 1.4 s cast hold + the orb on OPD frame 19), a full heal (zone on the floor below), then death
# (smoke bursts, floor slide, vanish) + 5 s; nothing may be left 5 s after.
extends SceneTree
var f := 0
var ms: Array = []
var ps: Array = []
var stage := Node2D.new()
var pre := "user://majo"
const FLOOR := 330.0
const XS := [300.0, 820.0]

func _make(pos: Vector2, facing: int, target: Node2D) -> EnemyWitch:
	var e := EnemyWitch.new()
	e.position = pos
	e.facing = facing
	e.is_solid = func(q: Vector2) -> bool: return q.y >= FLOOR or q.x <= -400.0 or q.x >= 1500.0
	e.on_se = func(_id: int, _p: Vector2) -> void: pass
	stage.add_child(e)
	e.setup("res://assets/enemies/majo", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/majo/enemy.json")), target)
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
		t.position = Vector2(XS[i] + (60.0 if i == 0 else -60.0), FLOOR - 20)
		stage.add_child(t)
		ps.append(t)
		var m := _make(Vector2(XS[i], 200.0), 1 if i == 0 else -1, t)
		ms.append(m)
	print("out: ", ProjectSettings.globalize_path(pre))

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _hold(frame: int) -> void:
	for m in ms:
		m.state = EnemyWitch.S_GONE
		m.show_frame(frame)

func _physics_process(_d: float) -> bool:
	f += 1
	# the exe spawns every majo facing left (Init never reads the set.dat flip); show the right-facing copy by turning it after the first frame
	if f == 5 and ms.size() == 2:
		ms[0].facing = 1
	# anims, several OPD frames each, both facings (the copies already face right / left)
	if f >= 20 and f < 20 + 12 * 16:
		var k := (f - 20) / 16
		var fr: int = [5, 9, 14, 15, 19, 20, 22, 24, 27, 28, 30, 33][k]
		if (f - 20) % 16 == 0:
			_hold(fr)
		if (f - 20) % 16 == 10:
			_snap("frame%02d" % fr)
	# live attack: target above-left of each witch, fly + turn + cast hold + orb on frame 19
	if f == 230:
		for i in 2:
			var m: EnemyWitch = ms[i]
			m.position = Vector2(XS[i], FLOOR - 80)
			ps[i].position = Vector2(XS[i] + (60.0 if i == 0 else -60.0), FLOOR - 20)
			m._update_aware()
			m._enter(EnemyWitch.S_CAST)
	if f == 300: _snap("cast_fly")
	if f == 460: _snap("cast_hold")     # within the 1.4 s hold
	if f == 620: _snap("cast_orb")      # after the orb leaves (frame 19)
	if f == 760: _snap("cast_end")
	# live heal: hurt both, then a heal zone on the floor below
	if f == 900:
		for m in ms:
			m.hp = 5.0
			m._on_hit_alive()
	if f == 1000: _snap("heal_zone")
	if f == 1160: _snap("heal_after")
	# death: smoke, slide, vanish, then 5 s
	if f == 1300:
		for m in ms:
			m.kill()
	if f == 1330: _snap("death_smoke")
	if f == 1420: _snap("death_slide")
	if f == 1700: _snap("death_vanish")
	if f == 2000:   # 5 s after the bodies are gone: nothing may be left
		_snap("end")
		var left := stage.get_children().filter(func(c): return c is FxSprite or c is EnemyWitchSparkle or (c is EnemyWitch and not c.removed)).size()
		print("left: ", left)
		return true
	return false
