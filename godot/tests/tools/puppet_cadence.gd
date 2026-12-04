# Headless trace: godot --headless --path godot --script res://tests/tools/puppet_cadence.gd -- <seconds> <hp fraction>
# Puppet Master in the 00_01 boss room (boss (2288, 1116), maidens (2188, 1175) / (2388, 1175) with set.dat param[1] = 1, two map maidens),
# a stub player standing at (2288, 1175). Prints every state change with the game time, to see the cadence of the attacks (docs/enemies/puppet.md).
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
"""
const DIR := "res://assets/enemies/boss_puppet"
var f := 0
var m: EnemyPuppet
var pl: Node2D
var maidens: Array = []
var last := -1
var last_sub := -1
var secs := 90.0
var hp_frac := 1.0

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: secs = float(a[0])
	if a.size() > 1: hp_frac = float(a[1])
	var stage := Node2D.new()
	root.add_child(stage)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	pl = gs.new()
	pl.position = Vector2(2288, 1175)
	stage.add_child(pl)
	m = EnemyPuppet.new()
	m.position = Vector2(2288, 1116)
	stage.add_child(m)
	m.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), pl)
	m._ensure_init()
	m.view_rect = func() -> Rect2: return Rect2(2088, 1000, 400, 240)
	m.is_solid = func(pt: Vector2) -> bool: return pt.y >= 1175.0
	m.hp = m.max_hp * hp_frac
	for d in [[Vector2(2188, 1175), true], [Vector2(2388, 1175), true], [Vector2(1500, 1175), false], [Vector2(2800, 1175), false]]:
		var g := GimmickIronMaiden.new()
		g.param0 = 0
		g.boss_room = d[1]
		g.position = d[0]
		stage.add_child(g)
		g._make_sprites()
		g.boss = m
		maidens.append(g)
		m.maiden_points.append({"pos": g.position, "flag": d[1], "node": g})

func _physics_process(dt: float) -> bool:
	f += 1
	for g in maidens:
		g.update(dt, [pl])
	if m.state != last or (m.state == EnemyPuppet.S_SWITCH and m.sub != last_sub):
		print("%6.2f s  state %d sub %d  hp %.0f%%  dolls %d  pick %d  target %s sw_count %d" % [f * dt, m.state, m.sub, 100.0 * m.hp / m.max_hp, m.dolls, m.pick, str(m.has_target), m.sw_count])
		last = m.state
		last_sub = m.sub
	if f * dt >= secs:
		quit(0)
	return false
