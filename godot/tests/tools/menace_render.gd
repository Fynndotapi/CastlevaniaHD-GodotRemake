# Debug render (not headless): godot --path godot --script res://tests/tools/menace_render.gd -- <out prefix>
# Menace (docs/enemies/last.md): both facings through sleep, wake, ready, combos, jump smash (crouch / rise / fall / landing), swipe, kick, slam, knock-back,
# lying down, get-up, then the death with 5 s after it (nothing may be left on the stage). One contact sheet per facing (<prefix>_l.png / _r.png) and <prefix>_death.png.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
const FLOOR_Y := 1904.0   # the arena floor band; a StageHit floor under him (BT-6m: ray landings + base collision)
const GX := 2400.0
const K := 0.55    # stage scale (he is 2x size)
const DIR := "res://assets/enemies/last"
# [label, state, tick to capture (ticks since the state was forced)]
const SHOTS := [["asleep", 12, 30], ["wake a", 13, 150], ["wake b", 13, 400], ["wake c", 13, 700], ["ready", 0, 100], ["combo hit", 2, 540], ["combo end", 2, 700],
	["crouch", 10, 250], ["rise", 10, 380], ["fall", 10, 440], ["landing", 10, 520], ["landed", 10, 700], ["swipe", 14, 330], ["kick", 15, 400], ["kick2", 16, 450],
	["slam", 17, 130], ["knock head", 18, 60], ["knocked landed", 18, 300], ["down", 20, 120], ["get up", 21, 150]]
var pre := "user://menace"
var stage := Node2D.new()
var m: EnemyMenace
var pl: Node2D
var step := 0
var face := -1
var t := 0
var sheet: Image
var tile_i := 0
var phase := "setup"
const COLS := 5

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	Engine.time_scale = 1.0   # more makes the physics steps fall behind the skeleton (8 steps per frame cap)
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.4, 0.4)
	bg.size = Vector2(9000, 4000)
	bg.position = Vector2(0, -400)
	bg.z_index = -4000
	stage.add_child(bg)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.2, 0.2)
	fl.position = Vector2(1000, FLOOR_Y)
	fl.size = Vector2(3000, 200)
	fl.z_index = -10
	stage.add_child(fl)
	stage.scale = Vector2(K, K)
	stage.position = Vector2(576.0 - GX * K, 560.0 - FLOOR_Y * K)
	root.add_child(stage)

func _spawn(f: int) -> void:
	if m != null and is_instance_valid(m):
		m.queue_free()
		pl.queue_free()
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(GX + f * 700.0, FLOOR_Y)
	stage.add_child(pl)
	m = EnemyMenace.new()
	m.position = Vector2(GX, FLOOR_Y)
	m.facing = f
	m.hit = TestHarness.flat_floor(int(FLOOR_Y), 400)
	m.is_solid = m.hit.point
	stage.add_child(m)
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()

func _force() -> void:
	var s: int = SHOTS[step][1]
	m.script_done = true
	m.forced_pick = 0   # no picker: every state is looked at on its own
	m.awake = s != 12 and s != 13
	m.standing = s != 12 and s != 13
	m.position = Vector2(GX, FLOOR_Y)
	m.facing = face
	m._place_sprite()
	m._enter(s)

func _snap(label: String) -> void:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var o: Vector2 = stage.position + m.position * K
	var r := Rect2i(int(o.x) - 384, int(o.y) - 400, 768, 432)
	var tile := img.get_region(r)
	tile.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	sheet.blit_rect(tile, Rect2i(0, 0, 320, 180), Vector2i((tile_i % COLS) * 320, (tile_i / COLS) * 180))
	tile_i += 1
	print("tile ", tile_i, " ", label, " state ", m.state, " sub ", m.sub, " anim ", m.jp.anim, " step ", m.jp.step, " pos ", m.position, " facing ", m.facing, " flip ", m.jp.flip)

func _physics_process(_d: float) -> bool:
	t += 1
	if phase == "setup":
		if t == 1:
			_spawn(face)
			sheet = Image.create(COLS * 320, 4 * 180, false, Image.FORMAT_RGBA8)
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
				if face == -1:
					face = 1
					phase = "setup"
					t = 0
				else:
					phase = "death"
					face = -1
					t = 0
					_spawn(-1)
					sheet = Image.create(COLS * 320, 180, false, Image.FORMAT_RGBA8)
					tile_i = 0
			else:
				t = 0
				m.vel = Vector2.ZERO
				m.jv = Vector2.ZERO
				_force()
		return false
	if phase == "death":
		if t == 4:
			m.awake = true
			m.standing = true
			m._enter(EnemyMenace.S_READY)
		if t == 30:
			m.hp = 1.0
			m.hit_part = 5
			m.receive_hit(100.0)
		if t == 100 or t == 600 or t == 1000 or t == 1400:
			_snap("death %d" % t)
		if t == 1500:
			phase = "after"
			t = 0
		return false
	if phase == "after":
		if t == 330:
			_snap("5 s after the death")
			sheet.save_png("%s_death.png" % pre)
			print("removed ", m.removed, " visible ", m.visible)
			return true
	return false
