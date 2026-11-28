# Debug render (not headless): godot --path godot --script res://tests/tools/gergoth_states_render.gd -- <out prefix>
# Gergoth (docs/enemies/gergoth.md): both facings through walk, turn, jump, roar, the state 6 beam, the laser, vacuum + bite, organ lash, slide, sleep,
# then the death with 5 s after it (nothing may be left on the stage). One contact sheet per facing (<prefix>_r.png / _l.png) and <prefix>_death.png.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
const FLOOR_Y := 1968.0   # the arena bottom floor (the rock list after the fall lies on y 1968)
const GX := 3300.0
const DIR := "res://assets/enemies/boss_fafni_00"
# [label, state, tick to capture]
const SHOTS := [["walk", 0, 60], ["turn idle", 1, 30], ["turn OPD", 1, 110], ["turn done", 1, 160], ["jump", 2, 135], ["roar", 5, 100], ["state6 beam", 6, 150], ["laser", 8, 235],
	["vacuum", 10, 220], ["bite", 10, 330], ["lash", 16, 340], ["slide", 17, 330], ["sleep", 3, 100], ["laser angled", -8, 235],
	["legs off", -100, 12], ["legs off turn", -103, 110], ["rocks lying", -101, 10], ["rocks thrown", -102, 25]]
var pre := "user://gergoth"
var stage := Node2D.new()
var g: EnemyGergoth
var pl: Node2D
var shots: Array = []
var step := 0       # index in the plan
var face := 1
var t := 0
var sheet: Image
var tile_i := 0
var phase := "setup"   # setup, run, death, after
var sheets: Array = []

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.4, 0.4)
	bg.size = Vector2(9000, 4000)
	bg.position = Vector2(0, 0)
	bg.z_index = -4000
	stage.add_child(bg)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.2, 0.2)
	fl.position = Vector2(2000, FLOOR_Y)
	fl.size = Vector2(3000, 200)
	fl.z_index = -10
	stage.add_child(fl)
	stage.position = Vector2(576.0 - GX, 550.0 - FLOOR_Y)
	root.add_child(stage)

func _spawn(f: int) -> void:
	if g != null and is_instance_valid(g):
		g.queue_free()
		pl.queue_free()
	for s in shots:
		if is_instance_valid(s):
			s.queue_free()
	shots.clear()
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(GX + f * 230.0, FLOOR_Y)
	stage.add_child(pl)
	g = EnemyGergoth.new()
	g.position = Vector2(GX, FLOOR_Y)
	g.facing = f
	g.is_solid = func(q: Vector2) -> bool: return q.y >= FLOOR_Y
	g.spawn_shot = func(s) -> void:
		shots.append(s)
		stage.add_child(s)
	stage.add_child(g)
	g.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)

func _force() -> void:
	var s: int = SHOTS[step][1]
	if s == -8:
		g.angled = true
		g.facing = face
		g._place_sprite()
		g._enter(EnemyGergoth.S_LASER)
		return
	if s == EnemyGergoth.S_ASLEEP:
		g._enter(EnemyGergoth.S_ASLEEP)
		return
	if s == -100:
		g._break_legs()
		g._enter(EnemyGergoth.S_IDLE)
		return
	if s == -103:   # the legs-broken turn: OPD anim 2
		g._enter(EnemyGergoth.S_TURN)
		return
	if s == -101 or s == -102:
		g._enter(EnemyGergoth.S_IDLE)
		g.rocks.spawn(g.position + g.jp.joint_pos(10), g.facing)
		if s == -102:
			g.rocks.launch_floor(g.position + g.jp.joint_pos(10))
			g.rocks.launch_held(g.facing)
		return
	if s == EnemyGergoth.S_TURN or s == EnemyGergoth.S_SLIDE:
		g.facing = face
	g._enter(s)
	if s == EnemyGergoth.S_SLIDE:
		g.jb_vx = 0.0

func _snap(label: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var o := stage.position + g.position
	var r := Rect2i(int(o.x) - 320, int(o.y) - 300, 640, 360)
	var tile := img.get_region(r)
	tile.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	sheet.blit_rect(tile, Rect2i(0, 0, 320, 180), Vector2i((tile_i % 4) * 320, (tile_i / 4) * 180))
	tile_i += 1
	var lf := FileAccess.open(pre + ".progress.txt", FileAccess.READ_WRITE if FileAccess.file_exists(pre + ".progress.txt") else FileAccess.WRITE)
	lf.seek_end()
	lf.store_line("tile %d %s state %d anim %d shots %d facing %d flip %s bubbles %d" % [tile_i, label, g.state, g.jp.anim, shots.size(), g.facing, str(g.jp.flip), g.bubbles.size()])
	lf.close()
	print("tile ", tile_i, " ", label, " state ", g.state, " anim ", g.jp.anim, " shots ", shots.size())

func _physics_process(_d: float) -> bool:
	t += 1
	if phase == "setup":
		if t == 1:
			_spawn(face)
			sheet = Image.create(1280, 900, false, Image.FORMAT_RGBA8)
			tile_i = 0
			step = 0
		if t == 4:
			phase = "run"
			t = 0
			_force()
		return false
	if phase == "run":
		if t == SHOTS[step][2]:
			_snap(SHOTS[step][0])
			step += 1
			if step >= SHOTS.size():
				sheet.save_png("%s_%s.png" % [pre, "r" if face == 1 else "l"])
				if face == 1:
					face = -1
					phase = "setup"
					t = 0
				else:
					phase = "death"
					face = 1
					t = 0
					_spawn(1)
					sheet = Image.create(1280, 180, false, Image.FORMAT_RGBA8)
					tile_i = 0
			else:
				t = 0
				# a new forced state from a clean stand: reset the position / shots
				for s in shots:
					if is_instance_valid(s):
						s.queue_free()
				shots.clear()
				g.position = Vector2(GX, FLOOR_Y)
				g.vel = Vector2.ZERO
				g.hbeam = null
				g.lash_on = false
				g.facing = face
				g._place_sprite()
				_force()
		return false
	if phase == "death":
		if t == 4:
			g.broken = true
			g.hp = 1.0
			g.receive_hit(100.0)
		if t == 60 or t == 160 or t == 300:
			_snap("death %d" % t)
		if t == 300:
			phase = "after"
			t = 0
		return false
	if phase == "after":
		if t == 330:
			_snap("5 s after the death")
			sheet.save_png("%s_death.png" % pre)
			var left := 0
			for s in shots:
				if is_instance_valid(s) and not s.is_queued_for_deletion():
					left += 1
			print("removed ", g.removed, " shots left ", left)
			return true
	return false
