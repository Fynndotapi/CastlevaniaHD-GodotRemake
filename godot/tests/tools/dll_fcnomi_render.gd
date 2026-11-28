# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcnomi_render.gd -- <out prefix>
# DLL_FCnomi (docs/enemies/DLL_FCnomi.md): two walkers (facing left / right) hopping at a target between them on a floor with a wall (low / high hops,
# wall clamp, turn), a rider on a moving stand-in eagle point (DLL_FCaltair is not built) that drops when the target is below, a franc-mode one
# waiting for its link (anim 1), death flames; nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcnomi/fcnomi"
var f := 0
var zs: Array = []
var t := Node2D.new()
var eagle := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllnomi"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(170, 216):
		hit.set_type(tx, 40, 3)
	for ty in range(30, 40):
		hit.set_type(213, ty, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.15)
	floor_r.position = Vector2(2720, 640)
	floor_r.size = Vector2(736, 16)
	floor_r.z_index = -3000
	var wall_r := ColorRect.new()
	wall_r.color = Color(0.25, 0.2, 0.15)
	wall_r.position = Vector2(3408, 480)
	wall_r.size = Vector2(16, 160)
	wall_r.z_index = -3000
	var em := ColorRect.new()   # stand-in eagle point marker
	em.color = Color(1, 1, 0)
	em.size = Vector2(4, 4)
	em.position = Vector2(-2, -2)
	eagle.add_child(em)
	stage.scale = Vector2(2, 2)
	stage.position = Vector2(-2900 * 2, -400 * 2)
	root.add_child(stage)
	stage.add_child(floor_r)
	stage.add_child(wall_r)
	stage.add_child(t)
	t.position = Vector2(3290, 640)
	eagle.set_meta("set_name", "DLL_FCaltair")
	eagle.position = Vector2(3200, 560)
	stage.add_child(eagle)
	var spots := [[Vector2(3230, 620), -1, 0], [Vector2(3380, 620), 1, 0], [Vector2(3200, 560), 1, 1], [Vector2(3330, 600), -1, 16]]
	for s in spots:
		var z := EnemyDllFcNomi.new()
		z.position = s[0]
		z.facing = s[1]
		z.param = s[2]
		z.hit = hit
		z.is_solid = hit.point
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		z.find_enemy = func(n: String, p: Vector2, _m) -> Node2D: return eagle if n == "DLL_FCaltair" and p.distance_to(eagle.position) <= 1.5 else null
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCnomi")}, t)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f < 120:
		eagle.position.x = 3200 - f * 0.5   # the stand-in eagle flies left
	if f == 120:
		t.position = Vector2(eagle.position.x + 20, 640)   # target below the rider -> it drops
	if f in [8, 20, 30, 45, 60, 90, 125, 140, 160, 200, 260, 320]:
		_snap("f%d" % f)
		print(f, " ", zs.map(func(z): return "s%d (%d,%d) d%d" % [z.state, z.position.x, z.position.y, z.dir]))
	match f:
		340:
			for z in zs:
				z.kill()
		344: _snap("dead0")
		350: _snap("dead1")
		356: _snap("dead2")
		700:
			var left := stage.get_children().filter(func(c): return c is EnemyDllFcNomi and not c.removed)
			print("left: ", left.size())
			return true
	return false
