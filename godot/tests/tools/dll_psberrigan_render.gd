# Debug render (not headless): godot --path godot --script res://tests/tools/dll_psberrigan_render.gd -- <out prefix>
# DLL_PSberrigan (docs/enemies/DLL_PSberrigan.md): two knights (facing right / left) on a floor: idle, chase (turn, walk), attack (wind-up, lunge), death (fade + fire puffs);
# nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/01/dll_psberrigan/beriga"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllberrigan"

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
	for x in 60:
		hit.set_type(x, 10, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.5, 0.55)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.2, 0.15)
	fl.position = Vector2(0, 160)
	fl.size = Vector2(960, 16)
	fl.z_index = -3000
	stage.add_child(fl)
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(0, -60)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(400, 160)
	t.position = Vector2(430, 160)
	for i in 2:
		var z := EnemyDllPSberrigan.new()
		z.position = Vector2(250 + 300 * i, 160 + 0)
		z.facing = 1 if i == 0 else -1
		z.hit = hit
		z.is_solid = hit.point
		z.hard = i == 1
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_PSberrigan")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: _snap("idle")
		300: zs[0].hit_flag = true
		320: zs[1].hit_flag = true
		340: for e in zs: e.hp = 50.0
		345: for e in zs: e.hit_flag = true
		360: _snap("flinch")
		400: _snap("chase0")
		500: _snap("chase1")
		700: _snap("attack0")
		800: _snap("attack1")
		900: _snap("attack2")
		1000:
			for e in zs:
				e.kill()
		1010: _snap("dead0")
		1040: _snap("dead1")
		1070: _snap("dead2")
		1600:
			var left := stage.get_children().filter(func(c): return c is EnemyBase and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("knights left: ", left.size(), " effects left: ", fx.size())
			return true
	return false
