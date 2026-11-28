# Debug render (not headless): godot --path godot --script res://tests/tools/pros_render.gd -- <out prefix>
# With a second user arg "sheet": a contact sheet of every OPD anim (0..20) at its middle frame, facing left (row 1) and right (row 2),
# plus the cloaked walk (dust part 4) and a dropped cleaner (part 3).
# Persephone (docs/enemies/pros.md): two copies (facing right / left) forced into the long charge (k 3) on a gray background, saved
# during the dash (afterimage trail) and after a kill at 0.3 / 1.2 / 2.4 / 5 s (death piece emitter; nothing may be left at 5 s).
extends SceneTree
var f := 0
var ps: Array = []
var stage := Node2D.new()
var pre := "user://pros"
var sheet := false
var grid: Array = []

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	sheet = a.size() > 1 and a[1] == "sheet"
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1, 1) if sheet else Vector2(2, 2)
	root.add_child(stage)
	if sheet:
		_make_sheet()
		return
	for i in 2:
		var t := Node2D.new()
		t.position = Vector2(150 + 350 * i + (60 if i == 0 else -60), 200)
		stage.add_child(t)
		var p := EnemyPersephone.new()
		p.position = Vector2(150 + 350 * i, 200)
		p.facing = 1 if i == 0 else -1
		p.cloaked = false
		stage.add_child(p)
		p.setup("res://assets/enemies/pros", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/pros/enemy.json")), t)
		ps.append(p)

func _make_sheet() -> void:
	var t := Node2D.new()
	t.position = Vector2(-5000, 0)
	stage.add_child(t)
	for row in 3:
		for a in 21:
			var p := EnemyPersephone.new()
			p.position = Vector2(70 + 90 * (a % 11), 130 + 150 * row + 330 * (a / 11) * (1 if row < 2 else 0))
			if row == 2:
				if a > 1: break
				p.position = Vector2(70 + 200 * a, 780)
			p.facing = -1 if row != 1 else 1
			p.cloaked = row == 2 and a == 0
			stage.add_child(p)
			p.setup("res://assets/enemies/pros", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/pros/enemy.json")), t)
			grid.append([p, a, row])

func _sheet_frame() -> bool:
	if f == 5:
		for g in grid:
			var p: EnemyPersephone = g[0]
			p.state = 99
			p.vel = Vector2.ZERO
			if g[2] == 2:   # cloaked walk with dust / dropped cleaner
				p._start(12 if g[1] == 0 else 0)
				p._part(4, 20, true) if g[1] == 0 else p._drop_cleaner()
			else:
				p._start(g[1])
				var n: int = p.sf.get_frame_count("a%03d" % g[1])
				p.spr.pause()
				p.spr.frame = n / 2
	if f == 20:
		_snap("sheet")
		return true
	return false

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if sheet:
		return _sheet_frame()
	for p in ps:
		if is_instance_valid(p) and not p.removed:
			p.position.y = 200.0
	if f == 10:
		for p in ps:   # state 8 picked k 3: anim 15 at half speed, then 11 starts the trail and the 200 px/s dash
			p.k = 3
			p.speed = EnemyPersephone.SPEED_LONG_DASH
			p._start(15, true, 0.5)
			p.state = EnemyPersephone.S_CHARGE
	for p in ps:
		if is_instance_valid(p) and p.state == EnemyPersephone.S_DASH and not p.has_meta("snap"):
			p.set_meta("snap", f)
	if ps[0].has_meta("snap") and f == int(ps[0].get_meta("snap")) + 8:
		_snap("dash")
		print(ps.map(func(p): return [p.facing, p.vel.x, p.position.x, p.target.position.x, p.state]))
	if f == 400:
		for p in ps: p.kill()
	match f - 400:
		18: _snap("dead03")
		72: _snap("dead12")
		144: _snap("dead24")
		300: _snap("dead50"); return true
	return false
