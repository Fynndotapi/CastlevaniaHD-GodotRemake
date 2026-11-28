# Debug render (not headless): godot --path godot --script res://tests/tools/disk00_render.gd -- <out prefix>
# Disc Armor (docs/enemies/disk00.md): both facings through idle, walk toward / away, the full throw cycle (anim 2, disc outbound / drop / three bounces with sparks /
# return, catch anim 3), a knocked-away disc, and death (16 parts falling, sparks) + 5 s; nothing may be left on the stage afterwards.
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
var pre := "user://disk00"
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
	stage.scale = Vector2(2.0, 2.0)
	stage.position = Vector2(0, -160)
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
			h.data[(y * 64 + x) * 2 + 1] = 3 if y >= 19 else 0   # floor row 19 = px 304 (the grey rect at 302 is 2 px higher: art only)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	for i in 2:
		var pl: Node2D = gs.new()
		pl.position = Vector2(2000, FLOOR_Y)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemyDiscArmor.new()
		e.position = Vector2(200 if i == 0 else 700, 303)
		e.hit = h
		e.is_solid = h.point
		e.staged = true
		stage.add_child(e)
		e.setup("res://assets/enemies/disk00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/disk00/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		3:
			es[0].facing = 1
			es[1].facing = -1
			for e in es: e.t[0] = 0.05
		10, 30: _snap("idle%d" % f)
		40:   # player far ahead -> walk toward; second armour: player very close -> walk away
			pls[0].position = Vector2(es[0].position.x + 200, FLOOR_Y)
			pls[1].position = Vector2(es[1].position.x - 40, FLOOR_Y)
		70, 90, 110, 130: _snap("walk%d" % f)
		200:   # both at 100 px: throw
			pls[0].position = Vector2(es[0].position.x + 100, FLOOR_Y)
			pls[1].position = Vector2(es[1].position.x - 100, FLOOR_Y)
		205, 215, 225, 235, 245, 255, 265, 275: _snap("throw%d" % f)
		285, 300, 320, 340, 360, 380, 400, 440, 480, 520, 560, 600, 640, 680, 720: _snap("disc%d" % f)
	if f == 800 and es[1].disc != null:
		es[1].receive_hit(9999.0)   # armour 1 dies mid-throw: its death entry releases the disc (0x82487e28 -> mode 3 knocked fall)
	match f:
		804, 810, 820, 835, 860, 900, 940: _snap("knock%d" % f)
		1000:
			for e in es:
				if not e.dying: e.receive_hit(9999.0)
		1002, 1006, 1012, 1020, 1032, 1050, 1080, 1120, 1200, 1300: _snap("dead%d" % f)
		1700:
			for e in es: print("removed ", e.removed)
		1800:   # a disc released by a death lives on (invisible after its fade) until its 20 s life ends
			var discs := stage.get_children().filter(func(c): return c is DiscArmorDisc and not c.dead)
			print("released discs still alive at 1800: ", discs.size(), " ", discs.map(func(c): return "a=%.2f life=%.1f" % [c.alpha, c.life]))
		2500:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c in pls or c is EnemyDiscArmor))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
