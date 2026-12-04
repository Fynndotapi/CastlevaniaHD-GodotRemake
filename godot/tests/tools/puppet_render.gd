# Debug render (not headless): godot --path godot --script res://tests/tools/puppet_render.gd -- <out prefix>
# Puppet Master (docs/enemies/puppet.md): entrance (strings), idle sway, doll summon (anim 3, dolls), death (anims 12..14, shatter, burst) + 5 s.
extends SceneTree
const STUB := """extends Node2D
var held_by: Node = null
var in_maiden := false
var dead := false
var max_hp := 300.0
var damage = null
func low_posture() -> bool: return false
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -40), Vector2(8, 39))
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var m: EnemyPuppet
var pl: Node2D
var maiden: GimmickIronMaiden = null
var stage := Node2D.new()
var pre := "user://puppet"
const DIR := "res://assets/enemies/boss_puppet"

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
	stage.position = Vector2(0, -60)
	root.add_child(stage)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(150, 300)
	stage.add_child(pl)
	m = EnemyPuppet.new()
	m.position = Vector2(300, 240)
	stage.add_child(m)
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m.view_rect = func() -> Rect2: return Rect2(120, 30, 400, 240)   # the 2x stage view of this render (zoom 3 equivalent: pass-1 scale 1)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: pl.position.x = 250
		20, 40, 60, 90, 130, 200, 400, 800, 1200: _snap("enter%d" % f)
		1500: _snap("idle")
		1510:
			m.rng.seed = 3
		1800, 2100: _snap("dolls%d" % f)
		2200:
			m.maiden_points = [{"pos": Vector2(520, 300), "flag": false}]
			m.hp = m.max_hp * 0.7
			m._pick_maiden()
		2350, 2500, 2700, 2900: _snap("crawl%d" % f)
		3000:
			m.maiden_cur = 0
			m.has_target = true
			m.maiden_pos = m.position; m.crawl_dir = Vector2.ZERO; m.pick = -1
			maiden = GimmickIronMaiden.new()   # the real gimmick, not a bare point
			maiden.param0 = 1
			maiden.z_index = DrawOrder.GIMMICK   # as StageObjects: behind the enemies (door depth 5327.68 < 10000)
			maiden.position = m.position + Vector2(40, 40)
			stage.add_child(maiden)
			maiden._make_sprites()
			maiden.boss = m
			m.maiden_points = [{"pos": maiden.position, "flag": false, "node": maiden}]
			m.sw_count = 0
		3300, 3500, 3600, 3650, 3700, 3750, 3800, 3900: _snap("switch%d" % f)
		4000: m.kill()
		4100, 4300, 4500, 4700, 4900: _snap("death%d" % f)
		5400: _snap("after5s")
		5410:
			quit(0)
	if maiden != null:
		maiden.update(1.0 / 60.0, [pl])
	if f > 1510 and f < 4000 and m.state == EnemyPuppet.S_WAIT and f != 2200:
		m.atk_t = 100.0
	return false
