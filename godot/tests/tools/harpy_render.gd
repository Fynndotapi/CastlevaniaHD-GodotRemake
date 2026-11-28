# Debug render (not headless): godot --path godot --script res://tests/tools/harpy_render.gd -- <out prefix>
# Harpy (docs/enemies/harpy.md): two copies (facing right and left) held in a representative frame of every body anim 0..8, then LIVE
# cycles: a full hover/roll cycle (the loop-end attack roll), the kick dive, the knife throw + the knife's bounce on a hit, the three
# Featherblades, then the death (15 death feathers + the trail) + 5 s with extra late-death snapshots; nothing may be left 5 s after.
extends SceneTree
var f := 0
var ms: Array = []
var ps: Array = []
var stage := Node2D.new()
var pre := "user://harpy"
const XS := [340.0, 860.0]
var _t_gone := -1

# a representative OPD frame of each body anim (0..8)
const ANIM_FRAMES := [0, 2, 6, 7, 10, 12, 14, 15, 18]

func _make(pos: Vector2, facing: int, target: Node2D) -> EnemyHarpy:
	var e := EnemyHarpy.new()
	e.position = pos
	e.facing = facing
	e.room_at = func(_p: Vector2) -> int: return 0
	stage.add_child(e)
	e.spawn_shot = func(s: Node) -> void: stage.add_child(s)
	e.setup("res://assets/enemies/harpy", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/harpy/enemy.json")), target)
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
	var cam := Camera2D.new()
	cam.position = Vector2(600, 320)
	cam.zoom = Vector2(1.0, 1.0)
	stage.add_child(cam)
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(XS[i] + (200.0 if i == 0 else -200.0), 300)
		stage.add_child(t)
		ps.append(t)
		var m := _make(Vector2(XS[i], 300), 1 if i == 0 else -1, t)
		ms.append(m)
	print("out: ", ProjectSettings.globalize_path(pre))

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _hold(frame: int) -> void:
	for m in ms:
		m.state = EnemyHarpy.S_GONE
		m.show_frame(frame)

func _live() -> void:
	for m in ms:
		m._reset()
		m._init_state()

func _physics_process(_d: float) -> bool:
	f += 1
	# every body anim 0..8, one representative frame, both facings
	if f >= 20 and f < 20 + 9 * 14:
		var k := (f - 20) / 14
		if (f - 20) % 14 == 0:
			_hold(ANIM_FRAMES[k])
		if (f - 20) % 14 == 9:
			_snap("anim%02d_f%02d" % [k, ANIM_FRAMES[k]])
	var m0: EnemyHarpy = ms[0]
	if f > 4000 and _t_gone < 0 and ms.all(func(m): return m.removed):
		_t_gone = f
	if _t_gone > 0 and f == _t_gone + 5:
		_snap("gone")
	match f:
		200:
			_live()
			for i in 2: ps[i].position = Vector2(XS[i] + (120.0 if i == 0 else -120.0), 300)
		220: _snap("patrol")
		300: _snap("patrol_flap")
		# hover + the loop-end attack roll (kick / knife / feathers over several loops)
		400:
			for i in 2: ps[i].position = Vector2(XS[i] + (80.0 if i == 0 else -80.0), 300)
			for m in ms: m.state = EnemyHarpy.S_HOVER; m.sub = 1
		440: _snap("hover")
		560: _snap("hover_low")
		# kick dive
		760:
			for i in 2: ps[i].position = Vector2(XS[i] + (60.0 if i == 0 else -60.0), 300)
			for m in ms: m.state = EnemyHarpy.S_KICK; m.sub = 0
		790: _snap("kick_rise")
		850: _snap("kick_dive")
		900: _snap("kick_end")
		# knife: approach, tilt back, full turn, throw
		1000:
			for i in 2: ps[i].position = Vector2(XS[i] + (80.0 if i == 0 else -80.0), 300)
			for m in ms: m.has_knife = true; m.state = EnemyHarpy.S_KNIFE; m.sub = 0
		1040: _snap("knife_rise")
		1110: _snap("knife_tilt")
		1180: _snap("knife_turn")
		1230: _snap("knife_throw")
		# the knife's bounce: hit the flying knife so it bounces (state 3)
		1280:
			for k in stage.get_children().filter(func(c): return c is EnemyHarpyKnife and not c.dead):
				k.on_player_hit()
		1300: _snap("knife_bounce")
		1360: _snap("knife_bounce_fall")
		# feathers: rise, then the three Featherblades
		1500:
			for i in 2: ps[i].position = Vector2(XS[i] + (90.0 if i == 0 else -90.0), 300)
			for m in ms: m.state = EnemyHarpy.S_FEATHER; m.sub = 0
		1560: _snap("feather_rise")
		1700: _snap("feathers_shot")
		1800: _snap("feathers_fly")
		# death: 15 feathers burst + trail, fade, spin
		2100:
			for m in ms: m.kill()
		2120: _snap("death_pop")
		2140: _snap("death_feathers")
		2190: _snap("death_trail")
		2300: _snap("death_fade")
		2400: _snap("death_late1")
		2700: _snap("death_late2")
		3000: _snap("death_late3")
		3500: _snap("death_late4")
	if f == 4100:   # 5 s after the bodies are gone: nothing may be left
		_snap("end")
		var left := stage.get_children().filter(func(c): return c is EnemyHarpyFeather or c is EnemyHarpyKnife or c is EnemyFeatherblade or (c is EnemyHarpy and not c.removed)).size()
		print("left: ", left, " gone at frame ", _t_gone)
		return true
	return false
