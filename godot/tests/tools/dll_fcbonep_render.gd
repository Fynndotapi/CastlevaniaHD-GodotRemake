# Debug render (not headless): godot --path godot --script res://tests/tools/dll_fcbonep_render.gd -- <out prefix>
# DLL_FCbonep (docs/enemies/DLL_FCbonep.md): two bone pillars between which the target stands (both facings): wait, aim, flash (anim 1),
# fireballs (both directions), Hard spread on the right one, death (flame); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fcbonep/fcbonep"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllbonep"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	for tx in range(196, 216):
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
	floor_r.position = Vector2(3136, 640)
	floor_r.size = Vector2(320, 16)
	floor_r.z_index = -3000
	var wall_r := ColorRect.new()
	wall_r.color = Color(0.25, 0.2, 0.15)
	wall_r.position = Vector2(3408, 480)
	wall_r.size = Vector2(16, 160)
	wall_r.z_index = -3000
	stage.scale = Vector2(4, 4)
	stage.position = Vector2(-3180 * 4, -560 * 4)
	root.add_child(stage)
	stage.add_child(floor_r)
	stage.add_child(wall_r)
	stage.add_child(t)
	t.position = Vector2(3290, 640)
	for i in 2:
		var z := EnemyDllFcBonep.new()
		z.position = Vector2(3230 + 120 * i, 620)
		z.facing = -1 if i == 0 else 1
		z.hit = hit
		z.is_solid = hit.point
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		z.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FCbonep")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	if f in [8, 20, 50, 80, 85, 100, 110, 130, 150, 180, 240, 300]:
		_snap("f%d" % f)
	match f:
		12:
			zs[0].timer = 2.9
		40:
			zs[1].timer = 1.4
		330:
			zs[0].kill()
			zs[1].kill()
		334: _snap("dead0")
		340: _snap("dead1")
		346: _snap("dead2")
		352: _snap("dead3")
		700:
			var left := stage.get_children().filter(func(c): return (c is EnemyDllFcBonep and not c.removed) or c is DllShotFireball)
			print("left: ", left.size())
			return true
	return false
