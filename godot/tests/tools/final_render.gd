# Debug render (not headless): godot --path godot --script res://tests/tools/final_render.gd -- <out prefix>
# Final Guard (docs/enemies/final.md): two copies (facing right / left) through every jnt anim 0..15, then the throw (mace afterimage in yellow; two flame pillars each, chaining
# left / right until the walls at x 40 / 760), the thrust (halberd regions drawn: yellow = guard, red = hurting), the swing (mace afterimage from step 7 to 11), the guard, and death (anim 11, 26
# pieces, smoke); nothing may be left after.
extends SceneTree
var f := 0
var ms: Array = []
var stage := Node2D.new()
var pre := "user://final"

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
	var cam := Camera2D.new()
	cam.position = Vector2(400, 230)
	cam.zoom = Vector2(1.4, 1.4)
	stage.add_child(cam)
	var p := Node2D.new()
	p.position = Vector2(400, 280)
	stage.add_child(p)
	for i in 2:
		var m := EnemyFinalGuard.new()
		m.position = Vector2(250 + 300 * i, 320)
		m.facing = 1 if i == 0 else -1
		m.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(m)
		m.setup("res://assets/enemies/final00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/final00/enemy.json")), p)
		m.hit = _floor_hit()   # BT-6f: the base terrain step needs the StageHit floor (y 320)
		m.is_solid = func(q: Vector2) -> bool: return q.y >= 320.0 or q.x <= 40.0 or q.x >= 760.0
		ms.append(m)

func _floor_hit() -> StageHit:
	var h := StageHit.new()
	h.w = 100
	h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		for ty in range(20, h.h):
			h.data[(ty * h.w + tx) * 2 + 1] = 3
	return h

var marks: Array = []
func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])
	var sh := stage.get_children().filter(func(c): return c is FinalGuardShot)
	if not sh.is_empty():
		print(n, ": pillars ", sh.size(), " first ", sh[0].position, " t ", sh[0].t, " scale ", sh[0].sx, " ", sh[0].sy, " visible ", sh[0].spr.texture != null)

func _boxes() -> void:   # region outlines (guard yellow, contact red) for the next snapshot
	for c in marks: c.queue_free()
	marks.clear()
	for m in ms:
		for b in m.guard_boxes():
			_mark(b, Color(1, 1, 0, 0.35))
		for b in m.contact_boxes():
			_mark(b, Color(1, 0, 0, 0.25))

func _mark(b: Rect2, c: Color) -> void:
	var r := ColorRect.new()
	r.position = b.position
	r.size = b.size
	r.color = c
	r.z_index = 100
	stage.add_child(r)
	marks.append(r)

func _physics_process(_d: float) -> bool:
	f += 1
	if f >= 20 and f < 20 + 16 * 40:
		var k := (f - 20) / 40
		if (f - 20) % 40 == 0:
			for i in 2:
				var m: EnemyFinalGuard = ms[i]
				m.state = EnemyFinalGuard.S_ROOM
				m.room = -99   # holds the room wait (no state change)
				m.entering = false
				m.position = Vector2(250 + 300 * i, 320)
				m._anim(k, true)
		if (f - 20) % 40 == 30:
			_snap("anim%02d" % k)
	if f > 1300 and f < 1500 and ms[0].trail.shown and f % 4 == 0:   # the swing's afterimage (steps 7..11)
		_snap("swing_after_%d" % f)
	if f > 1000 and f < 1300 and ms[0].trail.shown and f % 4 == 0:   # the thrust's afterimage (steps 6..9)
		_snap("thrust_after_%d" % f)
	match f:
		10: _snap("start")
		700:
			for m in ms:
				m.room = 1
				m._go(EnemyFinalGuard.S_THROW)
		790: _snap("throw")
		820: _snap("throw2")
		835: _snap("throw3")
		850: _snap("throw4")
		880: _snap("throw5")
		1000:
			for m in ms: m._go(EnemyFinalGuard.S_THRUST)
		1039: _boxes()
		1040: _snap("thrust")
		1069: _boxes()
		1070: _snap("thrust2")
		1080:
			for c in marks: c.queue_free()
			marks.clear()
		1300:
			for m in ms: m._go(EnemyFinalGuard.S_SWING)
		1500:
			for m in ms: m._go(EnemyFinalGuard.S_GUARD)
		1560: _snap("guard")
		1600:
			ms[0].position.x = 300.0
			ms[1].position.x = 500.0
			ms[0].room = 1
			ms[1].room = 1
			ms[0]._go(EnemyFinalGuard.S_FWD)
			ms[1]._go(EnemyFinalGuard.S_BACK)
		1650: _snap("walk")
		1700: _snap("walk2")
		2100:
			for m in ms: m.kill()
		2160: _snap("dead")
		2220: _snap("pieces")
		2300: _snap("pieces2")
		2700:
			print("left: ", stage.get_children().filter(func(c): return c is FxSprite or c is FinalGuardShot or (c is EnemyFinalGuard and not c.removed)).size())
			return true
	return false
