# Debug render (not headless): godot --path godot --script res://tests/tools/puppet_switch_render.gd -- <out prefix>
# Puppet Master Puppet Switch (state 7) with the real ironMaiden gimmick, entrance skipped: the hand carrying the doll (hand anim 6 / 7 = OPD frames 13..17),
# the maiden's reply and the dummy doll (part 14) dropping where the player stood. Snapshots every 20 frames from sub 2 on.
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
const DIR := "res://assets/enemies/boss_puppet"
var f := 0
var m: EnemyPuppet
var pl: Node2D
var maiden: GimmickIronMaiden
var stage := Node2D.new()
var pre := "user://pms"
var shots := 0
var last_sub := -1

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
	stage.position = Vector2(-100, -60)
	root.add_child(stage)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(250, 330)
	stage.add_child(pl)
	m = EnemyPuppet.new()
	m.position = Vector2(300, 240)
	stage.add_child(m)
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()
	m.is_solid = func(pt: Vector2) -> bool: return pt.y >= 330.0
	m.awake_fight = true
	m.stage_start()   # vt+0x54: +0x117 (the entrance is skipped)
	m._enter(EnemyPuppet.S_WAIT)
	m.rdy = true
	maiden = GimmickIronMaiden.new()
	maiden.param0 = 1
	maiden.z_index = DrawOrder.GIMMICK   # StageObjects puts gimmicks behind the characters; the maiden door depth 5327.68 < enemy 10000 (0x827ee740, 0x8291f97c)
	maiden.position = Vector2(400, 330)
	stage.add_child(maiden)
	maiden._make_sprites()
	maiden.boss = m
	m.maiden_points = [{"pos": maiden.position, "flag": true, "node": maiden}]
	m.maiden_cur = 0
	m.has_target = true
	m.maiden_pos = m.position
	m.pick = EnemyPuppet.S_SWITCH

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(dt: float) -> bool:
	f += 1
	maiden.update(dt, [pl])
	if m.state == EnemyPuppet.S_SWITCH and m.sub != last_sub:
		print("f %d state 7 sub %d limb %d anim %s" % [f, m.sub, m.sw_limb, str(m.arms[m.sw_limb][2].animation) if m.sw_limb >= 0 else "-"])
		last_sub = m.sub
	if m.state == EnemyPuppet.S_SWITCH and m.sub >= 2 and f % 20 == 0 and shots < 24:
		_snap("s%d_f%d" % [m.sub, f])
		shots += 1
	if f > 1500 or (shots > 0 and m.state == EnemyPuppet.S_WAIT and f > 100):
		quit(0)
	return false
