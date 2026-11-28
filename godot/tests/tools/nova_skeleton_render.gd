# Debug render (not headless): godot --path godot --script res://tests/tools/nova_skeleton_render.gd -- <out prefix>
# Nova Skeleton (docs/enemies/YA_SK7.md): both facings asleep, woken by a player inside the box, the walk, the cast (glyph kind 3 + held anim 1), the Nitesco beam
# (anim 2), the hop (anim 3), and the death (5 pieces, 2 s fade) + 5 s; nothing may be left on the stage afterwards.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func absorbs_glyphs() -> bool: return false
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var es: Array = []
var pls: Array = []
var stage := Node2D.new()
var pre := "user://nova"
const FLOOR_Y := 302.0

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.4, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3.0, 3.0)
	stage.position = Vector2(0, -600)
	root.add_child(stage)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.2)
	floor_r.position = Vector2(0, FLOOR_Y)
	floor_r.size = Vector2(1000, 100)
	floor_r.z_index = -10
	stage.add_child(floor_r)
	var h := StageHit.new()
	h.w = 64
	h.h = 40
	h.data.resize(64 * 40 * 2)
	for x in 64:
		for y in 40:
			h.data[(y * 64 + x) * 2 + 1] = 3 if y >= 19 else 0
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/ya_sk7/enemy.json"))
	for i in 2:
		var pl: Node2D = gs.new()
		pl.position = Vector2(2000, FLOOR_Y)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemyNovaSkeleton.new()
		e.position = Vector2(150 if i == 0 else 420, FLOOR_Y + 1)
		e.hit = h
		e.is_solid = h.point
		e.facing = 1 if i == 0 else -1
		e.spawn_shot = func(s: Node) -> void: stage.add_child(s)
		stage.add_child(e)
		e.setup("res://assets/enemies/ya_sk7", j, pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10, 30: _snap("asleep%d" % f)
		35:   # players in front, level, 100 px: wake at the next idle loop end, walk, cast at the next walk loop end
			pls[0].position = Vector2(es[0].position.x + 100, FLOOR_Y)
			pls[1].position = Vector2(es[1].position.x - 100, FLOOR_Y)
		60, 90, 110, 130, 150, 170, 190, 210, 230, 250, 270, 290, 310, 340, 370, 400, 430: _snap("run%d" % f)
		450:
			for e in es: e.receive_hit(60.0)
		455, 470, 490, 510, 540, 560, 580: _snap("death%d" % f)
		900:
			_snap("after")
			var left := 0
			for c in stage.get_children():
				if c is EnemyNovaSkeleton: continue
				if c.get_class() == "Node2D" and c.get_script() != null and c.get_script().get_global_name() in ["EnemyGlyphShot", "EnemyMazeSpell"]:
					left += 1
			print("nodes of glyph / beam classes left on the stage: ", left)
			for e in es:
				print("enemy state ", e.state, " removed ", e.removed, " parts ", e.parts.size())
			quit()
	return false
