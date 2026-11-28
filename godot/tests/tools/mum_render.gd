# Debug render (not headless): godot --path godot --script res://tests/tools/mum_render.gd -- <out prefix>
# Mummy (docs/enemies/mum.md): both facings through the 2 s spawn wipe, walk, the attack (anims 2..6 + part 1), and death (palette flash, sand mesh, pieces) + 5 s;
# nothing may be left on the stage afterwards.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var es: Array = []
var pls: Array = []
var stage := Node2D.new()
var pre := "user://mum"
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
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/mum/enemy.json"))
	for fn in DirAccess.open("res://assets/json").get_files():
		if fn.begins_with("EnemyParam_dlc") and fn.ends_with(".json"):
			for r in JSON.parse_string(FileAccess.get_file_as_string("res://assets/json/" + fn)).records:
				if r.name == "mum" and j.stats == null:
					j.stats = {"name": "mum", "record": r}
	for i in 2:
		var pl: Node2D = gs.new()
		pl.position = Vector2(2000, FLOOR_Y)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemyMum.new()
		e.position = Vector2(120 if i == 0 else 320, 303)
		e.hit = h
		e.is_solid = h.point
		stage.add_child(e)
		e.setup("res://assets/enemies/mum", j, pl)
		e.facing = 1 if i == 0 else -1
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10, 40, 70, 100, 130: _snap("spawn%d" % f)   # 0.17 .. 2.2 s
		150, 180, 210: _snap("walk%d" % f)
		220:   # players near and in sight: attack at the next decision
			pls[0].position = Vector2(es[0].position.x + 150, FLOOR_Y)
			pls[1].position = Vector2(es[1].position.x - 150, FLOOR_Y)
			for e in es: e.wait = 0.0
		226, 236, 250, 262, 272, 285, 300, 320: _snap("attack%d" % f)
		400:
			for e in es: e.receive_hit(9999.0)
		402, 406, 412, 418, 424, 432, 444, 452, 462, 480: _snap("dead%d" % f)
		900:
			for e in es: print("removed ", e.removed)
		1000:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c in pls or c is EnemyMum))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			for e in es: print("children: ", e.get_children().map(func(c): return c.get_class()))
			return true
	return false
