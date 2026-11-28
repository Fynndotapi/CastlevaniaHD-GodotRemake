# Debug render (not headless): godot --path godot --script res://tests/tools/brauner_render.gd -- <out prefix>
# Brauner (docs/enemies/brau.md): wait, paint (state 3), the three shot states (ink bits + shot), flight (state 2: bat form, wander, swoop, dive), both facings,
# death + 5 s. The stone state runs 1300 frames: the thrown stone, its puffs, the petrify children (BraunerStone: bob, one broken by a hit, the rest fade after 7 s). Forces each state from the script; the arena (3169..3808 x 464..624, floor 594) is drawn as a frame.
extends SceneTree
const STUB := """extends Node2D
var dead := false
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
func _draw() -> void:
	draw_rect(Rect2(-4, -39, 8, 39), Color(0.2, 0.5, 1.0, 0.8))
"""
const DIR := "res://assets/enemies/brau00"
var f := 0
var m: EnemyBrauner
var pl: Node2D
var stage := Node2D.new()
var pre := "user://brau"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.3, 0.35)
	bg.size = Vector2(6000, 4000)
	bg.position = Vector2(-1000, -1000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1.6, 1.6)
	stage.position = Vector2(-3169.0 * 1.6 + 60.0, -440.0 * 1.6)
	root.add_child(stage)
	var fr := ReferenceRect.new()
	fr.position = Vector2(3169, 464)
	fr.size = Vector2(639, 160)
	fr.border_color = Color(1, 1, 0)
	fr.editor_only = false
	stage.add_child(fr)
	var fl := ColorRect.new()
	fl.color = Color(0.15, 0.12, 0.1)
	fl.size = Vector2(900, 60)
	fl.position = Vector2(3100, 595)
	fl.z_index = -10
	stage.add_child(fl)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(3400, 594)
	stage.add_child(pl)
	m = EnemyBrauner.new()
	m.position = Vector2(3488, 594)
	m.facing = -1
	stage.add_child(m)
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 595.0
	m.players = [pl]
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _force(s: int, pos := Vector2(3488, 594)) -> void:
	m.position = pos
	m.vel = Vector2.ZERO
	m.dead_flag = false
	m.state = -1
	m._go(s)
	m.picker = 99   # keep the picker out of the way

func _fresh(pos: Vector2) -> void:   # a new boss for a second death (the first one stays in its death state)
	m.queue_free()
	m = EnemyBrauner.new()
	m.position = pos
	m.facing = -1
	stage.add_child(m)
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 595.0
	m.players = [pl]
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()

func _break_one_stone() -> void:
	for c in stage.get_children():
		if c is BraunerStone and not c.dead:
			c.take_player_hit(500.0, 1, c.position - Vector2(20, 0))
			return

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		3: _snap("wait")
		10, 130: m.picker = 99
		200: _force(EnemyBrauner.S_PAINT)
		230, 270, 330, 400, 460, 520, 580, 640, 700, 760, 820, 880: _snap("paint%d" % f)
		900: _force(EnemyBrauner.S_CURSE)
		960, 1020, 1100, 1180, 1260, 1340, 1420, 1500: _snap("curse%d" % f)
		1600: m.facing = 1; _force(EnemyBrauner.S_POISON)
		1660, 1740, 1800, 1860, 1920, 1980, 2040: _snap("poison%d" % f)
		2100: m.facing = -1; _force(EnemyBrauner.S_STONE)
		2160, 2240, 2300, 2360, 2420, 2480, 2540, 2620, 2700, 2900, 3100, 3400: _snap("stone%d" % f)
		2640: _break_one_stone()   # a player hit on one child (rule 9: breakable, 20 HP) -> anim 3, debris + puffs
		3500: _force(EnemyBrauner.S_FLY, Vector2(3400, 560))
		3530, 3570, 3620, 3680, 3740, 3800, 3900: _snap("fly%d" % f)
		4300: _force(EnemyBrauner.S_HOVER)
		4400: m.hp = 0.0; m.kill()
		4420, 4500, 4600, 4700, 4800, 5100: _snap("death%d" % f)
		5200:
			_fresh(Vector2(3400, 540))
			m.picker = 99
			m.state = EnemyBrauner.S_FLY
			m.sub = 3
			m.play(0x23, true)
			m.tv = Vector2(60.0, -20.0)
		5240: _snap("flydead_before")
		5250: m.hp = 0.0; m.kill()
		5270, 5320, 5380, 5440, 5500, 5600, 5700, 5800, 6000: _snap("flydead%d" % f)
		6100:
			quit()
	return false
