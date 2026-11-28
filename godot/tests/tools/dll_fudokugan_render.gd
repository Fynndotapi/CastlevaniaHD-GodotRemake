# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fudokugan_render.gd -- <out prefix>
# DLL_FuDokugan (docs/enemies/DLL_FuDokugan.md): hover + weave, both facings, a companion dies (souls), rain, death + effects; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_dokugan/dokugan"
class Comp extends Node2D:
	var pub_dead := false
	var pub_pos := Vector2.ZERO
var f := 0
var es: Array = []
var stage := Node2D.new()
var tgt := Node2D.new()
var comps := {}
var pre := "user://dllfudokugan"

func _find(n: String, _pt: Vector2, _me: Node) -> Node2D:
	return comps.get(n, null)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.3, 0.35, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(3, 3)
	root.add_child(stage)
	tgt.position = Vector2(150, 150)
	stage.add_child(tgt)
	for n in ["DLL_FuKyokotsu", "DLL_FuRyukibi"]:
		var c := Comp.new()
		c.position = Vector2(60, 140) if n == "DLL_FuKyokotsu" else Vector2(260, 140)
		c.pub_pos = c.position
		stage.add_child(c)
		comps[n] = c
	for i in 2:
		var e := EnemyDllFuDokugan.new()
		e.position = Vector2(100 + 120 * i, 110)
		e.facing = 1 if i == 0 else -1
		e.room_at = func(_p: Vector2) -> int: return 1
		e.find_enemy = _find
		stage.add_child(e)
		e.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuDokugan")}, tgt)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 3:
		for e in es:
			e.p_wall_l_ofs.x = -e.position.x
			e.p_wall_r_ofs.x = 480.0 - e.position.x
			e.r_wall_l = 1
			e.r_wall_r = -1
			e.r_ceil = 1
			e.r_floor = -1
	if f % 60 == 0 and f < 1200: print(f, " ", es.map(func(e): return [e.state, e.souls, e.position.snapped(Vector2(1,1)), e.spr.animation]))
	match f:
		200: _snap("hover")
		400:
			(comps["DLL_FuKyokotsu"] as Comp).pub_dead = true
			(comps["DLL_FuRyukibi"] as Comp).pub_dead = true
		600: _snap("souls_spawn")
		1000:
			_snap("souls_arrived")
			var s0: AnimatedSprite2D = es[0].soul_sprite[0]
			print("soul0 vis ", s0.visible, " pos ", s0.position, " anim ", s0.animation, " frame ", s0.frame, " playing ", s0.is_playing(), " soul_pos ", es[0].soul_pos[0], " head ", es[0].position, " souls ", es[0].souls)
		1500:
			for e in es:
				e.kill()
		1503: _snap("dead0")
		1530: _snap("dead1")
		1900:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFuDokugan and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("skulls left: ", left.size(), " effects left: ", fx.size(), " states: ", es.map(func(e): return e.state))
			return true
	return false
