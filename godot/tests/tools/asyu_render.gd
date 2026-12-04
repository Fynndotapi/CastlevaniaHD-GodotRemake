# Debug render (not headless): godot --path godot --script res://tests/tools/asyu_render.gd -- <out prefix>
# Astarte (docs/enemies/asyu.md): wall + opening, intro, walk, turn, charm (hearts, caught player), leap (triangle bolts), swing A, swing B (sweep + whirl),
# both facings, death (die2 kirakira, wipe + statue reveal, strips, wall break, cells) + 5 s. Forces each state from the script.
extends SceneTree
const STUB := """extends Node2D
var dead := false
var possessed_by = null
var held_by = null
var forced_dir := 0
var def = null
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
func _draw() -> void:
	draw_rect(Rect2(-4, -39, 8, 39), Color(0.2, 0.5, 1.0, 0.8))
"""
const DIR := "res://assets/enemies/boss_asyu"
var f := 0
var m: EnemyAsyu
var pl: Node2D
var stage := Node2D.new()
var pre := "user://asyu"
var seq: Array = []   # [frame, label, callable]

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.35)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(2.0, 2.0)
	root.add_child(stage)
	var fl := ColorRect.new()
	fl.color = Color(0.15, 0.12, 0.1)
	fl.size = Vector2(1000, 60)
	fl.position = Vector2(0, 304)
	fl.z_index = -10
	stage.add_child(fl)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(150, 304)
	stage.add_child(pl)
	m = EnemyAsyu.new()
	m.position = Vector2(300, 303)
	m.facing = 1
	stage.add_child(m)
	m.hit = TestHarness.flat_floor(304, 100)   # BT-6a: the base terrain; one wall column (x 160..175) shortens the first leap's back line
	for ty in range(10, 19):
		m.hit.data[(ty * m.hit.w + 10) * 2 + 1] = 3
	var wl := ColorRect.new()
	wl.color = Color(0.3, 0.25, 0.2)
	wl.position = Vector2(160, 160)
	wl.size = Vector2(16, 144)
	wl.z_index = -10
	stage.add_child(wl)
	m.is_solid = m.hit.point
	m.players = [pl]
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _force(s: int) -> void:
	m.position = Vector2(300, 304)
	m.vel = Vector2.ZERO
	m._go(s)

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		3: _snap("wait")
		5: pl.position.x = 200
		60, 160, 220: _snap("start%d" % f)
		300: _force(EnemyAsyu.S_WALK); m.walk_time = 3.0
		330: _snap("walk")
		340: m.walk_time = 0.0
		345: _force(EnemyAsyu.S_TURN)
		352, 365: _snap("turn%d" % f)
		400: _force(EnemyAsyu.S_CH1)
		440, 470, 490, 520, 560, 600: _snap("charm%d" % f)
		780: m.caught = false
		800: _force(EnemyAsyu.S_LEAP1)
		830, 880, 920, 960, 1000, 1040, 1080: _snap("leap%d" % f)
		1200: _force(EnemyAsyu.S_SWA1)
		1230, 1260, 1275, 1290, 1310: _snap("swingA%d" % f)
		1400: _force(EnemyAsyu.S_SWB1)
		1440, 1470, 1490, 1510, 1540, 1580: _snap("swingB%d" % f)
		1700:
			m.facing = -1
			pl.position.x = 420
			_force(EnemyAsyu.S_SWB1)
		1780, 1800, 1840: _snap("left_swingB%d" % f)
		1900:
			m.facing = -1
			_force(EnemyAsyu.S_CH1)
		1990, 2030: _snap("left_charm%d" % f)
		2060:
			m.facing = -1
			_force(EnemyAsyu.S_LEAP1)   # facing left: the back line runs right (no wall)
		2110, 2150, 2185, 2215, 2245: _snap("left_leap%d" % f)
		2300: m.facing = 1; m.kill()
		2350, 2400, 2473, 2533, 2593, 2680, 2720, 2800, 2860, 2950, 3040, 3100: _snap("death%d" % (f - 100))   # D2 from 2383: wipe 1.5 / 2.5 s, reveal, strips; break 2713; cells 2773..
		3400, 3600: _snap("after")
		3660: quit(0)
	return false
