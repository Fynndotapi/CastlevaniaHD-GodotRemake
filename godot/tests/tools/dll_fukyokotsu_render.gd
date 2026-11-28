# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fukyokotsu_render.gd -- <out prefix>
# DLL_FuKyokotsu (docs/enemies/DLL_FuKyokotsu.md): patrol both facings, hop, both souls, death flicker + effects; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_kyokotsu/kyokotsu"
class Comp extends Node2D:
	var pub_dead := false
	var pub_pos := Vector2.ZERO
var f := 0
var es: Array = []
var stage := Node2D.new()
var tgt := Node2D.new()
var comps := {}
var pre := "user://dllfukyokotsu"

func _find(n: String, _pt: Vector2, _me: Node) -> Node2D:
	return comps.get(n, null)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.new()
	hit.w = 60
	hit.h = 20
	hit.data.resize(60 * 20 * 2)
	for y in 20:
		for x in 60:
			hit.data[(y * 60 + x) * 2] = 1
	for x in 41:   # arena: floor row 12 (y 192), ceiling row 2, walls at columns 2 and 40
		hit.set_type(x, 12, 3)
		hit.set_type(x, 2, 3)
	for y in range(2, 13):
		hit.set_type(2, y, 3)
		hit.set_type(40, y, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.35, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1.7, 1.7)
	stage.position = Vector2(0, 40)
	root.add_child(stage)
	tgt.position = Vector2(350, 192)
	stage.add_child(tgt)
	for n in ["DLL_FuDokugan", "DLL_FuRyukibi"]:
		var c := Comp.new()
		c.position = Vector2(120, 140) if n == "DLL_FuDokugan" else Vector2(560, 140)
		c.pub_pos = c.position
		stage.add_child(c)
		comps[n] = c
	for i in 2:
		var e := EnemyDllFuKyokotsu.new()
		e.position = Vector2(260 + 180 * i, 192)
		e.hit = hit
		e.is_solid = hit.point
		e.hard = i == 1
		e.facing = 1 if i == 0 else -1
		e.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		e.find_enemy = _find
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuKyokotsu")}, tgt, i == 1)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f % 60 == 0 and f < 1800: print(f, " ", es.map(func(e): return [e.state, e.souls, e.position.snapped(Vector2(1,1)), e.spr.animation, e.spr.frame, e.slots.map(func(s): return s.active)]))
	match f:
		200: _snap("patrol")
		400:
			(comps["DLL_FuDokugan"] as Comp).pub_dead = true
			(comps["DLL_FuRyukibi"] as Comp).pub_dead = true
		700: _snap("souls_spawn")
		1000:
			_snap("souls_arrived")
			var s0: AnimatedSprite2D = es[0].soul_sprite[0]
			print("soul0 vis ", s0.visible, " pos ", s0.position, " anim ", s0.animation, " souls ", es[0].souls, es[1].souls)
		1500:
			for e in es:
				e.kill()
		1503: _snap("dead0")
		1540: _snap("dead1")
		1900:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuKyokotsu and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("bodies left: ", left.size(), " effects left: ", fx.size(), " states: ", es.map(func(e): return e.state), " effects made ", es.map(func(e): return e.effects_made))
			return true
	return false
