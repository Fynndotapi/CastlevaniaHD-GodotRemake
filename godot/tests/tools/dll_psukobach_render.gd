# Debug render (not headless): godot --path godot --script res://tests/tools/dll_psukobach_render.gd -- <out prefix>
# DLL_PSukobach (docs/enemies/DLL_PSukobach.md): two fire spirits (facing right / left) bouncing in a room, the player in the room (shots counted), then death (slide, puffs, fade); nothing may be left 5 s after.
extends SceneTree
const DIR := "res://assets/enemies_dlc/04/dll_psukobach/ukback"
var f := 0
var zs: Array = []
var t := Node2D.new()
var stage := Node2D.new()
var pre := "user://dllukobach"

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var hit := StageHit.new()
	hit.w = 28
	hit.h = 14
	hit.data.resize(28 * 14 * 2)
	for y in 14:
		for x in 28:
			hit.data[(y * 28 + x) * 2] = 1
	for x in 28:
		hit.set_type(x, 0, 2)
		hit.set_type(x, 13, 3)
	for y in 14:
		hit.set_type(0, y, 2)
		hit.set_type(27, y, 2)
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.22, 0.3)
	bg.size = Vector2(448, 224)
	bg.z_index = -4000
	stage.add_child(bg)
	stage.scale = Vector2(2.8, 2.8)
	root.add_child(stage)
	stage.add_child(t)
	t.position = Vector2(224, 200)
	for i in 2:
		var z := EnemyDllPSukobach.new()
		z.position = Vector2(150 + 150 * i, 100)
		z.facing = 1 if i == 0 else -1
		z.param = i
		z.hit = hit
		z.is_solid = hit.point
		z.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
		stage.add_child(z)
		z.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_PSukobach")}, t, i == 1)
		zs.append(z)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		30: _snap("fly0")
		130: _snap("fly1")
		400:
			for e in zs: e.kill()
		410: _snap("dead0")
		450: _snap("dead1")
		480: _snap("dead2")
		900:
			var left := stage.get_children().filter(func(c): return c is EnemyBase and not c.removed)
			var fx := stage.get_children().filter(func(c): return c is AnimatedSprite2D and not c is EnemyBase)
			print("spirits left: ", left.size(), " effects left: ", fx.size(), " shots: ", zs[0].shots_requested + zs[1].shots_requested)
			return true
	return false
