# Debug render (not headless): godot --path godot --script res://tests/tools/dll_ryukotsu_render.gd -- <out prefix>
# DLL_Ryukotsu (docs/enemies/DLL_Ryukotsu.md): two skeletons (facing right / left): form 1 (walk, jump, attack), transform bursts, form 2, dragon (steps, slam, fire, aimed), death burst;
# nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_ryukotsu/ryukotsu"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllryukotsu"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.new()
	hit.w = 100
	hit.h = 30
	hit.data.resize(100 * 30 * 2)
	for y in 30:
		for x in 100:
			hit.data[(y * 100 + x) * 2] = 1
	for x in 100:
		hit.set_type(x, 12, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.5, 0.55)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.2, 0.15)
	fl.position = Vector2(0, 192)
	fl.size = Vector2(1600, 16)
	fl.z_index = -3000
	stage.add_child(fl)
	stage.scale = Vector2(2, 2)
	stage.position = Vector2(0, -20)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(420, 192)
	for i in 2:
		var z := EnemyDllRyukotsu.new()
		z.position = Vector2(250 + 300 * i, 192)
		z.facing = 1 if i == 0 else -1
		z.hit = hit
		z.is_solid = hit.point
		z.hard = i == 1
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_Ryukotsu")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		5: _snap("start")
		120: _snap("form1_a")
		180: _snap("form1_b")
		200:
			for e in zs: e.receive_hit(e.max_hp * 5.0, 0)
		230: _snap("burst1")
		330: _snap("burst1_parts")
		460: _snap("form2_a")
		560: _snap("form2_b")
		600:
			for e in zs: e.receive_hit(e.max_hp * 5.0, 0)
		640: _snap("burst2")
		760: _snap("burst2_parts")
		900: _snap("dragon_a")
		1000: _snap("dragon_b")
		1100: _snap("dragon_c")
		1200:
			for e in zs: e.receive_hit(e.max_hp * 5.0, 0)
		1260: _snap("death_a")
		1400: _snap("death_b")
		1500: _snap("death_c")
		2200:
			var left := stage.get_children().filter(func(c): return c is EnemyBase and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("skeletons left: ", left.size(), " effects left: ", fx.size())
			return true
	return false
